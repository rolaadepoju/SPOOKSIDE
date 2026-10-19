--!strict
-- Arrival routing and graduation, reward claims through the gateway, membership verification,
-- purchase receipts and live config loading.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ArrivalRouter = require(Platform.ArrivalRouter)
local LiveConfigLoader = require(Platform.LiveConfigLoader)
local PlatformRuntime = require(Platform.PlatformRuntime)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local PurchaseEntitlements = require(Platform.PurchaseEntitlements)

local REWARDS_ON = {
	premiumRewards = true,
	groupRewards = true,
	promoRewards = true,
	dailyRewards = true,
	battlePass = true,
}

local PASS = {
	id = "bp_S1",
	seasonId = "S1",
	tiers = {
		{ tier = 1, xp = 0, free = { coins = 10 }, premium = { coins = 50 } },
	},
}

return {
	["Beginner: level 4 stays, earns level 5 mid-match, graduates only after the match"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		local profile = beginner.join(1, function(p)
			p.Progression.Level = 4
		end)
		Expect.equal(ArrivalRouter.decide(beginner.ctx, 1, "Beginner").action, "stay")
		profile.Progression.Level = 5 -- reached during the match
		local facts = PlayerRouting.factsFromProfile(profile, false)
		Expect.equal(PlayerRouting.duringBeginnerMatch(facts, "Live").destination, "Stay")
		-- Match closed: the server routes them to the Hub with the graduation sequence.
		local decision = PlatformRuntime.route(beginner.server, 1)
		Expect.equal(decision.purpose, "graduation")
		Expect.equal(beginner.ctx.teleport.calls[1].target.placeId, 102)
		Expect.falsy(profile.Beginner.Graduated) -- set only when the Hub plays the sequence
	end,

	["a failed graduation teleport changes nothing; the next attempt still reaches the Hub"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		local profile = beginner.join(1, function(p)
			p.Progression.Level = 5
		end)
		beginner.ctx.teleport.fail = true
		local decision = PlatformRuntime.route(beginner.server, 1)
		Expect.equal(decision.action, "stay")
		Expect.falsy(profile.Beginner.Graduated)
		Expect.equal(profile.Progression.Level, 5)
		beginner.ctx.teleport.fail = false
		Expect.truthy(beginner.request(1, "hub.return", {}).ok)
		Expect.equal(
			beginner.ctx.teleport.calls[#beginner.ctx.teleport.calls].data.purpose,
			"graduation"
		)
		-- On the Hub, the pending sequence is announced; Graduated is set when it completes.
		local hub = Fakes.platform()
		local there = hub.join(1, function(p)
			p.Progression.Level = 5
		end)
		Expect.equal(PlatformRuntime.route(hub.server, 1).runGraduation, true)
		Expect.equal(hub.ctx.analytics.count("hub_entered"), 1)
		Expect.truthy(hub.ctx.push.last(1, "graduation"))
		Expect.truthy(PlayerRouting.completeGraduation(there, hub.ctx.clock.now()))
	end,

	["Beginner players cannot leave to the Hub; Hub players under 5 are sent to Beginner"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(1, function(p)
			p.Progression.Level = 3
		end)
		Expect.equal(beginner.request(1, "hub.return", {}).code, "NOT_AVAILABLE_HERE")
		local hub = Fakes.platform()
		hub.join(2, function(p)
			p.Progression.Level = 2
		end)
		Expect.equal(ArrivalRouter.decide(hub.ctx, 2, "Hub").purpose, "toBeginner")
		hub.join(3, function(p)
			p.Progression.Level = 30
			p.Beginner.Graduated = true
		end)
		Expect.equal(ArrivalRouter.decide(hub.ctx, 3, "Hub").action, "stay")
	end,

	["routing waits for the profile and survives a reconnect-store outage"] = function()
		local router = Fakes.platform({ role = "Router" })
		router.ctx.players.join(1)
		Expect.equal(ArrivalRouter.decide(router.ctx, 1, "Router").action, "wait")
		router.ctx.profiles.add(1)
		router.ctx.stores.reconnect.down = true
		local decision = ArrivalRouter.decide(router.ctx, 1, "Router")
		Expect.equal(decision.purpose, "toBeginner")
		Expect.truthy(decision.degraded)
	end,

	["Premium: verified now → granted once; duplicates and failed checks refused"] = function()
		local hub = Fakes.platform({ flags = REWARDS_ON })
		hub.join(1)
		hub.join(2)
		hub.ctx.premium.members[1] = true
		local first = hub.request(1, "reward.premium", { kind = "monthly" })
		Expect.truthy(first.ok)
		Expect.equal(
			hub.request(1, "reward.premium", { kind = "monthly" }).code,
			"REWARD_ALREADY_CLAIMED"
		)
		Expect.equal(
			hub.request(2, "reward.premium", { kind = "monthly" }).code,
			"REWARD_NOT_ELIGIBLE"
		)
		hub.ctx.premium.down = true
		Expect.equal(
			hub.request(1, "reward.premium", { kind = "welcome" }).code,
			"REWARD_VERIFYING"
		)
		Expect.equal(hub.ctx.analytics.count("reward_claimed"), 1)
		-- The profile never stores membership.
		local profile = hub.ctx.profiles.get(1)
		for key in profile do
			Expect.falsy(string.find(string.lower(key), "premium", 1, true), key)
		end
	end,

	["Group: an operator-cleared id (0) is a clean unavailable result with no lookup"] = function()
		local hub =
			Fakes.platform({ flags = REWARDS_ON, settings = { ["group.rolaworksGroupId"] = 0 } })
		hub.join(1)
		hub.ctx.groups.ranks[1] = 5
		local result = hub.request(1, "reward.group", { rewardId = "founding" })
		Expect.equal(result.code, "GROUP_NOT_CONFIGURED")
		Expect.equal(hub.ctx.profiles.get(1).Wallet.Coins, 0)
	end,

	["Group: configured id verifies on the server; API failure never fakes success"] = function()
		local hub =
			Fakes.platform({ flags = REWARDS_ON, settings = { ["group.rolaworksGroupId"] = 4242 } })
		hub.join(1)
		hub.join(2)
		hub.ctx.groups.ranks[1] = 1
		Expect.truthy(hub.request(1, "reward.group", { rewardId = "founding" }).ok)
		Expect.equal(
			hub.request(1, "reward.group", { rewardId = "founding" }).code,
			"REWARD_ALREADY_CLAIMED"
		)
		Expect.equal(
			hub.request(2, "reward.group", { rewardId = "founding" }).code,
			"REWARD_NOT_ELIGIBLE"
		)
		hub.ctx.groups.down = true
		hub.join(3)
		Expect.equal(
			hub.request(3, "reward.group", { rewardId = "founding" }).code,
			"REWARD_VERIFYING"
		)
	end,

	["promo codes: provenance, duplicate refusal and brute-force limits"] = function()
		local env = Fakes.platform().server.env
		env.campaigns = {
			{
				key = "promo:Launch2026",
				source = "code",
				code = "LAUNCH2026",
				rewards = { coins = 100 },
			},
		} :: any
		local hub = Fakes.platform({ flags = REWARDS_ON, env = env })
		hub.join(1)
		Expect.truthy(hub.request(1, "reward.promo", { code = "launch-2026" }).ok)
		Expect.equal(hub.ctx.profiles.get(1).Entitlements["promo:Launch2026"].Source, "code")
		Expect.equal(
			hub.request(1, "reward.promo", { code = "LAUNCH2026" }).code,
			"REWARD_ALREADY_CLAIMED"
		)
		Expect.equal(
			hub.request(1, "reward.promo", { code = "WRONG123" }).code,
			"PROMO_CODE_INVALID"
		)
		Expect.equal(hub.request(1, "reward.promo", { code = "WRONG124" }).code, "RATE_LIMITED")
	end,

	["Battle Pass: premium track needs a receipt; the claim intent cannot buy it"] = function()
		local env = Fakes.platform().server.env
		env.currentPass = PASS :: any
		env.products = { [555] = { kind = "battlePassPremium" } }
		local hub = Fakes.platform({ flags = REWARDS_ON, env = env })
		hub.join(1)
		Expect.truthy(hub.request(1, "reward.battlePass", { tier = 1, track = "free" }).ok)
		Expect.equal(
			hub.request(1, "reward.battlePass", { tier = 1, track = "premium" }).code,
			"PREMIUM_REQUIRED"
		)
		local receipt = { PlayerId = 1, ProductId = 555, PurchaseId = "rcpt-1" }
		local decision = PurchaseEntitlements.process(hub.ctx, env, receipt)
		Expect.equal(decision, "granted")
		Expect.equal(PurchaseEntitlements.process(hub.ctx, env, receipt), "granted") -- redelivery: no double grant
		-- One save for the free claim, one for the receipt, one for its re-delivery.
		Expect.equal(hub.ctx.profiles.commits, 3)
		Expect.truthy(hub.request(1, "reward.battlePass", { tier = 1, track = "premium" }).ok)
		Expect.equal(hub.ctx.profiles.get(1).Wallet.Coins, 60)
	end,

	["purchases are acknowledged only after a successful save; unknown products wait"] = function()
		local env = Fakes.platform().server.env
		env.products = { [777] = { kind = "cosmetics", cosmetics = { "banner_test" } } }
		env.isCosmetic = function(id)
			return id == "banner_test"
		end
		local hub = Fakes.platform({ env = env })
		hub.join(1)
		Expect.deepEqual({
			PurchaseEntitlements.process(
				hub.ctx,
				env,
				{ PlayerId = 1, ProductId = 999, PurchaseId = "r-0" }
			),
		}, { "notProcessed", "unknownProduct" })
		Expect.deepEqual({
			PurchaseEntitlements.process(
				hub.ctx,
				env,
				{ PlayerId = 50, ProductId = 777, PurchaseId = "r-1" }
			),
		}, { "notProcessed", "profileNotLoaded" })
		hub.ctx.profiles.commitFails = true
		Expect.equal(
			PurchaseEntitlements.process(
				hub.ctx,
				env,
				{ PlayerId = 1, ProductId = 777, PurchaseId = "r-2" }
			),
			"notProcessed"
		)
		hub.ctx.profiles.commitFails = false
		Expect.equal(
			PurchaseEntitlements.process(
				hub.ctx,
				env,
				{ PlayerId = 1, ProductId = 777, PurchaseId = "r-2" }
			),
			"granted"
		)
		Expect.truthy(hub.ctx.profiles.get(1).Inventory.Cosmetics.banner_test)
		Expect.deepEqual(
			PurchaseEntitlements.validate(
				{ [1] = { kind = "cosmetics", cosmetics = { "nope" } } } :: any,
				env.isCosmetic
			),
			{ "1: unknown cosmetic nope" }
		)
	end,

	["live config: versioned overrides validate; outages and bad documents fall back to defaults"] = function()
		local loaded = LiveConfigLoader.load({
			load = function()
				return true,
					{
						version = 3,
						flags = { ranked = false },
						settings = { ["ranked.minLevel"] = 12, ["bogus.key"] = 1 },
					}
			end,
		})
		Expect.equal(loaded.version, 3)
		Expect.equal(loaded.source, "remote")
		Expect.equal(loaded.config.flags.ranked, false)
		Expect.equal(loaded.config.settings.ranked.minLevel, 12)
		Expect.equal(#loaded.problems, 1)
		local down = LiveConfigLoader.load({
			load = function()
				return false, nil
			end,
		})
		Expect.equal(down.source, "defaults")
		Expect.equal(down.config.settings.ranked.minLevel, 10)
		Expect.equal(LiveConfigLoader.parse({ flags = {} }).version, 0)
		Expect.equal(
			LiveConfigLoader.parse({ version = 2, flags = "x" }).problems[1],
			"flags must be a table"
		)
	end,
}
