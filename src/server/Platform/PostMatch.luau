--!strict
-- What the platform does for one player after their match is settled (MatchSettlement is the
-- match service's job). One call, in this order, all idempotent per match:
--   challenges (semantic events, once per match) → playtime credit → Mastery level sync →
--   milestones → leaderboard writes → analytics.
-- Custom matches pass straight through: every step asks ProgressionPolicy and does nothing.
--
-- Idempotency: challenges are guarded by `match:<id>:challenges`, playtime by
-- `match:<id>:playtime`, Mastery sync and milestones are naturally idempotent, and leaderboard
-- writes (some boards add) by `match:<id>:boards`, granted in the same profile update before any
-- write is sent. Calling apply twice for the same
-- match and player never pays or counts twice.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ChallengeService = require(Shared.Challenges.ChallengeService)
local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local Milestones = require(Shared.Meta.Milestones)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local RewardLedger = require(Shared.Profile.RewardLedger)
local LeaderboardWriter = require(script.Parent.LeaderboardWriter)
local PlatformServer = require(script.Parent.PlatformServer)

export type Outcome = {
	challengesCompleted: { string },
	milestones: { string },
	playtimeSeconds: number,
	masteryLevel: number?,
	leaderboardWrites: number,
}

local PostMatch = {}

function PostMatch.boardsKey(matchId: string): string
	return "match:" .. matchId .. ":boards"
end

-- `summary`: the settlement's own Summary when the caller has it; it feeds the balancing
-- analytics (reward breakdown, level-ups), which a replayed settlement never re-emits, and tells
-- the leaderboard step whether the account level moved.
function PostMatch.apply(
	server: PlatformServer.Server,
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants,
	summary: MatchSettlement.Summary?
): Outcome
	local outcome: Outcome = {
		challengesCompleted = {},
		milestones = {},
		playtimeSeconds = 0,
		masteryLevel = nil,
		leaderboardWrites = 0,
	}
	if not ProgressionPolicy.isProgressionEligible(result.matchType) then
		return outcome
	end
	local ctx = server.ctx
	local entry = MatchResult.entryFor(result, userId)
	local now = ctx.clock.now()
	local submitBoards = false
	local levelBefore: number? = nil
	local ok = ctx.profiles.update(userId, function(profile)
		levelBefore = profile.Progression.Level
		outcome.challengesCompleted =
			ChallengeService.applyMatch(profile, userId, result, grants, now)
		if entry then
			outcome.playtimeSeconds =
				PlaytimeRewards.creditMatch(profile, result, entry, grants, now)
		end
		if entry and grants.mastery then
			outcome.masteryLevel = MonsterMastery.sync(profile, entry.monster)
		end
		outcome.milestones = Milestones.grantReached(profile, server.env.milestones, now)
		if entry and (grants.leaderboards or grants.rp) then
			submitBoards =
				RewardLedger.grant(profile, PostMatch.boardsKey(result.matchId), "match", {}, now)
		end
		return nil
	end)
	if not ok then
		return outcome
	end
	local profile = ctx.profiles.get(userId)
	if profile and submitBoards then
		-- The level board is a `set` of the current level: skip it when this settlement proved
		-- the level did not move (settlement, then milestones in this step). Unknown → write.
		local levelChanged: boolean? = nil
		if summary and not summary.alreadySettled then
			local from = if summary.levels then summary.levels.from else levelBefore
			levelChanged = from ~= profile.Progression.Level
		end
		outcome.leaderboardWrites = LeaderboardWriter.submit(
			{ clock = ctx.clock, leaderboards = ctx.leaderboards },
			result,
			userId,
			grants,
			profile,
			{ levelChanged = levelChanged }
		)
	end
	if summary then
		for _, event in EconomyAnalytics.forSettlement(result, userId, summary) do
			ctx.analytics.emit(event.name, event.payload)
		end
		local pass = server.env.currentPass
		if pass and profile and summary.passXp and not summary.alreadySettled then
			local passXp = profile.BattlePass.XP
			for _, event in
				EconomyAnalytics.forPassProgress(userId, pass, passXp - summary.passXp, passXp)
			do
				ctx.analytics.emit(event.name, event.payload)
			end
		end
	end
	for _, id in outcome.challengesCompleted do
		ctx.analytics.emit("challenge_completed", {
			userId = userId,
			challengeId = id,
			period = if string.sub(id, 1, 2) == "w_" then "weekly" else "daily",
		})
	end
	return outcome
end

return table.freeze(PostMatch)
