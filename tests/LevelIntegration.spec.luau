--!strict
-- Account level across its sources: match settlement and XP claims both level the account at
-- once, graduation (Level 5) is only ever "pending" until the Hub runs the sequence and never
-- moves anyone mid-match, and the account_level board is written when the level moves and only
-- then.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local Shared = ReplicatedStorage.Shared
local Eligibility = require(Shared.Match.Eligibility)
local LeaderboardPolicy = require(Shared.Leaderboards.LeaderboardPolicy)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local Progression = require(Shared.Profile.Progression)
local BeginnerRuntime = require(Platform.BeginnerRuntime)
local PostMatch = require(Platform.PostMatch)

local LEVEL_KEY = "lb:account_level:allTime:all"

-- Counts writes per board key on a fake platform's leaderboard port.
local function countWrites(platform: any): { [string]: number }
	local counts: { [string]: number } = {}
	local boards = platform.ctx.leaderboards
	local write = boards.write
	boards.write = function(key: string, ...)
		counts[key] = (counts[key] or 0) + 1
		return write(key, ...)
	end
	return counts
end

-- Puts the profile at `level` with `missing` XP to go to the next one.
local function at(profile: any, level: number, missing: number)
	profile.Progression.Level = level
	profile.Progression.XP = Progression.xpToNext(level) - missing
end

local function casual(userId: number, matchId: string): MatchResult.Result
	return MatchResult.freeze(Fixtures.result("Casual", {
		Fixtures.entry(userId, { score = 80, grabs = 3, possession = 40 }),
		Fixtures.entry(userId + 1, { score = 10, grabs = 1, possession = 5 }),
	}, { matchId = matchId }))
end

local function settleAndPost(hub: any, profile: any, result: MatchResult.Result, userId: number)
	local summary = MatchSettlement.settle(profile, result, userId, {
		level = profile.Progression.Level,
		graduated = profile.Beginner.Graduated,
	}, nil, hub.ctx.clock.now(), nil)
	PostMatch.apply(hub.server, result, userId, summary.grants, summary)
	return summary
end

