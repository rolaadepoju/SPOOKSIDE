--!strict
-- Static Slam (behavior "StaticSlam", the Patchwork; docs/design/LAUNCH_ROSTER_KIT_MATRIX.md
-- section 3.3, LAUNCH-LOCKED 2026-10-18): heavy, slow and local. Strong when it connects, weak
-- when read.
--
--   windup    WINDUP seconds after the press the brute plants: its walk speed drops to
--             WINDUP_SPEED_MULT (Modifiers.walkSpeed) and Dash is locked (Actor.bodyBusy reads
--             `ssAt`). No hit immunity. A stun, hit-stop or ragdoll during the windup CANCELS the
--             slam (the cooldown is spent): that is the counterplay for a chaser.
--   slam      at the windup's end, centred on the Patchwork's root, every other monster within
--             REACH_UP studs vertically:
--               inner ring (flat distance <= INNER_RADIUS): a HEAVY hit (55 / 40, ragdoll 0.75 s).
--                 A carrier hit heavy drops the pumpkin (Knockback.applyHit), the only forced drop.
--               outer ring (<= OUTER_RADIUS): a LIGHT variant, OUTER_PUSH horizontal / OUTER_LIFT
--                 vertical and OUTER_STUN (0: pure displacement). A carrier is pushed but keeps it.
--             Every hit points away from the centre. The usual tier rules hold (a phased or
--             collapsed body ignores the light ring; the anti-chain window downgrades the heavy).
--   carrier   `variant`: a carrying Patchwork has a longer windup and smaller rings
--             (carrierTunables), so the brute cannot slam and carry at full strength.
--   social    no score, no status: only the two hit tiers.
--
-- State is model attributes written only in the simulation step:
--   ssAt     the windup end (fire time, 0 none)   ssCarry  carrying at the press
--   ssOuter  the outer radius of this slam        ssInner  the inner radius (presentation reads both)
--   ssFired  the time the slam fired              ssPos    the slam centre (Vector3)
-- Hits are server-only (Knockback.knock); the predicting client stamps the same attributes.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local StaticSlam = {}

export type Ring = "inner" | "outer"

-- Pure: which ring (if any) the body at `offset` (target minus slam centre) is in.
function StaticSlam.ringOf(offset: Vector3, inner: number, outer: number, reachUp: number): Ring?
	if math.abs(offset.Y) >= reachUp then
		return nil
	end
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if inner > 0 and flat <= inner then
		return "inner"
	end
	return if flat <= outer then "outer" else nil
end

-- The outer ring's light variant (Knockback.LightVariant) for one activation.
function StaticSlam.outerHit(def: AttackDef, carrying: boolean): Knockback.LightVariant
	return {
		horizontal = tune(def, "OUTER_PUSH", carrying),
		vertical = tune(def, "OUTER_LIFT", carrying),
		stun = tune(def, "OUTER_STUN", carrying),
	}
end

function StaticSlam.activate(actor: Actor, now: number, def: AttackDef, carrying: boolean)
	local model = actor.model
	model:SetAttribute("ssAt", now + tune(def, "WINDUP", carrying))
	model:SetAttribute("ssCarry", carrying)
	model:SetAttribute("ssOuter", tune(def, "OUTER_RADIUS", carrying))
	model:SetAttribute("ssInner", tune(def, "INNER_RADIUS", carrying))
end

local function slam(actor: Actor, now: number, def: AttackDef, carrying: boolean)
	local origin = actor.root.Position
	local inner = tune(def, "INNER_RADIUS", carrying)
	local outer = tune(def, "OUTER_RADIUS", carrying)
	local reachUp = tune(def, "REACH_UP", carrying)
	local light = StaticSlam.outerHit(def, carrying)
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
		local away = Actor.flatUnit(offset, facing)
		Knockback.knock(
			other,
			away,
			heavy,
			now,
			"slam " .. actor.id,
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
			"slam by %d%s: %d heavy, %d light",
			actor.id,
			if carrying then " (carrying)" else "",
			heavyCount,
			lightCount
		)
	)
end

-- Fires the slam at the windup's end (both sides stamp it; only the server hits). A body that
-- cannot act any more (hit, stunned, ragdolled) loses the slam.
function StaticSlam.apply(actor: Actor, now: number)
	local model = actor.model
	local fireAt = num(model, "ssAt")
	if fireAt == 0 then
		return
	end
	if not Actor.canAct(actor, now) then
		model:SetAttribute("ssAt", 0) -- interrupted: the cooldown is spent, nothing lands
		return
	end
	if now < fireAt then
		return
	end
	model:SetAttribute("ssAt", 0)
	model:SetAttribute("ssFired", now)
	model:SetAttribute("ssPos", actor.root.Position)
	local def = Actor.behaviorAttack(actor, "StaticSlam")
	if Context.isServer and def then
		slam(actor, now, def, model:GetAttribute("ssCarry") == true)
	end
end

return table.freeze(StaticSlam)
