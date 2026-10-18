--!strict
-- Crow Scatter (behavior "CrowScatter", the Scarecrow; docs/design/LAUNCH_ROSTER_KIT_MATRIX.md
-- section 3.4, LAUNCH-LOCKED 2026-10-18): a flock that settles into a lingering patch. Area and
-- directional pressure through slowness and clutter. It hits nobody, pushes nobody and never draws
-- over anyone's camera.
--
--   press     the placement point is fixed at the press: DISTANCE studs from the Scarecrow's root
--             along its aim (camera aim, else facing; nothing after the press moves it), at the
--             root's height. Dash is locked during the WINDUP (Actor.bodyBusy reads `csAt`). A
--             stun, hit-stop or ragdoll during the windup CANCELS the cast (the cooldown is spent).
--   flight    at the windup's end the flock leaves; it settles DISTANCE / FLOCK_SPEED seconds
--             later (0.35 s), so the zone is telegraphed from the press and exists only after it.
--   zone      a circle of RADIUS studs (REACH_UP studs vertically) for DURATION seconds. Every
--             monster inside whose own attack is not Crow Scatter walks at x MOVE_MULT and Dashes
--             at x DASH_MULT; a loose pumpkin inside has its grab range cut to GRAB_RANGE for them
--             (Modifiers: walkSpeed, dashScale, grabRange; read on both sides from these
--             attributes). Slows never stack with other slows (the strongest wins).
--   carrier   `normal`: a carrying Scarecrow may place the zone to cover its own retreat.
--   social    no hit, no push, no score, no forced drop.
--
-- State is model attributes written only in the simulation step:
--   csAt     the windup end (fire time, 0 none)    csPos    the zone centre (Vector3, at the press)
--   csFired  the time the flock left               csStart  the zone exists from
--   csEnd    the zone's end
-- The presentation reads csPos/csAt/csFired/csStart/csEnd.

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local CrowScatter = {}

-- Seconds the flock flies before the zone exists.
function CrowScatter.flightTime(def: AttackDef): number
	return tune(def, "DISTANCE") / tune(def, "FLOCK_SPEED")
end

-- Pure: the zone centre for a Scarecrow at `origin` aiming along the flat unit `dir`.
function CrowScatter.placement(origin: Vector3, dir: Vector3, def: AttackDef): Vector3
	return origin + dir * tune(def, "DISTANCE")
end

function CrowScatter.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	local model = actor.model
	model:SetAttribute(
		"csPos",
		CrowScatter.placement(actor.root.Position, Actor.aimDirection(actor), def)
	)
	model:SetAttribute("csAt", now + tune(def, "WINDUP"))
	-- A new cast replaces the last zone (the cooldown is longer than a zone, so this is a guard).
	model:SetAttribute("csStart", 0)
	model:SetAttribute("csEnd", 0)
end

-- Releases the flock when the windup ends (both sides stamp the attributes, so the zone reads the
-- same on the server and the predicting client).
function CrowScatter.apply(actor: Actor, now: number)
	local model = actor.model
	local fireAt = num(model, "csAt")
	if fireAt == 0 then
		return
	end
	if not Actor.canAct(actor, now) then
		model:SetAttribute("csAt", 0) -- interrupted: the cooldown is spent, no flock
		return
	end
	if now < fireAt then
		return
	end
	model:SetAttribute("csAt", 0)
	local def = Actor.behaviorAttack(actor, "CrowScatter")
	if not def then
		return
	end
	local settle = now + CrowScatter.flightTime(def)
	model:SetAttribute("csFired", now)
	model:SetAttribute("csStart", settle)
	model:SetAttribute("csEnd", settle + tune(def, "DURATION"))
	Context.log(string.format("crow scatter by %d", actor.id))
end

return table.freeze(CrowScatter)
