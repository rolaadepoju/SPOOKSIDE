--!strict
-- Account level + retention (docs/architecture/ECONOMY.md §9.7): the unbounded level curve, the level
-- milestones (once each, Coins + text-only titles, nothing big before graduation), the
-- first-of-the-day Keep / top-finish bonuses (once per UTC day across replays, relays and
-- servers), daily / weekly challenge counts and resets, Custom and AFK earning nothing, Ranked
-- earning XP and challenge progress, the v5 profile migration and the retention views.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local AccountProgression = require(Shared.Economy.AccountProgression)
local ChallengeCatalog = require(Shared.Challenges.ChallengeCatalog)
local ChallengeConfig = require(Shared.Economy.ChallengeConfig)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local ChallengeText = require(Shared.Challenges.ChallengeText)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local FirstOfDay = require(Shared.Meta.FirstOfDay)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local Milestones = require(Shared.Meta.Milestones)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local ResultsViews = require(Shared.UX.ResultsViews)
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)
local RetentionStatus = require(Shared.Meta.RetentionStatus)
local RetentionView = require(Shared.UX.RetentionView)
local PostmatchView = require(Shared.UX.PostmatchView)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)
local HubState = require(Platform.HubState)
local PostMatch = require(Platform.PostMatch)

local DAY = 86400
local DAY0 = 20402 -- a Monday (UTC; day 0 was a Thursday)
local PLAYER = { level = 6, graduated = true }
local ON = { firstOfDay = true }
local KEEP = RetentionRewardConfig.FIRST_OF_DAY.keep :: any
local TOP = RetentionRewardConfig.FIRST_OF_DAY.top :: any

-- A frozen 8-player match of `matchType` ending at `endedAt`; user 1 places `place`.
local function match(
	matchType: string,
	id: string,
	endedAt: number,
	place: number,
	me: { [string]: any }?
): MatchResult.Result
	local entries = {}
	for userId = 1, 8 do
		-- Higher score = better place; user 1 gets the score for `place`.
		local rank = if userId == 1 then place elseif userId < place + 1 then userId - 1 else userId
		local overrides: { [string]: any } = {
			score = 100 - rank,
			possession = 20,
			grabs = 3,
			chargedThrows = 1,
		}
		if userId == 1 and me then
			for key, value in me do
				overrides[key] = value
			end
		end
		table.insert(entries, Fixtures.entry(userId, overrides))
	end
	return MatchResult.freeze(Fixtures.result(matchType, entries, {
		matchId = id,
		startedAt = endedAt - 240,
		endedAt = endedAt,
	}))
end

local function worth(profile: any): { number }
	return { profile.Progression.LifetimeXP, profile.Wallet.Coins }
end

