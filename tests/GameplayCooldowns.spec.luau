--!strict
-- Server authority over Dash and Monster Attack cooldowns, headless: the production per-actor
-- step (Gameplay/Simulation.stepActor, what the server runs for every actor each 1/60 s, and the
-- predicting client for its own) driven over a stand-in body, on the server path. A press starts
-- the cooldown; presses inside it are refused by the simulation's own checks; the action is ready
-- again when it ends; each monster's attack cooldown is its catalog COOLDOWN. Last, the HUD's
-- view (UX/ActionCooldownView) offers an action exactly when this step would take the press.
-- Physics is not simulated (Studio verifies movement); every rule here reads attributes and time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local ActionCooldownView = require(Shared.UX.ActionCooldownView)
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Attacks = require(Shared.Gameplay.Attacks)
local Config = require(Gameplay.Config)
local Context = require(Gameplay.Context)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local KeepThePumpkinRules = require(Gameplay.KeepThePumpkinRules)
local Objective = require(Gameplay.Objective)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local Simulation = require(Gameplay.Simulation)
local Types = require(Gameplay.Types)

local DT = 1 / 60
local ACTOR_ID = 1

-- The four playable monsters and their canonical attacks.
local MONSTERS =
	{ werewolf = "pounce", witch = "hex_gust", ghost = "phase_glide", skeleton = "rattle_apart" }
-- The whole launch roster: the four starters plus the six Coin monsters.
local ROSTER: { [string]: string } = table.clone(MONSTERS)
ROSTER.vampire = "bat_burst"
ROSTER.mummy = "tangle_wrap"
ROSTER.patchwork = "static_slam"
ROSTER.slime = "sludge_slide"
ROSTER.scarecrow = "crow_scatter"
ROSTER.gargoyle = "stone_drop"

-- An attribute holder standing in for a Model or a Part.
local function attributes(extra: { [string]: any }?): { [string]: any }
	local values: { [string]: any } = {}
	local object: { [string]: any } = {
		GetAttribute = function(_self, name: string): any
			return values[name]
		end,
		SetAttribute = function(_self, name: string, value: any)
			values[name] = value
		end,
	}
	for key, value in extra or {} do
		object[key] = value
	end
	return object
end

type Body = {
	actor: Types.Actor,
	model: any,
	held: { [string]: boolean }, -- InputAction name → pressed
}

local function body(monster: string): Body
	local held: { [string]: boolean } = {}
	local function action(name: string): any
		return {
			GetState = function(_self): boolean
				return held[name] == true
			end,
		}
	end
	local model = attributes()
	model:SetAttribute("mon", monster)
	model:SetAttribute("aid", ACTOR_ID)
	local state = "Enum.HumanoidStateType.Running"
	local humanoid = {
		WalkSpeed = Config.WALK_SPEED,
		MoveDirection = Vector3.zero,
		GetState = function(_self): string
			return state
		end,
		ChangeState = function(_self, next: string)
			state = next
		end,
	}
	local root = {
		Position = Vector3.zero,
		AssemblyLinearVelocity = Vector3.zero,
		CFrame = CFrame.new(),
	}
	local actor = {
		id = ACTOR_ID,
		model = model,
		root = root,
		humanoid = humanoid,
		player = nil,
		dash = action("Dash"),
		heavyDash = nil,
		grab = action("Grab"),
		ability = action("Ability"),
		monsterKeys = {},
		resetKey = nil,
		joints = {},
		limbs = {},
		limbCollide = {},
		carryAttachment = {},
		spawnCFrame = CFrame.new(),
		moving = false,
	}
	return { actor = (actor :: any) :: Types.Actor, model = model, held = held }
end

local function num(b: Body, name: string): number
	return Actor.num(b.model, name)
end

-- One simulation step for the body, as the step runs it: the actor pass, then the grab resolution.
local function stepAt(b: Body, t: number)
	Simulation.stepActor(b.actor, t)
	Objective.resolveGrabs(t)
end

-- A tap: the action held for one step at `t`, released on the next.
local function tap(b: Body, action: string, t: number)
	b.held[action] = true
	stepAt(b, t)
	b.held[action] = false
	stepAt(b, t + DT)
end

-- Steps with the inputs as they are, from `from` up to `to`.
local function run(b: Body, from: number, to: number)
	local t = from
	while t < to do
		stepAt(b, t)
		t += DT
	end
