--!strict
-- Playtime rewards: eligible seconds accrue into a daily UTC bucket; milestones pay once per day.
-- The server feeds `accrue` from its own clock (never a client-reported duration), excludes AFK
-- time through `isAfk`, and Meta/ProgressionPolicy excludes Customs, so official playtime cannot
-- be farmed in a private Custom.
--
-- Profile fields (schema v1): `PlaytimeRewards.Day` (the bucket's UTC day), `.Seconds` (eligible
-- seconds that day) and `.Claimed` (milestone ids claimed that day). Ledger key
-- `playtime:<day>:<milestone>`.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProgressionPolicy = require(script.Parent.ProgressionPolicy)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Milestone = { id: string, seconds: number, rewards: RewardLedger.Rewards }

-- TUNABLE.
local MILESTONES: { Milestone } = {
	{ id = "m10", seconds = 600, rewards = { coins = 25 } },
	{ id = "m30", seconds = 1800, rewards = { coins = 50 } },
	{ id = "m60", seconds = 3600, rewards = { coins = 75 } },
	{ id = "m120", seconds = 7200, rewards = { xp = 200 } },
}
for _, milestone in MILESTONES do
	table.freeze(milestone.rewards)
	table.freeze(milestone)
end
table.freeze(MILESTONES)

local PlaytimeRewards = {}

PlaytimeRewards.MILESTONES = MILESTONES
PlaytimeRewards.MAX_TICK = 60 -- seconds credited per accrue call at most (server heartbeat)

-- AFK hook: no gameplay or menu input for `playtime.afkSeconds`.
function PlaytimeRewards.isAfk(lastInputAt: number, config: LiveConfig.Config, now: number): boolean
	return now - lastInputAt >= config.settings.playtime.afkSeconds
end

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

-- Credits up to MAX_TICK eligible seconds. Returns the seconds credited.
function PlaytimeRewards.accrue(
	profile: ProfileSchema.Profile,
	seconds: number,
	activity: ProgressionPolicy.Activity,
	afk: boolean,
	now: number
): number
	PlaytimeRewards.roll(profile, now)
	if afk or seconds ~= seconds or seconds <= 0 then
		return 0
	end
	if not ProgressionPolicy.allows(activity, "PlaytimeRewards") then
		return 0
	end
	local credited = math.min(seconds, PlaytimeRewards.MAX_TICK)
	profile.PlaytimeRewards.Seconds += credited
	return credited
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