return {
	-- Level curve ---------------------------------------------------------------------------------
	["the level curve rises, never falls and is effectively unbounded"] = function()
		Expect.truthy(AccountProgression.MAX_LEVEL >= 999)
		for level = 2, AccountProgression.MAX_LEVEL do
			Expect.truthy(Progression.xpToNext(level) >= Progression.xpToNext(level - 1))
			Expect.truthy(Progression.xpToNext(level) > 0)
		end
		-- Years of play: at the tail cap, Level 999 is millions of XP away.
		Expect.truthy(Progression.totalXpFor(AccountProgression.MAX_LEVEL) > 2000000)
		local profile = ProfileSchema.default()
		profile.Progression.XP = Progression.totalXpFor(300) + 5
		Expect.equal(Progression.applyLevels(profile).to, 300)
		Expect.equal(profile.Progression.XP, 5)
		-- The early curve stays fast (the Yard): Level 5 in 1,650 XP, LOCKED milestones intact.
		Expect.equal(Progression.totalXpFor(5), 1650)
		Expect.equal(AccountProgression.GRADUATION_LEVEL, 5)
		Expect.equal(AccountProgression.RANKED_LEVEL, 10)
	end,

	-- Level milestones ----------------------------------------------------------------------------
	["level milestones validate, rise and pay nothing big before graduation"] = function()
		Expect.deepEqual(Milestones.validate(Milestones.DEFAULT), {})
		Expect.deepEqual(EconomyConfig.validate(), {})
		local toGraduation = 0
		for _, milestone in Milestones.DEFAULT do
			Expect.equal(milestone.metric, "level")
			if milestone.threshold <= AccountProgression.GRADUATION_LEVEL then
				toGraduation += milestone.rewards.coins or 0
			end
			Expect.equal(milestone.rewards.attacks, nil, "never power")
			for _, id in milestone.rewards.cosmetics or {} do
				local item = LaunchCatalog.get(LaunchCatalog.DEFAULT, id)
				Expect.truthy(item, id)
				Expect.equal((item :: any).kind, "title", id)
				Expect.deepEqual((item :: any).acquisition, { "LEVEL" }, id)
				Expect.equal((item :: any).coins, nil, id)
				Expect.falsy((item :: any).crateEligible, id)
			end
		end
		Expect.truthy(toGraduation <= EconomyConfig.MAX_MILESTONE_COINS_TO_GRADUATION)
	end,

	["a level milestone pays once; milestones stop at the authored ladder"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.Level = 10
		local granted = Milestones.grantReached(profile, Milestones.DEFAULT, 5)
		Expect.deepEqual(
			granted,
			{ "level_2", "level_3", "level_4", "level_5", "level_7", "level_10" }
		)
		local coins = profile.Wallet.Coins
		Expect.equal(coins, 10 + 10 + 15 + 20 + 50 + 100)
		Expect.truthy(profile.Inventory.Cosmetics.title_level_yard_graduate)
		Expect.truthy(profile.Inventory.Cosmetics.title_level_lamplighter)
		Expect.deepEqual(Milestones.grantReached(profile, Milestones.DEFAULT, 6), {})
		Expect.equal(profile.Wallet.Coins, coins)
		local next = RetentionStatus.nextMilestone(profile)
		Expect.equal((next :: any).level, 15)
		-- Far past the ladder: everything once, then nothing more to offer.
		profile.Progression.Level = AccountProgression.MAX_LEVEL
		Milestones.grantReached(profile, Milestones.DEFAULT, 7)
		Expect.equal(RetentionStatus.nextMilestone(profile), nil)
		Expect.deepEqual(Milestones.grantReached(profile, Milestones.DEFAULT, 8), {})
	end,

	["the next milestone is always above the player's level, even with an older one unpaid"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.Level = 5 -- reached by a jump: nothing granted yet
		Expect.equal((RetentionStatus.nextMilestone(profile) :: any).level, 7)
	end,

	["a claim that levels the account pays its milestone at once, once"] = function()
		local hub = Fakes.platform({
			flags = { dailyRewards = true },
			clock = Fakes.clock(DAY0 * DAY + 100),
		})
		local profile = hub.join(1, function(p)
			p.Progression.Level = 2
			p.Progression.XP = Progression.xpToNext(2) - 10
			p.DailyRewards.Streak = 2 -- the next daily entry is 100 XP
		end)
		Milestones.grantReached(profile, Milestones.DEFAULT, 1) -- level 2 already paid
		local coins = profile.Wallet.Coins
		local claimed = hub.request(1, "reward.daily", {})
		Expect.truthy(claimed.ok, tostring(claimed.code))
		Expect.equal(profile.Progression.Level, 3)
		Expect.equal(profile.Wallet.Coins, coins + 10, "level 3 milestone")
	end,

	-- First of the day ----------------------------------------------------------------------------
	["first Keep and first top finish of the day pay once each, then roll at UTC midnight"] = function()
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 3600
		local first = MatchSettlement.settle(
			profile,
			match("Casual", "m-fod-0001", t, 2),
			1,
			PLAYER,
			nil,
			t,
			ON
		)
		Expect.deepEqual(first.firstOfDay, {
			{ kind = "keep", xp = KEEP.xp, coins = KEEP.coins },
			{ kind = "top", xp = TOP.xp, coins = TOP.coins },
		})
		Expect.equal(profile.FirstOfDay.Day, DAY0)
		Expect.equal(profile.FirstOfDay.Keep, "m-fod-0001")
		-- A second match the same day: no bonus.
		local second = MatchSettlement.settle(
			profile,
			match("Casual", "m-fod-0002", t + 600, 1),
			1,
			PLAYER,
			nil,
			t + 600,
			ON
		)
		Expect.equal(second.firstOfDay, nil)
		-- The next UTC day: both again.
		local tomorrow = (DAY0 + 1) * DAY + 60
		local third = MatchSettlement.settle(
			profile,
			match("Casual", "m-fod-0003", tomorrow, 1),
			1,
			PLAYER,
			nil,
			tomorrow,
			ON
		)
		Expect.equal(#(third.firstOfDay :: any), 2)
		Expect.equal(profile.FirstOfDay.Day, DAY0 + 1)
	end,

	["the first-of-day bonus survives retries, relays and late results exactly once"] = function()
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 7200
		local result = match("Casual", "m-fod-0101", t, 6)
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t, ON)
		Expect.equal(#(summary.firstOfDay :: any), 1, "6th of 8 is not a top finish")
		local once = worth(profile)
		for attempt = 1, 3 do
			local again = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t + attempt, ON)
			Expect.truthy(again.alreadySettled)
			Expect.equal(again.firstOfDay, nil)
		end
		-- Applying the bonus step directly again (a second server, a crash replay) pays nothing.
		local entry = MatchResult.entryFor(result, 1) :: MatchResult.Entry
		Expect.deepEqual(FirstOfDay.apply(profile, result, entry, summary.grants, t + 9), {})
		Expect.deepEqual(worth(profile), once)
		-- A relayed result from yesterday arriving after today's bonus: that day has closed.
		local today = (DAY0 + 1) * DAY + 10
		MatchSettlement.settle(
			profile,
			match("Casual", "m-fod-0102", today, 1),
			1,
			PLAYER,
			nil,
			today,
			ON
		)
		local late = MatchSettlement.settle(
			profile,
			match("Casual", "m-fod-0103", DAY0 * DAY + 9000, 1),
			1,
			PLAYER,
			nil,
			today + 60,
			ON
		)
		Expect.equal(late.firstOfDay, nil)
		Expect.equal(profile.FirstOfDay.Day, DAY0 + 1)
		-- The match's own day counts, not the settling clock: a match that ended before midnight
		-- and settles after it still belongs to its day.
		local fresh = ProfileSchema.default()
		local beforeMidnight = (DAY0 + 2) * DAY - 5
		local relayed = MatchSettlement.settle(
			fresh,
			match("Casual", "m-fod-0104", beforeMidnight, 1),
			1,
			PLAYER,
			nil,
			beforeMidnight + 120,
			ON
		)
		Expect.equal(#(relayed.firstOfDay :: any), 2)
		Expect.equal(fresh.FirstOfDay.Day, DAY0 + 1)
	end,

	["without the flag option, settlement pays no first-of-day bonus"] = function()
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 100
		local summary =
			MatchSettlement.settle(profile, match("Casual", "m-fod-0201", t, 1), 1, PLAYER, nil, t)
		Expect.equal(summary.firstOfDay, nil)
		Expect.equal(profile.FirstOfDay.Keep, "")
	end,

	["top finish: top 3, or the top half of a small lobby"] = function()
		Expect.equal(FirstOfDay.topPlaces(16), 3)
		Expect.equal(FirstOfDay.topPlaces(8), 3)
		Expect.equal(FirstOfDay.topPlaces(4), 2)
		Expect.equal(FirstOfDay.topPlaces(2), 1)
		Expect.equal(FirstOfDay.topPlaces(1), 1)
	end,

	-- Custom, AFK, Ranked -------------------------------------------------------------------------
	["Custom grants nothing: no XP, Coins, bonus, challenge or milestone"] = function()
		for _, channel in ProgressionPolicy.CHANNELS do
			Expect.falsy(ProgressionPolicy.allowsMatch("Custom", channel), channel)
		end
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 500
		local result = match("Custom", "m-fod-0301", t, 1)
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t, ON)
		Expect.equal(summary.firstOfDay, nil)
		Expect.deepEqual(worth(profile), { 0, 0 })
		Expect.deepEqual(ChallengeService.applyMatch(profile, 1, result, summary.grants, t), {})
		Expect.deepEqual(profile.Challenges.Daily.Progress, {})
		Expect.equal(profile.FirstOfDay.Keep, "")
		local hub = Fakes.platform()
		hub.join(1)
		local outcome = PostMatch.apply(hub.server, result, 1, summary.grants, summary)
		Expect.deepEqual(outcome.milestones, {})
		Expect.deepEqual(outcome.challengesCompleted, {})
	end,

	["AFK (passive or absent) grants nothing, not even the first Keep of the day"] = function()
		for _, participation in { "passive", "absent" } do
			local profile = ProfileSchema.default()
			local t = DAY0 * DAY + 900
			local result = match("Casual", "m-fod-afk-" .. participation, t, 1, {
				participation = participation,
				participated = false,
				grabs = 0,
				possession = 0,
				chargedThrows = 0,
			})
			local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t, ON)
			Expect.equal(summary.firstOfDay, nil, participation)
			Expect.deepEqual(worth(profile), { 0, 0 }, participation)
			Expect.deepEqual(ChallengeService.applyMatch(profile, 1, result, summary.grants, t), {})
			Expect.equal(profile.FirstOfDay.Keep, "", participation)
		end
	end,

	["Ranked pays account XP, the first-of-day bonus and challenge progress"] = function()
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 1200
		local result = match("Ranked", "m-fod-0401", t, 1)
		local summary =
			MatchSettlement.settle(profile, result, 1, PLAYER, { mmrByUser = {} }, t, ON)
		Expect.truthy(summary.grants.xp)
		Expect.truthy(profile.Progression.LifetimeXP > 0)
		Expect.equal(#(summary.firstOfDay :: any), 2)
		ChallengeService.applyMatch(profile, 1, result, summary.grants, t)
		local moved = false
		for _ in profile.Challenges.Daily.Progress do
			moved = true
		end
		Expect.truthy(moved, "a Ranked match moves daily challenges")
	end,

	-- Challenges ----------------------------------------------------------------------------------
	["three daily and three weekly challenges, reset at UTC midnight and Monday"] = function()
		local t = DAY0 * DAY + 3600 -- Monday
		for userId = 1, 40 do
			local daily =
				ChallengeService.active("daily", ChallengeService.periodId("daily", t), userId)
			local weekly =
				ChallengeService.active("weekly", ChallengeService.periodId("weekly", t), userId)
			Expect.equal(#daily, 3)
			Expect.equal(#weekly, ChallengeConfig.CLASSES.weekly.count)
			Expect.equal(#weekly, 3)
		end
		Expect.equal(ChallengeService.expiresAt("daily", t), (DAY0 + 1) * DAY)
		Expect.equal(ChallengeService.expiresAt("weekly", t), (DAY0 + 7) * DAY)
		Expect.equal(
			ChallengeService.periodId("weekly", (DAY0 + 6) * DAY + 86399),
			ChallengeService.periodId("weekly", t)
		)
		Expect.truthy(
			ChallengeService.periodId("weekly", (DAY0 + 7) * DAY)
				~= ChallengeService.periodId("weekly", t)
		)
		Expect.truthy(
			ChallengeService.periodId("daily", (DAY0 + 1) * DAY)
				~= ChallengeService.periodId("daily", t)
		)
	end,

	["challenges ask for normal play and never a paid monster"] = function()
		Expect.deepEqual(ChallengeCatalog.validate(ChallengeCatalog.POOL), {})
		local launch: { [string]: boolean } = {}
		for _, id in RosterUnlockConfig.LAUNCH do
			launch[id] = true
		end
		for _, def in ChallengeCatalog.POOL do
			if def.monster then
				Expect.truthy(launch[def.monster], def.id .. " names a free launch monster only")
			end
			Expect.truthy(ChallengeText.label(def.id) ~= "Challenge", def.id)
		end
		Expect.equal(ChallengeText.label("d_e_grab_6"), "Grab the pumpkin 6 times")
		Expect.equal(ChallengeText.label("d_e_witch_1"), "Finish a Keep as the Witch")
		Expect.equal(ChallengeText.label("w_variety_3"), "Finish Keeps as 3 different monsters")
	end,

	["play-different-monsters counts each monster once per week"] = function()
		local def = ChallengeCatalog.get(ChallengeCatalog.POOL, "w_variety_3") :: any
		local pool = { def }
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 100
		local function play(id: string, monster: string)
			local result = match("Casual", id, t, 4, { monster = monster })
			local grants = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t).grants
			return ChallengeService.applyMatch(profile, 1, result, grants, t, pool)
		end
		play("m-var-0001", "werewolf")
		play("m-var-0002", "werewolf")
		Expect.equal(profile.Challenges.Weekly.Progress.w_variety_3, 1)
		play("m-var-0003", "witch")
		Expect.deepEqual(play("m-var-0004", "ghost"), { "w_variety_3" })
		Expect.equal(profile.Challenges.Weekly.Progress.w_variety_3, 3)
	end,

	-- Profile schema ------------------------------------------------------------------------------
	["schema v5: FirstOfDay migrates in additively and round-trips"] = function()
		Expect.truthy(ProfileSchema.VERSION >= 5, "FirstOfDay arrived in v5")
		Expect.equal(ProfileMigrations.COUNT, ProfileSchema.VERSION)
		Expect.deepEqual(ProfileSchema.default().FirstOfDay, { Day = 0, Keep = "", Top = "" })
		local v4: any = ProfileSchema.default()
		v4.Version = 4
		v4.FirstOfDay = nil
		v4.Wallet.Coins = 777
		v4.Progression.Level = 12
		local loaded = ProfileMigrations.load(v4)
		Expect.equal(loaded.migratedFrom, 4)
		Expect.equal(loaded.profile.Version, ProfileSchema.VERSION)
		Expect.deepEqual(loaded.profile.FirstOfDay, { Day = 0, Keep = "", Top = "" })
		Expect.equal(loaded.profile.Wallet.Coins, 777)
		Expect.equal(loaded.profile.Progression.Level, 12)
		Expect.deepEqual(ProfileMigrations.shapeProblems(loaded.profile :: any), {})
		local saved: any = ProfileSchema.default()
		saved.FirstOfDay = { Day = DAY0, Keep = "m-a", Top = "" }
		Expect.deepEqual(ProfileMigrations.load(saved).profile.FirstOfDay, saved.FirstOfDay)
	end,

	-- Views ---------------------------------------------------------------------------------------
	["the Hub's retention block and the Rewards book list"] = function()
		local hub = Fakes.platform({
			flags = { challenges = true, dailyRewards = true, firstOfDayBonus = true },
		})
		hub.join(1, function(p)
			p.Progression.Level = 6
			p.Progression.XP = 200
		end)
		local state = HubState.build(hub.server, 1) :: any
		Expect.equal(state.retention.level, 6)
		Expect.equal(state.retention.xpToNext, Progression.xpToNext(6))
		Expect.truthy(state.retention.firstOfDay.enabled)
		Expect.falsy(state.retention.firstOfDay.keep.earned)
		Expect.equal(#state.quests, 6)
		local view = RetentionView.build(state)
		Expect.equal((view.account :: any).levelText, "Level 6")
		local ids = {}
		for _, section in view.sections do
			table.insert(ids, section.id)
		end
		-- Premium extras are on by default, so the Membership claim follows the challenges (the group
		-- claim joins it once live config names the group).
		Expect.deepEqual(ids, { "today", "daily", "weekly", "membership" })
		Expect.equal(#view.sections[2].rows, 3)
		Expect.equal(#view.sections[3].rows, 3)
		Expect.truthy(RetentionView.available(state))
		Expect.falsy(RetentionView.available({}))
	end,

	["the postmatch shows XP with the bonus, the bonus line and challenge ticks"] = function()
		local profile = ProfileSchema.default()
		local t = DAY0 * DAY + 4000
		local result = match("Casual", "m-fod-0501", t, 1)
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, t, ON)
		ChallengeService.applyMatch(profile, 1, result, summary.grants, t)
		local view = ResultsViews.forPlayer(result, 1, "local", summary, profile) :: any
		local xpLine = view.lines[1]
		Expect.equal(xpLine.kind, "xp")
		Expect.equal(xpLine.amount, (summary.rewards :: any).xp + KEEP.xp + TOP.xp)
		Expect.equal(view.account.added, xpLine.amount)
		Expect.equal(#view.firstOfDay, 2)
		Expect.truthy(view.challenges and #view.challenges > 0)
		local lines = RetentionView.postmatchLines(view)
		Expect.truthy(string.find(lines[1], "First Keep today", 1, true) ~= nil)
		local rewards = PostmatchView.rewards(view, "m-fod-0501", nil)
		local found = false
		for _, note in rewards.notes do
			if string.find(note, "First Keep today", 1, true) then
				found = true
			end
		end
		Expect.truthy(found)
		-- Without the profile (challenges off) there are no ticks.
		local plain = ResultsViews.forPlayer(result, 1, "local", summary) :: any
		Expect.equal(plain.challenges, nil)
		Expect.equal(LiveConfig.default().flags.firstOfDayBonus, true)
	end,
}
