--!strict
-- Account level (Progression, Economy/AccountProgression, Economy/RetentionRewardConfig): where
-- the XP comes from, the two anti-farm gates (AFK earns nothing, a Custom feeds nothing), the
-- shape of the curve and what the level milestones may pay. Separate from Monster Mastery (per
-- monster) and from the Ranked rating (placement only).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local AccountProgression = require(Shared.Economy.AccountProgression)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewards = require(Shared.Match.MatchRewards)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local Milestones = require(Shared.Meta.Milestones)
local Participation = require(Shared.Match.Participation)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)
local PostMatch = require(Platform.PostMatch)

local PLAYER = { level = 12, graduated = true }
local DAY = 86400
local T = 20402 * DAY + 600 -- a UTC Monday, inside the First Night window

-- An 8-player match; user 1 is the focal player and places `place`.
local function lobby(
	matchType: string,
	id: string,
	place: number,
	focal: { [string]: any }?
): MatchResult.Result
	local entries = {}
	for userId = 1, 8 do
		local rank = if userId == 1 then place elseif userId <= place then userId - 1 else userId
		local overrides: { [string]: any } = {
			score = 100 - rank,
			possession = 20,
			grabs = 3,
			steals = 1,
			chargedThrows = 1,
		}
		if userId == 1 then
			for key, value in focal or {} do
				overrides[key] = value
			end
		end
		table.insert(entries, Fixtures.entry(userId, overrides))
	end
	return MatchResult.freeze(
		Fixtures.result(matchType, entries, { matchId = id, startedAt = T - 240, endedAt = T })
	)
end

local function isEmpty(map: { [string]: any }): boolean
	return next(map) == nil
end

-- Everything an account can bank from one settled match, for the Custom and AFK cases.
local function assertNothingBanked(profile: ProfileSchema.Profile, label: string)
	Expect.equal(profile.Progression.LifetimeXP, 0, label .. ": no account XP")
	Expect.equal(profile.Progression.XP, 0, label)
	Expect.equal(profile.Progression.Level, 1, label)
	Expect.equal(profile.Wallet.Coins, 0, label .. ": no Coins")
	Expect.truthy(isEmpty(profile.MonsterMastery), label .. ": no Mastery")
	Expect.equal(profile.FirstOfDay.Keep, "", label .. ": no first Keep of the day")
	Expect.equal(profile.FirstOfDay.Top, "", label)
	Expect.truthy(isEmpty(profile.Challenges.Daily.Progress), label .. ": no daily progress")
	Expect.truthy(isEmpty(profile.Challenges.Weekly.Progress), label .. ": no weekly progress")
end

