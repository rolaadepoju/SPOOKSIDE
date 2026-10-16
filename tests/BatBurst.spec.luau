--!strict
-- Bat Burst (the Vampire's attack), headless: the production per-actor step
-- (Gameplay/Simulation.stepActor, what the server runs for every actor each 1/60 s and the
-- predicting client for its own) driven over a stand-in body, on the server path. Physics is not
-- simulated: the body's position is integrated here from the velocity the behavior writes, one
-- step at a time, which is exactly the displacement the Humanoid would get. Studio verifies the
-- feel; every rule below reads attributes and time.
--
-- The Vampire is DEV-ONLY (its catalog entry is not "playable" outside the test gate), but
-- MonsterCatalog.get and the simulation work with it, so the attack itself is fully testable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Attacks = require(Gameplay.Attacks)
local BatBurst = require(Gameplay.AttackBehaviors.BatBurst)
local Config = require(Gameplay.Config)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Objective = require(Gameplay.Objective)
local PhaseGlide = require(Gameplay.AttackBehaviors.PhaseGlide)
local Simulation = require(Gameplay.Simulation)
local Types = require(Gameplay.Types)

local DT = 1 / 60
local ACTOR_ID = 1

local DEF = AttackCatalog.get("bat_burst") :: AttackCatalog.AttackDef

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
	held: { [string]: boolean },
	position: Vector3, -- integrated from the behavior's velocity
}

