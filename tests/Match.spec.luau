--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local MatchResult = require(Shared.Match.MatchResult)
local MatchTypes = require(Shared.Match.MatchTypes)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local RewardRules = require(Shared.Match.RewardRules)

local Fixtures = require(script.Parent.Fixtures)

local function entry(userId: number, score: number, possession: number?): MatchResult.Entry
	return Fixtures.entry(userId, { score = score, possession = possession or score })
end

return {
	["custom grants nothing at all"] = function()
		for _, reward in
			{
				"XP",
				"Coins",
				"Mastery",
				"BattlePassXP",
				"Challenges",
				"CareerStats",
				"RP",
				"Leaderboards",
			}
		do
			Expect.falsy(RewardRules.grants("Custom", reward :: any), reward)
		end
		Expect.falsy(RewardRules.isOfficial("Custom"))
	end,

	["RP is Ranked only; casual and ranked stats stay separate"] = function()
		Expect.truthy(RewardRules.grants("Ranked", "RP"))
		Expect.falsy(RewardRules.grants("Casual", "RP"))
		Expect.truthy(RewardRules.grants("Casual", "CasualStats"))
		Expect.falsy(RewardRules.grants("Casual", "RankedStats"))
		Expect.truthy(RewardRules.grants("Ranked", "RankedStats"))
		Expect.falsy(RewardRules.grants("Ranked", "CasualStats"))
		Expect.truthy(RewardRules.grants("Casual", "CareerStats"))
		Expect.truthy(RewardRules.grants("Ranked", "CareerStats"))
	end,

	["phases advance one step at a time, abort to Closed from anywhere"] = function()
		Expect.truthy(MatchTypes.canTransition("Waiting", "Loadout"))
		Expect.truthy(MatchTypes.canTransition("Countdown", "Live"))
		Expect.falsy(MatchTypes.canTransition("Waiting", "Live"))
		Expect.falsy(MatchTypes.canTransition("Live", "Countdown"))
		Expect.truthy(MatchTypes.canTransition("Live", "Closed"))
		Expect.truthy(MatchTypes.canTransition("Loadout", "Waiting"))
		Expect.falsy(MatchTypes.canTransition("Closed", "Closed"))
	end,

	["ranked never accepts random joiners; casual join-in-progress only when open"] = function()
		Expect.falsy(MatchTypes.acceptsJoiner("Ranked", "Waiting", "open", 3, 16))
		Expect.truthy(MatchTypes.acceptsJoiner("Casual", "Live", "open", 12, 16))
		Expect.falsy(MatchTypes.acceptsJoiner("Casual", "Live", "freshOnly", 12, 16))
		Expect.falsy(MatchTypes.acceptsJoiner("Casual", "Live", "open", 16, 16))
		Expect.falsy(MatchTypes.acceptsJoiner("Casual", "Podium", "open", 3, 16))
		Expect.truthy(MatchTypes.acceptsJoiner("Custom", "Loadout", "freshOnly", 1, 2))
	end,

	["placements are strict and deterministic, abandoners last"] = function()
		local quitter = entry(5, 99)
		quitter.finished = false
		local placed = MatchResult.place({
			entry(30, 10, 10),
			entry(20, 12),
			entry(10, 10, 11),
			quitter,
			entry(40, 10, 10),
		})
		local order = {}
		for _, e in placed do
			table.insert(order, e.userId)
			Expect.equal(e.placement, #order)
		end
		Expect.deepEqual(order, { 20, 10, 30, 40, 5 })
	end,

	["frozen results cannot be edited"] = function()
		local result = MatchResult.freeze(Fixtures.result("Casual", { entry(1, 5), entry(2, 9) }))
		Expect.equal(MatchResult.topThree(result)[1].userId, 2)
		Expect.errors(function()
			(result.entries[1] :: any).score = 1000
		end)
	end,

	["validation rejects inconsistent results"] = function()
		local bad = Fixtures.result("Casual", { entry(1, 5), entry(1, 9) })
		Expect.truthy(#MatchResult.validate(bad) > 0, "duplicate user")
		local flags = Fixtures.result("Casual", { entry(1, 5) });
		(flags.entries[1] :: any).participation = "passive"
		Expect.truthy(#MatchResult.validate(flags) > 0, "participation flags disagree")
		Expect.errors(function()
			MatchResult.freeze(bad)
		end)
	end,

	["every mode is designed for the 16-player ceiling"] = function()
		for _, mode in ModeCatalog.all() do
			Expect.equal(mode.maxPlayers, 16, mode.id)
		end
		local capture = ModeCatalog.get("capture_the_pumpkin") :: ModeCatalog.ModeDef
		Expect.equal(capture.teamCount * capture.teamSize, 16)
		Expect.truthy(ModeCatalog.isPlayable("keep_the_pumpkin"))
		Expect.falsy(ModeCatalog.isPlayable("pumpkin_hoard"))
		local keep = ModeCatalog.get("keep_the_pumpkin") :: ModeCatalog.ModeDef
		Expect.falsy(keep.rankedParties, "FFA Ranked is solo queue")
	end,
}
