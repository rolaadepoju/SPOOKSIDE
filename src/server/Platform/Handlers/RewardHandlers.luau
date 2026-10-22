--!strict
-- reward.* intents. Every claim runs the domain module inside ProfilePort.update on the
-- server-loaded profile; membership facts are read fresh on the server; reward values come from
-- server config. The client names WHICH reward, never what it is worth or whether it is owed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local DailyRewards = require(Shared.Meta.DailyRewards)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local GroupRewards = require(Shared.Entitlements.GroupRewards)
local Milestones = require(Shared.Meta.Milestones)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PremiumRewards = require(Shared.Entitlements.PremiumRewards)
local PromoRewards = require(Shared.Entitlements.PromoRewards)
local RankedMath = require(Shared.Ranked.RankedMath)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local LeaderboardWriter = require(script.Parent.Parent.LeaderboardWriter)
local MembershipService = require(script.Parent.Parent.MembershipService)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local PromoCampaigns = require(script.Parent.Parent.PromoCampaigns)

type Server = PlatformServer.Server

local RewardHandlers = {}

-- Runs `run` on the loaded profile and answers with a client code.
function RewardHandlers.claim(
	server: Server,
	userId: number,
	run: (any) -> RewardClaim.ClaimResult
): ErrorCodes.Result
	local profile, readOnly = server.ctx.profiles.get(userId)
	if not profile or readOnly then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local outcome: RewardClaim.ClaimResult? = nil
	local ok = server.ctx.profiles.update(userId, function(p)
		local claimed = run(p)
		outcome = claimed
		-- Claim XP that levelled the account pays the level milestones at once (each pays once,
		-- Meta/Milestones), instead of waiting for the next match.
		local levels = claimed.levels
		if claimed.ok and levels and levels.to > levels.from then
			Milestones.grantReached(p, server.env.milestones, server.ctx.clock.now())
		end
		return nil
	end)
	if not ok or not outcome then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local claimed = outcome :: RewardClaim.ClaimResult
	if not claimed.ok then
		for _, event in EconomyAnalytics.forClaim(userId, claimed) do
			server.ctx.analytics.emit(event.name, event.payload)
		end
		return ErrorCodes.failReason("reward", claimed.reason)
	end
	-- Acknowledge (and report) only what is saved. The claim record and the grant are one profile
	-- mutation: a failed save leaves both in memory for the autosave, so it can never pay twice.
	if not server.ctx.profiles.commit(userId) then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE")
	end
	for _, event in EconomyAnalytics.forClaim(userId, claimed, profile.Wallet.Coins) do
		server.ctx.analytics.emit(event.name, event.payload)
	end
	local pass = server.env.currentPass
	if claimed.passXp and pass then
		local xp = profile.BattlePass.XP
		for _, event in EconomyAnalytics.forPassProgress(userId, pass, xp - claimed.passXp, xp) do
			server.ctx.analytics.emit(event.name, event.payload)
		end
	end
	local levels = claimed.levels
	if levels and levels.to > levels.from then
		-- Claim XP levelled the account: the level board only moves when the level does.
		LeaderboardWriter.submitLevel(server.ctx, userId, profile)
	end
	return ErrorCodes.ok({ rewards = claimed.rewards })
end

-- reward.promo answer -> its analytics event (AnalyticsEvents promo_*).
local PROMO_OUTCOMES: { [string]: string } = {
	ok = "promo_success",
	PROMO_CODE_INVALID = "promo_invalid",
	REQUEST_INVALID = "promo_invalid",
	REWARD_ALREADY_CLAIMED = "promo_already_redeemed",
	PROMO_CODE_NOT_ACTIVE = "promo_not_active",
	PROMO_CODE_EXPIRED = "promo_expired",
}

local function now(server: Server): number
	return server.ctx.clock.now()
end