end

-- A loose pumpkin two studs away (in grab range), or one held by `holder`.
local function pumpkin(holder: number?): any
	local part = attributes({
		Position = Vector3.new(2, 0, 0),
		CanCollide = true,
		AssemblyLinearVelocity = Vector3.zero,
		AssemblyAngularVelocity = Vector3.zero,
		CFrame = CFrame.new(),
	})
	part:SetAttribute("holder", holder or 0)
	return { part = part, carry = { Attachment1 = nil }, home = CFrame.new() }
end

-- Runs `fn` with the simulation's world and pumpkin set, restoring them after (one process runs
-- every spec).
local function withWorld(fn: () -> ())
	local world, objective = Context.world, Context.objective
	Context.world = {
		floorY = 0,
		oobDepth = 50,
		inputContext = "GameplayInput",
		spawnFor = function()
			return CFrame.new()
		end,
	} :: any
	Context.objective = nil
	local ok, err = pcall(fn)
	Context.world, Context.objective = world, objective
	if not ok then
		error(err, 0)
	end
end

-- What the client reads for its HUD (Screens/Match/ActionWatch), from the same body and pumpkin.
local function factsOf(b: Body, now: number): ActionCooldownView.Facts
	local model = b.model
	local def = Actor.attackOfBody(model)
	local obj = Context.objective
	local holder = if obj then Actor.num(obj.part, "holder") else 0
	return {
		now = now,
		inputOn = true,
		body = true,
		canAct = Actor.bodyCanAct(model, now),
		busy = Actor.bodyBusy(model, now),
		freeAt = Actor.bodyBlockEnd(model),
		dashEnd = num(b, "dCd"),
		dashDuration = Config.DASH_COOLDOWN,
		attackEnd = num(b, "abCd"),
		attackDuration = if def then AttackCatalog.number(def, "COOLDOWN") else 0,
		attackCarrier = if def then def.carrier else nil,
		carrying = holder == ACTOR_ID,
		objective = obj ~= nil,
		closed = obj ~= nil and obj.part:GetAttribute("locked") == true,
		held = holder ~= 0,
		noGrabUntil = if obj then Actor.num(obj.part, "noGrab") else 0,
		lockoutUntil = num(b, "lockEnd"),
		lockoutDuration = KeepThePumpkin.REGRAB_LOCKOUT,
	}
end

-- Did a tap of `id` at `t` do anything? (Dash: a new cooldown; attack: a new activation; Grab: the
-- pumpkin became ours; Throw: the charge started.)
local function acted(b: Body, id: ActionCooldownView.ActionId, t: number): boolean
	local obj = Context.objective
	if id == "Dash" then
		local before = num(b, "dCd")
		tap(b, "Dash", t)
		return num(b, "dCd") ~= before
	elseif id == "MonsterAttack" then
		local before = num(b, "abAt")
		tap(b, "Ability", t)
		return num(b, "abAt") ~= before
	end
	local carrying = obj ~= nil and Actor.num(obj.part, "holder") == ACTOR_ID
	b.held.Grab = true
	stepAt(b, t)
	local result = if carrying
		then num(b, "chg") == t
		else obj ~= nil and Actor.num(obj.part, "holder") == ACTOR_ID
	b.held.Grab = false
	return result
end

