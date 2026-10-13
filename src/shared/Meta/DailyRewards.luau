--!strict
-- Daily rewards, claim-next-reward style. One claim per UTC day; each claim pays the next entry of
-- a repeating sequence. Missing a day never resets progress: the player simply claims the next
-- reward the next time they visit. (Decision 2026-10-13, see PLATFORM_AND_META_SERVICES.md.)
--
-- Profile fields (schema v1): `DailyRewards.Streak` is the number of claims made so far (the
-- sequence index), `DailyRewards.LastClaimDay` the UTC day of the last claim. Duplicate
-- protection is the ledger key `daily:<day>`.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

-- TUNABLE. A week of modest Coins and XP that repeats.
local SEQUENCE: { RewardLedger.Rewards } = {
	{ coins = 50 },
	{ coins = 60 },
	{ xp = 100 },
	{ coins = 80 },
	{ coins = 90 },
	{ xp = 150 },
	{ coins = 150 },
}
for _, reward in SEQUENCE do
	table.freeze(reward)
end
table.freeze(SEQUENCE)

export type Status = {
	enabled: boolean,
	claimable: boolean,
	claimedCount: number,
	nextIndex: number, -- 1-based position in the sequence
	nextReward: RewardLedger.Rewards,
	nextClaimAt: number, -- server time the next claim opens (now when claimable)
}

local DailyRewards = {}

DailyRewards.SEQUENCE = SEQUENCE

local function indexFor(claimed: number): number
	return claimed % #SEQUENCE + 1
end

function DailyRewards.status(
	profile: ProfileSchema.Profile,
	config: LiveConfig.Config,
	now: number
): Status
	local data = profile.DailyRewards
	local today = RewardClaim.day(now)
	local enabled = FeatureFlags.enabled(config.flags, "dailyRewards")
	local claimedToday = data.Streak > 0 and data.LastClaimDay >= today
	local index = indexFor(data.Streak)
	return {
		enabled = enabled,
		claimable = enabled and not claimedToday,
		claimedCount = data.Streak,
		nextIndex = index,
		nextReward = SEQUENCE[index],
		nextClaimAt = if claimedToday then (today + 1) * 86400 else now,
	}
end

function DailyRewards.claim(
	profile: ProfileSchema.Profile,
	config: LiveConfig.Config,
	now: number
): RewardClaim.ClaimResult
	local today = RewardClaim.day(now)
	local key = "daily:" .. today
	local status = DailyRewards.status(profile, config, now)
	if not status.enabled then
		return RewardClaim.denied(key, "dailyReward", "disabled")
	end
	if not status.claimable then
		return RewardClaim.denied(key, "dailyReward", "alreadyClaimed")
	end
	local result = RewardClaim.grant(profile, key, "dailyReward", status.nextReward, now)
	if result.ok then
		profile.DailyRewards.Streak += 1
		profile.DailyRewards.LastClaimDay = today
	end
	return result
end

return table.freeze(DailyRewards)
