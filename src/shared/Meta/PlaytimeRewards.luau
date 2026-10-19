--!strict
-- Playtime rewards (docs/architecture/ECONOMY.md §9.2): milestones of ACTIVE OFFICIAL MATCH TIME in
-- one UTC day, each paid once per day. Time is credited from the settled match result, never from
-- presence: only an entry that earned match rewards (finished, active participation, an official
-- match, so never a Custom) adds its played seconds. Leaving the game open in the Hub, idling in a
-- match with an anti-AFK jiggler or farming a private Custom adds nothing.
--
-- Profile fields (schema v1): `PlaytimeRewards.Day` (the bucket's UTC day), `.Seconds` (eligible
-- seconds that day) and `.Claimed` (milestone ids claimed that day). Ledger keys
-- `playtime:<day>:<milestone>` (claims) and `match:<MatchId>:playtime` (one credit per match).

local Shared = script.Parent.Parent
local Eligibility = require(Shared.Match.Eligibility)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewards = require(Shared.Match.MatchRewards)
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProgressionPolicy = require(script.Parent.ProgressionPolicy)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Milestone = { id: string, seconds: number, rewards: RewardLedger.Rewards }

-- Economy/MetaRewardConfig.
local MILESTONES: { Milestone } = MetaRewardConfig.PLAYTIME_MILESTONES

local PlaytimeRewards = {}

PlaytimeRewards.MILESTONES = MILESTONES

-- Starts a new bucket when the UTC day changed.
function PlaytimeRewards.roll(profile: ProfileSchema.Profile, now: number)
	local data = profile.PlaytimeRewards
	local today = RewardClaim.day(now)
	if data.Day ~= today then
		data.Day = today
		data.Seconds = 0
		data.Claimed = {}
	end
end

function PlaytimeRewards.matchKey(matchId: string): string
	return "match:" .. matchId .. ":playtime"
end

-- Credits one settled match's active play time to today's bucket, once per match. `grants` is the
-- settlement's Eligibility result: only an entry that earned XP counts, and its seconds are scaled
-- by the same engagement factor as its match reward (Match/MatchRewards), so a token action per
-- match does not buy full playtime. Returns seconds credited.
function PlaytimeRewards.creditMatch(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result,
	entry: MatchResult.Entry,
	grants: Eligibility.Grants,
	now: number
): number
	PlaytimeRewards.roll(profile, now)
	if
		not grants.xp
		or grants.practice -- an uncontested round, Yard onboarding included, credits no playtime
		or not ProgressionPolicy.allowsMatch(result.matchType, "PlaytimeRewards")
	then
		return 0
	end
	local cap = math.min(MatchResult.durationSeconds(result), MetaRewardConfig.PLAYTIME_MATCH_CAP)
	local seconds =
		math.floor(math.clamp(entry.playedSeconds, 0, cap) * MatchRewards.engagement(entry))
	if seconds <= 0 then
		return 0
	end
	if
		not RewardLedger.grant(profile, PlaytimeRewards.matchKey(result.matchId), "match", {}, now)
	then
		return 0 -- this match was already credited
	end
	profile.PlaytimeRewards.Seconds += seconds
	return seconds
end

function PlaytimeRewards.milestone(id: string): Milestone?
	for _, milestone in MILESTONES do
		if milestone.id == id then
			return milestone
		end
	end
	return nil
end

function PlaytimeRewards.claim(
	profile: ProfileSchema.Profile,
	milestoneId: string,
	config: LiveConfig.Config,
	now: number
): RewardClaim.ClaimResult
	PlaytimeRewards.roll(profile, now)
	local data = profile.PlaytimeRewards
	local key = string.format("playtime:%d:%s", data.Day, milestoneId)
	if not FeatureFlags.enabled(config.flags, "playtimeRewards") then
		return RewardClaim.denied(key, "playtime", "disabled")
	end
	local milestone = PlaytimeRewards.milestone(milestoneId)
	if not milestone then
		return RewardClaim.denied(key, "playtime", "unknownMilestone")
	end
	if data.Seconds < milestone.seconds then
		return RewardClaim.denied(key, "playtime", "notReached")
	end
	if data.Claimed[milestoneId] then
		return RewardClaim.denied(key, "playtime", "alreadyClaimed")
	end
	local result = RewardClaim.grant(profile, key, "playtime", milestone.rewards, now)
	if result.ok then
		data.Claimed[milestoneId] = true
	end
	return result
end

return table.freeze(PlaytimeRewards)
