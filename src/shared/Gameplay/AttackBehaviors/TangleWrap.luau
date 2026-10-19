--!strict
-- Tangle Wrap (behavior "TangleWrap", the Mummy; docs/art/mummy/mummy-design.md section 8):
-- a BANDAGE LINE that snags the first monster it meets. It moves nobody (no push, no stun, no
-- ragdoll, no drop): it SLOWS one target and denies a carrier's big throw. It is the only kit
-- whose whole effect is a timed status on someone else's movement; every other kit changes where a
-- body is (Dash, Pounce, Hex Gust, Phase Glide, Rattle Apart, Bat Burst) or what a hit does.
--
--   windup    WINDUP seconds after the press (an arm unwinds the bandage). Dash is locked while it
--             runs (Actor.bodyBusy reads `twAt`). A stun, hit-stop or ragdoll during the windup
--             CANCELS the throw (the cooldown is spent): that is the counterplay for a chaser.
--   flight    the bandage leaves the Mummy's root along the direction LOCKED at the press (camera
--             aim; nothing after the press steers it) at SPEED studs/s for RANGE studs, WIDTH
--             studs across and within REACH_UP studs vertically. The server advances it on its own
--             tick (a client only supplies "Attack pressed" plus its aim, like every attack).
--             A wall (the engine ray, `setLineBlocker`) ends it. The first eligible body inside the
--             line is wrapped and the bandage is spent.
--   eligible  any other monster that is not ragdolled, not light-immune (a Phase Glide or a Bat
--             Burst vault is intangible to the line; a Rattle Apart collapse too: the bandage
--             flies on), not already wrapped and not inside its REWRAP_GRACE. A Mummy never wraps
--             itself.
--   wrap      WRAP_DURATION seconds on the target: walk speed x SLOW_MULT (Actor.walkSpeedOf, read
--             by Movement every step on both sides) and a throw charge cap of THROW_CAP
--             (Objective.grabInput). The target keeps full steering and can always jump, Dash and
--             Grab. A Dash BREAKS the wrap at once (Movement.dashInput); the escape costs the
--             Dash cooldown. After the wrap ends, REWRAP_GRACE seconds of immunity so several
--             Mummies cannot lock one player down.
--   carrier   `normal`: allowed while carrying; a carrying Mummy keeps full speed. A wrapped
--             CARRIER cannot charge a throw past THROW_CAP, so objective pressure is the denied
--             heavy throw (heavy needs 0.6), never a stolen or dropped pumpkin.
--   social    nothing here hits: no Knockback, no hit event, no forced drop, no score.
--
-- State is model attributes written only in the simulation step:
--   Mummy:  twAt windup end (fire time, 0 none)   twDir locked direction   twFired fire time
--           twFrom the root position at the throw
--   Target: twEnd wrap end (0 none)  twMult slow share  twCap throw cap  twFree rewrap-immunity end
--           twBy the wrapping Mummy's actor id   twHit the time it was wrapped
-- The server alone keeps the bandages in flight (plain Lua, below); the presentation reads the
-- attributes.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Ragdoll = require(Gameplay.Ragdoll)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local TangleWrap = {}

type Shot = {
	owner: Actor,
	origin: Vector3,
	dir: Vector3,
	firedAt: number,
}

-- Bandages in flight, by the owning actor's id. Server-only; a Mummy has at most one (the
-- cooldown is longer than the flight).
local shots: { [number]: Shot } = {}

export type LineBlocker = (from: Vector3, to: Vector3) -> boolean

local rayParams = RaycastParams.new()

-- Default blocker: an engine ray under the character collision group, so it meets the map but not
-- other bodies. Studio-verified; the headless specs inject their own through `setLineBlocker`.
local function engineBlocker(from: Vector3, to: Vector3): boolean
	local ok, hit = pcall(function(): any
		rayParams.CollisionGroup = Ragdoll.CHARACTER_GROUP
		return workspace:Raycast(from, to - from, rayParams)
	end)
	return ok and hit ~= nil
end

local blocker: LineBlocker = engineBlocker

-- TEST SEAM: replaces the map ray (nil restores the engine one).
function TangleWrap.setLineBlocker(fn: LineBlocker?)
	blocker = fn or engineBlocker
end

-- Server-only bookkeeping reset (headless specs).
function TangleWrap.reset()
	table.clear(shots)
end

-- The bandage's front, in studs from the throw, `elapsed` seconds after it left.
function TangleWrap.front(def: AttackDef, elapsed: number): number
	return math.min(tune(def, "RANGE"), tune(def, "SPEED") * math.max(elapsed, 0))
end

-- Seconds from the throw to the end of the line.
function TangleWrap.flightTime(def: AttackDef): number
	return tune(def, "RANGE") / tune(def, "SPEED")
