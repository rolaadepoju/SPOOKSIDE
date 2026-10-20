--!strict
-- The retention facts the Hub shows (query.hub `retention`, built by Platform/HubState): account
-- level and XP, the next level milestone, today's first-of-the-day bonuses and the challenge reset
-- times. Pure and read-only: built from the server's profile and clock, it never grants anything.
-- The challenge list itself is query.hub `quests` (ChallengeService.view).

local Shared = script.Parent.Parent
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local RewardLedger = require(Shared.Profile.RewardLedger)
local FirstNight = require(script.Parent.FirstNight)
local FirstOfDay = require(script.Parent.FirstOfDay)
local Milestones = require(script.Parent.Milestones)

export type NextMilestone = { level: number, coins: number, title: string? }

export type Status = {
	level: number,
	xp: number,
	xpToNext: number,
	nextMilestone: NextMilestone?, -- nil once every authored milestone is granted
	firstOfDay: FirstOfDay.Status & { enabled: boolean },
	challenges: { enabled: boolean, dailyResetsAt: number, weeklyResetsAt: number },
	-- The founder identity reward: earned, or still open for a Level 2 reached before closesAt.
	firstNight: FirstNight.Status,
}

local RetentionStatus = {}

-- The lowest level milestone above the player's level and not yet granted (a title is shown by its
-- display name). One already reached but not yet paid (Milestones.grantReached pays it at the next
-- settlement) is never offered as "next": a Level 5 card must not read "Next: Level 2".
function RetentionStatus.nextMilestone(
	profile: ProfileSchema.Profile,
	list: { Milestones.Milestone }?
): NextMilestone?
	local best: Milestones.Milestone? = nil
	local level = profile.Progression.Level
	for _, milestone in list or Milestones.DEFAULT do
		if
			milestone.metric == "level"
			and milestone.threshold > level
			and not RewardLedger.has(profile, Milestones.key(milestone.id))
			and (best == nil or milestone.threshold < (best :: Milestones.Milestone).threshold)
		then
			best = milestone
		end
	end
	if not best then
		return nil
	end
	local title: string? = nil
	for _, id in best.rewards.cosmetics or ({} :: { string }) do
		local item = LaunchCatalog.get(LaunchCatalog.DEFAULT, id)
		if item and item.kind == "title" then
			title = item.displayName
		end
	end
	return { level = best.threshold, coins = best.rewards.coins or 0, title = title }
end

function RetentionStatus.build(
	profile: ProfileSchema.Profile,
	now: number,
	flags: FeatureFlags.Flags
): Status
	local progression = profile.Progression
	local firstOfDay = FirstOfDay.status(profile, now) :: any
	firstOfDay.enabled = FeatureFlags.enabled(flags, "firstOfDayBonus")
	return {
		level = progression.Level,
		xp = progression.XP,
		xpToNext = Progression.xpToNext(progression.Level),
		nextMilestone = RetentionStatus.nextMilestone(profile),
		firstOfDay = firstOfDay,
		challenges = {
			enabled = FeatureFlags.enabled(flags, "challenges"),
			dailyResetsAt = ChallengeService.expiresAt("daily", now),
			weeklyResetsAt = ChallengeService.expiresAt("weekly", now),
		},
		firstNight = FirstNight.status(profile, now),
	}
end

return table.freeze(RetentionStatus)
