--!strict
-- Bat Burst (the Vampire's attack: the BAT-ARC VAULT), headless: the production per-actor step
-- (Gameplay/Simulation.stepActor, what the server runs for every actor each 1/60 s and the
-- predicting client for its own) driven over a stand-in body, on the server path.
--
-- Physics is a small stand-in for the engine, applied after each step to the velocity the behavior
-- wrote: the 60 Hz integration with the engine's own gravity pulling the root down, a floor
-- height per position (flat, a step, a slope), an optional wall, ceiling and body obstacle, and a
-- Humanoid that reports a floor. The behavior is verified against what it READS from the engine
-- (the velocity left after contact and FloorMaterial), exactly as in play. Studio verifies the
-- feel; every rule below reads attributes, velocity and time.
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
local ENGINE_GRAVITY = 196.2

local DEF = AttackCatalog.get("bat_burst") :: AttackCatalog.AttackDef
local GHOST = AttackCatalog.get("phase_glide") :: AttackCatalog.AttackDef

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

-- The stand-in map. `floor` is the ground height under a position; `wallX` a solid wall on +X,
-- `ceilY` a ceiling, `blockerX` a body on the line (blocks anything that does not pass over it).
type Map = {
	floor: (x: number, z: number) -> number,
	wallX: number?,
	ceilY: number?,
	blockerX: number?,
}

local FLAT: Map = {
	floor = function()
		return 0
	end,
}

type Body = {
	actor: Types.Actor,
	model: any,
	held: { [string]: boolean },
	position: Vector3,
	velocity: Vector3, -- what the engine left after the last step
	grounded: boolean,
	map: Map,
	peakY: number,
	peakSpeed: number, -- the fastest horizontal speed written
	clock: number, -- the last step's time (the stand-in never skips or repeats a step)
}

local function body(monster: string, id: number?, map: Map?): Body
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
		FloorMaterial = "Material.Plastic",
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
		velocity = Vector3.zero,
		grounded = true,
		map = map or FLAT,
		peakY = 0,
		peakSpeed = 0,
		clock = 0,
	}
end

local function num(b: Body, name: string): number
	return Actor.num(b.model, name)
end

-- The engine after the step: integrate the written velocity (gravity pulls the root down by half
-- a step of its own during the step), then resolve contact with the map and bodies.
local function engine(b: Body, now: number)
	local root = b.actor.root
	local v = root.AssemblyLinearVelocity
	b.peakSpeed = math.max(b.peakSpeed, math.sqrt(v.X * v.X + v.Z * v.Z))
	local vy = v.Y
	local dy = if b.grounded and vy <= 0 then 0 else (vy - ENGINE_GRAVITY * DT / 2) * DT
	local x, y, z = b.position.X + v.X * DT, b.position.Y + dy, b.position.Z + v.Z * DT
	local vx = v.X
	local map = b.map
	local wall = map.wallX
	if wall and x > wall then
		x, vx = wall, 0
	end
	local blocker = map.blockerX
	if
		blocker
		and b.position.X <= blocker
		and x > blocker
		and not Actor.passesOverBodies(b.model, now)
	then
		x, vx = blocker, 0 -- a body in the way blocks anything that does not pass over it
	end
	local ceiling = map.ceilY
	if ceiling and y > ceiling then
		y, vy = ceiling, 0
	end
	local floor = map.floor(x, z)
	if y <= floor and vy <= 0 then
		y, vy = floor, 0
		b.grounded = true
	elseif y > floor + 1e-6 then
		b.grounded = false
	end
	b.position = Vector3.new(x, y, z)
	b.peakY = math.max(b.peakY, y)
	-- Grounded, nothing drives the body: the Humanoid brakes it. Airborne: gravity pulls on.
	b.velocity = if b.grounded
		then Vector3.new(0, 0, 0)
		else Vector3.new(vx, vy - ENGINE_GRAVITY * DT, v.Z)
end

