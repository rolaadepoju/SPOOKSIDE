--!strict
-- Ability fires count toward quests and participation only when meaningful
-- (Gameplay/AbilityEngagement): carrying, near an enemy body or near a loose pumpkin.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local AbilityBodies = require(script.Parent.AbilityBodies)
local AbilityEngagement = require(ReplicatedStorage.Shared.Gameplay.AbilityEngagement)

return {
	["firing into empty air does not count"] = function()
		local lone = AbilityBodies.body("ghost", 1, Vector3.new(0, 0, 0))
		local far = AbilityBodies.body("witch", 2, Vector3.new(500, 0, 0))
		AbilityBodies.withWorld(
			{ lone, far },
			AbilityBodies.pumpkin(0, Vector3.new(0, 0, 400)),
			function()
				Expect.falsy(AbilityEngagement.meaningful(1))
			end
		)
	end,

	["near an enemy, near a loose pumpkin, or carrying counts (no hit needed)"] = function()
		local ghost = AbilityBodies.body("ghost", 1, Vector3.new(0, 0, 0))
		local near = AbilityBodies.body("witch", 2, Vector3.new(10, 0, 0))
		AbilityBodies.withWorld({ ghost, near }, nil, function()
			Expect.truthy(AbilityEngagement.meaningful(1), "an opponent close by")
		end)
		local solo = AbilityBodies.body("slime", 3, Vector3.new(0, 0, 0))
		AbilityBodies.withWorld({ solo }, AbilityBodies.pumpkin(0, Vector3.new(5, 0, 0)), function()
			Expect.truthy(AbilityEngagement.meaningful(3), "a loose pumpkin close by")
		end)
		AbilityBodies.withWorld(
			{ solo },
			AbilityBodies.pumpkin(3, Vector3.new(900, 0, 0)),
			function()
				Expect.truthy(AbilityEngagement.meaningful(3), "carrying")
			end
		)
	end,

	["a teammate close by is not engagement"] = function()
		local a = AbilityBodies.body("ghost", 1, Vector3.new(0, 0, 0))
		local mate = AbilityBodies.body("witch", 2, Vector3.new(6, 0, 0))
		a.model:SetAttribute("team", 1)
		mate.model:SetAttribute("team", 1)
		AbilityBodies.withWorld({ a, mate }, nil, function()
			Expect.falsy(AbilityEngagement.meaningful(1))
		end)
	end,
}