end

-- Pure: how far along the line (studs) the body at `offset` (target minus throw point) is caught,
-- or nil. `dir` is the locked flat unit direction; the body must be ahead of the throw point, no
-- farther than `front`, within `halfWidth` studs across and `reachUp` studs vertically.
function TangleWrap.catchDistance(
	dir: Vector3,
	offset: Vector3,
	front: number,
	halfWidth: number,
	reachUp: number
): number?
	if math.abs(offset.Y) > reachUp then
		return nil
	end
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local along = flat:Dot(dir)
	if along < 0 or along > front then
		return nil
	end
	if (flat - dir * along).Magnitude > halfWidth then
		return nil
	end
	return along
end

-- Pure: seconds of wrap left on a body at `now` (0 when none).
function TangleWrap.remaining(model: Instance, now: number): number
	return math.max(0, num(model, "twEnd") - now)
end

-- Can this body be wrapped right now? (`wrapped` or inside the grace: the bandage flies past.)
function TangleWrap.eligible(victim: Actor, now: number): boolean
	if not Knockback.hittable(victim, false) then
		return false -- ragdolled
	end
	if Actor.isLightImmune(victim, now) or Actor.isCollapsed(victim) then
		return false -- intangible to the line
	end
	return now >= num(victim.model, "twFree")
end

local function wrap(owner: Actor, victim: Actor, def: AttackDef, now: number)
	local model = victim.model
	local duration = tune(def, "WRAP_DURATION")
	model:SetAttribute("twEnd", now + duration)
	model:SetAttribute("twMult", tune(def, "SLOW_MULT"))
	model:SetAttribute("twCap", tune(def, "THROW_CAP"))
	model:SetAttribute("twFree", now + duration + tune(def, "REWRAP_GRACE"))
	model:SetAttribute("twBy", owner.id)
	model:SetAttribute("twHit", now)
	Context.log(string.format("wrap by %d on %d", owner.id, victim.id))
end

function TangleWrap.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	local model = actor.model
	model:SetAttribute("twDir", Actor.aimDirection(actor))
	model:SetAttribute("twAt", now + tune(def, "WINDUP"))
end

-- Fires the bandage when the windup ends (both sides stamp the attributes; only the server keeps
-- a bandage). A body that cannot act any more (hit, stunned, ragdolled) loses the throw.
function TangleWrap.apply(actor: Actor, now: number)
	local model = actor.model
	local fireAt = num(model, "twAt")
	if fireAt == 0 then
		return
	end
	if not Actor.canAct(actor, now) then
		model:SetAttribute("twAt", 0) -- interrupted: the cooldown is spent, nothing flies
		return
	end
	if now < fireAt then
		return
	end
	model:SetAttribute("twAt", 0)
	-- Written by activate in this same simulation (never a client value); the cast keeps the
	-- headless specs' table-backed vectors working.
	local dir = ((model:GetAttribute("twDir") :: any) :: Vector3?) or Vector3.zAxis
	local origin = actor.root.Position
	model:SetAttribute("twFrom", origin)
	model:SetAttribute("twFired", now)
	if Context.isServer and Actor.behaviorAttack(actor, "TangleWrap") then
		shots[actor.id] = { owner = actor, origin = origin, dir = dir, firedAt = now }
	end
end

-- Server pass: advance every bandage, wrap the first eligible body it reaches.
function TangleWrap.serverStep(now: number)
	for id, shot in shots do
		local owner = shot.owner
		local def = Actor.behaviorAttack(owner, "TangleWrap")
		if not def or Context.actors[id] ~= owner then
			shots[id] = nil -- the Mummy left, or no longer carries the attack
			continue
		end
		local front = TangleWrap.front(def, now - shot.firedAt)
		local halfWidth = tune(def, "WIDTH") / 2
		local reachUp = tune(def, "REACH_UP")
		local best: Actor? = nil
		local bestAlong = math.huge
		for _, other in Context.actors do
			if
				other == owner
				or Context.friendly(owner.id, other.id)
				or not TangleWrap.eligible(other, now)
			then
				continue
			end
			local along = TangleWrap.catchDistance(
				shot.dir,
				other.root.Position - shot.origin,
				front,
				halfWidth,
				reachUp
			)
			if along and along < bestAlong then
				best, bestAlong = other, along
			end
		end
		local reached = if best then bestAlong else front
		-- A wall ends the line before it reaches anything behind it.
		local stop = shot.origin + shot.dir * reached
		local spent = blocker(shot.origin, stop)
		if not spent and best then
			wrap(owner, best, def, now)
			spent = true
		end
		if spent or front >= tune(def, "RANGE") then
			shots[id] = nil -- a wall, a wrap or the end of the line
		end
	end
end

return table.freeze(TangleWrap)
