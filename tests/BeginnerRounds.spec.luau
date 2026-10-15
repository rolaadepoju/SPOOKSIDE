--!strict
-- Beginner servers run round after round (review P0-4): after a round closed and settled, a new
-- round starts with a new match id; each round settles once, a replay of an old round pays nothing,
-- and a player who reached Level 5 is never moved mid-round and is sent to the Hub in the gap.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local MatchCycle = require(Shared.Match.MatchCycle)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local PlayerRouting = require(Shared.Routing.PlayerRouting)

local LEARNER = { level = 2, graduated = false }

-- Runs one lifecycle from Waiting to Closed with one ready player. Returns (state, closedAt).
local function playRound(start: number): (MatchLifecycle.State, number)
	local state = MatchLifecycle.new("Casual", start, nil)
	local facts: MatchLifecycle.Facts =
		{ players = 1, minPlayers = 1, allLoaded = true, scoreTargetReached = false }
	local now = start
	for _ = 1, 400 do
		MatchLifecycle.advance(state, now, facts)
		if state.phase == "Closed" then
			break
		end
		now += 1
	end
	Expect.equal(state.phase, "Closed")
	return state, state.closedAt :: number
end

local function beginnerResult(matchId: string, entries: { MatchResult.Entry }): MatchResult.Result
	return MatchResult.freeze(
		Fixtures.result("Casual", entries, { matchId = matchId, beginner = true })
	)
end

return {
	["the restart decision: only after Closed, settled, the gap, and never on a Match server"] = function()
		local gap = MatchCycle.NEXT_ROUND_SECONDS
		Expect.truthy(MatchCycle.shouldRestart("Closed", 100, 100 + gap, false, true))
		Expect.falsy(MatchCycle.shouldRestart("Closed", 100, 100 + gap - 1, false, true), "the gap")
		Expect.falsy(
			MatchCycle.shouldRestart("Closed", 100, 100 + gap, false, false),
			"not settled yet"
		)
		Expect.falsy(
			MatchCycle.shouldRestart("Closed", 100, 100 + gap, true, true),
			"a platform Match server"
		)
		Expect.falsy(MatchCycle.shouldRestart("Rewards", 100, 999, false, true))
		Expect.falsy(MatchCycle.shouldRestart("Closed", nil, 999, false, true))
	end,

	["two consecutive rounds: each settles once under its own id; an old round never pays again"] = function()
		local _, firstClosed = playRound(0)
		Expect.truthy(
			MatchCycle.shouldRestart(
				"Closed",
				firstClosed,
				firstClosed + MatchCycle.NEXT_ROUND_SECONDS,
				false,
				true
			)
		)
		local _, secondClosed = playRound(firstClosed + MatchCycle.NEXT_ROUND_SECONDS)
		Expect.truthy(secondClosed > firstClosed)

		local profile = ProfileSchema.default()
		profile.Progression.Level = 2
		local first = beginnerResult("m-beginner-round-1", { Fixtures.entry(1, { score = 20 }) })
		local second = beginnerResult("m-beginner-round-2", { Fixtures.entry(1, { score = 10 }) })
		local a = MatchSettlement.settle(profile, first, 1, LEARNER, nil, 1000)
		Expect.falsy(a.alreadySettled)
		local afterFirst = profile.Progression.LifetimeXP
		Expect.truthy(afterFirst > 0, "round 1 paid")
		local replay = MatchSettlement.settle(profile, first, 1, LEARNER, nil, 1001)
		Expect.truthy(replay.alreadySettled, "round 1 again pays nothing")
		Expect.equal(profile.Progression.LifetimeXP, afterFirst)
		Expect.equal(profile.Beginner.MatchesPlayed, 1, "a replay never counts twice")
		local b = MatchSettlement.settle(profile, second, 1, LEARNER, nil, 1100)
		Expect.falsy(b.alreadySettled, "round 2 has its own id")
		Expect.truthy(profile.Progression.LifetimeXP > afterFirst, "round 2 paid")
		Expect.equal(profile.Beginner.MatchesPlayed, 2, "each finished Beginner round counts once")
		local left = beginnerResult("m-beginner-round-3", {
			Fixtures.entry(1, { finished = false, participation = "absent", participated = false }),
		})
		MatchSettlement.settle(profile, left, 1, LEARNER, nil, 1200)
		Expect.equal(profile.Beginner.MatchesPlayed, 2, "a round the player left does not count")
		local casual = MatchResult.freeze(
			Fixtures.result(
				"Casual",
				{ Fixtures.entry(1, { score = 10 }) },
				{ matchId = "m-casual-after-beginner" }
			)
		)
		MatchSettlement.settle(profile, casual, 1, LEARNER, nil, 1300)
		Expect.equal(profile.Beginner.MatchesPlayed, 2, "a Casual match is not a Beginner match")
	end,

	["a Level 5 crossing waits for the round to close, then the gap sends the graduate to the Hub"] = function()
		local profile = Fixtures.onboarded(ProfileSchema.default())
		profile.Progression.Level = 4
		profile.Progression.XP = Progression.xpToNext(4) - 1
		profile.Progression.LifetimeXP = Progression.totalXpFor(4) + profile.Progression.XP
		local summary = MatchSettlement.settle(
			profile,
			beginnerResult("m-beginner-grad", { Fixtures.entry(1, { score = 25 }) }),
			1,
			{ level = 4, graduated = false },
			nil,
			2000
		)
		Expect.truthy(
			summary.levels and summary.levels.reachedGraduation,
			"the match pushed Level 5"
		)
		local facts = PlayerRouting.factsFromProfile(profile, false)
		Expect.equal(
			PlayerRouting.duringBeginnerMatch(facts, "Rewards").destination,
			"Stay",
			"never mid-round"
		)
		local closed = PlayerRouting.duringBeginnerMatch(facts, "Closed")
		Expect.equal(closed.destination, "Hub")
		Expect.truthy(closed.runGraduation)
		-- The Beginner runtime ticks every 2 s; the gap before the next round is far longer.
		Expect.truthy(MatchCycle.NEXT_ROUND_SECONDS >= 10)
		Expect.falsy(profile.Beginner.Graduated, "graduation completes on the Hub, once")
	end,
}
