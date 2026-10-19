--!strict
-- Personal milestones: one-time rewards for crossing a threshold on a server-recorded metric
-- (career wins, total pumpkin time, longest possession, a mode counter, best Mastery level,
-- account level). Metrics are read from the profile the server wrote, so a client can never
-- report progress. Each milestone pays once under `milestone:<id>` with source "milestone".
-- Only official matches feed the stats, so Customs cannot farm milestones.
--
-- Milestone content is data. The default list is the account-level ladder from
-- Economy/RetentionRewardConfig (`level_<n>`: modest Coins and, at some levels, a text-only title
-- from Catalog/LaunchCatalog); it ends at the last authored level, the account level does not.
-- Granted after every settled official match (Platform/PostMatch) and after a claim that levelled
-- the account (Platform/Handlers/RewardHandlers).

local Shared = script.Parent.Parent
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local FirstNight = require(script.Parent.FirstNight)
local IdentityGrants = require(script.Parent.IdentityGrants)
local MonsterMastery = require(script.Parent.MonsterMastery)

-- Metric ids:
--   career.<Field>            CareerStats field (Matches, Wins, Top3, Score, PossessionSeconds,
--                             LongestPossession, Steals, ForcedDrops...)
--   mode.<modeId>.<Counter>   CareerStats.PerMode counter (captures, banked...)
--   mastery.best              highest Monster Mastery level on any monster
--   level                     account level
export type Milestone = {
	id: string,
	metric: string,
	threshold: number,
	rewards: RewardLedger.Rewards,
}

local Milestones = {}

function Milestones.levelId(level: number): string
	return "level_" .. level
end

-- The account-level ladder as milestones (`level_<n>` on the `level` metric).
function Milestones.levelLadder(): { Milestone }
	local list: { Milestone } = {}
	for _, entry in RetentionRewardConfig.LEVEL_MILESTONES do
		local rewards: RewardLedger.Rewards = { coins = entry.coins }
		if entry.title then
			rewards.cosmetics = { entry.title }
		end
		table.insert(list, {
			id = Milestones.levelId(entry.level),
			metric = "level",
			threshold = entry.level,
			rewards = rewards,
		})
	end
	return list
end

Milestones.DEFAULT = table.freeze(Milestones.levelLadder())

function Milestones.metric(profile: ProfileSchema.Profile, metric: string): number
	if metric == "level" then
		return profile.Progression.Level
	elseif metric == "mastery.best" then
		local best = 0
		for _, track in profile.MonsterMastery do
			best = math.max(best, MonsterMastery.levelFor(track.XP))
		end
		return best
	end
	local field = string.match(metric, "^career%.(%w+)$")
	if field then
		local value = (profile.CareerStats :: any)[field]
		return if typeof(value) == "number" then value else 0
	end
	local mode, counter = string.match(metric, "^mode%.([%w_]+)%.(%w+)$")
	if mode and counter then
		local perMode = profile.CareerStats.PerMode[mode]
		return if perMode and typeof(perMode[counter]) == "number" then perMode[counter] else 0
	end
	return 0
end

function Milestones.validate(list: { Milestone }): { string }
	local problems = {}
	local seen: { [string]: boolean } = {}
	for _, milestone in list do
		if seen[milestone.id] or not string.match(milestone.id, "^[%w_]+$") then
			table.insert(problems, "bad or duplicate id " .. milestone.id)
		end
		seen[milestone.id] = true
		if milestone.threshold <= 0 then
			table.insert(problems, milestone.id .. ": threshold must be positive")
		end
		local known = milestone.metric == "level"
			or milestone.metric == "mastery.best"
			or string.match(milestone.metric, "^career%.%w+$") ~= nil
			or string.match(milestone.metric, "^mode%.[%w_]+%.%w+$") ~= nil
		if not known then
			table.insert(problems, milestone.id .. ": unknown metric " .. milestone.metric)
		end
		for _, problem in RewardClaim.problems(milestone.rewards, false) do
			table.insert(problems, milestone.id .. ": " .. problem)
		end
	end
	return problems
end

function Milestones.key(id: string): string
	return "milestone:" .. id
end

-- Progress for the Profile screen.
function Milestones.progress(
	profile: ProfileSchema.Profile,
	list: { Milestone }
): { { id: string, value: number, threshold: number, granted: boolean } }
	local out = {}
	for _, milestone in list do
		table.insert(out, {
			id = milestone.id,
			value = Milestones.metric(profile, milestone.metric),
			threshold = milestone.threshold,
			granted = RewardLedger.has(profile, Milestones.key(milestone.id)),
		})
	end
	return out
end

-- Grants every milestone the profile has reached and not yet received. Call after settlement.
-- Returns the ids granted now (empty on a replay). Also grants FIRST NIGHT (Meta/FirstNight, the
-- founder identity reward for reaching Level 2 in the launch window) here, the one hook both
-- server paths that move the level already call. It is not a milestone id: read it with
-- FirstNight.earned.
function Milestones.grantReached(
	profile: ProfileSchema.Profile,
	list: { Milestone },
	now: number
): { string }
	local granted = {}
	for _, milestone in list do
		if Milestones.metric(profile, milestone.metric) >= milestone.threshold then
			local result = RewardClaim.grant(
				profile,
				Milestones.key(milestone.id),
				"milestone",
				milestone.rewards,
				now
			)
			if result.ok then
				table.insert(granted, milestone.id)
			end
		end
	end
	FirstNight.grantIfEarned(profile, now)
	-- Earned identity cosmetics (Ranked titles, the First Night title): idempotent, same hook.
	IdentityGrants.reconcile(profile, nil, now)
	return granted
end

return table.freeze(Milestones)
