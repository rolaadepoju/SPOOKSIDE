--!strict
-- Phase Glide (behavior "PhaseGlide"): a short glide in the move (or aim) direction. While
-- phased, light hits are ignored (Knockback.decideTier) and a carried pumpkin's fuse heats
-- HEAT_MULT times faster (Keep the Pumpkin rules read `heatRate`).

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local num = Actor.num
local tune = Actor.tune

local PhaseGlide = {}

function PhaseGlide.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	local model = actor.model
	model:SetAttribute("phEnd", now + tune(def, "DURATION"))
	model:SetAttribute(
		"phDir",
		Actor.flatUnit(actor.humanoid.MoveDirection, Actor.aimDirection(actor))
	)
end

function PhaseGlide.apply(actor: Actor, now: number)
	local model = actor.model
	if now >= num(model, "phEnd") then
		return
	end
	local def = Actor.behaviorAttack(actor, "PhaseGlide")
	if not def then
		return
	end
	local direction = model:GetAttribute("phDir")
	local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
	local current = actor.root.AssemblyLinearVelocity
	local speed = tune(def, "SPEED")
	actor.root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, current.Y, dir.Z * speed)
end

-- Fuse heat multiplier for a carrier right now (1 when not phased).
function PhaseGlide.heatRate(actor: Actor, now: number): number
	if not Actor.isPhased(actor, now) then
		return 1
	end
	local def = Actor.behaviorAttack(actor, "PhaseGlide")
	return if def then tune(def, "HEAT_MULT") else 1
end

return table.freeze(PhaseGlide)
