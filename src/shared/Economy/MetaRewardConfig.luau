--!strict
-- Non-match reward values (docs/architecture/ECONOMY.md §9): Daily, Playtime, Premium, group and
-- the per-claim ceilings. Read by Meta/DailyRewards, Meta/PlaytimeRewards,
-- Entitlements/PremiumRewards, Entitlements/GroupRewards and Entitlements/RewardClaim.
--
-- Daily rewards are claim-next (LOCKED): each claim pays the next entry, a missed day never resets.
-- Premium and group rewards are cosmetic or modest Coins (LOCKED): never RP, multipliers, attacks.

local RewardLedger = require(script.Parent.Parent.Profile.RewardLedger)
local Tuning = require(script.Parent.Tuning)

type Rewards = RewardLedger.Rewards

-- A week of modest Coins and XP that repeats.
local DAILY_SEQUENCE: { Rewards } = {
	{ coins = 50 },
	{ coins = 60 },
	{ xp = 100 },
	{ coins = 80 },
	{ coins = 90 },
	{ xp = 150 },
	{ coins = 150 },
}

-- Milestones of active official match time (seconds) in one UTC day; each pays once per day.
-- Value per minute falls with every milestone and stops at the last one, so long sessions are
-- never rewarded more than normal ones.
local PLAYTIME_MILESTONES: { { id: string, seconds: number, rewards: Rewards } } = {
	{ id = "m10", seconds = 600, rewards = { coins = 45 } },
	{ id = "m25", seconds = 1500, rewards = { coins = 40 } },
	{ id = "m45", seconds = 2700, rewards = { coins = 40 } },
	{ id = "m90", seconds = 5400, rewards = { coins = 50 } },
}

-- Membership extras (owner launch directive 2026-10-19). The launch benefits are the round bonuses
-- (Entitlements/MembershipBonus: group +10% Coins, Premium +10% Account XP). On top: a one-time
-- RolaWorks group nameplate and a modest Premium profile accent. No Coin payouts are promised
-- (the old placeholder welcome/monthly Coins are retired); the accent is never competitive prestige.
local PREMIUM: { [string]: Rewards } = {
	welcome = { cosmetics = { "banner_premium_moonglow" } },
	-- Kept so a monthly claim path stays valid: it re-confirms the same accent (no Coins).
	monthly = { cosmetics = { "banner_premium_moonglow" } },
}

local GROUP: { { id: string, minRank: number, rewards: Rewards } } = {
	{ id = "founding", minRank = 1, rewards = { cosmetics = { "nameplate_rolaworks_neighbour" } } },
}

return Tuning.deepFreeze({
	DAILY_SEQUENCE = DAILY_SEQUENCE,
	PLAYTIME_MILESTONES = PLAYTIME_MILESTONES,
	PREMIUM = PREMIUM,
	GROUP = GROUP,
	-- Most seconds one match can credit to playtime (a full match plus overtime).
	PLAYTIME_MATCH_CAP = 600,
	-- Ceiling on a single non-match claim. Keeps a misconfigured payout from becoming an
	-- economy event.
	CLAIM_MAX_COINS = 5000,
	CLAIM_MAX_XP = 5000,

	STATUS = {
		DAILY_SEQUENCE = "BASELINE_CANDIDATE",
		PLAYTIME_MILESTONES = "BASELINE_CANDIDATE",
		PLAYTIME_MATCH_CAP = "TUNABLE",
		PREMIUM = "PROPOSED",
		GROUP = "PROPOSED",
		CLAIM_MAX_COINS = "TUNABLE",
		CLAIM_MAX_XP = "TUNABLE",
	},
})
