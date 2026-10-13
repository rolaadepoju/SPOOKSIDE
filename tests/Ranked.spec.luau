--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local RankedMath = require(ReplicatedStorage.Shared.Ranked.RankedMath)

local function net(placement: number, tier: string): number
	return RankedMath.compute({
		placement = placement,
		lobbySize = 16,
		tier = tier,
		performance = 0,
		lobbyAdjustment = 0,
		participated = true,
		abandoned = false,
	}).total
end

return {
	["HARD RULE: at every tier a win is strong and the top three clearly gain"] = function()
		for _, tier in RankedMath.CONFIG.TIERS do
			local first, second, third = net(1, tier.name), net(2, tier.name), net(3, tier.name)
			Expect.truthy(first >= 30, tier.name .. " 1st net " .. first)
			Expect.truthy(second > third and third > 0, tier.name .. " 2nd/3rd")
			Expect.truthy(net(16, tier.name) < 0, tier.name .. " last place must lose RP")
		end
	end,

	["high ranks: 4th-6th may gain, mid-pack is dangerous, bottom is painful"] = function()
		Expect.truthy(net(6, "Nightmare") > 0)
		Expect.truthy(net(8, "Nightmare") < 0)
		Expect.truthy(net(16, "Nightmare") <= -50)
	end,

	["placement stays the strongest component"] = function()
		local cap = RankedMath.CONFIG.PERFORMANCE_CAP + RankedMath.CONFIG.LOBBY_CAP
		local swing = RankedMath.placementPoints(1, 16) - RankedMath.placementPoints(16, 16)
		Expect.truthy(swing > 2 * cap, "placement swing must dominate capped extras")
	end,

	["same placement, different performance, different RP (capped)"] = function()
		local base = {
			placement = 4,
			lobbySize = 16,
			tier = "Gold",
			performance = 6,
			lobbyAdjustment = 0,
			participated = true,
			abandoned = false,
		}
		local a = RankedMath.compute(base).total
		base.performance = 999
		local b = RankedMath.compute(base)
		Expect.truthy(b.total > a)
		Expect.equal(b.performance, RankedMath.CONFIG.PERFORMANCE_CAP)
	end,

	["no participation means no positive RP, the fare still applies"] = function()
		local breakdown = RankedMath.compute({
			placement = 1,
			lobbySize = 16,
			tier = "Diamond",
			performance = 0,
			lobbyAdjustment = 0,
			participated = false,
			abandoned = false,
		})
		Expect.equal(breakdown.total, 0)
		local low = RankedMath.compute({
			placement = 14,
			lobbySize = 16,
			tier = "Diamond",
			performance = 0,
			lobbyAdjustment = 0,
			participated = false,
			abandoned = false,
		})
		Expect.equal(low.total, -18 - 16)
	end,

	["abandoning takes the worst placement plus a penalty"] = function()
		local breakdown = RankedMath.compute({
			placement = 1,
			lobbySize = 12,
			tier = "Silver",
			performance = 15,
			lobbyAdjustment = 10,
			participated = true,
			abandoned = true,
		})
		Expect.equal(breakdown.total, -30 - 4 - RankedMath.CONFIG.ABANDON_PENALTY)
	end,

	["small lobbies map onto the 16-slot curve by relative position"] = function()
		Expect.equal(RankedMath.placementPoints(1, 8), 70)
		Expect.equal(RankedMath.placementPoints(8, 8), -30)
		Expect.truthy(RankedMath.placementPoints(4, 8) > RankedMath.placementPoints(5, 8))
	end,

	["rank names follow the ladder"] = function()
		Expect.equal(RankedMath.rankFor(0), "Bronze III")
		Expect.equal(RankedMath.rankFor(250), "Bronze I")
		Expect.equal(RankedMath.rankFor(300), "Silver III")
		Expect.equal(RankedMath.rankFor(1499), "Diamond I")
		Expect.equal(RankedMath.rankFor(1700), "Master")
		Expect.equal(RankedMath.rankFor(5000), "Nightmare")
	end,
}
