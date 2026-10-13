--!strict
-- RolaWorks group rewards. The server verifies membership itself (`Player:IsInGroup` /
-- `GetRankInGroup`, read fresh) and passes the facts in; the client never reports membership.
-- Claims are idempotent ledger grants:
--   group:rolaworks:founding        one-time founding/join reward
--   group:rolaworks:<milestoneId>   future milestone rewards (community goals, anniversaries)
-- No competitive power: Coins, titles, banners or cosmetics only (RewardClaim).
--
-- The group id lives in live config (`group.rolaworksGroupId`). It is 0 until the developer sets
-- the real id, and every claim fails closed while it is unset.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(script.Parent.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type GroupFacts = {
	groupId: number, -- the group the server checked
	member: boolean,
	rank: number, -- 0 when not a member
	verifiedAt: number,
}

export type GroupReward = {
	id: string,
	minRank: number,
	rewards: RewardLedger.Rewards,
	-- Optional claim window (server time). Founding rewards may close after launch.
	opensAt: number?,
	closesAt: number?,
}

-- Milestone rewards are added to Economy/MetaRewardConfig as they are announced.
local REWARDS: { GroupReward } = MetaRewardConfig.GROUP :: any

local GroupRewards = {}

GroupRewards.REWARDS = REWARDS
GroupRewards.MAX_FACT_AGE = 300

function GroupRewards.get(id: string, catalog: { GroupReward }?): GroupReward?
	for _, reward in catalog or REWARDS do
		if reward.id == id then
			return reward
		end
	end
	return nil
end

function GroupRewards.keyFor(id: string): string
	return "group:rolaworks:" .. id
end

function GroupRewards.claim(
	profile: ProfileSchema.Profile,
	rewardId: string,
	facts: GroupFacts,
	config: LiveConfig.Config,
	now: number,
	catalog: { GroupReward }?
): RewardClaim.ClaimResult
	local key = GroupRewards.keyFor(rewardId)
	if not FeatureFlags.enabled(config.flags, "groupRewards") then
		return RewardClaim.denied(key, "group", "disabled")
	end
	local groupId = config.settings.group.rolaworksGroupId
	if groupId == 0 then
		return RewardClaim.denied(key, "group", "groupNotConfigured")
	end
	local reward = GroupRewards.get(rewardId, catalog)
	if not reward then
		return RewardClaim.denied(key, "group", "unknownReward")
	end
	if
		facts.groupId ~= groupId
		or now < facts.verifiedAt
		or now - facts.verifiedAt > GroupRewards.MAX_FACT_AGE
	then
		return RewardClaim.denied(key, "group", "reverify")
	end
	if not facts.member or facts.rank < reward.minRank then
		return RewardClaim.denied(key, "group", "notMember")
	end
	if (reward.opensAt and now < reward.opensAt) or (reward.closesAt and now > reward.closesAt) then
		return RewardClaim.denied(key, "group", "outsideWindow")
	end
	return RewardClaim.grant(profile, key, "group", reward.rewards, now)
end

return table.freeze(GroupRewards)
