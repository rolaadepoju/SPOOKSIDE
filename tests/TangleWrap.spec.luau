--!strict
-- Tangle Wrap (the Mummy's attack: the BANDAGE LINE), headless: the production per-actor step
-- (Gameplay/Simulation.stepActor, what the server runs for every actor each 1/60 s) plus the
-- server pass (Attacks.serverStep) over stand-in bodies. The bodies do not move on their own:
-- the spec sets positions, so every rule below reads attributes, positions and time. Studio
-- verifies the feel, the wall ray and the presentation.
--
-- The Mummy is DEV-ONLY (a `disabled`, gated catalog entry), but MonsterCatalog.get and the
-- simulation work with it, so the attack itself is fully testable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Gameplay = Shared.Gameplay
local Actor = require(Gameplay.Actor)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local Attacks = require(Gameplay.Attacks)
local CatalogValidation = require(Shared.Catalog.CatalogValidation)
local Config = require(Gameplay.Config)
local Context = require(Gameplay.Context)
local DevTestGate = require(Shared.Flags.DevTestGate)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Loadout = require(Shared.Catalog.Loadout)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local Simulation = require(Gameplay.Simulation)
local TangleWrap = require(Gameplay.AttackBehaviors.TangleWrap)
local Types = require(Gameplay.Types)

local DT = 1 / 60
local DEF = AttackCatalog.get("tangle_wrap") :: AttackCatalog.AttackDef
local WINDUP = DEF.tunables.WINDUP :: number
local DURATION = DEF.tunables.WRAP_DURATION :: number
local GRACE = DEF.tunables.REWRAP_GRACE :: number

local function attributes(): { [string]: any }
	local values: { [string]: any } = {}
	return {
		GetAttribute = function(_self, name: string): any
			return values[name]
		end,
		SetAttribute = function(_self, name: string, value: any)
			values[name] = value
		end,
	}
end

type Body = {
	actor: Types.Actor,
	model: any,
	held: { [string]: boolean },
}

local function body(monster: string, id: number, position: Vector3): Body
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
	model:SetAttribute("aid", id)
	local root = {
		Position = position,
		AssemblyLinearVelocity = Vector3.zero,
		-- Everyone faces +X, so the camera-less aim fallback throws along +X.
		CFrame = CFrame.lookAt(position, position + Vector3.new(1, 0, 0)),
	}
	local actor = {
		id = id,
		model = model,
		root = root,
		humanoid = {
			WalkSpeed = Config.WALK_SPEED,
			MoveDirection = Vector3.zero,
			FloorMaterial = "Material.Plastic",
			GetState = function(_self): string
				return "Enum.HumanoidStateType.Running"
			end,
			ChangeState = function(_self, _next: string) end,
		},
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

-- A world with these bodies as the actors, and (optionally) a pumpkin; always restored.
local function withWorld(bodies: { Body }, objective: any?, fn: () -> ())
	local world, previous, actors = Context.world, Context.objective, Context.actors
	Context.world = {
		floorY = 0,
		oobDepth = 50,
		inputContext = "GameplayInput",
		spawnFor = function()
			return CFrame.new()
		end,
	} :: any
	Context.objective = objective
	Context.actors = {}
	for _, b in bodies do
		Context.actors[b.actor.id] = b.actor
	end
	TangleWrap.reset()
	TangleWrap.setLineBlocker(function()
		return false
	end)
	local ok, err = pcall(fn)
	TangleWrap.setLineBlocker(nil)
	TangleWrap.reset()
	Context.world, Context.objective, Context.actors = world, previous, actors
	if not ok then
		error(err, 0)
	end
end

local clock = 0

-- One simulation step of every body at `t`, then the server pass.
local function tick(bodies: { Body }, t: number)
	clock = t
	for _, b in bodies do
		Simulation.stepActor(b.actor, t)
	end
	Attacks.serverStep(t)
end

local function run(bodies: { Body }, from: number, to: number)
	local t = from
	while t < to do
		tick(bodies, t)
		t += DT
	end
	clock = t
end

local function press(bodies: { Body }, b: Body, t: number)
	b.held.Ability = true
	tick(bodies, t)
	b.held.Ability = false
	tick(bodies, t + DT)
end

local function pumpkin(holder: number): any
	local part = attributes()
	part.Position = Vector3.zero
	part.CanCollide = true
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	part.CFrame = CFrame.new()
	part:SetAttribute("holder", holder)
	return { part = part, carry = { Attachment1 = nil }, home = CFrame.new() }
end

local function at(x: number, y: number?, z: number?): Vector3
	return Vector3.new(x, y or 0, z or 0)
end

return {
	["the PROPOSED values: 8 s, 0.25 s windup, 55 studs/s x 15 studs, 1.4 s at x0.65, cap 0.4"] = function()
		local t = DEF.tunables
		Expect.equal(t.COOLDOWN, 8)
		Expect.equal(t.WINDUP, 0.25)
		Expect.equal(t.SPEED, 55)
		Expect.equal(t.RANGE, 15)
		Expect.equal(t.WIDTH, 3)
		Expect.equal(t.WRAP_DURATION, 1.4)
		Expect.equal(t.SLOW_MULT, 0.65)
		Expect.equal(t.THROW_CAP, 0.4)
		Expect.equal(t.REWRAP_GRACE, 1)
		Expect.equal(DEF.behavior, "TangleWrap")
		Expect.equal(DEF.carrier, "normal")
		Expect.near(TangleWrap.flightTime(DEF), 15 / 55, 1e-9, "about 0.27 s of flight")
		Expect.near(Config.WALK_SPEED * 0.65, 10.4, 1e-9, "10.4 studs/s while wrapped")
		-- Nothing in the data can push, stun, drop or move the user.
		for _, absent in { "SPEED_SELF", "IMPULSE", "HIT_RADIUS", "HEAVY", "LIFT", "HEAT_MULT" } do
			Expect.equal(t[absent], nil, absent)
		end
		Expect.truthy(TangleWrap.front(DEF, 10) == 15, "the line never exceeds its range")
	end,

	["it is a gated, live-but-devOnly, fail-closed entry: in no roster, loadout or flag"] = function()
		Expect.equal(DEF.featureFlag, "mummyTest")
		Expect.equal(DEF.monster, "mummy")
		local monster = MonsterCatalog.get("mummy") :: MonsterCatalog.MonsterDef
		Expect.equal(monster.status, "live")
		Expect.equal(monster.devOnly, true)
		Expect.equal(monster.featureFlag, "mummyTest")
		Expect.equal(monster.starterAttack, "tangle_wrap")
		Expect.falsy(MonsterCatalog.isPlayable("mummy"))
		for _, m in MonsterCatalog.playable() do
			Expect.truthy(m.id ~= "mummy")
		end
		Expect.equal(Loadout.defaultFor("mummy"), nil)
		Expect.equal(Loadout.monsterAvailable("mummy"), false)
		-- Headless (and so every published place) the gate is closed.
		Expect.equal(DevTestGate.mummyTest(), false)
		Expect.equal(DevTestGate.open("mummyTest"), false)
		Expect.equal(FeatureFlags.DEFAULTS.mummyTest, false)
		Expect.equal(FeatureFlags.resolve({ mummyTest = true }).mummyTest, false, "a live doc")
		Expect.truthy(
			FeatureFlags.disabledSet(FeatureFlags.resolve({ mummyTest = true })).mummyTest
		)
		-- The pure rule needs its own opt-in, a Studio session and an unpublished/private place.
		Expect.falsy(
			DevTestGate.allowed({ isStudio = true, gameId = 0, placeId = 0, attribute = false })
		)
		Expect.falsy(
			DevTestGate.allowed({ isStudio = false, gameId = 0, placeId = 0, attribute = true })
		)
		Expect.equal(DevTestGate.MUMMY_ATTRIBUTE, "SS_MummyTest")
		Expect.truthy(
			DevTestGate.MUMMY_ATTRIBUTE ~= DevTestGate.VAMPIRE_ATTRIBUTE,
			"its own opt-in"
		)
		local problems = CatalogValidation.problems()
		Expect.equal(#problems, 0, table.concat(problems, "; "))
		Expect.equal(#Attacks.missingBehaviors(), 0)
	end,

	["catchDistance: width, range, behind, and height"] = function()
		local dir = at(1)
		local c = TangleWrap.catchDistance
		Expect.near(c(dir, at(10), 15, 1.5, 6) :: number, 10, 1e-9, "dead ahead")
		Expect.near(c(dir, at(10, 0, 1.4), 15, 1.5, 6) :: number, 10, 1e-9, "inside the half width")
		Expect.equal(c(dir, at(10, 0, 1.6), 15, 1.5, 6), nil, "outside the 3 stud line")
		Expect.equal(c(dir, at(15.1), 15, 1.5, 6), nil, "past the range")
		Expect.equal(c(dir, at(10), 8, 1.5, 6), nil, "past the bandage's front so far")
		Expect.equal(c(dir, at(-0.5), 15, 1.5, 6), nil, "behind the Mummy")
		Expect.equal(c(dir, at(10, 6.5), 15, 1.5, 6), nil, "too far above")
		Expect.equal(c(dir, at(10, -6.5), 15, 1.5, 6), nil, "too far below")
	end,

	["windup 0.25 s: Dash is locked, the line leaves the root along the locked direction"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(8))
		local all = { mummy, target }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			Expect.near(num(mummy, "abAt"), 20, 1e-9)
			Expect.near(num(mummy, "twAt"), 20 + WINDUP, 1e-9, "fires after the windup")
			Expect.truthy(Actor.abilityBusy(mummy.actor, 20.1), "busy in the windup")
			mummy.held.Dash = true
			tick(all, 20.1)
			Expect.equal(num(mummy, "dEnd"), 0, "no Dash in the windup")
			mummy.held.Dash = false
			Expect.equal(num(target, "twEnd"), 0, "nothing flies during the windup")
			run(all, 20.1 + DT, 20 + WINDUP + 2 * DT)
			Expect.equal(num(mummy, "twAt"), 0, "the windup is over")
			Expect.near(num(mummy, "twFired"), 20 + WINDUP, 2 * DT, "stamped for the presentation")
			Expect.falsy(Actor.abilityBusy(mummy.actor, 20.4), "free again at once")
		end)
	end,

	["the first body on the line is wrapped; the one behind it is not"] = function()
		local mummy = body("mummy", 1, at(0))
		local near = body("witch", 2, at(6))
		local far = body("ghost", 3, at(11))
		local all = { mummy, near, far }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 21)
			Expect.truthy(Actor.isWrapped(near.model, 20.5), "the first body is wrapped")
			Expect.equal(num(far, "twEnd"), 0, "the line is spent on the first")
			Expect.equal(num(near, "twBy"), 1, "attributed to the Mummy")
			Expect.near(num(near, "twMult"), 0.65, 1e-9)
			Expect.near(num(near, "twCap"), 0.4, 1e-9)
		end)
	end,

	["the bandage travels at 55 studs/s: a target is wrapped when the front reaches it"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(14))
		local all = { mummy, target }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			local fireAt = 20 + WINDUP
			run(all, 20 + 2 * DT, fireAt + 14 / 55 - 3 * DT)
			Expect.equal(num(target, "twEnd"), 0, "not yet: the front is short of it")
			run(all, clock, fireAt + 14 / 55 + 4 * DT)
			Expect.truthy(num(target, "twEnd") > 0, "wrapped once the front arrives")
			Expect.near(num(target, "twHit"), fireAt + 14 / 55, 3 * DT, "after the flight time")
		end)
	end,

	["range 15 and width 3: out of the line or past the end is untouched"] = function()
		local mummy = body("mummy", 1, at(0))
		local past = body("witch", 2, at(16))
		local aside = body("ghost", 3, at(8, 0, 2))
		local all = { mummy, past, aside }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 22)
			Expect.equal(num(past, "twEnd"), 0, "16 studs is past the range")
			Expect.equal(num(aside, "twEnd"), 0, "2 studs aside is outside the 3 stud line")
		end)
		local mummy2 = body("mummy", 1, at(0))
		local edge = body("witch", 2, at(14.9, 0, 1.4))
		local all2 = { mummy2, edge }
		withWorld(all2, nil, function()
			press(all2, mummy2, 20)
			run(all2, 20 + 2 * DT, 22)
			Expect.truthy(num(edge, "twEnd") > 0, "the edge of the line still counts")
		end)
	end,

	["the direction is locked at the press: turning afterwards does not steer the line"] = function()
		local mummy = body("mummy", 1, at(0))
		local ahead = body("witch", 2, at(8))
		local side = body("ghost", 3, at(0, 0, 8))
		local all = { mummy, ahead, side }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			-- Turn toward the side body during the windup: the line stays on +X.
			mummy.actor.root.CFrame = CFrame.lookAt(at(0), at(0, 0, 1))
			run(all, 20 + 2 * DT, 21)
			Expect.truthy(num(ahead, "twEnd") > 0, "wrapped along the locked line")
			Expect.equal(num(side, "twEnd"), 0)
		end)
	end,

	["wrapped: walk speed x0.65 for 1.4 s, then back to 16; steering and jumping untouched"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(6))
		local all = { mummy, target }
		withWorld(all, nil, function()
			target.actor.humanoid.MoveDirection = at(0, 0, 1)
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 20.6)
			local hitAt = num(target, "twHit")
			Expect.truthy(hitAt > 0)
			Expect.near(target.actor.humanoid.WalkSpeed, 10.4, 1e-9, "slowed")
			Expect.equal(target.actor.humanoid.MoveDirection, at(0, 0, 1), "the stick still steers")
			Expect.equal(num(target, "stunEnd"), 0, "no stun")
			Expect.equal(num(target, "ragEnd"), 0, "no ragdoll")
			Expect.equal(num(target, "kEnd"), 0, "no push")
			Expect.equal(num(target, "hStart"), 0, "no hit")
			Expect.truthy(Actor.canAct(target.actor, 20.6), "it can still act")
			-- Still wrapped just before the end, free just after.
			run(all, 20.6, hitAt + DURATION - 2 * DT)
			Expect.near(target.actor.humanoid.WalkSpeed, 10.4, 1e-9, "still wrapped")
			run(all, clock, hitAt + DURATION + 3 * DT)
			Expect.near(target.actor.humanoid.WalkSpeed, Config.WALK_SPEED, 1e-9, "free again")
			Expect.falsy(Actor.isWrapped(target.model, clock))
		end)
	end,

	["distance lost to the wrap, in numbers: 7.84 studs over 1.4 s"] = function()
		local lost = Config.WALK_SPEED * (1 - 0.65) * DURATION
		Expect.near(lost, 7.84, 1e-9)
		-- Less than one Dash (12.6 studs) and about a third of Pounce's 26: it never decides a chase.
		Expect.truthy(lost < Config.DASH_SPEED * Config.DASH_DURATION)
	end,

	["a Dash breaks the wrap at once and costs the Dash cooldown"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(6))
		local all = { mummy, target }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 20.6)
			Expect.truthy(Actor.isWrapped(target.model, 20.6))
			target.held.Dash = true
			tick(all, 20.6)
			target.held.Dash = false
			Expect.falsy(Actor.isWrapped(target.model, 20.6 + DT), "the wrap is gone")
			Expect.truthy(num(target, "dEnd") > 20.6, "and the Dash happened")
			Expect.near(num(target, "dCd"), 20.6 + Config.DASH_COOLDOWN, 1e-9, "the escape's price")
			tick(all, 20.6 + 2 * DT)
			Expect.near(target.actor.humanoid.WalkSpeed, Config.WALK_SPEED, 1e-9, "full speed")
		end)
	end,

	["after a wrap, REWRAP_GRACE seconds of immunity (so several Mummies cannot lock one player)"] = function()
		local mummy = body("mummy", 1, at(0))
		local second = body("mummy", 4, at(0, 0, 5))
		local target = body("witch", 2, at(6))
		local all = { mummy, second, target }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 20.6)
			local hitAt = num(target, "twHit")
			local freeAt = num(target, "twFree")
			Expect.near(freeAt, hitAt + DURATION + GRACE, 1e-9)
			-- The target breaks free by Dash; a second Mummy throws at once from beside it.
			target.held.Dash = true
			tick(all, 20.6)
			target.held.Dash = false
			mummy.actor.root.Position = at(0, 0, 20) -- out of the second Mummy's line
			second.actor.root.Position = at(0, 0, 0)
			target.actor.root.Position = at(6)
			press(all, second, 20.8)
			run(all, 20.8 + 2 * DT, 21.5)
			Expect.falsy(
				Actor.isWrapped(target.model, 21.5),
				"inside the grace: the line flies past"
			)
			Expect.near(num(target, "twHit"), hitAt, 1e-9, "no new wrap")
			-- After the grace a Mummy may wrap again.
			target.model:SetAttribute("twFree", 0)
			press(all, second, 40)
			run(all, 40 + 2 * DT, 41)
			Expect.truthy(num(target, "twHit") >= 40, "wrapped again once free")
		end)
	end,

	["intangible bodies let the line fly on: Phase Glide, a Bat Burst vault, a collapse, a ragdoll"] = function()
		local function trial(setup: (Body) -> ())
			local mummy = body("mummy", 1, at(0))
			local shy = body("ghost", 2, at(6))
			local behind = body("witch", 3, at(11))
			setup(shy)
			local all = { mummy, shy, behind }
			withWorld(all, nil, function()
				press(all, mummy, 20)
				run(all, 20 + 2 * DT, 21)
				Expect.equal(num(shy, "twEnd"), 0, "the intangible body is not wrapped")
				Expect.truthy(num(behind, "twEnd") > 0, "the body behind it is")
			end)
		end
		trial(function(b)
			b.model:SetAttribute("phEnd", 100) -- Phase Glide
		end)
		trial(function(b)
			b.model:SetAttribute("bbImm", 100) -- Bat Burst airborne
		end)
		trial(function(b)
			b.model:SetAttribute("collEnd", 100) -- Rattle Apart collapse
		end)
		trial(function(b)
			b.model:SetAttribute("ragEnd", 100) -- ragdolled
		end)
	end,

	["a wall ends the line before it reaches a body behind it"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(10))
		local all = { mummy, target }
		withWorld(all, nil, function()
			-- A wall at x = 5.
			TangleWrap.setLineBlocker(function(from: Vector3, to: Vector3): boolean
				return from.X < 5 and to.X >= 5
			end)
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 21)
			Expect.equal(num(target, "twEnd"), 0, "nothing behind a wall")
			-- A body in front of the wall is still wrapped.
			local near = body("ghost", 3, at(4))
			Context.actors[3] = near.actor
			all = { mummy, target, near }
			press(all, mummy, 40)
			run(all, 40 + 2 * DT, 41)
			Expect.truthy(num(near, "twEnd") > 0, "in front of the wall")
		end)
	end,

	["a hit or stun during the windup cancels the throw; the cooldown is spent"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(6))
		local all = { mummy, target }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			Expect.truthy(num(mummy, "twAt") > 0)
			mummy.model:SetAttribute("stunEnd", 20.5) -- hit by a light hit in the windup
			run(all, 20 + 2 * DT, 21)
			Expect.equal(num(mummy, "twAt"), 0, "the windup was dropped")
			Expect.equal(num(target, "twEnd"), 0, "nothing flew")
			Expect.near(num(mummy, "abCd"), 20 + DEF.tunables.COOLDOWN, 1e-9, "the 8 s is spent")
		end)
	end,

	["cooldown 8 s: a press at 7.9 s is refused, at 8 s it fires"] = function()
		local mummy = body("mummy", 1, at(0))
		local all = { mummy }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			Expect.near(num(mummy, "abCd"), 28, 1e-9)
			run(all, 20 + 2 * DT, 27.9)
			press(all, mummy, 27.9)
			Expect.near(num(mummy, "abAt"), 20, 1e-9, "refused inside the cooldown")
			press(all, mummy, 28.1)
			Expect.near(num(mummy, "abAt"), 28.1, 1e-9, "accepted after it")
		end)
	end,

	["the Mummy never moves or hits anyone: no push, no hit event, no stat, no drop"] = function()
		local carried = pumpkin(2)
		local mummy = body("mummy", 1, at(0))
		local carrier = body("witch", 2, at(6))
		local all = { mummy, carrier }
		withWorld(all, carried, function()
			local stats = table.clone(Context.stats)
			local origin = mummy.actor.root.Position
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 22)
			Expect.truthy(num(carrier, "twEnd") > 0, "the carrier was wrapped")
			Expect.equal(Actor.num(carried.part, "holder"), 2, "and still holds the pumpkin")
			Expect.equal(next(Context.lastHitBy), nil, "no hit was attributed")
			for key, value in stats do
				Expect.equal(Context.stats[key], value, "stat " .. key)
			end
			Expect.equal(mummy.actor.root.Position, origin, "the user never moved")
			Expect.equal(mummy.actor.root.AssemblyLinearVelocity, Vector3.zero, "nor was it pushed")
			for _, name in { "hStart", "kEnd", "stunEnd", "ragEnd", "hDir", "dEnd" } do
				Expect.equal(num(carrier, name), 0, name)
			end
		end)
	end,

	["a wrapped carrier cannot release a throw charge past 0.4; an unwrapped one reaches 1"] = function()
		local function throwCharge(wrapped: boolean): number
			local held = pumpkin(1)
			local thrower = body("witch", 1, at(0))
			local all = { thrower }
			local charge = -1
			withWorld(all, held, function()
				if wrapped then
					thrower.model:SetAttribute("twEnd", 100)
					thrower.model:SetAttribute("twMult", 0.65)
					thrower.model:SetAttribute("twCap", 0.4)
				end
				thrower.held.Grab = true
				tick(all, 20)
				thrower.held.Grab = false
				-- Held for 2 s: a full charge (0.8 s) well over the cap.
				tick(all, 22)
				charge = Actor.num(held.part, "thrownCharge")
			end)
			return charge
		end
		Expect.near(throwCharge(false), 1, 1e-9, "unwrapped: a full charge")
		Expect.near(throwCharge(true), 0.4, 1e-9, "wrapped: capped")
		Expect.truthy(throwCharge(true) < 0.6, "below the heavy-throw charge")
	end,

	["a wrap does not outlive its time: the throw cap and the slow end together"] = function()
		local b = body("witch", 1, at(0))
		b.model:SetAttribute("twEnd", 30)
		b.model:SetAttribute("twMult", 0.65)
		b.model:SetAttribute("twCap", 0.4)
		Expect.near(Actor.throwCap(b.model, 29.9), 0.4, 1e-9)
		Expect.near(Actor.throwCap(b.model, 30), 1, 1e-9)
		Expect.near(Actor.walkSpeedOf(b.model, 29.9), 10.4, 1e-9)
		Expect.near(Actor.walkSpeedOf(b.model, 30), 16, 1e-9)
		-- A corrupt multiplier can never stop or speed a body.
		b.model:SetAttribute("twMult", 0)
		Expect.near(Actor.walkSpeedOf(b.model, 29), 1.6, 1e-9, "floored at 10 percent")
		b.model:SetAttribute("twMult", 9)
		Expect.near(Actor.walkSpeedOf(b.model, 29), 16, 1e-9, "never faster than walking")
	end,

	["a carrying Mummy may wrap and keeps full speed"] = function()
		local held = pumpkin(1)
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(7))
		local all = { mummy, target }
		withWorld(all, held, function()
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 21)
			Expect.truthy(num(target, "twEnd") > 0, "used while carrying")
			Expect.equal(Actor.num(held.part, "holder"), 1, "the pumpkin is never dropped")
			Expect.near(mummy.actor.humanoid.WalkSpeed, Config.WALK_SPEED, 1e-9, "no self slow")
			Expect.equal(DEF.carrier, "normal")
		end)
	end,

	["a Mummy leaving the match drops its bandage in flight"] = function()
		local mummy = body("mummy", 1, at(0))
		local target = body("witch", 2, at(12))
		local all = { mummy, target }
		withWorld(all, nil, function()
			press(all, mummy, 20)
			run(all, 20 + 2 * DT, 20 + WINDUP + 2 * DT)
			Context.actors[1] = nil :: any
			run(all, clock, 22)
			Expect.equal(num(target, "twEnd"), 0, "no bandage without its Mummy")
		end)
	end,

	["non-overlap: no self displacement, no immunity, no impulse; it differs from every kit"] = function()
		local function t(id: string): AttackCatalog.Tunables
			return (AttackCatalog.get(id) :: AttackCatalog.AttackDef).tunables
		end
		local dash = Config.DASH_SPEED * Config.DASH_DURATION
		local pounce = (t("pounce").SPEED :: number) * (t("pounce").DURATION :: number)
		local glide = (t("phase_glide").SPEED :: number) * (t("phase_glide").DURATION :: number)
		local vault = t("bat_burst").HOP1_REACH :: number
		Expect.near(dash, 12.6, 1e-9)
		Expect.near(pounce, 26.25, 1e-9)
		Expect.near(glide, 21, 1e-9)
		Expect.equal(vault, 12)
		-- Self displacement: the Mummy has none (no SPEED/DURATION/REACH on the user at all).
		Expect.equal(DEF.tunables.DURATION, nil)
		Expect.equal(DEF.tunables.HOP1_REACH, nil)
		-- Immunity: the others grant it (phase 0.6 s, collapse 0.5 s, vault 0.45 s); the Mummy none.
		Expect.equal(t("phase_glide").DURATION, 0.6)
		Expect.equal(t("rattle_apart").DURATION, 0.5)
		Expect.equal(t("bat_burst").HOP1_AIRTIME, 0.45)
		Actor.isLightImmune(body("mummy", 1, at(0)).actor, 20)
		local fresh = body("mummy", 1, at(0))
		Expect.falsy(Actor.isLightImmune(fresh.actor, 20), "no dodge frames for the user")
		-- Cooldowns: 8 s sits at the Skeleton's, above Dash (1.2) and every other kit (6-7).
		Expect.equal(DEF.tunables.COOLDOWN, 8)
		Expect.truthy((t("pounce").COOLDOWN :: number) < 8)
		Expect.truthy((t("bat_burst").COOLDOWN :: number) < 8)
		-- Hit tiers: it uses neither (no HEAVY flag, no impulse); the wrap is below a light hit.
		Expect.equal(DEF.tunables.HEAVY, nil)
		Expect.truthy(7.84 < dash)
	end,
}
