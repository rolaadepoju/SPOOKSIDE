--!strict
-- What the platform does for one player after their match is settled (MatchSettlement is the
-- match service's job). One call, in this order, all idempotent per match:
--   challenges (semantic events, once per match) → Mastery level sync → milestones →
--   leaderboard writes → analytics.
-- Custom matches pass straight through: every step asks ProgressionPolicy and does nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ChallengeService = require(Shared.Challenges.ChallengeService)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local Milestones = require(Shared.Meta.Milestones)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local LeaderboardWriter = require(script.Parent.LeaderboardWriter)
local PlatformServer = require(script.Parent.PlatformServer)

export type Outcome = {
	challengesCompleted: { string },
	milestones: { string },
	masteryLevel: number?,
	leaderboardWrites: number,
}

local PostMatch = {}

function PostMatch.apply(
	server: PlatformServer.Server,
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants
): Outcome
	local outcome: Outcome =
		{ challengesCompleted = {}, milestones = {}, masteryLevel = nil, leaderboardWrites = 0 }
	if not ProgressionPolicy.isProgressionEligible(result.matchType) then
		return outcome
	end
	local ctx = server.ctx
	local entry = MatchResult.entryFor(result, userId)
	local now = ctx.clock.now()
	local ok = ctx.profiles.update(userId, function(profile)
		outcome.challengesCompleted =
			ChallengeService.applyMatch(profile, userId, result, grants, now)
		if entry and grants.mastery then
			outcome.masteryLevel = MonsterMastery.sync(profile, entry.monster)
		end
		outcome.milestones = Milestones.grantReached(profile, server.env.milestones, now)
		return nil
	end)
	if not ok then
		return outcome
	end
	local profile = ctx.profiles.get(userId)
	if profile then
		outcome.leaderboardWrites = LeaderboardWriter.submit(ctx, result, userId, grants, profile)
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
