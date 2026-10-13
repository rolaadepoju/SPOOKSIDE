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

local Contribution = require(ReplicatedStorage.Shared.Ranked.Contribution)
local Fixtures = require(script.Parent.Fixtures)

-- A 16-player lobby of average contributors, with entry #1 replaced by `custom`.
local function lobbyWith(custom: { [string]: any }): { any }
	local lobby = {}
	for userId = 1, 16 do
		local stats = if userId == 1
			then custom
			else { score = 10, possession = 10, steals = 1, forcedDrops = 1, recoveries = 1 }
		table.insert(lobby, Fixtures.entry(userId, stats))
	end
	return lobby
end

local function rp(
	placement: number,
	tier: string,
	contribution: Contribution.Breakdown,
	lobby: number?
)
	return RankedMath.compute({
		placement = placement,
		lobbySize = 16,
		tier = tier,
		performance = contribution.objective + contribution.impact,
		lobbyAdjustment = lobby or 0,
		participated = true,
		abandoned = false,
	}).total
end

local STRONG = {
	score = 30,
	possession = 30,
	steals = 4,
	forcedDrops = 4,
	recoveries = 2,
	modeStats = { impacts = 3 },
}
local WEAK = { score = 2, possession = 2, steals = 0, forcedDrops = 0, recoveries = 0 }

return {
	["A: 3rd place with strong contribution clearly gains"] = function()
		local lobby = lobbyWith(STRONG)
		local c = Contribution.compute(lobby[1], lobby)
		Expect.truthy(c.objective > 0 and c.impact > 0)
		Expect.truthy(rp(3, "Gold", c) >= net(3, "Gold") + 8, "strong 3rd " .. rp(3, "Gold", c))
	end,

	["B: 3rd place with weak contribution still gains, but less"] = function()
		local lobby = lobbyWith(WEAK)
		local weak = Contribution.compute(lobby[1], lobby)
		local strongLobby = lobbyWith(STRONG)
		local strong = Contribution.compute(strongLobby[1], strongLobby)
		Expect.truthy(rp(3, "Gold", weak) > 0, "placement still respected")
		Expect.truthy(rp(3, "Gold", weak) < rp(3, "Gold", strong))
		Expect.truthy(rp(3, "Gold", weak) > rp(4, "Gold", strong) - 20, "placement stays dominant")
	end,

	["C: a Nightmare win stays strongly positive even with average contribution"] = function()
		local lobby =
			lobbyWith({ score = 10, possession = 10, steals = 1, forcedDrops = 1, recoveries = 1 })
		local c = Contribution.compute(lobby[1], lobby)
		Expect.equal(c.objective, 0)
		Expect.truthy(rp(1, "Nightmare", c) >= 40)
	end,

	["D: bottom placement loses even with a great contribution"] = function()
		local lobby = lobbyWith(STRONG)
		local c = Contribution.compute(lobby[1], lobby)
		Expect.truthy(rp(16, "Silver", c) < 0)
		Expect.truthy(rp(16, "Nightmare", c) < -30)
	end,

	["E: AFK and passive players cannot farm positive RP"] = function()
		local lobby = lobbyWith({ score = 0, possession = 0 })
		local c = Contribution.compute(lobby[1], lobby)
		Expect.truthy(c.objective < 0, "doing nothing is below average")
		local passiveWin = RankedMath.compute({
			placement = 1,
			lobbySize = 16,
			tier = "Bronze",
			performance = c.objective + c.impact,
			lobbyAdjustment = 10,
			participated = false,
			abandoned = false,
		})
		Expect.truthy(passiveWin.total <= 0)
	end,

	["F: the same placement in a stronger lobby earns a little more"] = function()
		local weaker, stronger = {}, {}
		for _ = 1, 15 do
			table.insert(weaker, 900)
			table.insert(stronger, 1300)
		end
		local inWeak = Contribution.lobbyAdjustment(1100, weaker, 4)
		local inStrong = Contribution.lobbyAdjustment(1100, stronger, 4)
		Expect.truthy(inStrong > inWeak, string.format("%d vs %d", inStrong, inWeak))
		Expect.truthy(math.abs(inStrong) <= Contribution.CONFIG.LOBBY_CAP)
		Expect.truthy(
			Contribution.mmrDelta(1100, stronger, 4) > Contribution.mmrDelta(1100, weaker, 4)
		)
	end,

	["raw attack spam and pickups do not raise contribution"] = function()
		local lobby = lobbyWith({
			score = 10,
			possession = 10,
			steals = 1,
			forcedDrops = 1,
			recoveries = 1,
			grabs = 200,
		})
		local c = Contribution.compute(lobby[1], lobby)
		Expect.equal(c.objective, 0, "grabs are not an input")
	end,

	["contribution is capped"] = function()
		local lobby = lobbyWith({
			score = 1e6,
			possession = 1e6,
			steals = 1e6,
			forcedDrops = 1e6,
			recoveries = 1e6,
			modeStats = { impacts = 1e6 },
		})
		local c = Contribution.compute(lobby[1], lobby)
		Expect.truthy(c.objective <= Contribution.CONFIG.OBJECTIVE_CAP)
		Expect.truthy(c.impact <= Contribution.CONFIG.IMPACT_CAP)
	end,

	["rank helpers order the ladder"] = function()
		Expect.equal(RankedMath.tierOf("Gold II"), "Gold")
		Expect.equal(RankedMath.tierOf("Spookside Legend"), "Spookside Legend")
		Expect.truthy(RankedMath.rankOrder("Silver III") > RankedMath.rankOrder("Bronze I"))
		Expect.truthy(RankedMath.rankOrder("Gold I") > RankedMath.rankOrder("Gold III"))
		Expect.truthy(RankedMath.rankOrder("Master") > RankedMath.rankOrder("Diamond I"))
	end,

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
