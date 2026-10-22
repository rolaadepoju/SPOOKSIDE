--!strict
-- The launch promo code (Platform/PromoCampaigns over Entitlements/PromoRewards, reward.promo,
-- UX/PromoCodeView): MIDNIGHTMAIL pays 300 Coins once per account, from the public launch to
-- 2026-12-01T16:00:00Z; the DEV universe may test it before launch; the answer states are
-- distinct; nothing about the code reaches a client; analytics never carry the typed text.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local PromoCampaigns = require(Platform.PromoCampaigns)
local PromoCodeView = require(Shared.UX.PromoCodeView)
local PromoRewards = require(Shared.Entitlements.PromoRewards)
local FeatureFlags = require(Shared.Flags.FeatureFlags)

local END = 1796140800
local LAUNCH = 1793000000 -- some public-launch moment before the end

local function hubAt(now: number, campaigns: { any }, analytics: any?)
	local env = Fakes.platform().server.env
	env.campaigns = campaigns :: any
	local hub = Fakes.platform({ env = env, clock = Fakes.clock(now), analytics = analytics })
	hub.join(1)
	return hub
end

local function coins(hub: any): number
	return hub.ctx.profiles.get(1).Wallet.Coins
end

return {
	["the shipped flag is on and the campaign list validates"] = function()
		Expect.truthy(FeatureFlags.DEFAULTS.promoRewards)
		Expect.deepEqual(PromoRewards.validate(PromoCampaigns.build(LAUNCH, "production")), {})
		local campaign = PromoCampaigns.build(LAUNCH, "production")[1]
		Expect.equal(campaign.code, "MIDNIGHTMAIL")
		Expect.deepEqual(campaign.rewards, { coins = 300 })
		Expect.equal(campaign.closesAt, END - 1)
	end,

	["production before the public launch: not active yet"] = function()
		local hub = hubAt(LAUNCH, PromoCampaigns.build(0, "production"))
		local before = coins(hub)
		Expect.equal(
			hub.request(1, "reward.promo", { code = "MIDNIGHTMAIL" }).code,
			"PROMO_CODE_NOT_ACTIVE"
		)
		Expect.equal(coins(hub), before)
	end,

	["after the launch: +300 once, whatever the case and spacing; never twice"] = function()
		local analytics = Fakes.analytics()
		local hub = hubAt(LAUNCH + 60, PromoCampaigns.build(LAUNCH, "production"), analytics)
		local before = coins(hub)
		local first = hub.request(1, "reward.promo", { code = "  midnightmail " })
		Expect.truthy(first.ok)
		Expect.deepEqual(first.data.rewards, { coins = 300 })
		Expect.equal(coins(hub), before + 300)
		Expect.equal(
			hub.request(1, "reward.promo", { code = "MIDNIGHTMAIL" }).code,
			"REWARD_ALREADY_CLAIMED"
		)
		Expect.equal(coins(hub), before + 300, "a repeat pays nothing")
		Expect.truthy(
			hub.ctx.profiles.get(1).Entitlements["promo:midnight_mail_launch"] ~= nil,
			"the redemption is in the saved ledger"
		)
		Expect.equal(analytics.count("promo_attempt"), 2)
		Expect.equal(analytics.count("promo_success"), 1)
		Expect.equal(analytics.count("promo_already_redeemed"), 1)
		for _, event in analytics.events do
			if string.sub(event.name, 1, 6) == "promo_" then
				Expect.equal(event.payload.kind, "midnight_mail_launch")
			end
		end
	end,

	["a rejoin keeps the redemption: the ledger says claimed"] = function()
		local hub = hubAt(LAUNCH + 60, PromoCampaigns.build(LAUNCH, "production"))
		Expect.truthy(hub.request(1, "reward.promo", { code = "MIDNIGHTMAIL" }).ok)
		local saved = hub.ctx.profiles.get(1)
		local again = Fakes.platform({ clock = Fakes.clock(LAUNCH + 120) })
		again.server.env.campaigns = PromoCampaigns.build(LAUNCH, "production") :: any
		again.join(1, function(p)
			p.Entitlements = table.clone(saved.Entitlements)
			p.Wallet.Coins = saved.Wallet.Coins
		end)
		Expect.equal(
			again.request(1, "reward.promo", { code = "MIDNIGHTMAIL" }).code,
			"REWARD_ALREADY_CLAIMED"
		)
	end,

	["after the season end: expired"] = function()
		local hub = hubAt(END, PromoCampaigns.build(LAUNCH, "production"))
		Expect.equal(
			hub.request(1, "reward.promo", { code = "MIDNIGHTMAIL" }).code,
			"PROMO_CODE_EXPIRED"
		)
	end,

	["the DEV universe can test it before launch; the end still applies"] = function()
		Expect.truthy(
			hubAt(LAUNCH, PromoCampaigns.build(0, "private-dev")).request(
				1,
				"reward.promo",
				{ code = "MIDNIGHTMAIL" }
			).ok
		)
		Expect.equal(
			hubAt(END, PromoCampaigns.build(0, "private-dev")).request(
				1,
				"reward.promo",
				{ code = "MIDNIGHTMAIL" }
			).code,
			"PROMO_CODE_EXPIRED"
		)
	end,

	["an unknown code is invalid, and its text never reaches analytics"] = function()
		local analytics = Fakes.analytics()
		local hub = hubAt(LAUNCH + 60, PromoCampaigns.build(LAUNCH, "production"), analytics)
		Expect.equal(
			hub.request(1, "reward.promo", { code = "SECRETWORD" }).code,
			"PROMO_CODE_INVALID"
		)
		Expect.equal(analytics.count("promo_invalid"), 1)
		for _, event in analytics.events do
			for _, value in event.payload do
				Expect.falsy(value == "SECRETWORD")
			end
		end
	end,

	["the code list is server-only"] = function()
		Expect.falsy(Shared:FindFirstChild("PromoCampaigns", true) ~= nil)
		Expect.deepEqual(PromoRewards.CAMPAIGNS, {}, "the replicated default list is empty")
	end,

	["the panel's answers"] = function()
		local ok = PromoCodeView.answer({ ok = true, data = { rewards = { coins = 300 } } })
		Expect.equal(ok.state, "redeemed")
		Expect.equal(ok.reward, "+300 Coins")
		local cases = {
			REWARD_ALREADY_CLAIMED = "alreadyRedeemed",
			PROMO_CODE_INVALID = "invalid",
			REQUEST_INVALID = "invalid",
			PROMO_CODE_EXPIRED = "expired",
			PROMO_CODE_NOT_ACTIVE = "notActive",
			RATE_LIMITED = "retry",
			PROFILE_NOT_READY = "retry",
		}
		for code, state in cases do
			Expect.equal(PromoCodeView.answer({ ok = false, code = code }).state, state, code)
		end
		Expect.equal(PromoCodeView.clean("   "), nil)
		Expect.equal(PromoCodeView.clean("  MidnightMail  "), "MidnightMail")
	end,
}
