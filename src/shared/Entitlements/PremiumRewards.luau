--!strict
-- Roblox Premium rewards (PRODUCT_BLUEPRINT.md §11). Cosmetic or modest Coins only: never an RP
-- multiplier, a Ranked advantage or a stronger attack (RewardClaim rejects attacks, and the
-- reward shape cannot express RP or multipliers).
--
-- Membership is a FACT the server reads fresh from `Player.MembershipType` and passes in with
-- the time it was read. It is never saved on the profile and never trusted when stale, so a
-- lapsed membership stops paying the next period. What is stored is only what was claimed:
--   premium:<YYYY-MM>          the monthly reward
--   premium:welcome            a one-time welcome reward

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(script.Parent.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type MembershipFacts = {
	premium: boolean, -- Player.MembershipType == Enum.MembershipType.Premium, read by the server
	verifiedAt: number, -- server time of that read
}

export type Kind = "monthly" | "welcome"

-- Modest Coins; cosmetic ids join when the cosmetic catalog exists. Economy/MetaRewardConfig.
local REWARDS: { [Kind]: RewardLedger.Rewards } = MetaRewardConfig.PREMIUM :: any

local PremiumRewards = {}

PremiumRewards.REWARDS = REWARDS

function PremiumRewards.isVerified(
	facts: MembershipFacts,
	config: LiveConfig.Config,
	now: number
): boolean
	return facts.premium
		and now >= facts.verifiedAt
		and now - facts.verifiedAt <= config.settings.premium.verifyMaxAgeSeconds
end

function PremiumRewards.keyFor(kind: Kind, now: number): string
	return if kind == "monthly" then "premium:" .. RewardClaim.month(now) else "premium:welcome"
end

function PremiumRewards.claim(
	profile: ProfileSchema.Profile,
	kind: Kind,
	facts: MembershipFacts,
	config: LiveConfig.Config,
	now: number
): RewardClaim.ClaimResult
	local key = PremiumRewards.keyFor(kind, now)
	if not FeatureFlags.enabled(config.flags, "premiumRewards") then
		return RewardClaim.denied(key, "premium", "disabled")
	end
	local rewards = REWARDS[kind]
	if not rewards then
		return RewardClaim.denied(key, "premium", "unknownReward")
	end
	if not facts.premium then
		return RewardClaim.denied(key, "premium", "notMember")
	end
	if not PremiumRewards.isVerified(facts, config, now) then
		return RewardClaim.denied(key, "premium", "reverify")
	end
	return RewardClaim.grant(profile, key, "premium", rewards, now)
end

return table.freeze(PremiumRewards)
