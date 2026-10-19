--!strict
-- Daily, playtime, Premium, group and promotional rewards, and Monster Mastery claims.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local DailyRewards = require(Shared.Meta.DailyRewards)
local Eligibility = require(Shared.Match.Eligibility)
local Fixtures = require(script.Parent.Fixtures)
local MatchResult = require(Shared.Match.MatchResult)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local PromoRewards = require(Shared.Entitlements.PromoRewards)
local RewardClaim = require(Shared.Entitlements.RewardClaim)

local GROUP_ID = 123
local CONFIG = LiveConfig.resolve({
	dailyRewards = true,
	playtimeRewards = true,
	premiumRewards = true,
	groupRewards = true,
	promoRewards = true,
}, { ["group.rolaworksGroupId"] = GROUP_ID }, { "launch_week" })

local DAY = 86400
local T0 = 20000 * DAY + 3600 -- some UTC morning

local PLAYER = { level = 12, graduated = true }

local function facts()
	return { level = 12, groupMember = true, rankedSeasonId = "S1", peakRankOrder = 7 }
end

return {
	-- Daily ---------------------------------------------------------------------------------------
	["daily: one claim per day, duplicate denied, provenance kept"] = function()
		local profile = ProfileSchema.default()
		local first = DailyRewards.claim(profile, CONFIG, T0)
		Expect.truthy(first.ok)
		Expect.equal(first.source, "dailyReward")
		Expect.equal(profile.Wallet.Coins, 50)
		local again = DailyRewards.claim(profile, CONFIG, T0 + 600)
		Expect.falsy(again.ok)
		Expect.equal(again.reason, "alreadyClaimed")
		Expect.equal(profile.Wallet.Coins, 50)
		local entry = profile.Entitlements[first.key]
		Expect.equal(entry.Source, "dailyReward")
		Expect.equal(entry.Summary, "coins=50")
	end,

	["daily: a missed day never resets progress (claim-next-reward)"] = function()
		local profile = ProfileSchema.default()
		DailyRewards.claim(profile, CONFIG, T0)
		DailyRewards.claim(profile, CONFIG, T0 + DAY)
		local status = DailyRewards.status(profile, CONFIG, T0 + 5 * DAY)
		Expect.truthy(status.claimable)
		Expect.equal(status.nextIndex, 3)
		local third = DailyRewards.claim(profile, CONFIG, T0 + 5 * DAY)
		Expect.truthy(third.ok)
		Expect.equal(profile.DailyRewards.Streak, 3)
		Expect.equal(profile.Progression.XP, 100) -- entry 3 is XP
		Expect.equal(
			DailyRewards.status(profile, CONFIG, T0 + 5 * DAY).nextClaimAt,
			(20000 + 6) * DAY
		)
	end,

	["daily: the sequence repeats and the flag gates it"] = function()
		local profile = ProfileSchema.default()
		for day = 0, #DailyRewards.SEQUENCE do
			Expect.truthy(DailyRewards.claim(profile, CONFIG, T0 + day * DAY).ok)
		end
		Expect.equal(DailyRewards.status(profile, CONFIG, T0 + 99 * DAY).nextIndex, 2)
		Expect.equal(
			DailyRewards.claim(
				ProfileSchema.default(),
				(LiveConfig.resolve({ dailyRewards = false }, nil, nil)),
				T0
			).reason,
			"disabled"
		)
	end,

	-- Playtime ------------------------------------------------------------------------------------
	["playtime: only active official match time counts, once per match"] = function()
		local profile = ProfileSchema.default()
		local function match(id: string, matchType: string, overrides: { [string]: any }?)
			-- Fully engaged by default (Match/MatchRewards.engagement).
			local stats: { [string]: any } = { grabs = 2, steals = 1, possession = 12 }
			for key, value in overrides or {} do
				stats[key] = value
			end
			local result = MatchResult.freeze(Fixtures.result(matchType, {
				Fixtures.entry(1, stats),
				Fixtures.entry(2),
			}, { matchId = id, startedAt = T0 - 240, endedAt = T0 }))
			local entry = MatchResult.entryFor(result, 1) :: any
			return result, entry, Eligibility.evaluate(result, entry, PLAYER)
		end
		local casual, entry, grants = match("pt_casual_1", "Casual")
		Expect.equal(PlaytimeRewards.creditMatch(profile, casual, entry, grants, T0), 240)
		Expect.equal(PlaytimeRewards.creditMatch(profile, casual, entry, grants, T0), 0, "replay")
		local custom, centry, cgrants = match("pt_custom_1", "Custom")
		Expect.equal(PlaytimeRewards.creditMatch(profile, custom, centry, cgrants, T0), 0)
		local idle, ientry, igrants =
			match("pt_idle_1", "Casual", { participation = "passive", participated = false })
		Expect.equal(PlaytimeRewards.creditMatch(profile, idle, ientry, igrants, T0), 0, "AFK")
		local quit, qentry, qgrants = match("pt_quit_1", "Casual", { finished = false })
		Expect.equal(PlaytimeRewards.creditMatch(profile, quit, qentry, qgrants, T0), 0, "abandon")
		local late, lentry, lgrants = match("pt_late_1", "Casual", { playedSeconds = 100 })
		Expect.equal(PlaytimeRewards.creditMatch(profile, late, lentry, lgrants, T0), 100)
		-- One token grab is "active", but buys only the engagement floor's share.
		local token, tentry, tgrants =
			match("pt_token_1", "Casual", { grabs = 1, steals = 0, possession = 0 })
		local credited = PlaytimeRewards.creditMatch(profile, token, tentry, tgrants, T0)
		Expect.truthy(credited > 0 and credited < 240)
		Expect.equal(profile.PlaytimeRewards.Seconds, 340 + credited)
	end,

	["playtime: milestones pay once per day and reset with the daily bucket"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(PlaytimeRewards.claim(profile, "m10", CONFIG, T0).reason, "notReached")
		PlaytimeRewards.roll(profile, T0)
		profile.PlaytimeRewards.Seconds = PlaytimeRewards.MILESTONES[1].seconds
		local ok = PlaytimeRewards.claim(profile, "m10", CONFIG, T0)
		Expect.truthy(ok.ok)
		Expect.equal(
			PlaytimeRewards.claim(profile, "m10", CONFIG, T0 + 60).reason,
			"alreadyClaimed"
		)
		Expect.equal(PlaytimeRewards.claim(profile, "m999", CONFIG, T0).reason, "unknownMilestone")
		-- Next day: a fresh bucket, the old claim stays in the ledger.
		PlaytimeRewards.roll(profile, T0 + DAY)
		Expect.equal(profile.PlaytimeRewards.Seconds, 0)
		Expect.truthy(profile.Entitlements[ok.key])
		Expect.equal(PlaytimeRewards.claim(profile, "m10", CONFIG, T0 + DAY).reason, "notReached")
	end,

	-- Premium -------------------------------------------------------------------------------------
	["premium: verified members claim once per month; duplicates denied"] = function()
		local profile = ProfileSchema.default()
		local member = { premium = true, verifiedAt = T0 }
		local first = PremiumRewards.claim(profile, "monthly", member, CONFIG, T0 + 10)
		Expect.truthy(first.ok)
		Expect.equal(
			PremiumRewards.claim(profile, "monthly", member, CONFIG, T0 + 20).reason,
			"alreadyClaimed"
		)
		Expect.equal(profile.Entitlements[first.key].Source, "premium")
		Expect.equal(string.sub(first.key, 1, 8), "premium:")
	end,

	["premium: stale or false membership is never trusted"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(
			PremiumRewards.claim(
				profile,
				"monthly",
				{ premium = true, verifiedAt = T0 - 3600 },
				CONFIG,
				T0
			).reason,
			"reverify"
		)
		Expect.equal(
			PremiumRewards.claim(
				profile,
				"monthly",
				{ premium = false, verifiedAt = T0 },
				CONFIG,
				T0
			).reason,
			"notMember"
		)
		Expect.equal(profile.Wallet.Coins, 0)
	end,

	["premium and promo rewards can never carry competitive power"] = function()
		for kind, rewards in PremiumRewards.REWARDS do
			Expect.deepEqual(RewardClaim.problems(rewards, false), {}, kind)
		end
		Expect.equal(#RewardClaim.problems({ attacks = { "pounce" } }, false), 1)
		Expect.equal(#RewardClaim.problems({ rpMultiplier = 2 } :: any, false), 1)
		Expect.equal(#RewardClaim.problems({ coins = 10 ^ 9 }, false), 1)
		local profile = ProfileSchema.default()
		local denied =
			RewardClaim.grant(profile, "promo:Bad", "code", { attacks = { "pounce" } }, T0)
		Expect.equal(denied.reason, "invalidReward")
		Expect.equal(next(profile.Entitlements), nil)
	end,

	-- Group ---------------------------------------------------------------------------------------
	["group: verified members claim the founding reward once"] = function()
		local profile = ProfileSchema.default()
		local member = { groupId = GROUP_ID, member = true, rank = 1, verifiedAt = T0 }
		local first = GroupRewards.claim(profile, "founding", member, CONFIG, T0)
		Expect.truthy(first.ok)
		Expect.equal(first.key, "group:rolaworks:founding")
		Expect.equal(
			GroupRewards.claim(profile, "founding", member, CONFIG, T0 + 5).reason,
			"alreadyClaimed"
		)
		-- The founding reward is the RolaWorks nameplate (no Coin payout is promised).
		Expect.equal(profile.Wallet.Coins, 0)
		Expect.truthy(profile.Inventory.Cosmetics["nameplate_rolaworks_neighbour"])
	end,

	["group: non-members, wrong group, stale facts and an unset group id are refused"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(
			GroupRewards.claim(
				profile,
				"founding",
				{ groupId = GROUP_ID, member = false, rank = 0, verifiedAt = T0 },
				CONFIG,
				T0
			).reason,
			"notMember"
		)
		Expect.equal(
			GroupRewards.claim(
				profile,
				"founding",
				{ groupId = 999, member = true, rank = 1, verifiedAt = T0 },
				CONFIG,
				T0
			).reason,
			"reverify"
		)
		Expect.equal(
			GroupRewards.claim(
				profile,
				"founding",
				{ groupId = GROUP_ID, member = true, rank = 1, verifiedAt = T0 - 999 },
				CONFIG,
				T0
			).reason,
			"reverify"
		)
		local unset = LiveConfig.resolve(
			{ groupRewards = true },
			{ ["group.rolaworksGroupId"] = 0 },
			nil
		)
		Expect.equal(
			GroupRewards.claim(
				profile,
				"founding",
				{ groupId = 0, member = true, rank = 1, verifiedAt = T0 },
				unset,
				T0
			).reason,
			"groupNotConfigured"
		)
	end,

	-- Promotions ----------------------------------------------------------------------------------
	["promo: codes redeem once with provenance; invalid and duplicate codes denied"] = function()
		local campaigns = {
			{
				key = "promo:Launch2026",
				source = "code",
				code = "LAUNCH-2026",
				rewards = { coins = 200 },
			},
			{
				key = "creator:Campaign01",
				source = "creator",
				code = "spooky crew",
				rewards = { coins = 100 },
			},
		} :: { PromoRewards.Campaign }
		Expect.deepEqual(PromoRewards.validate(campaigns), {})
		local profile = ProfileSchema.default()
		local first = PromoRewards.redeem(profile, " launch 2026 ", facts(), CONFIG, T0, campaigns)
		Expect.truthy(first.ok)
		Expect.equal(first.key, "promo:Launch2026")
		Expect.equal(
			PromoRewards.redeem(profile, "LAUNCH2026", facts(), CONFIG, T0, campaigns).reason,
			"alreadyClaimed"
		)
		Expect.equal(
			PromoRewards.redeem(profile, "NOPE1234", facts(), CONFIG, T0, campaigns).reason,
			"invalidCode"
		)
		Expect.equal(
			PromoRewards.redeem(profile, { "x" }, facts(), CONFIG, T0, campaigns).reason,
			"invalidCode"
		)
		local creator = PromoRewards.redeem(profile, "SPOOKYCREW", facts(), CONFIG, T0, campaigns)
		Expect.equal(profile.Entitlements[creator.key].Source, "creator")
		Expect.equal(profile.Wallet.Coins, 300)
	end,

	["promo: windows, events, level, group and season-rank eligibility"] = function()
		local profile = ProfileSchema.default()
		local windowed = {
			key = "event:Anniv",
			source = "anniversary",
			rewards = { coins = 1 },
			opensAt = T0 + 10,
		} :: PromoRewards.Campaign
		Expect.equal(
			PromoRewards.claim(profile, windowed, facts(), CONFIG, T0).reason,
			"outsideWindow"
		)
		local event = {
			key = "event:Other",
			source = "event",
			rewards = { coins = 1 },
			eventId = "not_live",
		} :: PromoRewards.Campaign
		Expect.equal(
			PromoRewards.claim(profile, event, facts(), CONFIG, T0).reason,
			"eventInactive"
		)
		local live = {
			key = "event:Launch",
			source = "event",
			rewards = { coins = 1 },
			eventId = "launch_week",
		} :: PromoRewards.Campaign
		Expect.truthy(PromoRewards.claim(profile, live, facts(), CONFIG, T0).ok)
		local gold = {
			key = "season:S1:Gold",
			source = "rankedSeason",
			rewards = { cosmetics = { "banner_s1_gold" } },
			seasonId = "S1",
			minPeakRankOrder = 7,
		} :: PromoRewards.Campaign
		Expect.truthy(PromoRewards.claim(profile, gold, facts(), CONFIG, T0).ok)
		local lower = facts()
		lower.peakRankOrder = 6
		Expect.equal(
			PromoRewards.claim(ProfileSchema.default(), gold, lower, CONFIG, T0).reason,
			"rankNotReached"
		)
		local wrongSeason = facts()
		wrongSeason.rankedSeasonId = "S2"
		Expect.equal(
			PromoRewards.claim(ProfileSchema.default(), gold, wrongSeason, CONFIG, T0).reason,
			"rankNotReached"
		)
		Expect.equal(#PromoRewards.validate({ gold, gold }), 1)
	end,

	-- Mastery -------------------------------------------------------------------------------------
	["mastery milestones need the level, pay once, and only unlock that monster's attacks"] = function()
		local profile = ProfileSchema.default()
		profile.MonsterMastery.witch = { XP = 1300, Level = 1, Claimed = {} }
		Expect.equal(MonsterMastery.sync(profile, "witch"), 3)
		Expect.equal(
			MonsterMastery.claimMilestone(profile, "witch", 4, { coins = 50 }, T0).reason,
			"levelLocked"
		)
		Expect.truthy(MonsterMastery.claimMilestone(profile, "witch", 3, { coins = 50 }, T0).ok)
		Expect.equal(
			MonsterMastery.claimMilestone(profile, "witch", 3, { coins = 50 }, T0).reason,
			"alreadyClaimed"
		)
		Expect.equal(
			MonsterMastery.claimMilestone(profile, "witch", 2, { attacks = { "pounce" } }, T0).reason,
			"attackNotForMonster"
		)
	end,
}