-- One simulation step at `t`: the sim reads the engine's state and writes the velocity, then the
-- engine integrates it.
local function stepAt(b: Body, t: number)
	-- The engine integrates every 1/60 s step: a jump in time is filled with idle steps (nothing
	-- pressed), so a skipped step cannot skew the arc.
	if b.clock > 0 and t - b.clock > 1.5 * DT then
		local saved = table.clone(b.held)
		table.clear(b.held)
		while t - b.clock > 1.5 * DT do
			stepAt(b, b.clock + DT)
		end
		for key, value in saved do
			b.held[key] = value
		end
	end
	if t <= b.clock then
		return
	end
	b.clock = t
	local root = b.actor.root
	root.Position = b.position
	root.AssemblyLinearVelocity = b.velocity
	b.actor.humanoid.FloorMaterial = if b.grounded then "Material.Plastic" else Enum.Material.Air
	Simulation.stepActor(b.actor, t)
	Objective.resolveGrabs(t)
	engine(b, t)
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

-- Presses at `t` toward +X and runs to the end of the vault (the landing), returns the landing time.
local function vault(b: Body, t: number): number
	b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
	b.held.Ability = true
	stepAt(b, t)
	b.held.Ability = false
	local limit = t + 1.5
	while num(b, "bbEnd") > b.clock and b.clock < limit do
		stepAt(b, b.clock + DT)
	end
	return num(b, "bbEnd")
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

local AIRTIME = DEF.tunables.HOP1_AIRTIME :: number
local SETTLE = DEF.tunables.HOP1_SETTLE :: number
local WINDOW = DEF.tunables.REHOP_WINDOW :: number

