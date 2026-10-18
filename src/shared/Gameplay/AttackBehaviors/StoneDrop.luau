--!strict
-- Stone Drop (behavior "StoneDrop", the Gargoyle; docs/design/LAUNCH_ROSTER_KIT_MATRIX.md section
-- 3.5, LAUNCH-LOCKED 2026-10-18): a controlled vertical reposition that ends in a landing
-- shockwave. Mostly up and down, never a horizontal lunge.
--
--   windup    WINDUP seconds of wing-flare crouch, planted (horizontal speed held at 0). A stun,
--             hit-stop or ragdoll here cancels the drop (the cooldown starts at once).
--   rise      RISE_HEIGHT studs over RISE_TIME seconds, decelerating to the apex (a
--             server-driven vertical arc like Bat Burst's: the velocity is written onto the root
--             every step and the engine integrates and collides it), then APEX_HOLD seconds held.
--   steer     in the air the Humanoid's own air control at AIR_STEER studs/s
--             (Modifiers.walkSpeed), so the stick drifts it about 8 studs at most.
--   dive      a second press (Attacks followUp) dives at once (no sooner than MIN_DIVE_AT after
--             takeoff, about 6.7 studs up: an earlier press is kept and dives then); otherwise the
--             dive starts when the apex hold ends. The drop runs at RISE_HEIGHT / DROP_TIME studs/s, so a full flight
--             lands at RISE_TIME + APEX_HOLD + DROP_TIME = 0.9 s of airtime on level ground. The
--             landing is the Humanoid reporting a floor (the REAL ground, never a predicted
--             height); a drop off a ledge longer than FALL_CAP drop times ends without a landing.
--   airborne  Grab/Throw is deferred (Actor.grabLocked) and Dash is locked (Actor.bodyBusy).
--             No immunity: above 6 studs it is out of Dash and Pounce reach by geometry, but a
--             thrown pumpkin (or any hit) still lands, and any hit ends the flight where it is
--             (no shockwave; gravity takes over).
--   landing   centred on the landing point, every other monster within REACH_UP studs
--             vertically: inner ring (<= INNER_RADIUS) a HEAVY hit (a carrier drops the pumpkin);
--             outer ring (<= OUTER_RADIUS) a LIGHT variant OUTER_PUSH / OUTER_LIFT, OUTER_STUN 0.
--   cooldown  COOLDOWN starts at the landing (or when a hit or the cap ends the flight); Attacks
--             adds the worst case (`cooldownLead`) at the press and the landing corrects it.
--   carrier   `variant`: a carrying Gargoyle rises less and lands with a smaller outer ring and no
--             heavy ring (INNER_RADIUS 0), so it never forces a drop while carrying.
--
-- State is model attributes written only in the simulation step:
--   sdAt     takeoff time (the windup's end)      sdEnd    the flight's end (busy until; scheduled
--   sdDive   the dive's start (0 before)                   worst case, corrected at the end)
--   sdCarry  carrying at the press                sdRise   this flight's rise height
--   sdOuter  this flight's outer radius            sdInner  its inner radius (0 = none)
--   sdLand   the landing time (stamp)              sdLandPos the landing point (Vector3)
-- The presentation reads sdAt/sdDive/sdLand/sdLandPos and the radii.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local StaticSlam = require(script.Parent.StaticSlam)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local StoneDrop = {}

-- One simulation step (Config.SIM_FREQUENCY is Hz60).
local SIM_STEP = 1 / 60
-- Roblox's default Workspace.Gravity: the engine pulls the root down over each step after the
-- velocity is written; the half-step below cancels it, so the written profile is the flown one.
local ENGINE_GRAVITY = 196.2
-- A drop longer than this many DROP_TIMEs (off a ledge) ends the flight without a landing.
local FALL_CAP = 4

StoneDrop.FALL_CAP = FALL_CAP

-- Seconds from takeoff to the auto-dive (rise plus apex hold).
function StoneDrop.autoDiveAt(def: AttackDef): number
	return tune(def, "RISE_TIME") + tune(def, "APEX_HOLD")
end

-- Seconds of airtime of a full flight on level ground (rise, apex hold, drop).
function StoneDrop.airtime(def: AttackDef): number
	return StoneDrop.autoDiveAt(def) + tune(def, "DROP_TIME")
end

-- Seconds Attacks adds to COOLDOWN at the press: the windup plus the longest flight allowed
-- (the landing corrects it to landing + COOLDOWN).
function StoneDrop.cooldownLead(def: AttackDef): number
	return tune(def, "WINDUP") + StoneDrop.autoDiveAt(def) + tune(def, "DROP_TIME") * FALL_CAP
end

-- Pure: the climb speed `t` seconds after takeoff for a rise of `height` over `riseTime`
-- (decelerating to 0 at the apex: height x (2u - u^2), u = t / riseTime).
function StoneDrop.climbSpeed(height: number, riseTime: number, t: number): number
	local u = math.clamp(t / riseTime, 0, 1)
	return 2 * height / riseTime * (1 - u)
end

-- Pure: the drop speed (studs/s, downward) for a rise of `height`.
function StoneDrop.dropSpeed(height: number, def: AttackDef): number
	return height / tune(def, "DROP_TIME")
end

function StoneDrop.activate(actor: Actor, now: number, def: AttackDef, carrying: boolean)
	local model = actor.model
	local takeoff = now + tune(def, "WINDUP", carrying)
	model:SetAttribute("sdAt", takeoff)
	model:SetAttribute("sdEnd", now + StoneDrop.cooldownLead(def))
	model:SetAttribute("sdDive", 0)
	model:SetAttribute("sdCarry", carrying)
	model:SetAttribute("sdRise", tune(def, "RISE_HEIGHT", carrying))
	model:SetAttribute("sdOuter", tune(def, "OUTER_RADIUS", carrying))
	model:SetAttribute("sdInner", tune(def, "INNER_RADIUS", carrying))
end

-- A second press before the dive: dive now, or at MIN_DIVE_AT after takeoff when pressed sooner
-- (the press is kept, never dropped). The floor keeps every dive coming from above Dash and
-- Pounce reach, so a double tap is never a 0.25 s ground slam. Returns true when it took it.
function StoneDrop.followUp(actor: Actor, now: number, def: AttackDef): boolean
	local model = actor.model
	local takeoff = num(model, "sdAt")
	if takeoff == 0 or now >= num(model, "sdEnd") or num(model, "sdDive") > 0 then
		return false
	end
	model:SetAttribute("sdDive", math.max(now, takeoff + tune(def, "MIN_DIVE_AT")))
	Context.clientLog("ability stone drop: early dive")
	return true
end

-- The flight is over: free to act, and the cooldown starts now.
local function finish(model: Instance, now: number, def: AttackDef)
	model:SetAttribute("sdEnd", now)
	model:SetAttribute("abCd", now + tune(def, "COOLDOWN"))
end

local function shockwave(actor: Actor, now: number, def: AttackDef, carrying: boolean)
	local origin = actor.root.Position
	local inner = tune(def, "INNER_RADIUS", carrying)
	local outer = tune(def, "OUTER_RADIUS", carrying)
	local reachUp = tune(def, "REACH_UP", carrying)
	local light: Knockback.LightVariant = {
		horizontal = tune(def, "OUTER_PUSH", carrying),
		vertical = tune(def, "OUTER_LIFT", carrying),
		stun = tune(def, "OUTER_STUN", carrying),
	}
	local facing = Actor.flatUnit(actor.root.CFrame.LookVector, Vector3.zAxis)
	local heavyCount, lightCount = 0, 0
	for _, other in Context.actors do
		if other == actor then
			continue
		end
		local offset = other.root.Position - origin
		local ring = StaticSlam.ringOf(offset, inner, outer, reachUp)
		if not ring then
			continue
		end
		local heavy = ring == "inner"
		if not Knockback.hittable(other, heavy) then
			continue
		end
		Knockback.knock(
			other,
			Actor.flatUnit(offset, facing),
			heavy,
			now,
			"stone drop " .. actor.id,
			Actor.monsterOf(actor),
			actor.id,
			if heavy then nil else light
		)
		if heavy then
			heavyCount += 1
		else
			lightCount += 1
		end
	end
	Context.log(
		string.format(
			"stone drop landed by %d%s: %d heavy, %d light",
			actor.id,
			if carrying then " (carrying)" else "",
			heavyCount,
			lightCount
		)
	)
end

local function land(actor: Actor, now: number, def: AttackDef)
	local model = actor.model
	finish(model, now, def)
	model:SetAttribute("sdLand", now)
	model:SetAttribute("sdLandPos", actor.root.Position)
	if Context.isServer then
		shockwave(actor, now, def, model:GetAttribute("sdCarry") == true)
	end
end

-- Movement every step from the press to the landing (both sides).
function StoneDrop.apply(actor: Actor, now: number)
	local model = actor.model
	local takeoff = num(model, "sdAt")
	if takeoff == 0 or now >= num(model, "sdEnd") then
		return
	end
	local def = Actor.behaviorAttack(actor, "StoneDrop")
	if not def then
		model:SetAttribute("sdEnd", now) -- the attack changed under a flight; end it
		return
	end
	if not Actor.canAct(actor, now) then
		finish(model, now, def) -- a hit ends it where it is: no shockwave
		return
	end
	local root = actor.root
	local current = root.AssemblyLinearVelocity
	if now < takeoff then
		-- Wind-up crouch: planted (the telegraph).
		root.AssemblyLinearVelocity = Vector3.new(0, current.Y, 0)
		return
	end
	local t = now - takeoff
	local height = num(model, "sdRise")
	local dive = num(model, "sdDive")
	if dive == 0 and t >= StoneDrop.autoDiveAt(def) then
		dive = now
		model:SetAttribute("sdDive", dive)
	end
	local vertical
	if dive == 0 or now < dive then
		-- Rise, then the apex hold (climb speed 0). The velocity at the middle of this step, plus
		-- the half-step the engine's own gravity will take off it.
		local climb = StoneDrop.climbSpeed(height, tune(def, "RISE_TIME"), t + SIM_STEP / 2)
		vertical = climb + ENGINE_GRAVITY * SIM_STEP / 2
	else
		-- The drop: landing is the Humanoid reporting a floor.
		if Actor.isGrounded(actor) then
			land(actor, now, def)
			return
		end
		if now - dive >= tune(def, "DROP_TIME") * FALL_CAP then
			finish(model, now, def) -- a long fall off a ledge: no landing shockwave
			return
		end
		vertical = -StoneDrop.dropSpeed(height, def) + ENGINE_GRAVITY * SIM_STEP / 2
	end
	-- Horizontal is the Humanoid's air control at AIR_STEER studs/s (Modifiers.walkSpeed).
	root.AssemblyLinearVelocity = Vector3.new(current.X, vertical, current.Z)
end

return table.freeze(StoneDrop)