return {
	["account_level is written when a match moves the level, and skipped when it does not"] = function()
		local hub = Fakes.platform()
		local counts = countWrites(hub)
		local profile = hub.join(1, function(p)
			p.Beginner.Graduated = true
			at(p, 7, 5) -- any match XP levels up
		end)
		local first = settleAndPost(hub, profile, casual(1, "m-level-0001"), 1)
		Expect.truthy(first.levels and first.levels.to > first.levels.from)
		Expect.equal(counts[LEVEL_KEY], 1)
		Expect.equal(hub.ctx.leaderboards.boards[LEVEL_KEY][1], profile.Progression.Level)
		-- Next match: far from the next level. Other boards still move; the level board does not.
		profile.Progression.XP = 0
		local wins = counts["lb:career_wins:allTime:all"] or 0
		local second = settleAndPost(hub, profile, casual(1, "m-level-0002"), 1)
		Expect.truthy(second.levels and second.levels.to == second.levels.from)
		Expect.equal(counts[LEVEL_KEY], 1, "no write for an unchanged level")
		Expect.equal(counts["lb:career_wins:allTime:all"], wins + 1, "other boards unaffected")
	end,

	["the level board policy: skipped only when the level provably did not change"] = function()
		-- contested: two active finishers (an uncontested round is practice and writes no board)
		local profile = Fixtures.result("Casual", { Fixtures.entry(1), Fixtures.entry(2) })
		local result = MatchResult.freeze(profile)
		local grants = Eligibility.evaluate(result, result.entries[1], {
			level = 9,
			graduated = true,
		})
		local playerProfile = require(Shared.Profile.ProfileSchema).default()
		local function hasLevel(options: any): boolean
			for _, write in
				LeaderboardPolicy.contributions(result, 1, grants, playerProfile, 0, options)
			do
				if write.boardId == "account_level" then
					return true
				end
			end
			return false
		end
		Expect.truthy(hasLevel(nil), "unknown (e.g. a replayed settlement): write")
		Expect.truthy(hasLevel({ levelChanged = true }))
		Expect.falsy(hasLevel({ levelChanged = false }))
		Expect.equal(#LeaderboardPolicy.levelWrites(playerProfile, 0), 1)
	end,

	["claim XP levels the account at once: graduation pending, level board, level_up — never mid-match"] = function()
		local beginner = Fakes.platform({
			role = "Beginner",
			flags = { dailyRewards = true },
			clock = Fakes.clock(10 * 86400), -- day 10: the daily is claimable
		})
		local counts = countWrites(beginner)
		local profile = beginner.join(5, function(p)
			at(p, 4, 50)
			p.DailyRewards.Streak = 2 -- the next daily pays XP (Economy/MetaRewardConfig)
		end)
		beginner.server.localPhase = "Live"
		local claim = beginner.request(5, "reward.daily", {})
		Expect.truthy(claim.ok)
		Expect.equal(profile.Progression.Level, 5, "levelled by the claim, not the next match")
		Expect.falsy(profile.Beginner.Graduated, "graduation is only pending")
		Expect.equal(
			PlayerRouting.graduationStatus(PlayerRouting.factsFromProfile(profile, false)),
			"pending"
		)
		Expect.equal(beginner.ctx.analytics.count("level_up"), 1)
		Expect.equal(counts[LEVEL_KEY], 1)
		Expect.equal(beginner.ctx.leaderboards.boards[LEVEL_KEY][5], 5)
		-- The running Beginner match keeps them until it has closed; then the Hub graduates them.
		for _, phase in { "Live", "Ending", "Scoreboard", "Rewards" } do
			beginner.server.localPhase = phase
			Expect.deepEqual(BeginnerRuntime.tick(beginner.server), {}, phase)
		end
		beginner.server.localPhase = "Closed"
		Expect.deepEqual(BeginnerRuntime.tick(beginner.server), { 5 })
		Expect.equal(beginner.ctx.teleport.calls[1].target.placeId, 102)
		-- A coins-only claim never touches levels or the board.
		beginner.ctx.clock.advance(86400) -- the next day pays Coins only
		Expect.truthy(beginner.request(5, "reward.daily", {}).ok)
		Expect.equal(counts[LEVEL_KEY], 1)
		Expect.equal(beginner.ctx.analytics.count("level_up"), 1)

		local hub = Fakes.platform()
		hub.join(5, function(p)
			p.Progression.Level = profile.Progression.Level
		end)
		Expect.truthy(hub.request(5, "graduation.complete", {}).ok)
		Expect.equal(hub.request(5, "graduation.complete", {}).code, "GRADUATION_NOT_PENDING")
	end,

	["reaching Level 5 in a Beginner match still pays that match and stays pending until Closed"] = function()
		local profile = Fixtures.onboarded(require(Shared.Profile.ProfileSchema).default())
		at(profile, 4, 10)
		local result = MatchResult.freeze(Fixtures.result("Casual", {
			Fixtures.entry(9, { score = 60, grabs = 2, possession = 30 }),
			Fixtures.entry(10),
		}, { beginner = true, matchId = "m-beginner-0001" }))
		local summary = MatchSettlement.settle(profile, result, 9, {
			level = 4,
			graduated = false,
		}, nil, 0, nil)
		Expect.truthy(summary.grants.xp, "the Beginner match pays")
		Expect.truthy(summary.levels and summary.levels.reachedGraduation)
		Expect.falsy(profile.Beginner.Graduated)
		local facts = PlayerRouting.factsFromProfile(profile, false)
		Expect.equal(PlayerRouting.duringBeginnerMatch(facts, "Rewards").destination, "Stay")
		local closed = PlayerRouting.duringBeginnerMatch(facts, "Closed")
		Expect.equal(closed.destination, "Hub")
		Expect.truthy(closed.runGraduation)
		Expect.truthy(PlayerRouting.completeGraduation(profile, 1))
		Expect.falsy(PlayerRouting.completeGraduation(profile, 2), "once")
	end,
}
