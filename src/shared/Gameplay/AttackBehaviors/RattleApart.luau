--!strict
-- Rattle Apart (behavior "RattleApart"): a voluntary collapse over the proven ragdoll. Light hits
-- are ignored while collapsed; a heavy hit breaks the collapse. When it reassembles, a light
-- shove hits every monster within RADIUS. Using it while carrying drops the pumpkin (the
-- attack's `dropsPumpkin` carrier rule, applied by Attacks.activate).

local Gameplay = script.Parent.Parent
local AttackCatalog = require(Gameplay.Parent.Catalog.AttackCatalog)
local Actor = require(Gameplay.Actor)
local Context = require(Gameplay.Context)
local Knockback = require(Gameplay.Knockback)
local Ragdoll = require(Gameplay.Ragdoll)
local Types = require(Gameplay.Types)

type Actor = Types.Actor
type AttackDef = AttackCatalog.AttackDef

local tune = Actor.tune

local RattleApart = {}

-- Pure shove-area rule for one target offset.
function RattleApart.inShove(offset: Vector3, radius: number): boolean
	return math.abs(offset.Y) < 6 and Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius
end

function RattleApart.activate(actor: Actor, now: number, def: AttackDef, _carrying: boolean)
	actor.model:SetAttribute("collEnd", now + tune(def, "DURATION"))
	Ragdoll.start(actor, now, tune(def, "DURATION"))
end

-- Server: the collapse ended in a reassembly (Ragdoll.stop → Context.hooks.reassembled).
function RattleApart.reassembled(skeleton: Actor, now: number)
	local def = Actor.behaviorAttack(skeleton, "RattleApart")
	if not def then
		return
	end
	local radius = tune(def, "RADIUS")
	local origin = skeleton.root.Position
	for _, other in Context.actors do
		if other == skeleton or not Knockback.hittable(other, false) then
			continue
		end
		local offset = other.root.Position - origin
		if RattleApart.inShove(offset, radius) then
			Knockback.knock(
				other,
				offset,
				false,
				now,
				"rattle " .. skeleton.id,
				Actor.monsterOf(skeleton),
				skeleton.id
			)
		end
	end
	Context.log(string.format("skeleton %d reassembled", skeleton.id))
end

return table.freeze(RattleApart)
