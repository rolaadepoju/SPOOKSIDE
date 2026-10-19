--!strict
-- Match → result → eligibility → settlement, end to end on pure modules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local Eligibility = require(Shared.Match.Eligibility)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local PLAYER = { level = 8, graduated = true }
local PASS = { id = "bp_S1", seasonId = "S1", tiers = { { tier = 1, xp = 0 } } }
local RANKED_CTX = { mmrByUser = {} }

local function frozen(
	matchType: string,
	entries: { MatchResult.Entry },
	overrides: { [string]: any }?
)
	return MatchResult.freeze(Fixtures.result(matchType, entries, overrides))
end

local function casualWin(userId: number): MatchResult.Result
	return frozen("Casual", {
		Fixtures.entry(userId, { score = 45, possession = 45, steals = 2 }),
		Fixtures.entry(2, { score = 10, possession = 10 }),
	})
end

return {
	["casual settles XP, coins, mastery, pass XP, Career and Casual stats exactly once"] = function()
		local profile = ProfileSchema.default()
		local first =
			MatchSettlement.settle(profile, casualWin(7), 7, PLAYER, nil, 1, { pass = PASS })
		Expect.falsy(first.alreadySettled)
		Expect.deepEqual(first.statsWritten, { "Career", "Casual" })
		local xp, coins = profile.Progression.LifetimeXP, profile.Wallet.Coins
		Expect.truthy(xp > 0 and coins > 0)
		Expect.truthy(profile.MonsterMastery.werewolf.XP > 0)
		Expect.truthy(profile.BattlePass.XP > 0)
		Expect.equal(profile.BattlePass.SeasonId, "S1", "Pass XP belongs to the running season")
		Expect.equal(profile.Ranked.MMR, 1000, "no rating change in Casual")
		Expect.equal(profile.Ranked.Matches, 0)
		local passXp = profile.BattlePass.XP
		local again =
			MatchSettlement.settle(profile, casualWin(7), 7, PLAYER, nil, 2, { pass = PASS })
		Expect.equal(profile.BattlePass.XP, passXp)
		Expect.truthy(again.alreadySettled)
		Expect.equal(profile.Progression.LifetimeXP, xp)
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(profile.CareerStats.Matches, 1)
	end,

	["custom matches settle nothing"] = function()
		local profile = ProfileSchema.default()
		local summary = MatchSettlement.settle(
			profile,
			frozen("Custom", { Fixtures.entry(7, { score = 45 }) }),
			7,
			PLAYER,
			nil,
			1
		)
		Expect.falsy(summary.grants.official)
		Expect.equal(profile.Progression.LifetimeXP, 0)
		Expect.equal(profile.CareerStats.Matches, 0)
		Expect.equal(next(profile.Entitlements), nil)
	end,

	["passive or absent players earn no rewards; abandoners neither"] = function()
		for _, overrides in
			{
				{ participation = "passive", participated = false },
				{ participation = "absent", participated = false },
				{ finished = false },
			}
		do
			local entry = Fixtures.entry(7, overrides)
			local result = frozen("Casual", { entry, Fixtures.entry(2, { score = 5 }) })
			local grants =
				Eligibility.evaluate(result, MatchResult.entryFor(result, 7) :: any, PLAYER)
			Expect.falsy(grants.xp)
			Expect.falsy(grants.coins)
			Expect.falsy(grants.careerStats)
			Expect.truthy(#grants.reasons > 0)
		end
	end,

	["idling through Casual matches never counts towards Career, Casual or the Ranked unlock"] = function()
		local RankedEligibility = require(Shared.Routing.RankedEligibility)
		local LiveConfig = require(Shared.Flags.LiveConfig)
		local profile = ProfileSchema.default()
		profile.Progression.Level = 12
		profile.Tutorial.Completed = true
		for index, overrides in
			{
				{ participation = "passive", participated = false },
				{ participation = "absent", participated = false },
				{ finished = false },
			}
		do
			local entry = Fixtures.entry(7, overrides)
			local result = frozen(
				"Casual",
				{ entry, Fixtures.entry(2, { score = 5 }) },
				{ matchId = "m-idle-000" .. index }
			)
			local summary = MatchSettlement.settle(profile, result, 7, PLAYER, nil, 1)
			Expect.deepEqual(summary.statsWritten, {}, "no stat ecosystem")
		end
		Expect.equal(profile.CareerStats.Matches, 0)
		Expect.equal(profile.CasualStats.Matches, 0)
		Expect.equal(#profile.MatchHistory, 3, "the matches stay in history")
		local eligibility = RankedEligibility.check(profile, false, LiveConfig.default())
		Expect.equal(eligibility.casualMatches.current, 0, "idle matches never unlock Ranked")
		-- Ranked still records an abandon (the penalty is part of the Ranked record).
		local ranked = frozen("Ranked", {
			Fixtures.entry(7, { finished = false }),
			Fixtures.entry(2, { score = 5 }),
		}, { matchId = "m-idle-ranked" })
		local line = MatchSettlement.settle(profile, ranked, 7, PLAYER, { mmrByUser = {} }, 1)
		Expect.deepEqual(line.statsWritten, { "Career", "Ranked" })
	end,

	["graduated players cannot farm the Beginner experience"] = function()
		local result = frozen("Casual", { Fixtures.entry(7, { score = 45 }) }, { beginner = true })
		local entry = MatchResult.entryFor(result, 7) :: any
		Expect.falsy(Eligibility.evaluate(result, entry, { level = 5, graduated = true }).official)
		Expect.truthy(Eligibility.evaluate(result, entry, { level = 3, graduated = false }).xp)
		Expect.falsy(Eligibility.evaluate(result, entry, { level = 7, graduated = false }).official)
	end,

	["a player who reached Level 5 between matches still earns from the Beginner match"] = function()
		-- e.g. a Daily XP claim crossed Level 5 while this Beginner match was already running
		-- (a contested round: a second active finisher; solo practice is its own spec)
		local result = frozen(
			"Casual",
			{ Fixtures.entry(7, { score = 45 }), Fixtures.entry(8, { score = 20 }) },
			{ beginner = true }
		)
		local entry = MatchResult.entryFor(result, 7) :: any
		Expect.truthy(Eligibility.evaluate(result, entry, { level = 5, graduated = false }).xp)
	end,

	["aborted matches grant nothing"] = function()
		local result = frozen(
			"Ranked",
			{ Fixtures.entry(7, { score = 45 }) },
			{ completion = "aborted" }
		)
		Expect.falsy(
			Eligibility.evaluate(result, MatchResult.entryFor(result, 7) :: any, PLAYER).official
		)
	end,

	["ranked settles the rating once, records Ranked stats and the delta in history"] = function()
		local profile = ProfileSchema.default()
		local entries = {}
		for userId = 1, 16 do
			table.insert(
				entries,
				Fixtures.entry(userId, { score = 100 - userId * 5, possession = 50 - userId })
			)
		end
		local result = frozen("Ranked", entries)
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, RANKED_CTX, 1)
		local line = summary.ranked :: MatchSettlement.RankedLine
		Expect.truthy(line.rated)
		Expect.truthy(line.delta > 0, "a win gains rating")
		Expect.equal(profile.Ranked.MMR, 1000 + line.delta)
		Expect.equal(profile.Ranked.PlacementsPlayed, 1)
		Expect.equal(profile.Ranked.Matches, 1)
		Expect.equal(profile.Ranked.Wins, 1)
		Expect.equal(profile.Ranked.TopFinishes, 1)
		Expect.equal(profile.Ranked.Rank, "Unranked", "placements are not done")
		Expect.equal(profile.Ranked.SeasonId, "S1")
		Expect.deepEqual(summary.statsWritten, { "Career", "Ranked" })
		Expect.equal(profile.MatchHistory[1].RatingDelta, line.delta)
		local again = MatchSettlement.settle(profile, result, 1, PLAYER, RANKED_CTX, 2)
		Expect.equal(again.ranked, nil)
		Expect.equal(profile.Ranked.MMR, 1000 + line.delta, "idempotent")
		Expect.equal(profile.Ranked.Matches, 1, "counted once")
	end,

	["ranked AFK cannot gain even when placed high"] = function()
		local profile = ProfileSchema.default()
		profile.Ranked.MMR = 1750
		profile.Ranked.PlacementsPlayed = 5
		profile.Ranked.Rank = "Diamond II"
		local entries =
			{ Fixtures.entry(1, { score = 90, participation = "passive", participated = false }) }
		for userId = 2, 16 do
			table.insert(entries, Fixtures.entry(userId, { score = 80 - userId }))
		end
		local summary =
			MatchSettlement.settle(profile, frozen("Ranked", entries), 1, PLAYER, RANKED_CTX, 1)
		local line = summary.ranked :: MatchSettlement.RankedLine
		Expect.truthy(line.rated)
		Expect.equal(line.delta, 0, "first place, but never took part: no gain")
		Expect.equal(profile.Ranked.MMR, 1750)
		Expect.equal(profile.Wallet.Coins, 0, "no coins while passive")
	end,

	["the Keep the Pumpkin builder turns tracker state into a valid 16-player result"] = function()
		local tracker = PossessionTracker.new()
		local config = { STEAL_WINDOW = 3, RECOVERY_IDLE = 4, CHARGED_THROW = 0.6 }
		local roster = {}
		for actor = 1, 16 do
			table.insert(roster, {
				userId = 5000 + actor,
				actorId = actor,
				monster = "ghost",
				attack = "phase_glide",
				joinedAt = if actor == 16 then 200 else 0,
				leftAt = if actor == 15 then 100 else nil,
			})
		end
		local now = 0
		for actor = 1, 10 do
			PossessionTracker.gain(tracker, actor, now, config)
			PossessionTracker.tick(tracker, actor)
			now += actor
			PossessionTracker.release(tracker, now, "forcedDrop", actor + 1, nil, config)
		end
		local result = KeepThePumpkinResult.build({
			matchId = "m-keep-0001",
			matchType = "Casual",
			beginner = false,
			map = "crooked_suburb",
			startedAt = 0,
			endedAt = 240,
			completion = "timer",
			roster = roster,
			tracker = tracker,
		})
		Expect.equal(#result.entries, 16)
		Expect.equal(result.entries[1].userId, 5010, "most possession wins")
		local late = MatchResult.entryFor(result, 5016) :: MatchResult.Entry
		Expect.equal(late.participation, "absent", "joined with 40 s left and did nothing")
		local leaver = MatchResult.entryFor(result, 5015) :: MatchResult.Entry
		Expect.falsy(leaver.finished)
		Expect.equal(result.entries[16].userId, 5015, "abandoner places last")
		Expect.equal(#MatchResult.validate(result), 0)
	end,
}