function RewardHandlers.routes(): { [string]: any }
	return {
		["reward.daily"] = {
			bucket = "reward",
			handler = function(server: Server, userId: number)
				return RewardHandlers.claim(server, userId, function(p)
					return DailyRewards.claim(p, server.live, now(server))
				end)
			end,
		},
		["reward.playtime"] = {
			bucket = "reward",
			handler = function(server: Server, userId: number, payload)
				return RewardHandlers.claim(server, userId, function(p)
					return PlaytimeRewards.claim(p, payload.milestoneId, server.live, now(server))
				end)
			end,
		},
		["reward.premium"] = {
			bucket = "reward",
			handler = function(server: Server, userId: number, payload)
				local ok, facts = MembershipService.premium(server.membership, userId)
				if not ok or not facts then
					return ErrorCodes.fail("REWARD_VERIFYING")
				end
				return RewardHandlers.claim(server, userId, function(p)
					return PremiumRewards.claim(p, payload.kind, facts, server.live, now(server))
				end)
			end,
		},
		["reward.group"] = {
			bucket = "reward",
			handler = function(server: Server, userId: number, payload)
				local groupId = server.live.settings.group.rolaworksGroupId
				if groupId == 0 then
					return ErrorCodes.fail("GROUP_NOT_CONFIGURED")
				end
				local ok, facts = MembershipService.group(server.membership, userId, groupId)
				if not ok or not facts then
					return ErrorCodes.fail("REWARD_VERIFYING")
				end
				return RewardHandlers.claim(server, userId, function(p)
					return GroupRewards.claim(p, payload.rewardId, facts, server.live, now(server))
				end)
			end,
		},
		["reward.promo"] = {
			bucket = "promo",
			handler = function(server: Server, userId: number, payload)
				local profile = server.ctx.profiles.get(userId)
				if not profile then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				local groupId = server.live.settings.group.rolaworksGroupId
				local member = false
				if groupId ~= 0 then
					local ok, facts = MembershipService.group(server.membership, userId, groupId)
					member = ok and facts ~= nil and facts.member
				end
				local facts: PromoRewards.PlayerFacts = {
					level = profile.Progression.Level,
					groupMember = member,
					rankedSeasonId = profile.Ranked.SeasonId,
					peakRankOrder = RankedMath.rankOrder(profile.Ranked.PeakRank),
				}
				-- Low-cardinality analytics: never the typed text; a known code only by its
				-- controlled id (Platform/PromoCampaigns.ANALYTICS_IDS).
				local claimKey: string? = nil
				local result = RewardHandlers.claim(server, userId, function(p)
					local claimed = PromoRewards.redeem(
						p,
						payload.code,
						facts,
						server.live,
						now(server),
						server.env.campaigns
					)
					claimKey = claimed.key
					return claimed
				end)
				local kind = (if claimKey then PromoCampaigns.ANALYTICS_IDS[claimKey] else nil)
					or "unknown"
				local outcome = PROMO_OUTCOMES[if result.ok then "ok" else tostring(result.code)]
					or "promo_failed"
				local analytics = server.ctx.analytics
				analytics.emit("promo_attempt", { userId = userId, kind = kind })
				analytics.emit(outcome, { userId = userId, kind = kind })
				return result
			end,
		},
		["reward.battlePass"] = {
			bucket = "reward",
			flag = "battlePass",
			handler = function(server: Server, userId: number, payload)
				local pass = server.env.currentPass
				if not pass then
					return ErrorCodes.fail("FEATURE_DISABLED")
				end
				return RewardHandlers.claim(server, userId, function(p)
					BattlePass.ensureSeason(p, pass)
					return BattlePass.claim(
						p,
						pass,
						payload.tier,
						payload.track,
						server.live,
						now(server)
					)
				end)
			end,
		},
		["reward.challenge"] = {
			bucket = "reward",
			handler = function(server: Server, userId: number, payload)
				local pass = if FeatureFlags.enabled(server.live.flags, "battlePass")
					then server.env.currentPass
					else nil
				return RewardHandlers.claim(server, userId, function(p)
					return ChallengeService.claim(
						p,
						userId,
						payload.challengeId,
						server.live,
						now(server),
						nil,
						pass
					)
				end)
			end,
		},
	}
end

return table.freeze(RewardHandlers)
