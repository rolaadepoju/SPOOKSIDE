--!strict
-- Analytics contracts for the platform and meta lanes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local RewardClaim = require(Shared.Entitlements.RewardClaim)

return {
	["platform and meta events validate against their contracts"] = function()
		local cases: { [string]: { [string]: any } } = {
			tutorial_started = { userId = 1, platform = "console" },
			queue_left = {
				userId = 1,
				queue = "ranked_keep",
				waitSeconds = 30,
				reason = "cancelled",
			},
			match_joined = {
				matchId = "m",
				userId = 1,
				matchType = "Casual",
				joinInProgress = true,
				partySize = 2,
			},
			match_abandoned = { matchId = "m", userId = 1, matchType = "Ranked", phase = "Live" },
			reconnect_attempt = { matchId = "m", userId = 1, matchType = "Ranked" },
			reconnect_result = {
				matchId = "m",
				userId = 1,
				success = false,
				reason = "windowExpired",
			},
			rank_changed = {
				userId = 1,
				seasonId = "S1",
				oldRank = "Gold I",
				newRank = "Platinum III",
			},
			challenge_completed = { userId = 1, challengeId = "w_win_5", period = "weekly" },
			custom_created = {
				userId = 1,
				mode = "keep_the_pumpkin",
				map = "greybox_arena",
				maxPlayers = 8,
			},
		}
		for name, payload in cases do
			Expect.deepEqual(AnalyticsEvents.validate(name, payload), {}, name)
		end
	end,

	["Premium and group claims are reward_claimed with their source"] = function()
		local payload =
			RewardClaim.analytics(1, { ok = true, key = "premium:2026-10", source = "premium" })
		Expect.deepEqual(AnalyticsEvents.validate("reward_claimed", payload), {})
		-- No personal data beyond the UserId is accepted.
		Expect.equal(#AnalyticsEvents.validate("match_joined", {
			matchId = "m",
			userId = 1,
			matchType = "Casual",
			joinInProgress = false,
			displayName = "x",
		}), 1)
	end,
}