return {
	["the PROPOSED vault values: 12 studs, 6.5 apex, 0.45 s, 0.15 s settle, 7 s cooldown"] = function()
		local t = DEF.tunables
		Expect.equal(t.COOLDOWN, 7)
		Expect.equal(t.HOP1_REACH, 12)
		Expect.equal(t.HOP1_APEX, 6.5)
		Expect.equal(t.HOP1_AIRTIME, 0.45)
		Expect.equal(t.HOP1_SETTLE, 0.15)
		Expect.equal(t.REHOP_WINDOW, 0.7)
		Expect.equal(t.HOP2_SPEED, 60)
		Expect.equal(t.HOP2_DURATION, 0.1)
		-- The old ground-burst tunables are gone: nothing can still read a flat hop.
		for _, gone in { "HOP1_SPEED", "HOP1_DURATION", "HOP1_IMMUNE_GRACE" } do
			Expect.equal(t[gone], nil, gone)
		end
		Expect.near(BatBurst.reach(DEF, 1), 12, 1e-9)
		Expect.near(BatBurst.reach(DEF, 2), 6, 1e-9)
		local launch, gravity = BatBurst.arc(DEF)
		Expect.near(launch * launch / (2 * gravity), 6.5, 1e-9, "the parabola peaks at the apex")
		Expect.near(2 * launch / gravity, 0.45, 1e-9, "and returns to the launch height at 0.45 s")
		Expect.equal(DEF.carrier, "normal")
		Expect.equal(DEF.behavior, "BatBurst")
		Expect.equal(t.WINDUP, nil, "no windup: the press tick launches")
		Expect.equal(t.HIT_RADIUS, nil, "it never hits")
		Expect.equal(t.IMPULSE, nil, "no push")
	end,

	["arc distance and apex: about 12 studs forward, about 6.5 high, back on the ground"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			b.held.Ability = true
			stepAt(b, 20)
			b.held.Ability = false
			Expect.near(num(b, "bbHopAt"), 20, 1e-9, "the same tick")
			Expect.equal(num(b, "bbHop"), 1)
			Expect.equal(num(b, "pwStart"), 0, "no windup state")
			Expect.falsy(b.grounded, "it left the ground on the press")
			run(b, 20 + DT, 21.2)
			Expect.near(flatDistance(Vector3.zero, b.position), 12, 0.6, "reach")
			Expect.near(b.peakY, 6.5, 0.4, "apex")
			Expect.near(b.position.Y, 0, 1e-6, "landed on the ground it left")
			Expect.truthy(b.grounded)
		end)
	end,

	["airtime: about 0.45 s from the press to the landing"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			local landed = vault(b, 20)
			Expect.near(landed - 20, AIRTIME, 2 * DT, "airtime")
			Expect.truthy(landed > 20.3, "a leap, not a dash (0.18 s)")
		end)
	end,

	["the direction is locked at the press: the move vector, else the aim"] = function()
		withWorld(nil, function()
			-- Move vector wins; steering after the press changes nothing.
			local c = body("vampire")
			c.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			c.held.Ability = true
			stepAt(c, 20)
			c.held.Ability = false
			c.actor.humanoid.MoveDirection = Vector3.new(0, 0, 1)
			c.actor.root.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(-1, 0, 0))
			run(c, 20 + DT, 21.2)
			Expect.truthy(c.position.X > 11, "still went +X: " .. tostring(c.position))
			Expect.near(c.position.Z, 0, 1e-6, "no steering")
			-- No stick: the aim (the root's facing for a dummy).
			local d = body("vampire")
			d.actor.root.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, 5))
			tap(d, "Ability", 20)
			run(d, 20 + 2 * DT, 21.2)
			Expect.truthy(d.position.Z > 11, "aimed +Z: " .. tostring(d.position))
		end)
	end,

	["light-hit immunity only while airborne: not before, not in the settle"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			Expect.falsy(Actor.isLightImmune(b.actor, 19.99), "before the press")
			local landed = vault(b, 20)
			Expect.truthy(Actor.isLightImmune(b.actor, 20.0))
			Expect.truthy(Actor.isLightImmune(b.actor, 20.2), "mid-air")
			Expect.truthy(Actor.isLightImmune(b.actor, landed - 2 * DT), "until the landing")
			Expect.falsy(Actor.isLightImmune(b.actor, landed + 0.01), "the instant it lands")
			Expect.falsy(Actor.isLightImmune(b.actor, landed + SETTLE / 2), "not in the settle")
			-- hop 2 re-arms exactly its own 0.1 s
			local t = landed + 0.3
			run(b, landed, t)
			tap(b, "Ability", t)
			Expect.equal(num(b, "bbHop"), 2)
			Expect.truthy(Actor.isLightImmune(b.actor, t + 0.05), "the cut")
			Expect.falsy(Actor.isLightImmune(b.actor, t + 0.11), "after the cut")
		end)
	end,

	["heavy hits and throws land during the vault; light hits do not"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			tap(b, "Ability", 20)
			local immune = Actor.isLightImmune(b.actor, 20.2)
			Expect.truthy(immune)
			Expect.equal(Knockback.decideTier(false, false, immune, false), "ignored", "light")
			Expect.equal(Knockback.decideTier(true, false, immune, false), "heavy", "heavy lands")
			-- The anti-chain window downgrades a heavy hit to light, which the vault then ignores.
			Expect.equal(Knockback.decideTier(true, true, immune, false), "ignored")
			-- Outside the vault everything lands.
			local clear = Actor.isLightImmune(b.actor, 21.5)
			Expect.equal(Knockback.decideTier(false, false, clear, false), "light")
		end)
	end,

	["it passes over a body in its path; a wall stops it and it falls"] = function()
		withWorld(nil, function()
			-- A body at x = 5 in the path.
			local over = body("vampire", ACTOR_ID, {
				floor = FLAT.floor,
				blockerX = 5,
			})
			local landed = vault(over, 20)
			Expect.truthy(Actor.passesOverBodies(over.model, 20.2), "airborne passes over bodies")
			Expect.falsy(Actor.passesOverBodies(over.model, landed + 0.01), "and only airborne")
			Expect.near(over.position.X, 12, 0.6, "the body did not stop the vault")
			-- The same kind of body DOES block the low cut (hop 2 stays on the ground and does not
			-- pass over bodies): the stand-in obeys the rule it is given.
			local cut = body("vampire", ACTOR_ID, {
				floor = FLAT.floor,
				blockerX = 15,
			})
			local cutLanded = vault(cut, 20)
			Expect.near(cut.position.X, 12, 0.6)
			cut.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(cut, "Ability", cutLanded + 0.1)
			Expect.equal(num(cut, "bbHop"), 2)
			Expect.falsy(Actor.passesOverBodies(cut.model, cutLanded + 0.12), "the cut is low")
			run(cut, cutLanded + 0.1 + 2 * DT, cutLanded + 0.4)
			Expect.near(cut.position.X, 15, 1e-6, "the cut is stopped by the body")

			-- A wall at x = 8: the leap stops at the wall and drops straight down.
			local wall = body("vampire", ACTOR_ID, {
				floor = FLAT.floor,
				wallX = 8,
			})
			local wallLanded = vault(wall, 30)
			Expect.truthy(wall.position.X <= 8 + 1e-6, "never through the wall")
			Expect.near(wall.position.X, 8, 1e-6, "stopped at it")
			Expect.equal(num(wall, "bbHold"), 1, "the wall stopped the leap")
			Expect.near(wall.position.Y, 0, 1e-6, "and it fell to the ground")
			Expect.truthy(wall.grounded and wallLanded > 30, "landed")
			Expect.truthy(wallLanded - 30 < AIRTIME * 2, "the fall is bounded")
		end)
	end,

	["a ceiling ends the climb: it never passes through and falls on"] = function()
		withWorld(nil, function()
			local b = body("vampire", ACTOR_ID, {
				floor = FLAT.floor,
				ceilY = 3,
			})
			local landed = vault(b, 20)
			Expect.truthy(b.peakY <= 3 + 1e-6, "never through the ceiling: " .. b.peakY)
			Expect.equal(num(b, "bbFall"), 1, "the ceiling ended the climb")
			Expect.equal(num(b, "bbHold"), 0, "the wall latch is untouched")
			Expect.truthy(landed - 20 < AIRTIME, "it landed sooner than a free vault")
			Expect.truthy(b.position.X > 6, "and kept its forward travel")
		end)
	end,

	["slopes and steps: it lands on the actual ground, not at the launch height"] = function()
		withWorld(nil, function()
			-- A step up at x = 6: lands on top of it, earlier than a free vault.
			local up = body("vampire", ACTOR_ID, {
				floor = function(x)
					return if x >= 6 then 3 else 0
				end,
			})
			local landedUp = vault(up, 20)
			Expect.near(up.position.Y, 3, 1e-6, "on the step")
			Expect.truthy(landedUp - 20 < AIRTIME - 0.02, "earlier than level ground")
			-- A downhill slope: the vault keeps falling to the real ground, later than 0.45 s.
			local down = body("vampire", ACTOR_ID, {
				floor = function(x)
					return -0.3 * math.max(x, 0)
				end,
			})
			local landedDown = vault(down, 40)
			Expect.near(down.position.Y, -0.3 * down.position.X, 1e-6, "on the slope")
			Expect.truthy(landedDown - 40 > AIRTIME, "later than level ground")
			Expect.truthy(landedDown - 40 < AIRTIME * 2, "inside the fall cap")
			Expect.truthy(down.grounded)
		end)
	end,

	["the landing settle blocks Dash and Grab, and ends"] = function()
		local held = pumpkin(ACTOR_ID)
		withWorld(held, function()
			local b = body("vampire")
			local landed = vault(b, 20)
			Expect.near(num(b, "bbSet"), landed + SETTLE, 1e-9, "the settle follows the landing")
			Expect.truthy(Actor.abilityBusy(b.actor, landed + 0.05))
			Expect.truthy(Actor.hopLocked(b.model, landed + 0.05))
			Expect.falsy(Actor.abilityBusy(b.actor, landed + SETTLE + 0.01), "free after it")
			Expect.near(Actor.bodyBlockEnd(b.model), landed + SETTLE, 1e-9)

			-- A Dash pressed inside the settle does nothing; just after it works.
			local before = num(b, "dCd")
			b.held.Dash = true
			stepAt(b, landed + 0.05)
			b.held.Dash = false
			stepAt(b, landed + 0.05 + DT)
			Expect.near(num(b, "dCd"), before, 1e-9, "no dash in the settle")
			tap(b, "Dash", landed + SETTLE + 0.02)
			Expect.truthy(num(b, "dEnd") > landed + SETTLE, "dash after the settle")

			-- A Grab/Throw charge does not start inside the settle; the held press starts after it.
			local c = body("vampire")
			local land2 = vault(c, 40)
			c.held.Grab = true
			stepAt(c, land2 + DT)
			Expect.equal(num(c, "chg"), 0, "Throw deferred in the settle")
			run(c, land2 + 2 * DT, land2 + SETTLE + 0.03)
			Expect.truthy(num(c, "chg") >= land2 + SETTLE, "the held press starts after it")
			c.held.Grab = false
		end)
	end,

	["hop 2: after the landing, inside 0.7 s, once, low, in a fresh direction"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(b, "Ability", 20)
			Expect.equal(num(b, "bbHop"), 1)
			local uses = Context.monsterCounters("vampire").uses

			-- Mid-air a press does nothing.
			tap(b, "Ability", 20.2)
			Expect.equal(num(b, "bbHop"), 1, "no hop 2 mid-air")
			Expect.near(num(b, "abAt"), 20, 1e-9)

			-- The window opens at the landing: a new direction is chosen at the second press.
			run(b, 20.2 + 3 * DT, 21)
			local landed = num(b, "bbEnd")
			Expect.truthy(landed > 20.4 and landed < 20.6, "landed: " .. landed)
			Expect.near(num(b, "bbWin"), landed + WINDOW, 1e-9)
			b.actor.humanoid.MoveDirection = Vector3.new(0, 0, 1)
			local before = b.position
			tap(b, "Ability", 21)
			Expect.equal(num(b, "bbHop"), 2)
			Expect.near(num(b, "bbHopAt"), 21, 1e-9)
			Expect.near(num(b, "abAt"), 20, 1e-9, "hop 2 is not a new use")
			Expect.equal(Context.monsterCounters("vampire").uses, uses, "one use counted")
			local dir = b.model:GetAttribute("bbDir") :: Vector3
			Expect.near(dir.Z, 1, 1e-9, "a freshly chosen direction")
			Expect.equal(num(b, "bbSet"), 0, "the cut ends the settle")
			run(b, 21 + 2 * DT, 21.5)
			local moved = b.position - before
			Expect.near(moved.X, 0, 1e-6)
			Expect.near(moved.Z, BatBurst.reach(DEF, 2), 0.05, "hop 2 reach")
			Expect.near(moved.Y, 0, 1e-6, "low: along the ground")

			-- A third press (still inside the old window) is refused: one cut per burst.
			tap(b, "Ability", 21.5)
			Expect.equal(num(b, "bbHop"), 2)
			Expect.near(num(b, "bbHopAt"), 21, 1e-9)

			-- A late second press (window lapsed) does nothing.
			local c = body("vampire")
			local land3 = vault(c, 40)
			run(c, land3, land3 + WINDOW + 0.02)
			tap(c, "Ability", land3 + WINDOW + 0.02)
			Expect.equal(num(c, "bbHop"), 1, "the window lapsed")
			Expect.near(num(c, "bbHopAt"), 40, 1e-9)
		end)
	end,

	["the cooldown is 7 s from the last hop, or from the lapse of the unused window"] = function()
		withWorld(nil, function()
			-- No hop 2: the cooldown starts when the re-hop window lapses.
			local b = body("vampire")
			local landed = vault(b, 20)
			local lapse = landed + WINDOW
			Expect.near(num(b, "abCd"), lapse + 7, 1e-9, "7 s after the window lapses")
			Expect.near(lapse - 20, AIRTIME + WINDOW, 2 * DT)
			run(b, landed, lapse + 7 - 0.1)
			tap(b, "Ability", lapse + 7 - 0.1)
			Expect.near(num(b, "abAt"), 20, 1e-9, "refused inside the cooldown")
			run(b, lapse + 7 - 0.1 + 2 * DT, lapse + 7)
			tap(b, "Ability", lapse + 7 + 0.01)
			Expect.near(num(b, "abAt"), lapse + 7 + 0.01, 1e-6, "ready again")

			-- With hop 2 the cooldown starts when that hop ends (sooner than the lapse).
			local c = body("vampire")
			local land2 = vault(c, 30)
			tap(c, "Ability", land2 + 0.1)
			Expect.equal(num(c, "bbHop"), 2)
			Expect.near(num(c, "abCd"), land2 + 0.1 + 0.1 + 7, 1e-9)
			Expect.truthy(num(c, "abCd") < land2 + WINDOW + 7, "used early = ready earlier")
		end)
	end,

	["the cooldown lead is the worst case the first press shows"] = function()
		Expect.near(BatBurst.cooldownLead(DEF), AIRTIME + WINDOW, 1e-9)
		withWorld(nil, function()
			local b = body("vampire")
			b.held.Ability = true
			stepAt(b, 20)
			b.held.Ability = false
			Expect.near(num(b, "abCd"), 20 + AIRTIME + WINDOW + 7, 1e-9)
		end)
	end,

	["a carrier may vault: the pumpkin stays held, the fuse is untouched, Grab/Throw waits"] = function()
		local held = pumpkin(ACTOR_ID)
		withWorld(held, function()
			local b = body("vampire")
			b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			-- The attack is allowed while carrying (`normal`) and nothing drops the pumpkin.
			tap(b, "Ability", 20)
			Expect.near(num(b, "abAt"), 20, 1e-9, "used while carrying")
			Expect.equal(Actor.num(held.part, "holder"), ACTOR_ID, "never dropped")
			run(b, 20 + 2 * DT, 21.5)
			Expect.equal(Actor.num(held.part, "holder"), ACTOR_ID, "still held after the landing")
			Expect.equal(Actor.num(b.model, "chg"), 0)
			Expect.equal(PhaseGlide.heatRate(b.actor, 20.2), 1, "the fuse burns normally")

			-- A throw charge cannot start in the air; the press is read once it is allowed.
			local c = body("vampire")
			c.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(c, "Ability", 40)
			c.held.Grab = true
			stepAt(c, 40.1)
			Expect.equal(Actor.num(c.model, "chg"), 0, "Throw deferred in the air")
			c.held.Grab = false

			-- The same carrier outside a hop charges at once.
			local d = body("werewolf", ACTOR_ID)
			Context.objective = pumpkin(ACTOR_ID)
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
			bystander.actor.root.Position = Vector3.new(3, 0, 0) -- right under the arc
			local stats = table.clone(Context.stats)
			local snapshot = {
				abCd = num(bystander, "abCd"),
				stunEnd = num(bystander, "stunEnd"),
				hStart = num(bystander, "hStart"),
				ragEnd = num(bystander, "ragEnd"),
				kEnd = num(bystander, "kEnd"),
			}
			vampire.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			local landed = vault(vampire, 20)
			tap(vampire, "Ability", landed + 0.2)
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
			Expect.falsy(Actor.isLightImmune(bystander.actor, 20.2), "no shared immunity")
			Expect.falsy(Actor.passesOverBodies(bystander.model, 20.2), "no shared flight")
		end)
	end,

	["it is NOT a Dash: it leaves the ground, and its horizontal speed profile differs"] = function()
		withWorld(nil, function()
			-- A Dash stays on the ground at a flat 70 studs/s for 0.18 s (Movement.applyDash writes
			-- only X/Z; the headless Vector3 cannot drive it, so its profile is read from Config)
			-- and gives no immunity.
			local dasher = body("werewolf")
			tap(dasher, "Dash", 20)
			Expect.truthy(num(dasher, "dEnd") > 20, "the dash happened")
			Expect.falsy(Actor.isLightImmune(dasher.actor, 20.05), "a dash is hittable")
			Expect.falsy(Actor.passesOverBodies(dasher.model, 20.05), "a dash does not pass over")

			-- The vault: apex above 4 studs, a steady horizontal speed far below the Dash's, in
			-- the air for much longer than the Dash lasts.
			local v = body("vampire")
			local landed = vault(v, 30)
			Expect.truthy(v.peakY > 4, "apex above 4 studs: " .. v.peakY)
			Expect.truthy(
				v.peakSpeed < Config.DASH_SPEED * 0.5,
				"horizontal speed: " .. v.peakSpeed
			)
			Expect.truthy(v.peakSpeed > 0, "and it did move")
			Expect.near(v.peakSpeed, BatBurst.reach(DEF, 1) / AIRTIME, 1e-6, "REACH / AIRTIME")
			Expect.truthy(landed - 30 > Config.DASH_DURATION * 2, "airborne far longer than a Dash")
			Expect.truthy(
				BatBurst.reach(DEF, 1) < Config.DASH_SPEED * Config.DASH_DURATION,
				"and covers no more ground than one"
			)
			-- Different cooldown class, no hit data, a second step.
			Expect.truthy(DEF.tunables.COOLDOWN > Config.DASH_COOLDOWN * 5, "cooldown")
			for _, key in { "HIT_RADIUS", "HEAVY", "RADIUS", "RANGE", "PUMPKIN_NUDGE" } do
				Expect.equal(DEF.tunables[key], nil, key)
			end

			-- A Dash cannot start during the vault (the body is busy).
			local w = body("vampire")
			tap(w, "Ability", 40)
			local dashes = num(w, "dCd")
			tap(w, "Dash", 40.2)
			Expect.near(num(w, "dCd"), dashes, 1e-9, "no dash mid-air")
			Expect.truthy(Actor.bodyBusy(w.model, 40.2))
		end)
	end,

	["it is NOT a Ghost Phase Glide: shorter, not steerable after the press, shorter immunity"] = function()
		local glideReach = AttackCatalog.number(GHOST, "SPEED")
			* AttackCatalog.number(GHOST, "DURATION")
		local glideTime = AttackCatalog.number(GHOST, "DURATION")
		Expect.truthy(BatBurst.reach(DEF, 1) < glideReach * 0.7, "shorter than the glide")
		Expect.truthy(
			BatBurst.reach(DEF, 1) + BatBurst.reach(DEF, 2) < glideReach,
			"the whole burst is shorter than one glide"
		)
		Expect.truthy(AIRTIME < glideTime, "less time in motion")
		Expect.equal(DEF.tunables.HEAT_MULT, nil, "no fuse penalty")
		withWorld(nil, function()
			-- Immunity: the airtime, against the glide's full duration.
			local b = body("vampire")
			b.actor.humanoid.MoveDirection = Vector3.new(1, 0, 0)
			tap(b, "Ability", 20)
			Expect.truthy(num(b, "bbImm") - 20 < glideTime, "shorter immunity")
			Expect.near(num(b, "bbImm") - 20, AIRTIME, 1e-9)
			Expect.equal(num(b, "phEnd"), 0, "not a phase")
			Expect.falsy(Actor.isPhased(b.actor, 20.2))
			-- Not steerable: stick and facing both turn after the press and nothing follows.
			b.actor.humanoid.MoveDirection = Vector3.new(0, 0, 1)
			b.actor.root.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, 1))
			run(b, 20 + 2 * DT, 21.2)
			Expect.near(b.position.Z, 0, 1e-6, "the line was fixed at the press")
			-- And the vault does not slide: it lands and stops (the glide keeps going for 0.6 s).
			Expect.truthy(num(b, "bbEnd") - 20 < glideTime)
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

	["the HUD lock matches the body: busy from the press to the end of the settle"] = function()
		withWorld(nil, function()
			local b = body("vampire")
			local landed = vault(b, 20)
			Expect.truthy(Actor.hopLocked(b.model, 20.2))
			Expect.truthy(Actor.abilityBusy(b.actor, 20.2))
			Expect.truthy(Actor.hopLocked(b.model, landed + 0.05), "locked in the settle")
			Expect.falsy(Actor.hopLocked(b.model, landed + SETTLE + 0.01))
			Expect.falsy(
				Actor.abilityBusy(b.actor, landed + SETTLE + 0.01),
				"free between the hops"
			)
		end)
	end,

	["the behavior is registered once and Attacks finds no missing behavior"] = function()
		Expect.equal(#Attacks.missingBehaviors(), 0)
		Expect.truthy(Attacks.behavior("BatBurst") ~= nil)
	end,
}
