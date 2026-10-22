--!strict
-- Exercise production tick, arrival, gateway and receipt paths, not just the archive helper.
local Shared = game:GetService("ReplicatedStorage").Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local BattlePass = require(Shared.Seasons.BattlePass)
local LiveConfig = require(Shared.Flags.LiveConfig)
local LiveConfigLoader = require(Platform.LiveConfigLoader)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local PassConfig = require(Shared.Economy.PassConfig)
local PlatformRuntime = require(Platform.PlatformRuntime)
local PurchaseEntitlements = require(Platform.PurchaseEntitlements)

local MM = PassCatalog.MIDNIGHT_MAIL
local END = 1796140800

local function setup(premium: boolean)
	local clock = Fakes.clock(END - 1)
	local hub = Fakes.platform({ clock = clock, live = LiveConfig.default() })
	local profile = hub.join(1, function(p)
		Fakes.rankedReady(p)
		BattlePass.ensureSeason(p, PassCatalog.build(MM))
		p.BattlePass.XP = 5 * PassConfig.XP_PER_TIER
		p.BattlePass.Premium = premium
	end)
	return hub, clock, profile
end

local function archiveCheck(profile: any, premium: boolean)
	Expect.equal(profile.BattlePass.SeasonId, nil, "no automatic next season")
	Expect.equal(profile.BattlePass.XP, 0, "active state is separate from history")
	local history = profile.BattlePass.History[MM.seasonKey]
	Expect.equal(history.XP, 5 * PassConfig.XP_PER_TIER)
	Expect.equal(history.Premium, premium)
	Expect.equal(profile.Wallet.Coins, 100, "free tier 5 Coins, once")
	Expect.truthy(profile.Inventory.Cosmetics.badge_mm_opening_postmark)
	Expect.equal(profile.Inventory.Cosmetics.title_mm_postmarked == true, premium)
	Expect.falsy(
		profile.Inventory.Cosmetics.nameplate_mm_inked_address,
		"unearned tiers stay locked"
	)
end

return {
	["online Free expiry archives durably once through the live tick"] = function()
		local hub, clock, profile = setup(false)
		Expect.truthy(hub.request(1, "reward.battlePass", { tier = 1, track = "free" }).ok)
		clock.set(END)
		PlatformRuntime.tick(hub.server)
		archiveCheck(profile, false)
		Expect.equal(hub.server.env.currentPass, nil)
		local commits = hub.ctx.profiles.commits
		PlatformRuntime.tick(hub.server)
		archiveCheck(profile, false)
		Expect.equal(hub.ctx.profiles.commits, commits, "no redundant expiry writes")
		Expect.truthy(commits > 1, "manual claim and expiry both committed")
	end,

	["online Premium expiry retains all earned premium tiers exactly once"] = function()
		local hub, clock, profile = setup(true)
		Expect.truthy(hub.request(1, "reward.battlePass", { tier = 2, track = "premium" }).ok)
		clock.set(END)
		PlatformRuntime.tick(hub.server)
		archiveCheck(profile, true)
		local keys = 0
		for key in profile.Entitlements do
			if string.match(key, "^bp:pass_mm1:%d+:premium$") then
				keys += 1
			end
		end
		Expect.equal(keys, 5, "claim plus archive does not duplicate a premium tier")
		PlatformRuntime.tick(hub.server)
		archiveCheck(profile, true)
	end,

	["an offline profile archives on arrival after expiry without starting a new pass"] = function()
		local _, _, saved = setup(true)
		local returning =
			Fakes.platform({ clock = Fakes.clock(END + 86400), live = LiveConfig.default() })
		local profile = returning.join(1, function(p)
			Fakes.rankedReady(p)
			p.BattlePass = saved.BattlePass
		end)
		PlatformRuntime.route(returning.server, 1)
		archiveCheck(profile, true)
		Expect.truthy(returning.ctx.profiles.commits > 0)
		PlatformRuntime.route(returning.server, 1)
		archiveCheck(profile, true)
	end,

	["a delayed premium receipt before the expiry tick archives the expired current season"] = function()
		local hub, clock, profile = setup(false)
		hub.server.env.products[123] = { kind = "battlePassPremium", passId = MM.id }
		clock.set(END)
		local receipt = { PlayerId = 1, ProductId = 123, PurchaseId = "late-current-pass" }
		Expect.equal(PurchaseEntitlements.process(hub.ctx, hub.server.env, receipt), "granted")
		archiveCheck(profile, true)
		Expect.equal(PurchaseEntitlements.process(hub.ctx, hub.server.env, receipt), "granted")
		PlatformRuntime.tick(hub.server)
		archiveCheck(profile, true)
	end,

	["a delayed premium receipt after the archive grants only the earned historical premium"] = function()
		local hub, clock, profile = setup(false)
		hub.server.env.products[123] = { kind = "battlePassPremium", passId = MM.id }
		clock.set(END)
		PlatformRuntime.tick(hub.server)
		archiveCheck(profile, false)
		local receipt = { PlayerId = 1, ProductId = 123, PurchaseId = "late-history-pass" }
		Expect.equal(PurchaseEntitlements.process(hub.ctx, hub.server.env, receipt), "granted")
		archiveCheck(profile, true)
		Expect.equal(PurchaseEntitlements.process(hub.ctx, hub.server.env, receipt), "granted")
		archiveCheck(profile, true)
	end,

	["failed archive commits retry without granting the rewards twice"] = function()
		local hub, clock, profile = setup(true)
		hub.ctx.profiles.commitFails = true
		clock.set(END)
		PlatformRuntime.tick(hub.server)
		Expect.truthy(hub.server.passPendingSaves[1])
		archiveCheck(profile, true)
		hub.ctx.profiles.commitFails = false
		PlatformRuntime.tick(hub.server)
		Expect.equal(hub.server.passPendingSaves[1], nil)
		Expect.equal(hub.ctx.profiles.commits, 1)
		archiveCheck(profile, true)
	end,

	["an exact-boundary request archives immediately and stale pass references cannot progress"] = function()
		local hub, clock, profile = setup(false)
		local stale = hub.server.env.currentPass
		clock.set(END)
		Expect.equal(BattlePass.addXp(profile, stale, 99999, END), 0)
		Expect.falsy(BattlePass.claim(profile, stale, 1, "free", hub.server.live, END).ok)
		Expect.falsy(hub.request(1, "reward.battlePass", { tier = 1, track = "free" }).ok)
		archiveCheck(profile, false)
	end,

	["a failed or malformed config reload preserves the last known launch timestamp"] = function()
		local launch = 1792800000
		local previous =
			LiveConfigLoader.parse({ version = 4, settings = { ["firstNight.launchAt"] = launch } })
		local failed = LiveConfigLoader.load({
			load = function()
				return false, nil
			end,
		}, previous)
		Expect.equal(failed.config.settings.firstNight.launchAt, launch)
		Expect.equal(failed.version, 4)
		local malformed = LiveConfigLoader.load({
			load = function()
				return true, { version = "bad" }
			end,
		}, failed)
		Expect.equal(malformed.config.settings.firstNight.launchAt, launch)
		Expect.equal(
			LiveConfig.default().settings.firstNight.launchAt,
			0,
			"production launch remains unset"
		)
	end,
}