return {
	["Dash: a press dashes and starts the Config.DASH_COOLDOWN cooldown"] = function()
		withWorld(function()
			local b = body("werewolf")
			tap(b, "Dash", 10)
			Expect.near(num(b, "dCd"), 10 + Config.DASH_COOLDOWN, 1e-9)
			Expect.near(num(b, "dEnd"), 10 + Config.DASH_DURATION, 1e-9)
		end)
	end,

	["Dash spam inside the cooldown is refused by the simulation"] = function()
		withWorld(function()
			local b = body("werewolf")
			tap(b, "Dash", 10)
			local ends = num(b, "dCd")
			for _, t in { 10.1, 10.4, 10.8, 11.1, ends - DT } do
				tap(b, "Dash", t)
				Expect.near(num(b, "dCd"), ends, 1e-9, "spam at " .. t)
				Expect.near(num(b, "dEnd"), 10 + Config.DASH_DURATION, 1e-9, "no second dash")
			end
		end)
	end,

	["Dash is ready again when its cooldown ends; a held key never re-fires"] = function()
		withWorld(function()
			local b = body("werewolf")
			tap(b, "Dash", 10)
			local ends = num(b, "dCd")
			-- Pressed during the cooldown and held through its end: refused, and no repeat.
			b.held.Dash = true
			run(b, 10.5, ends + 0.3)
			Expect.near(num(b, "dCd"), ends, 1e-9, "held through the end")
			b.held.Dash = false
			stepAt(b, ends + 0.3)
			-- Pressed again exactly as it ends: accepted.
			tap(b, "Dash", ends + 0.4)
			Expect.near(num(b, "dCd"), ends + 0.4 + Config.DASH_COOLDOWN, 1e-9)
			Expect.near(num(b, "dEnd"), ends + 0.4 + Config.DASH_DURATION, 1e-9)
			local second = num(b, "dCd")
			tap(b, "Dash", second)
			Expect.near(num(b, "dCd"), second + Config.DASH_COOLDOWN, 1e-9, "at the boundary")
		end)
	end,

	["each monster's attack cooldown is its catalog COOLDOWN: the whole launch roster"] = function()
		local seen = 0
		for _, def in MonsterCatalog.playable() do
			local attackId = ROSTER[def.id]
			Expect.truthy(attackId, def.id .. " is one of the ten")
			Expect.equal(def.starterAttack, attackId, def.id)
			local attack = AttackCatalog.get(attackId) :: AttackCatalog.AttackDef
			-- A cooldown that starts when the attack's last phase ends adds the worst case at the
			-- press (Bat Burst, Stone Drop: Attacks cooldownLead), corrected when it ends.
			local behavior = Attacks.behavior(attack.behavior)
			local lead = if behavior and behavior.cooldownLead
				then behavior.cooldownLead(attack)
				else 0
			local cooldown = AttackCatalog.number(attack, "COOLDOWN")
			Expect.truthy(cooldown >= 6 and cooldown <= 9, def.id .. " cooldown " .. cooldown)
			withWorld(function()
				local b = body(def.id)
				tap(b, "Ability", 20)
				Expect.near(num(b, "abAt"), 20, 1e-9, def.id .. " used")
				Expect.near(num(b, "abCd"), 20 + lead + cooldown, 1e-9, def.id .. " cooldown")
			end)
			seen += 1
		end
		Expect.equal(seen, 10)
	end,

	["attack spam is refused until the cooldown ends, then the attack is ready again"] = function()
		for monster in MONSTERS do
			withWorld(function()
				local b = body(monster)
				local counters = Context.monsterCounters(monster)
				local uses = counters.uses
				tap(b, "Ability", 20)
				local ends = num(b, "abCd")
				-- Mash every quarter second; the attack itself plays out between the presses.
				local t = 20 + 2 * DT
				while t < ends - 0.1 do
					tap(b, "Ability", t)
					run(b, t + 2 * DT, t + 0.25)
					t += 0.25
				end
				Expect.near(num(b, "abAt"), 20, 1e-9, monster .. ": spam refused")
				Expect.near(num(b, "abCd"), ends, 1e-9, monster .. ": cooldown unchanged")
				Expect.equal(counters.uses - uses, 1, monster .. ": one use counted")
				run(b, t, ends)
				tap(b, "Ability", ends + 0.01)
				Expect.near(num(b, "abAt"), ends + 0.01, 1e-6, monster .. ": ready again")
				Expect.equal(counters.uses - uses, 2, monster)
			end)
		end
	end,

	["the HUD offers each action exactly when the simulation would take a press"] = function()
		local T = 50
		-- Each situation: a monster, how to set it up at time T, and an optional pumpkin.
		type Situation = { name: string, monster: string, setup: (Body) -> (), pumpkin: number? }
		local situations: { Situation } = {
			{ name = "fresh", monster = "werewolf", setup = function() end, pumpkin = 0 },
			{
				name = "dash cooling",
				monster = "witch",
				setup = function(b)
					tap(b, "Dash", T - 0.5)
				end,
				pumpkin = 0,
			},
			{
				name = "attack cooling, lunge over",
				monster = "werewolf",
				setup = function(b)
					tap(b, "Ability", T - 2)
					run(b, T - 2 + 2 * DT, T)
				end,
			},
			{
				name = "own attack winding up",
				monster = "witch",
				setup = function(b)
					tap(b, "Ability", T - 0.1)
				end,
			},
			{
				name = "light stun",
				monster = "ghost",
				setup = function(b)
					b.model:SetAttribute("stunEnd", T + 0.3)
				end,
				pumpkin = 0,
			},
			{
				name = "ragdolled",
				monster = "werewolf",
				setup = function(b)
					b.model:SetAttribute("ragEnd", T + 0.5)
				end,
				pumpkin = 0,
			},
			{
				name = "hit-stop",
				monster = "skeleton",
				setup = function(b)
					b.model:SetAttribute("hStart", T + 0.1)
				end,
			},
			{
				name = "someone else holds it",
				monster = "ghost",
				setup = function() end,
				pumpkin = 99,
			},
			{
				name = "match not live",
				monster = "witch",
				setup = function()
					local obj: any = Context.objective
					obj.part:SetAttribute("locked", true)
				end,
				pumpkin = 0,
			},
			{
				name = "re-grab lockout",
				monster = "werewolf",
				setup = function(b)
					b.model:SetAttribute("lockEnd", T + 0.6)
				end,
				pumpkin = 0,
			},
			{
				name = "just burst",
				monster = "werewolf",
				setup = function()
					local obj: any = Context.objective
					obj.part:SetAttribute("noGrab", T + 0.5)
				end,
				pumpkin = 0,
			},
			{
				name = "carrying (variant attack)",
				monster = "werewolf",
				setup = function() end,
				pumpkin = ACTOR_ID,
			},
			{
				name = "carrying (drops it)",
				monster = "skeleton",
				setup = function() end,
				pumpkin = ACTOR_ID,
			},
			{
				name = "carrying while stunned",
				monster = "witch",
				setup = function(b)
					b.model:SetAttribute("stunEnd", T + 0.3)
				end,
				pumpkin = ACTOR_ID,
			},
		}
		for _, situation in situations do
			for _, id in ActionCooldownView.ACTIONS do
				withWorld(function()
					if situation.pumpkin then
						Context.objective = pumpkin(situation.pumpkin) :: any
					end
					local b = body(situation.monster)
					situation.setup(b)
					local view = ActionCooldownView.step(
						ActionCooldownView.new(),
						ActionCooldownView.input(id, factsOf(b, T))
					)
					local label = situation.name .. " / " .. id .. " (" .. view.state .. ")"
					Expect.equal(ActionCooldownView.offered(view), acted(b, id, T), label)
				end)
			end
		end
	end,
	-- Ability use counter (the "use your monster's ability" quest) ---------------------------------
	["ability uses are counted on the server per actor, only when the attack really fires"] = function()
		withWorld(function()
			local hook = Context.hooks.abilityUsed
			Context.hooks.abilityUsed = KeepThePumpkinRules.abilityUsed
			KeepThePumpkinRules.reset()
			local function uses(): number
				return PossessionTracker.stats(KeepThePumpkinRules.state.tracker, ACTOR_ID).abilityUses
			end
			local ok, err = pcall(function()
				local b = body("werewolf")
				Expect.equal(uses(), 0)
				-- A dash is not an ability.
				tap(b, "Dash", 5)
				Expect.equal(uses(), 0)
				tap(b, "Ability", 10)
				Expect.equal(uses(), 1)
				-- Spam inside the cooldown is refused by the simulation and not counted.
				local ends = num(b, "abCd")
				for _, t in { 10.2, 10.6, 11, ends - 2 * DT } do
					tap(b, "Ability", t)
				end
				Expect.equal(uses(), 1)
				-- Ready again: a second real fire counts.
				tap(b, "Ability", ends + DT)
				Expect.equal(uses(), 2)
				-- A predicting client never counts (the count is the server's alone).
				local isServer = Context.isServer
				Context.isServer = false
				local before = uses()
				tap(b, "Ability", num(b, "abCd") + DT)
				Context.isServer = isServer
				Expect.equal(uses(), before)
			end)
			Context.hooks.abilityUsed = hook
			KeepThePumpkinRules.reset()
			if not ok then
				error(err, 0)
			end
		end)
	end,

	["ability use is not an activity signal: it never refreshes the participation clock"] = function()
		local t = PossessionTracker.new()
		PossessionTracker.noteAbility(t, 7)
		PossessionTracker.noteAbility(t, 7)
		local stats = PossessionTracker.stats(t, 7)
		Expect.equal(stats.abilityUses, 2)
		Expect.equal(stats.lastEventAt, -math.huge)
	end,
}
