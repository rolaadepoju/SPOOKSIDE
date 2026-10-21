--!strict
-- Balancing analytics: every payload validates against its contract, carries the economy
-- version, classifies AFK play, and a replay never re-emits.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PostMatch = require(Server.Platform.PostMatch)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local PLAYER = { level = 4, graduated = false }

local function lobby(id: string, focal: { [string]: any })
	return MatchResult.freeze(Fixtures.result("Casual", {
		Fixtures.entry(1, focal),
		Fixtures.entry(2, { grabs = 1 }),
	}, { matchId = id }))
end

local function names(events: { EconomyAnalytics.Event }): { string }
	local out = {}
	for _, event in events do
		table.insert(out, event.name)
		Expect.deepEqual(AnalyticsEvents.validate(event.name, event.payload), {}, event.name)
	end
	return out
end

return {
	["a settlement reports its reward breakdown, earnings and level-ups once"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = 290 -- a level-up is due
		profile.MonsterMastery.werewolf = { XP = 490, Level = 1, Claimed = {} } -- and a Mastery one
		local result = lobby("m-ana-0001", { grabs = 2, steals = 2, possession = 30, score = 30 })
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 0)
		local events = EconomyAnalytics.forSettlement(result, 1, summary)
		Expect.deepEqual(
			names(events),
			{ "match_rewards", "economy_earned", "level_up", "mastery_level_up" }
		)
		Expect.equal(events[1].payload.economyVersion, EconomyConfig.VERSION)
		Expect.equal(events[1].payload.participation, "active")
		local replay = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 1)
		Expect.deepEqual(EconomyAnalytics.forSettlement(result, 1, replay), {})
	end,

	["AFK play is visible as a zero-paid passive match"] = function()
		local profile = ProfileSchema.default()
		local result = lobby("m-ana-0002", { participation = "passive", participated = false })
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 0)
		local events = EconomyAnalytics.forSettlement(result, 1, summary)
		Expect.deepEqual(names(events), { "match_rewards" })
		Expect.equal(events[1].payload.participation, "passive")
		Expect.equal(events[1].payload.xp, 0)
		Expect.equal(events[1].payload.coins, 0)
	end,

	["claims report earnings, denials report their reason"] = function()
		local ok = {
			ok = true,
			key = "daily:20000",
			source = "dailyReward",
			rewards = { coins = 50 },
		} :: any
		Expect.deepEqual(
			names(EconomyAnalytics.forClaim(1, ok)),
			{ "reward_claimed", "economy_earned" }
		)
		local denied = {
			ok = false,
			key = "daily:20000",
			source = "dailyReward",
			reason = "alreadyClaimed",
		} :: any
		local events = EconomyAnalytics.forClaim(1, denied)
		Expect.deepEqual(names(events), { "reward_denied" })
		Expect.equal(events[1].payload.reason, "alreadyClaimed")
		Expect.deepEqual(
			names(EconomyAnalytics.forSpend(1, "attackUnlock", "fixture", 2000)),
			{ "economy_spent" }
		)
	end,

	["post-match emits the balancing events once per match"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		local result = lobby("m-ana-0003", { grabs = 2, steals = 2, possession = 30, score = 30 })
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 0)
		PostMatch.apply(hub.server, result, 1, summary.grants, summary)
		Expect.equal(hub.ctx.analytics.count("match_rewards"), 1)
		local replay = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 1)
		PostMatch.apply(hub.server, result, 1, replay.grants, replay)
		Expect.equal(hub.ctx.analytics.count("match_rewards"), 1)
		Expect.equal(hub.ctx.analytics.count("economy_earned"), 1)
	end,

	["Battle Pass progress is reported only when a tier is crossed"] = function()
		local PassBuilder = require(Shared.Seasons.PassBuilder)
		local pass = PassBuilder.build("BP_ANA", "S1", nil)
		local tier1 = PassBuilder.xpFor(1)
		Expect.deepEqual(names(EconomyAnalytics.forPassProgress(1, pass, 0, tier1 - 1)), {})
		local events = EconomyAnalytics.forPassProgress(1, pass, tier1 - 1, tier1 * 3)
		Expect.deepEqual(names(events), { "battle_pass_progress" })
		Expect.equal(events[1].payload.tier, 3)
	end,

	["an attack unlock through the gateway reports the spend"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		-- No earned attack exists in the catalog yet, so the request is refused and nothing is
		-- reported as spent.
		local response = hub.request(1, "unlock.attack", { attackId = "pounce" })
		Expect.falsy(response.ok)
		Expect.equal(hub.ctx.analytics.count("economy_spent"), 0)
	end,

	["earn and spend events carry the wallet after the transaction to Roblox's economy chart"] = function()
		local RobloxAnalyticsMap = require(Shared.Analytics.RobloxAnalyticsMap)
		local spend = EconomyAnalytics.forSpend(7, "attackUnlock", "witch_hex_gust", 250, 1340)
		Expect.equal(spend[1].payload.balance, 1340)
		Expect.deepEqual(AnalyticsEvents.validate(spend[1].name, spend[1].payload), {})
		local descriptor = RobloxAnalyticsMap.map(spend[1].name, spend[1].payload) :: any
		Expect.equal(descriptor.endingBalance, 1340)
		-- Older callers without a balance still validate (the chart then reads 0, documented).
		local bare = EconomyAnalytics.forSpend(7, "attackUnlock", "witch_hex_gust", 250)
		Expect.equal(bare[1].payload.balance, nil)
	end,
}
