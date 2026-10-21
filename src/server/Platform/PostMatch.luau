--!strict
-- What happens for one player after their match is settled (MatchSettlement is the match
-- service's job). One call, in this order, all idempotent per match:
--   challenges (semantic events, once per match) → playtime credit → Mastery level sync →
--   milestones → leaderboard writes → analytics.
-- Custom matches pass straight through: every step asks ProgressionPolicy and does nothing.
--
-- Idempotency: challenges are guarded by `match:<id>:challenges`, playtime by
-- `match:<id>:playtime`, Mastery sync and milestones are naturally idempotent, and leaderboard
-- writes (some boards add) by `match:<id>:boards`, granted in the same profile update before any
-- write is sent. Calling apply twice for the same match and player never pays or counts twice,
-- whichever server runs it (the Match server, or the owner applying a relayed settlement).
--
-- `run` takes only what the step needs, so it also runs where the platform is inert (Studio and
-- test places): there `localDeps` has no leaderboard port, so test places never write boards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ChallengeService = require(Shared.Challenges.ChallengeService)
local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local FirstNight = require(Shared.Meta.FirstNight)
local Milestones = require(Shared.Meta.Milestones)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local RewardLedger = require(Shared.Profile.RewardLedger)
local BattlePass = require(Shared.Seasons.BattlePass)
local BadgeAwarder = require(script.Parent.BadgeAwarder)
local BadgeRules = require(Shared.Meta.BadgeRules)
local LeaderboardWriter = require(script.Parent.LeaderboardWriter)
local PlatformServer = require(script.Parent.PlatformServer)
local Ports = require(script.Parent.Ports)

export type Outcome = {
	challengesCompleted: { string },
	milestones: { string },
	playtimeSeconds: number,
	masteryLevel: number?,
	leaderboardWrites: number,
}

export type Deps = {
	clock: Ports.Clock,
	profiles: Ports.ProfilePort,
	analytics: Ports.AnalyticsSink,
	leaderboards: Ports.LeaderboardPort?, -- nil: no board writes (inert/test places)
	milestones: { Milestones.Milestone },
	currentPass: BattlePass.Pass?,
	badges: BadgeAwarder.Awarder?, -- nil: no badges (inert/test places)
}

local PostMatch = {}

function PostMatch.boardsKey(matchId: string): string
	return "match:" .. matchId .. ":boards"
end

-- The step's dependencies on a platform server.
function PostMatch.deps(server: PlatformServer.Server): Deps
	return {
		clock = server.ctx.clock,
		profiles = server.ctx.profiles,
		analytics = server.ctx.analytics,
		leaderboards = server.ctx.leaderboards,
		milestones = server.env.milestones,
		currentPass = server.env.currentPass,
		badges = server.badges,
	}
end

-- Where the platform is inert (Studio, test places): profile progression and analytics only.
function PostMatch.localDeps(
	profiles: Ports.ProfilePort,
	analytics: Ports.AnalyticsSink,
	clock: Ports.Clock
): Deps
	return {
		clock = clock,
		profiles = profiles,
		analytics = analytics,
		leaderboards = nil,
		milestones = Milestones.DEFAULT,
		currentPass = nil,
		badges = nil,
	}
end

-- `summary`: the settlement's own Summary when the caller has it; it feeds the balancing
-- analytics (reward breakdown, level-ups), which a replayed settlement never re-emits, and tells
-- the leaderboard step whether the account level moved.
function PostMatch.run(
	deps: Deps,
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
	local entry = MatchResult.entryFor(result, userId)
	local now = deps.clock.now()
	local submitBoards = false
	local levelBefore: number? = nil
	local ok = deps.profiles.update(userId, function(profile)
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
		if grants.practice then
			-- A practice round pays no level milestones (they hold Coins). They are idempotent
			-- catch-ups: the next rewarded settlement or claim pays the levels reached. The First
			-- Night identity reward (no Coins) is still earned at Level 2.
			FirstNight.grantIfEarned(profile, now)
		else
			outcome.milestones = Milestones.grantReached(profile, deps.milestones, now)
		end
		if entry and deps.leaderboards and (grants.leaderboards or grants.rp) then
			submitBoards =
				RewardLedger.grant(profile, PostMatch.boardsKey(result.matchId), "match", {}, now)
		end
		return nil
	end)
	if not ok then
		return outcome
	end
	local profile = deps.profiles.get(userId)
	local boards = deps.leaderboards
	if profile and boards and submitBoards then
		-- The level board is a `set` of the current level: skip it when this settlement proved
		-- the level did not move (settlement, then milestones in this step). Unknown → write.
		local levelChanged: boolean? = nil
		if summary and not summary.alreadySettled then
			local from = if summary.levels then summary.levels.from else levelBefore
			levelChanged = from ~= profile.Progression.Level
		end
		outcome.leaderboardWrites = LeaderboardWriter.submit(
			{ clock = deps.clock, leaderboards = boards },
			result,
			userId,
			grants,
			profile,
			{ levelChanged = levelChanged }
		)
	end
	if summary then
		local balance = if profile then profile.Wallet.Coins else nil
		for _, event in EconomyAnalytics.forSettlement(result, userId, summary, balance) do
			deps.analytics.emit(event.name, event.payload)
		end
		local pass = deps.currentPass
		if pass and profile and summary.passXp and not summary.alreadySettled then
			local passXp = profile.BattlePass.XP
			for _, event in
				EconomyAnalytics.forPassProgress(userId, pass, passXp - summary.passXp, passXp)
			do
				deps.analytics.emit(event.name, event.payload)
			end
		end
	end
	for _, id in outcome.challengesCompleted do
		deps.analytics.emit("challenge_completed", {
			userId = userId,
			challengeId = id,
			period = if string.sub(id, 1, 2) == "w_" then "weekly" else "daily",
		})
	end
	-- Roblox badges, last: the settled facts (stats, level, Mastery) are in the profile now. The
	-- event exists only for an official, finished, actively played, non-practice round.
	local badges = deps.badges
	if badges then
		BadgeAwarder.notify(badges, userId, BadgeRules.settlementEvent(result, userId, grants))
	end
	return outcome
end

-- The step on a platform server (Hub, Beginner, Match).
function PostMatch.apply(
	server: PlatformServer.Server,
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants,
	summary: MatchSettlement.Summary?
): Outcome
	return PostMatch.run(PostMatch.deps(server), result, userId, grants, summary)
end

return table.freeze(PostMatch)