return {
	-- Where XP comes from -------------------------------------------------------------------------
	["account XP is the match formula: completion, engagement, placement and the objective"] = function()
		local profile = ProfileSchema.default()
		local result = lobby("Casual", "m-acct-0001", 2)
		local entry = MatchResult.entryFor(result, 1) :: MatchResult.Entry
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, T)
		local breakdown = MatchRewards.compute(result, entry)
		Expect.equal(breakdown.xp, breakdown.baseXp + breakdown.placementXp + breakdown.objectiveXp)
		Expect.truthy(breakdown.baseXp > 0 and breakdown.placementXp > 0)
		Expect.equal(summary.account ~= nil, true)
		local expected = breakdown.xp
		Expect.equal(profile.Progression.LifetimeXP, expected, "the match paid exactly the formula")
		for key, entitlement in profile.Entitlements do
			Expect.equal(entitlement.Source, "match", key .. " is a match grant")
		end
		-- Settling the same match again pays nothing more.
		MatchSettlement.settle(profile, result, 1, PLAYER, nil, T + 5)
		Expect.equal(profile.Progression.LifetimeXP, expected)
	end,

	-- AFK -----------------------------------------------------------------------------------------
	["the participation gate: being present is not playing"] = function()
		local seconds = 240
		local still = {
			playedSeconds = seconds,
			grabs = 0,
			possession = 0,
			steals = 0,
			forcedDrops = 0,
			throws = 0,
			impacts = 0,
		}
		Expect.equal(Participation.evaluate(still, seconds), "passive", "stood there all match")
		Expect.equal(
			Participation.evaluate(table.clone(still) :: any, seconds),
			"passive",
			"no action, no possession"
		)
		local late = table.clone(still)
		late.playedSeconds = Participation.thresholdSeconds(seconds) - 1
		late.grabs = 5
		Expect.equal(Participation.evaluate(late, seconds), "absent", "too little of the match")
		local played = table.clone(still)
		played.grabs = 1
		Expect.equal(Participation.evaluate(played, seconds), "active", "one real action counts")
		local held = table.clone(still)
		held.possession = 4
		Expect.equal(Participation.evaluate(held, seconds), "active", "carrying the pumpkin counts")
	end,

	["AFK earns no account XP, Coins, Mastery, bonus or quest progress, in Casual or Ranked"] = function()
		for _, matchType in { "Casual", "Ranked" } do
			for _, kind in { "passive", "absent", "abandoned" } do
				local focal: { [string]: any } = { grabs = 0, steals = 0, possession = 0 }
				if kind == "passive" then
					focal.participation, focal.participated = "passive", false
				elseif kind == "absent" then
					focal.participation, focal.participated = "absent", false
					focal.playedSeconds = 10
				else
					focal.finished = false
				end
				local label = matchType .. "/" .. kind
				local profile = ProfileSchema.default()
				local result = lobby(matchType, "m-afk-" .. matchType .. kind, 1, focal)
				local summary = MatchSettlement.settle(
					profile,
					result,
					1,
					PLAYER,
					if matchType == "Ranked" then { mmrByUser = {} } else nil,
					T,
					{ firstOfDay = true }
				)
				Expect.falsy(summary.grants.xp, label)
				Expect.falsy(summary.grants.coins, label)
				Expect.falsy(summary.grants.mastery, label)
				Expect.falsy(summary.grants.challenges, label)
				Expect.equal(summary.firstOfDay, nil, label)
				Expect.deepEqual(
					ChallengeService.applyMatch(profile, 1, result, summary.grants, T),
					{}
				)
				assertNothingBanked(profile, label)
				if matchType == "Ranked" then
					Expect.truthy(
						profile.Ranked.MMR <= 1000,
						label .. ": an AFK never gains rating"
					)
				end
			end
		end
	end,

	["a player who actually plays does earn, so the gate is not simply closed"] = function()
		local profile = ProfileSchema.default()
		local result = lobby("Casual", "m-play-0001", 3)
		MatchSettlement.settle(profile, result, 1, PLAYER, nil, T, { firstOfDay = true })
		Expect.truthy(profile.Progression.LifetimeXP > 0)
		Expect.truthy(profile.Wallet.Coins > 0)
		Expect.truthy(profile.FirstOfDay.Keep ~= "")
	end,

	-- Custom --------------------------------------------------------------------------------------
	["Custom: 0 rating, 0 Coins, 0 Mastery, 0 account XP, 0 quest progress"] = function()
		-- The strongest possible Custom performance, with every optional channel switched on.
		local focal: { [string]: any } = {
			grabs = 9,
			steals = 6,
			recoveries = 4,
			forcedDrops = 3,
			chargedThrows = 5,
			possession = 120,
		}
		local result = lobby("Custom", "m-custom-farm", 1, focal)
		local profile = ProfileSchema.default()
		profile.Ranked.PlacementsPlayed = 5
		profile.Ranked.Rank = "Gold III"
		local before = {
			mmr = profile.Ranked.MMR,
			placements = profile.Ranked.PlacementsPlayed,
			matches = profile.Ranked.Matches,
			rank = profile.Ranked.Rank,
		}
		local summary = MatchSettlement.settle(
			profile,
			result,
			1,
			PLAYER,
			{ mmrByUser = { [1] = 1000, [2] = 1000, [3] = 1000, [4] = 1000 } },
			T,
			{
				firstOfDay = true,
				modifiers = { xp = 5, coins = 5, mastery = 5, passXp = 5 },
			}
		)
		Expect.falsy(summary.grants.official)
		-- 1. rating
		Expect.equal(profile.Ranked.MMR, before.mmr, "0 rating")
		Expect.equal(profile.Ranked.PlacementsPlayed, before.placements)
		Expect.equal(profile.Ranked.Matches, before.matches)
		Expect.equal(profile.Ranked.Rank, before.rank)
		Expect.equal(summary.ranked, nil)
		-- 2. Coins
		Expect.equal(profile.Wallet.Coins, 0, "0 Coins")
		-- 3. Mastery
		Expect.truthy(isEmpty(profile.MonsterMastery), "0 Mastery")
		Expect.equal(summary.mastery, nil)
		-- 4. account XP
		Expect.equal(profile.Progression.XP, 0, "0 account XP")
		Expect.equal(profile.Progression.LifetimeXP, 0)
		Expect.equal(summary.levels, nil)
		Expect.equal(summary.firstOfDay, nil)
		-- 5. quest progress
		Expect.deepEqual(ChallengeService.applyMatch(profile, 1, result, summary.grants, T), {})
		Expect.truthy(isEmpty(profile.Challenges.Daily.Progress), "0 quest progress")
		Expect.truthy(isEmpty(profile.Challenges.Weekly.Progress))
		-- The post-match step (challenges, playtime, Mastery sync, milestones) adds nothing either.
		local hub = Fakes.platform()
		hub.join(1)
		local outcome = PostMatch.apply(hub.server, result, 1, summary.grants, summary)
		Expect.deepEqual(outcome.challengesCompleted, {})
		Expect.equal(outcome.masteryLevel, nil)
		Expect.deepEqual(outcome.milestones, {})
		Expect.equal(outcome.playtimeSeconds, 0)
		-- And a Custom neither starts nor advances a level-gated reward.
		Expect.equal(Milestones.metric(profile, "level"), 1)
		Expect.equal(next(profile.Entitlements), nil)
	end,

	-- The curve ------------------------------------------------------------------------------------
	["the curve is config data: Progression reads Economy/AccountProgression"] = function()
		for level, cost in AccountProgression.LEVEL_TABLE do
			Expect.equal(Progression.xpToNext(level), cost)
		end
		local last = #AccountProgression.LEVEL_TABLE
		Expect.equal(
			Progression.xpToNext(last + 1),
			math.min(
				AccountProgression.TAIL_BASE + AccountProgression.TAIL_STEP * last,
				AccountProgression.TAIL_CAP
			)
		)
	end,

	["levels come fast at first and then slow down"] = function()
		-- Never cheaper later, strictly dearer from the first level to the tenth, then capped.
		for level = 1, 80 do
			Expect.truthy(Progression.xpToNext(level + 1) >= Progression.xpToNext(level), level)
		end
		Expect.truthy(Progression.xpToNext(10) > Progression.xpToNext(1))
		Expect.truthy(Progression.xpToNext(1) < Progression.xpToNext(5))
		Expect.equal(
			Progression.xpToNext(200),
			AccountProgression.TAIL_CAP,
			"the slowest level is bounded"
		)
		-- A genuine early player (a mid-table finish, some objective play) climbs several levels in
		-- their first sessions: count the matches it takes.
		local profile = ProfileSchema.default()
		local matchesToLevel: { [number]: number } = {}
		for index = 1, 60 do
			local result = lobby("Casual", string.format("m-curve-%04d", index), 4)
			MatchSettlement.settle(profile, result, 1, PLAYER, nil, T + index * 600)
			for level = 2, profile.Progression.Level do
				matchesToLevel[level] = matchesToLevel[level] or index
			end
		end
		Expect.truthy((matchesToLevel[2] or 99) <= 4, "Level 2 within a first session")
		Expect.truthy((matchesToLevel[4] or 99) <= 12, "Level 4 within a few sessions")
		Expect.truthy((matchesToLevel[5] or 99) <= 20, "graduation reachable by normal play")
		-- Slower afterwards: the gap between levels widens.
		local early = (matchesToLevel[3] or 0) - (matchesToLevel[2] or 0)
		local later = (matchesToLevel[10] or 60) - (matchesToLevel[9] or 59)
		Expect.truthy(later >= early, "each later level takes at least as long")
	end,

	-- Level rewards ---------------------------------------------------------------------------------
	["level rewards are sparse milestones: small Coins, text titles, never power"] = function()
		local list = RetentionRewardConfig.LEVEL_MILESTONES
		-- Not a bespoke reward every level.
		local last = list[#list].level
		Expect.truthy(#list <= last // 3, "milestones are far fewer than levels")
		local previous = 1
		for _, milestone in list do
			Expect.truthy(milestone.level > previous, "levels rise")
			previous = milestone.level
			Expect.truthy(milestone.coins <= 300, "Coins stay small at level " .. milestone.level)
			if milestone.level <= AccountProgression.GRADUATION_LEVEL then
				Expect.truthy(milestone.coins <= 25, "the Yard pays only a little")
			end
			if milestone.title then
				local item = LaunchCatalog.get(LaunchCatalog.DEFAULT, milestone.title)
				Expect.truthy(item, milestone.title)
				Expect.equal((item :: any).kind, "title", "a title is its text: no unreleased art")
			end
		end
		for _, milestone in Milestones.DEFAULT do
			for field in milestone.rewards :: any do
				Expect.truthy(
					field == "coins" or field == "cosmetics",
					"a level reward is Coins or a title, never " .. field
				)
			end
		end
	end,
}
