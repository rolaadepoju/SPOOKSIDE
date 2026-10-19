--!strict
-- Whether a Monster Attack fire was MEANINGFUL engagement (owner launch directive 2026-10-19: the
-- "use your ability" quests and participation must not be satisfied by firing into empty air).
-- Server-only, read when an attack really fires (Gameplay/Attacks.activate -> hooks.abilityUsed).
--
-- A fire counts when the user is in the play: carrying a pumpkin, OR within ENGAGE_RADIUS of an
-- enemy body (any other body in free-for-all) OR of a loose pumpkin. It never requires a hit, so
-- movement and support kits (Phase Glide, Bat Burst, Sludge Slide, Crow Scatter) count the same as
-- offensive ones when used where the game is happening.

local Context = require(script.Parent.Context)
local Objective = require(script.Parent.Objective)

local AbilityEngagement = {}

AbilityEngagement.ENGAGE_RADIUS = 28 -- studs (TUNABLE)

function AbilityEngagement.meaningful(actorId: number): boolean
	local actor = Context.actors[actorId]
	if not actor then
		return false
	end
	if Objective.isCarrying(actorId) then
		return true
	end
	local origin = actor.root.Position
	local radius = AbilityEngagement.ENGAGE_RADIUS
	for id, other in Context.actors do
		if id ~= actorId and not Context.friendly(actorId, id) then
			if (other.root.Position - origin).Magnitude <= radius then
				return true
			end
		end
	end
	for _, obj in Objective.all() do
		if Objective.holderOf(obj) == 0 and (obj.part.Position - origin).Magnitude <= radius then
			return true
		end
	end
	return false
end

return table.freeze(AbilityEngagement)
