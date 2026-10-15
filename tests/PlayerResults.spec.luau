--!strict
-- Each player's own post-match summary (review P0-5): built from the frozen result and THEIR
-- settlement outcome only, honest for relayed, pending and failed settlements, and pure, so
-- reading or re-publishing it never settles anything twice.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local MatchResult = require(ReplicatedStorage.Shared.Match.MatchResult)
local ResultsViews = require(ReplicatedStorage.Shared.UX.ResultsViews)
local SliceViews = require(ReplicatedStorage.Shared.UX.SliceViews)

local function result(): MatchResult.Result
	return MatchResult.freeze(Fixtures.result("Casual", {
		Fixtures.entry(1, { score = 30 }),
		Fixtures.entry(2, { score = 12 }),
		Fixtures.entry(3, { score = 4 }),
	}, { matchId = "m-results-01" }))
end

local function summary(): any
	return {
		grants = {
			official = true,
			xp = true,
			coins = true,
			mastery = true,
			battlePassXp = false,
			reasons = {},
		},
		alreadySettled = false,
		rewards = { xp = 132, coins = 47, masteryXp = 132, passXp = 0 },
		statsWritten = {},
		levels = { from = 4, to = 5, reachedGraduation = true },
		account = { level = 5, xp = 12 },
		-- Settlement's Mastery result: the line shows what was actually added to the monster.
		mastery = {
			monster = "werewolf",
			from = 1,
			to = 2,
			xpBefore = 400,
			xpAfter = 532,
			candlesBefore = 0,
			candlesAfter = 1,
		},
	}
end

return {
	["a saved settlement: my placement, my score, my lines, the Level 5 crossing"] = function()
		local frozen = result()
		local mine = summary()
		local view = ResultsViews.forPlayer(frozen, 2, "local", mine)
		Expect.equal(view.matchId, "m-results-01")
		Expect.equal(view.state, "saved")
		Expect.equal(view.placement, 2)
		Expect.equal(view.score, 12)
		Expect.equal(view.players, 3)
		Expect.equal(view.levelTo, 5)
		Expect.truthy(view.graduationReached)
		Expect.deepEqual(
			SliceViews.rewardLines(view :: any),
			{ "Level 5! Spookside is open.", "+132 XP", "+47 Coins", "+132 Mastery XP" }
		)
		Expect.equal(SliceViews.placementLine(view :: any), "2nd of 3 · 12.0")
		-- Pure: building it again changes nothing and gives the same view.
		Expect.deepEqual(ResultsViews.forPlayer(frozen, 2, "local", mine), view)
		Expect.deepEqual(mine.rewards, { xp = 132, coins = 47, masteryXp = 132, passXp = 0 })
	end,

	["relayed, pending and failed settlements are honest; nothing is invented"] = function()
		local frozen = result()
		local relayed = ResultsViews.forPlayer(frozen, 1, "relayed", nil)
		Expect.equal(relayed.state, "relayed")
		Expect.deepEqual(relayed.lines, {}, "the amounts were settled elsewhere")
		Expect.deepEqual(
			SliceViews.rewardLines(relayed :: any),
			{ "Your rewards were added to your profile." }
		)
		Expect.deepEqual(
			SliceViews.rewardLines(ResultsViews.forPlayer(frozen, 1, "pending", nil) :: any),
			{ "Saving your rewards…" }
		)
		Expect.deepEqual(
			SliceViews.rewardLines(ResultsViews.forPlayer(frozen, 1, "failed", nil) :: any),
			{ "We couldn't save this match's rewards." }
		)
	end,

	["a player not in the result gets nothing of anyone else's"] = function()
		local view = ResultsViews.forPlayer(result(), 99, "local", summary())
		Expect.equal(view.state, "notInMatch")
		Expect.equal(view.placement, nil)
		Expect.equal(view.score, nil)
		Expect.deepEqual(view.lines, {})
		Expect.equal(SliceViews.placementLine(view :: any), nil)
	end,
}