local function body(monster: string, id: number?): Body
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
	model:SetAttribute("aid", id or ACTOR_ID)
	local humanoid = {
		WalkSpeed = Config.WALK_SPEED,
		MoveDirection = Vector3.zero,
		GetState = function(_self): string
			return "Enum.HumanoidStateType.Running"
		end,
		ChangeState = function(_self, _next: string) end,
	}
	local root = {
		Position = Vector3.zero,
		AssemblyLinearVelocity = Vector3.zero,
		CFrame = CFrame.new(),
	}
	local actor = {
		id = id or ACTOR_ID,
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
	return {
		actor = (actor :: any) :: Types.Actor,
		model = model,
		held = held,
		position = Vector3.zero,
	}
end

local function num(b: Body, name: string): number
	return Actor.num(b.model, name)
end

-- One simulation step at `t`; the velocity the step left is applied for one step, then cleared
-- (the Humanoid brakes it), so the position is the sum of the per-step displacements.
local function stepAt(b: Body, t: number)
	local root = b.actor.root
	root.AssemblyLinearVelocity = Vector3.zero
	Simulation.stepActor(b.actor, t)
	Objective.resolveGrabs(t)
	b.position = b.position + root.AssemblyLinearVelocity * DT
end

local function tap(b: Body, action: string, t: number)
	b.held[action] = true
	stepAt(b, t)
	b.held[action] = false
	stepAt(b, t + DT)
end

local function run(b: Body, from: number, to: number)
	local t = from
	while t < to do
		stepAt(b, t)
		t += DT
	end
end

local function flatDistance(a: Vector3, b: Vector3): number
	local d = b - a
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

local function pumpkin(holder: number): any
	local part = attributes({
		Position = Vector3.new(2, 0, 0),
		CanCollide = true,
		AssemblyLinearVelocity = Vector3.zero,
		AssemblyAngularVelocity = Vector3.zero,
		CFrame = CFrame.new(),
	})
	part:SetAttribute("holder", holder)
	return { part = part, carry = { Attachment1 = nil }, home = CFrame.new() }
end

local function withWorld(objective: any?, fn: () -> ())
	local world, previous = Context.world, Context.objective
	Context.world = {
		floorY = 0,
		oobDepth = 50,
		inputContext = "GameplayInput",
		spawnFor = function()
			return CFrame.new()
		end,
	} :: any
	Context.objective = objective
	local ok, err = pcall(fn)
	Context.world, Context.objective = world, previous
	if not ok then
		error(err, 0)
	end
end

return {
	["the final values are the design sheet's (section 12.2)"] = function()
		local t = DEF.tunables
		Expect.equal(t.COOLDOWN, 7)
		Expect.equal(t.HOP1_SPEED, 72)
		Expect.equal(t.HOP1_DURATION, 0.18)
		Expect.equal(t.HOP1_IMMUNE_GRACE, 0.04)
		Expect.equal(t.REHOP_WINDOW, 0.7)
		Expect.equal(t.HOP2_SPEED, 60)
		Expect.equal(t.HOP2_DURATION, 0.1)
		Expect.near(BatBurst.reach(DEF, 1), 12.96, 1e-9, "about 13 studs")
		Expect.near(BatBurst.reach(DEF, 2), 6, 1e-9, "about 6 studs")
		Expect.truthy(
			BatBurst.reach(DEF, 1) + BatBurst.reach(DEF, 2) < 21,
			"total reach 19 is under the Ghost's 21"
		)
		Expect.equal(DEF.carrier, "normal")
		Expect.equal(DEF.behavior, "BatBurst")
		Expect.equal(DEF.tunables.WINDUP, nil, "no windup: the press tick starts the hop")
		Expect.equal(DEF.tunables.HIT_RADIUS, nil, "it never hits")
		Expect.equal(DEF.tunables.IMPULSE, nil, "no push")
	end,

	["hop 1 starts on the press tick, with no windup, and covers about 13 studs"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			b.held.Ability = true
			stepAt(b, 20)
			b.held.Ability = false
			Expect.near(num(b, "bbHopAt"), 20, 1e-9, "the same tick")
			Expect.equal(num(b, "bbHop"), 1)
			Expect.near(num(b, "abAt"), 20, 1e-9)
			Expect.equal(num(b, "pwStart"), 0, "no windup state")
			run(b, 20 + DT, 20.4)
			local d = flatDistance(Vector3.zero, b.position)
			Expect.near(d, BatBurst.reach(DEF, 1), 0.05, "hop 1 is exactly speed x duration")
		end)
	end,

	["the direction is locked at the press: the move vector, else the aim"] = function()
		withWorld(nil, function()
			-- Move vector wins.
			local b = body("vampire")
			b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(b, "Ability", 20)
			Expect.near((b.model:GetAttribute("bbDir") :: Vector3).X, 1, 1e-9)
			Expect.equal(num(b, "bbSpeed"), 72)
			-- Steering after the press changes nothing: the stick, then the facing, both turn.
			local c = body("vampire")
			c.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			c.held.Ability = true
			stepAt(c, 20)
			c.held.Ability = false
			c.actor.humanoid.MoveDirection = Vector3.new(0, 0, 1)
			c.actor.root.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(-1, 0, 0))
			run(c, 20 + DT, 20.4)
			Expect.truthy(c.position.X > 12, "still went +X: " .. tostring(c.position))
			Expect.near(c.position.Z, 0, 1e-6, "no steering")
			-- No stick: the aim (the root's facing for a dummy).
			local d = body("vampire")
			d.actor.root.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, 5))
			tap(d, "Ability", 20)
			run(d, 20 + 2 * DT, 20.4)
			Expect.truthy(d.position.Z > 12, "aimed +Z: " .. tostring(d.position))
		end)
	end,

	["the cooldown is 7 s from the last hop, or from the lapse of the unused window"] = function()
		withWorld(nil, function()
			-- No hop 2: the cooldown starts when the re-hop window lapses.
			local b = body("vampire")
			tap(b, "Ability", 20)
			local lapse = 20 + 0.18 + 0.7
			Expect.near(num(b, "abCd"), lapse + 7, 1e-9, "7 s after the window lapses")
			run(b, 20 + 2 * DT, lapse + 7 - 0.1)
			tap(b, "Ability", lapse + 7 - 0.1)
			Expect.near(num(b, "abAt"), 20, 1e-9, "refused inside the cooldown")
			run(b, lapse + 7 - 0.1 + 2 * DT, lapse + 7)
			tap(b, "Ability", lapse + 7 + 0.01)
			Expect.near(num(b, "abAt"), lapse + 7 + 0.01, 1e-6, "ready again")

			-- With hop 2 the cooldown starts when that hop ends (sooner than the lapse).
			local c = body("vampire")
			tap(c, "Ability", 30)
			run(c, 30 + 2 * DT, 30.3)
			tap(c, "Ability", 30.3)
			Expect.equal(num(c, "bbHop"), 2)
			Expect.near(num(c, "abCd"), 30.3 + 0.1 + 7, 1e-9)
			Expect.truthy(num(c, "abCd") < 30 + 0.88 + 7, "used early = ready earlier")
		end)
	end,

	["hop 2: only after hop 1 ends, inside the 0.7 s window, once, in a fresh direction"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(b, "Ability", 20)
			Expect.equal(num(b, "bbHop"), 1)
			local uses = Context.monsterCounters("vampire").uses

			-- During hop 1 (0.18 s) a press does nothing.
			b.held.Ability = false
			stepAt(b, 20 + 2 * DT)
			tap(b, "Ability", 20.1)
			Expect.equal(num(b, "bbHop"), 1, "no hop 2 mid-hop")
			Expect.near(num(b, "abAt"), 20, 1e-9)

			-- The window opens when hop 1 ends: a new direction is chosen at the second press.
			run(b, 20.1 + 3 * DT, 20.3)
			b.actor.humanoid.MoveDirection = Vector3.new(0, 0, 1)
			local before = b.position
			tap(b, "Ability", 20.3)
			Expect.equal(num(b, "bbHop"), 2)
			Expect.near(num(b, "bbHopAt"), 20.3, 1e-9)
			Expect.near(num(b, "abAt"), 20, 1e-9, "hop 2 is not a new use")
			Expect.equal(Context.monsterCounters("vampire").uses, uses, "one use counted")
			local dir = b.model:GetAttribute("bbDir") :: Vector3
			Expect.near(dir.Z, 1, 1e-9, "a freshly chosen direction")
			run(b, 20.3 + 2 * DT, 20.6)
			local moved = b.position - before
			Expect.near(moved.X, 0, 1e-6)
			Expect.near(moved.Z, BatBurst.reach(DEF, 2), 0.05, "hop 2 reach")

			-- A third press (still inside the old window) is refused: one cut per burst.
			tap(b, "Ability", 20.6)
			Expect.equal(num(b, "bbHop"), 2)
			Expect.near(num(b, "bbHopAt"), 20.3, 1e-9)

			-- A late second press (window lapsed) does nothing.
			local c = body("vampire")
			tap(c, "Ability", 40)
			run(c, 40 + 2 * DT, 40.18 + 0.7 + 0.02)
			tap(c, "Ability", 40.18 + 0.7 + 0.02)
			Expect.equal(num(c, "bbHop"), 1, "the window lapsed")
			Expect.near(num(c, "bbHopAt"), 40, 1e-9)
		end)
	end,

	["the window is exactly 0.7 s after hop 1 ends"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			tap(b, "Ability", 20)
			Expect.near(num(b, "bbEnd"), 20.18, 1e-9)
			Expect.near(num(b, "bbWin"), 20.88, 1e-9)
			-- Just before it closes: accepted.
			run(b, 20 + 2 * DT, 20.86)
			tap(b, "Ability", 20.86)
			Expect.equal(num(b, "bbHop"), 2)
			Expect.near(num(b, "bbWin"), 0, 1e-9, "the window is consumed")
		end)
	end,

	["light hits are ignored for the hop plus the grace, hop 2 for its length only"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			Expect.falsy(Actor.isLightImmune(b.actor, 19.99), "before the press")
			tap(b, "Ability", 20)
			-- hop 1: [20, 20.18) plus 0.04 grace = 20.22
			Expect.truthy(Actor.isLightImmune(b.actor, 20.0))
			Expect.truthy(Actor.isLightImmune(b.actor, 20.17))
			Expect.truthy(Actor.isLightImmune(b.actor, 20.21), "the grace")
			Expect.falsy(Actor.isLightImmune(b.actor, 20.23), "after the grace")
			-- hop 2 re-arms exactly its own 0.1 s, no grace
			run(b, 20 + 2 * DT, 20.4)
			Expect.falsy(Actor.isLightImmune(b.actor, 20.4), "between the hops")
			tap(b, "Ability", 20.4)
			Expect.truthy(Actor.isLightImmune(b.actor, 20.45))
			Expect.falsy(Actor.isLightImmune(b.actor, 20.51), "hop 2 has no grace")
			-- the whole burst: about 0.32 s of immunity, against the Ghost's 0.6 s
			local total = (0.18 + 0.04) + 0.1
			local ghost = AttackCatalog.get("phase_glide") :: AttackCatalog.AttackDef
			Expect.truthy(total < AttackCatalog.number(ghost, "DURATION"))
		end)
	end,

	["the light-hit exception: heavy hits and throws still land during a hop"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			tap(b, "Ability", 20)
			local immune = Actor.isLightImmune(b.actor, 20.05)
			Expect.truthy(immune)
			Expect.equal(Knockback.decideTier(false, false, immune, false), "ignored", "light")
			Expect.equal(Knockback.decideTier(true, false, immune, false), "heavy", "heavy lands")
			-- The anti-chain window downgrades a heavy hit to light, which a hop then ignores.
			Expect.equal(Knockback.decideTier(true, true, immune, false), "ignored")
			-- Outside the hop everything lands.
			local clear = Actor.isLightImmune(b.actor, 21.5)
			Expect.equal(Knockback.decideTier(false, false, clear, false), "light")
		end)
	end,

	["a Dash is not a Bat Burst: no immunity, no lock, a different cooldown and shape"] = function()
		withWorld(nil, function()
			-- Dash gives no immunity, ever.
			local dasher = body("werewolf")
			tap(dasher, "Dash", 20)
			Expect.truthy(Actor.num(dasher.model, "dEnd") > 20, "the dash happened")
			Expect.falsy(Actor.isLightImmune(dasher.actor, 20.05), "a dash is hittable")

			-- Same line length and speed class as the hop...
			Expect.near(
				BatBurst.reach(DEF, 1),
				Config.DASH_SPEED * Config.DASH_DURATION,
				0.8,
				"hop 1 is dash-sized on purpose"
			)
			-- ...so the difference is everything else.
			Expect.truthy(DEF.tunables.COOLDOWN > Config.DASH_COOLDOWN * 5, "cooldown")
			Expect.truthy(DEF.tunables.REHOP_WINDOW > 0, "a second step")
			-- The Dash hits others (Combat.dashHits); the hop carries no hit data at all.
			for _, key in { "HIT_RADIUS", "HEAVY", "RADIUS", "RANGE", "PUMPKIN_NUDGE" } do
				Expect.equal(DEF.tunables[key], nil, key)
			end

			-- A Dash cannot start during a hop (the body is busy), and a hop cannot start in a Dash.
			local v = body("vampire")
			tap(v, "Ability", 30)
			local dashes = Actor.num(v.model, "dCd")
			tap(v, "Dash", 30.05)
			Expect.near(Actor.num(v.model, "dCd"), dashes, 1e-9, "no dash mid-hop")
			Expect.truthy(Actor.bodyBusy(v.model, 30.05))
			Expect.falsy(Actor.bodyBusy(v.model, 30.2), "free after the hop")
			Expect.near(Actor.bodyBlockEnd(v.model), 30.18, 1e-9)
		end)
	end,

	["it is not a Phase Glide: short, locked, 72 studs/s, and the fuse is untouched"] = function()
		local glide = AttackCatalog.get("phase_glide") :: AttackCatalog.AttackDef
		local glideReach = AttackCatalog.number(glide, "SPEED")
			* AttackCatalog.number(glide, "DURATION")
		Expect.truthy(
			BatBurst.reach(DEF, 1) < glideReach * 0.7,
			"hop 1 is much shorter than a glide"
		)
		Expect.truthy(DEF.tunables.HOP1_SPEED > AttackCatalog.number(glide, "SPEED") * 2)
		Expect.truthy(DEF.tunables.HOP1_DURATION < AttackCatalog.number(glide, "DURATION") / 3)
		Expect.equal(DEF.tunables.HEAT_MULT, nil, "no fuse penalty")
		withWorld(nil, function()
			local b = body("vampire")
			tap(b, "Ability", 20)
			Expect.truthy(Actor.num(b.model, "bbEnd") > 20)
			Expect.equal(Actor.num(b.model, "phEnd"), 0, "not a phase")
			Expect.equal(PhaseGlide.heatRate(b.actor, 20.05), 1, "the carried fuse burns normally")
			Expect.falsy(Actor.isPhased(b.actor, 20.05))
		end)
	end,

	["a carrier may burst: the pumpkin stays held, the fuse is untouched, Grab/Throw waits"] = function()
		local held = pumpkin(ACTOR_ID)
		withWorld(held, function()
			local b = body("vampire")
			b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			-- The attack is allowed while carrying (`normal`) and nothing drops the pumpkin.
			tap(b, "Ability", 20)
			Expect.near(num(b, "abAt"), 20, 1e-9, "used while carrying")
			Expect.equal(Actor.num(held.part, "holder"), ACTOR_ID, "never dropped")
			Expect.equal(Actor.num(b.model, "chg"), 0)

			-- A throw charge cannot start inside the hop; the press is read once it ends.
			local c = body("vampire")
			c.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(c, "Ability", 40)
			c.held.Grab = true
			stepAt(c, 40.05)
			Expect.equal(Actor.num(c.model, "chg"), 0, "Throw deferred during the hop")
			run(c, 40.05 + DT, 40.25)
			Expect.truthy(Actor.num(c.model, "chg") >= 40.18, "the held press starts after the hop")
			c.held.Grab = false

			-- The same carrier outside a hop charges at once.
			local d = body("werewolf", ACTOR_ID)
			local holder = pumpkin(ACTOR_ID)
			Context.objective = holder
			d.held.Grab = true
			stepAt(d, 50)
			Expect.near(Actor.num(d.model, "chg"), 50, 1e-9, "no hop, no wait")
		end)
	end,

	["it only ever touches its own body: nobody else is pushed, dropped, or targeted"] = function()
		local carried = pumpkin(2)
		withWorld(carried, function()
			local vampire = body("vampire", 1)
			local bystander = body("witch", 2)
			bystander.actor.root.Position = Vector3.new(3, 0, 0) -- right in the line
			local stats = table.clone(Context.stats)
			local snapshot = {
				abCd = num(bystander, "abCd"),
				stunEnd = num(bystander, "stunEnd"),
				hStart = num(bystander, "hStart"),
				ragEnd = num(bystander, "ragEnd"),
				kEnd = num(bystander, "kEnd"),
			}
			vampire.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(vampire, "Ability", 20)
			run(vampire, 20 + 2 * DT, 20.5)
			tap(vampire, "Ability", 20.3)
			for key, value in stats do
				Expect.equal(Context.stats[key], value, "stat " .. key)
			end
			Expect.equal(next(Context.lastHitBy), nil, "no hit was attributed")
			for key, value in snapshot do
				Expect.equal(num(bystander, key), value, "bystander " .. key)
			end
			Expect.equal(
				Actor.num(carried.part, "holder"),
				2,
				"the other player's pumpkin is theirs"
			)
			Expect.falsy(Actor.isLightImmune(bystander.actor, 20.05), "no shared immunity")
		end)
	end,

	["no body, no burst: an actor without the vampire's attack never gets bb state"] = function()
		withWorld(nil, function()
			for _, monster in { "werewolf", "witch", "ghost", "skeleton" } do
				local b = body(monster)
				tap(b, "Ability", 20)
				Expect.equal(num(b, "bbHop"), 0, monster)
				Expect.equal(num(b, "bbEnd"), 0, monster)
			end
		end)
	end,

	["the HUD lock matches the body: busy and free times follow the hop"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			tap(b, "Ability", 20)
			Expect.truthy(Actor.hopLocked(b.model, 20.1))
			Expect.falsy(Actor.hopLocked(b.model, 20.2))
			Expect.truthy(Actor.abilityBusy(b.actor, 20.1))
			Expect.falsy(Actor.abilityBusy(b.actor, 20.3), "free between the hops")
			-- cooldownLead documents the worst case the HUD sees on the first press
			Expect.near(BatBurst.cooldownLead(DEF), 0.88, 1e-9)
		end)
	end,

	["the behavior is registered once and Attacks finds no missing behavior"] = function()
		Expect.equal(#Attacks.missingBehaviors(), 0)
		Expect.truthy(Attacks.behavior("BatBurst") ~= nil)
	end,
}
