--!strict
-- DEV ONLY pass QA tools (Platform/DevPassWindow, Profile/DevPassProfile, `/spk test-pass*`): the
-- window opens only in Studio or the private-dev environment, lives in memory on one server, wins
-- over live config until removed; the profile tools change only Pass XP / Premium / claims of the
-- running pass on the speaker's own profile, behind the same guards as the Mastery tools; and a
-- Custom match never grants Pass XP.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage.Shared
local Server = ServerScriptService.Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local BattlePass = require(Shared.Seasons.BattlePass)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local DevCommands = require(Server.Dev.DevCommands)
local DevPassProfile = require(Server.Profile.DevPassProfile)
local DevPassWindow = require(Server.Platform.DevPassWindow)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local HubState = require(Server.Platform.HubState)
local PlatformServer = require(Server.Platform.PlatformServer)

local DEF = PassCatalog.MIDNIGHT_MAIL
local DEVELOPER = 1400765970
local DEV_UNIVERSE = 10770745836
local DEV_STORE = DevTestProfile.STORE_NAME
local DEV_ACCESS: DevPassWindow.Access = { studio = false, environmentName = "private-dev" }

local function platform()
	return Fakes.platform({ flags = { battlePass = true } })
end

local function port(profile: any, readOnly: boolean?)
	local self: any = { commits = 0, failCommit = false }
	self.get = function(_userId: number)
		return profile, readOnly == true
	end
	self.update = function(_userId: number, mutate: (any) -> any)
		if readOnly then
			return false, nil
		end
		return true, mutate(profile)
	end
	self.commit = function(_userId: number)
		if self.failCommit then
			return false
		end
		self.commits += 1
		return true
	end
	return self
end

local function deps(target: any, overrides: { [string]: any }?): DevPassProfile.Deps
	local out: any = {
		studio = false,
		gameId = DEV_UNIVERSE,
		storeName = DEV_STORE,
		port = target,
		log = function() end,
		def = DEF,
		now = 5000,
	}
	for key, value in overrides or {} do
		out[key] = value
	end
	return out
end

local function xpOf(profile: any): number
	return profile.BattlePass.XP
end

return {
	["parse: the six pass words take no arguments"] = function()
		Expect.deepEqual(
			DevCommands.parse("/spk test-pass"),
			{ kind = "passWindow", action = "open" }
		)
		Expect.deepEqual(
			DevCommands.parse("/spk test-pass-off"),
			{ kind = "passWindow", action = "close" }
		)
		Expect.deepEqual(DevCommands.parse("/spk test-pass-xp"), { kind = "pass", action = "xp" })
		Expect.deepEqual(
			DevCommands.parse("/SPK  Test-Pass-XP-Max "),
			{ kind = "pass", action = "max" }
		)
		Expect.deepEqual(
			DevCommands.parse("/spk test-pass-premium"),
			{ kind = "pass", action = "premium" }
		)
		Expect.deepEqual(
			DevCommands.parse("/spk test-pass-reset"),
			{ kind = "pass", action = "reset" }
		)
		for _, text in
			{
				"/spk test-pass 3",
				"/spk test-pass-xp 9999",
				"/spk test-pass-premium 1400765970",
				"/spk test-pass-reset all",
			}
		do
			Expect.deepEqual(
				DevCommands.parse(text),
				{ kind = "help", problem = "malformed" },
				text
			)
		end
		Expect.truthy(string.find(DevCommands.HELP, "/spk test-pass-premium", 1, true))
	end,

	["window: refused in production and without an environment, allowed in private-dev and Studio"] = function()
		for _, name in { "production", "test", "staging" } do
			local hub = platform()
			local result =
				DevPassWindow.open(hub.server, { studio = false, environmentName = name }, nil)
			Expect.falsy(result.ok, name)
			Expect.equal(result.code, "notDevEnvironment")
			Expect.equal(hub.server.env.devPassWindow, nil)
			Expect.equal(hub.server.env.currentPass, nil, "production never sees a pass")
		end
		local noEnvironment = platform()
		Expect.falsy(
			DevPassWindow.open(noEnvironment.server, { studio = false, environmentName = nil }, nil).ok
		)
		Expect.equal(noEnvironment.server.env.currentPass, nil)
		local studio = platform()
		Expect.truthy(
			DevPassWindow.open(studio.server, { studio = true, environmentName = nil }, nil).ok
		)
		Expect.truthy(studio.server.env.currentPass ~= nil)
		Expect.falsy(DevPassWindow.open(nil, DEV_ACCESS, nil).ok, "inert platform")
	end,

	["window: private-dev makes the pass run in HubState; test-pass-off removes it"] = function()
		local hub = platform()
		hub.join(1)
		Expect.equal((HubState.build(hub.server, 1) :: any).battlePass, nil, "no pass by default")
		local opened = DevPassWindow.run(hub.server, DEV_ACCESS, "open", nil)
		Expect.truthy(opened.ok)
		local env = hub.server.env
		Expect.equal(env.passDef, DEF)
		Expect.equal(env.currentPass.seasonId, DEF.seasonKey)
		Expect.equal(env.passSalesOpen, false, "no purchase path inside the QA window")
		local now = hub.ctx.clock.now()
		Expect.equal(env.devPassWindow.startsAt, now - 3600)
		Expect.equal(env.devPassWindow.endsAt, now + 7 * 86400)
		local book = (HubState.build(hub.server, 1) :: any).battlePass
		Expect.equal(book.id, "midnight_mail")
		Expect.equal(#book.tiers, 30)
		local closed = DevPassWindow.run(hub.server, DEV_ACCESS, "close", nil)
		Expect.truthy(closed.ok)
		Expect.equal(env.currentPass, nil)
		Expect.equal(env.passDef, nil)
		Expect.equal(env.devPassWindow, nil)
		Expect.equal((HubState.build(hub.server, 1) :: any).battlePass, nil)
		Expect.equal(DevPassWindow.close(hub.server, DEV_ACCESS, nil).code, "unchanged")
	end,

	["window: wins over a live-config refresh until removed; config then applies again"] = function()
		local hub = platform()
		DevPassWindow.open(hub.server, DEV_ACCESS, nil)
		PlatformServer.refreshPass(hub.server)
		PlatformServer.setLive(hub.server, hub.server.live)
		Expect.truthy(hub.server.env.currentPass ~= nil, "a refresh keeps the override")
		Expect.equal(hub.server.env.passSalesOpen, false)
		-- Removing it hands the pass back to live config, which has a real window here.
		local now = hub.ctx.clock.now()
		local live = hub.server.live
		local settings = table.clone(live.settings) :: any
		settings.battlePass =
			{ passId = DEF.id, startsAt = now - 10, endsAt = now + 1000, closeSalesSeconds = 0 }
		local scheduled: any = table.clone(live)
		scheduled.settings = settings
		PlatformServer.setLive(hub.server, scheduled)
		DevPassWindow.close(hub.server, DEV_ACCESS, nil)
		Expect.truthy(hub.server.env.currentPass ~= nil, "live config's own window is back")
		Expect.truthy(hub.server.env.passSalesOpen)
	end,

	["window: lives on one server's memory only"] = function()
		local a, b = platform(), platform()
		DevPassWindow.open(a.server, DEV_ACCESS, nil)
		Expect.truthy(a.server.env.currentPass ~= nil)
		Expect.equal(b.server.env.currentPass, nil)
		Expect.equal(b.server.env.devPassWindow, nil)
	end,

	["profile tools: refusals (universe, scope, allow-list, Studio durable, no pass, not ready)"] = function()
		local profile = ProfileSchema.default()
		local cases = {
			{ { gameId = 1 }, DEVELOPER, "wrongUniverse" },
			{ { storeName = "datastore:SpooksideProfiles" }, DEVELOPER, "wrongStore" },
			{ { storeName = "datastore:SpooksideProfiles/production" }, DEVELOPER, "wrongStore" },
			{ {}, 77, "notAllowListed" },
			{ { studio = true, storeName = DEV_STORE }, DEVELOPER, "studioDurable" },
			{ { def = false }, DEVELOPER, "noPass" },
		}
		for _, case in cases do
			local overrides: any = case[1]
			if overrides.def == false then
				overrides = { def = nil }
			end
			local d: any = deps(port(profile), overrides)
			if case[1].def == false then
				d.def = nil
			end
			for _, action in { "xp", "max", "premium", "reset" } do
				local result = DevPassProfile.run(d, case[2], action :: any)
				Expect.falsy(result.ok, case[3])
				Expect.equal(result.code, case[3])
			end
		end
		Expect.equal(xpOf(profile), 0)
		Expect.equal(profile.BattlePass.SeasonId, nil, "nothing touched")
		Expect.equal(
			DevPassProfile.run(deps(port(profile, true)), DEVELOPER, "xp").code,
			"readOnly"
		)
		Expect.equal(
			DevPassProfile.run(
				deps({
					get = function()
						return nil, false
					end,
				}),
				DEVELOPER,
				"xp"
			).code,
			"profileNotReady"
		)
		-- Allowed: Studio with session-memory profiles, and the dev scope for a developer.
		Expect.truthy(
			DevPassProfile.run(
				deps(port(profile), { studio = true, storeName = "memory" }),
				1,
				"xp"
			).ok
		)
		Expect.truthy(DevPassProfile.run(deps(port(profile)), DEVELOPER, "xp").ok)
	end,

	["xp: each use crosses exactly one tier and only Pass XP changes"] = function()
		local profile = ProfileSchema.default()
		profile.Progression.XP = 123
		profile.Progression.LifetimeXP = 999
		profile.Progression.Level = 7
		profile.Wallet.Coins = 321
		profile.Ranked.MMR = 1234
		profile.MonsterMastery.werewolf = { XP = 50, Level = 1 }
		local before: any = table.clone(profile)
		local masteryBefore = profile.MonsterMastery.werewolf.XP
		local target = port(profile)
		local pass = PassCatalog.build(DEF)
		for expected = 1, 4 do
			local result = DevPassProfile.run(deps(target), DEVELOPER, "xp")
			Expect.truthy(result.ok)
			Expect.equal(result.tierAfter, expected)
			Expect.equal(BattlePass.tierFor(pass, xpOf(profile)), expected)
			Expect.equal(xpOf(profile), expected * 2400)
		end
		Expect.equal(target.commits, 4, "each use is saved durably")
		-- Part-way XP still lands on the next threshold, one tier only.
		profile.BattlePass.XP = 4 * 2400 + 17
		Expect.equal(DevPassProfile.run(deps(target), DEVELOPER, "xp").tierAfter, 5)
		Expect.equal(profile.Progression.XP, 123)
		Expect.equal(profile.Progression.LifetimeXP, 999)
		Expect.equal(profile.Progression.Level, 7)
		Expect.equal(profile.Wallet.Coins, 321)
		Expect.equal(profile.Ranked.MMR, 1234)
		Expect.equal(profile.MonsterMastery.werewolf.XP, masteryBefore)
		Expect.equal(profile.Inventory, before.Inventory)
		Expect.equal(profile.BattlePass.Premium, false)
		Expect.equal(profile.BattlePass.SeasonId, DEF.seasonKey)
	end,

	["xp-max reaches the final tier, never lowers, and the last tier is a no-op for xp"] = function()
		local profile = ProfileSchema.default()
		local target = port(profile)
		local pass = PassCatalog.build(DEF)
		local result = DevPassProfile.run(deps(target), DEVELOPER, "max")
		Expect.truthy(result.ok)
		Expect.equal(result.tierAfter, 30)
		Expect.equal(xpOf(profile), 30 * 2400)
		Expect.equal(BattlePass.tierFor(pass, xpOf(profile)), #pass.tiers)
		Expect.equal(DevPassProfile.run(deps(target), DEVELOPER, "max").code, "unchanged")
		Expect.equal(DevPassProfile.run(deps(target), DEVELOPER, "xp").code, "unchanged")
		profile.BattlePass.XP = 40 * 2400
		DevPassProfile.run(deps(target), DEVELOPER, "max")
		Expect.equal(xpOf(profile), 40 * 2400, "never lowered")
	end,

	["premium: DEV receipt through the receipt path, idempotent, earned premium tiers claim once"] = function()
		local hub = platform()
		DevPassWindow.open(hub.server, DEV_ACCESS, nil)
		local pass = hub.server.env.currentPass :: BattlePass.Pass
		local profile = hub.join(DEVELOPER)
		local target = port(profile)
		for _ = 1, 3 do
			DevPassProfile.run(deps(target), DEVELOPER, "xp")
		end
		local live = hub.server.live
		Expect.equal(
			BattlePass.claim(profile, pass, 1, "premium", live, 10).reason,
			"premiumRequired"
		)
		local result = DevPassProfile.run(deps(target), DEVELOPER, "premium")
		Expect.truthy(result.ok)
		Expect.equal(result.code, "changed")
		Expect.equal(profile.BattlePass.Premium, true)
		Expect.truthy(profile.Entitlements["purchase:dev:" .. DEVELOPER .. ":midnight_mail"])
		Expect.truthy(profile.Entitlements["bp:pass_mm1:premium"])
		Expect.equal(xpOf(profile), 3 * 2400, "premium never adds Pass XP")
		-- Idempotent.
		Expect.equal(DevPassProfile.run(deps(target), DEVELOPER, "premium").code, "unchanged")
		-- Every earned premium tier is claimable, once; later tiers stay locked.
		for tier = 1, 3 do
			Expect.truthy(
				BattlePass.claim(profile, pass, tier, "premium", live, 10).ok,
				"tier " .. tier
			)
			Expect.equal(
				BattlePass.claim(profile, pass, tier, "premium", live, 11).reason,
				"alreadyClaimed"
			)
		end
		Expect.equal(BattlePass.claim(profile, pass, 4, "premium", live, 12).reason, "tierLocked")
		Expect.truthy(profile.Inventory.Cosmetics[DEF.rows[1].premium :: string])
		Expect.equal(
			DevPassProfile.receiptKey(DEVELOPER, DEF),
			"dev:" .. DEVELOPER .. ":midnight_mail"
		)
	end,

	["reset: clears progress, claims, premium and ledger keys so the flow replays"] = function()
		local hub = platform()
		DevPassWindow.open(hub.server, DEV_ACCESS, nil)
		local pass = hub.server.env.currentPass :: BattlePass.Pass
		local profile = hub.join(DEVELOPER)
		local target = port(profile)
		profile.Wallet.Coins = 50
		DevPassProfile.run(deps(target), DEVELOPER, "xp")
		DevPassProfile.run(deps(target), DEVELOPER, "premium")
		BattlePass.claim(profile, pass, 1, "premium", hub.server.live, 1)
		BattlePass.claim(profile, pass, 1, "free", hub.server.live, 1)
		local result = DevPassProfile.run(deps(target), DEVELOPER, "reset")
		Expect.truthy(result.ok)
		Expect.equal(xpOf(profile), 0)
		Expect.equal(profile.BattlePass.Premium, false)
		Expect.deepEqual(profile.BattlePass.ClaimedFree, {})
		Expect.deepEqual(profile.BattlePass.ClaimedPremium, {})
		Expect.equal(profile.BattlePass.History[DEF.seasonKey], nil)
		for key in profile.Entitlements do
			Expect.falsy(string.find(key, "bp:pass_mm1:", 1, true), key)
			Expect.falsy(string.find(key, "purchase:dev:", 1, true), key)
		end
		Expect.equal(profile.Wallet.Coins, 50, "reset does not touch Coins")
		Expect.equal(DevPassProfile.run(deps(target), DEVELOPER, "reset").code, "unchanged")
		-- Replayable: premium grants again after a reset.
		Expect.equal(DevPassProfile.run(deps(target), DEVELOPER, "premium").code, "changed")
		Expect.equal(profile.BattlePass.Premium, true)
	end,

	["a failed save is reported, never claimed as saved"] = function()
		local profile = ProfileSchema.default()
		local target = port(profile)
		target.failCommit = true
		local result = DevPassProfile.run(deps(target), DEVELOPER, "xp")
		Expect.falsy(result.ok)
		Expect.equal(result.code, "commitFailed")
	end,

	["a Custom match grants no Pass XP, even with a pass running; Casual does"] = function()
		local profile = ProfileSchema.default()
		local passSeason = PassCatalog.build(DEF)
		local custom = MatchResult.freeze(
			Fixtures.result("Custom", { Fixtures.entry(7, { score = 45, possession = 45 }) })
		)
		local grants = Eligibility.evaluate(
			custom,
			MatchResult.entryFor(custom, 7) :: any,
			{ level = 8, graduated = true }
		)
		Expect.falsy(grants.battlePassXp)
		MatchSettlement.settle(
			profile,
			custom,
			7,
			{ level = 8, graduated = true },
			nil,
			1,
			{ pass = passSeason }
		)
		Expect.equal(profile.BattlePass.XP, 0)
		Expect.equal(profile.BattlePass.SeasonId, nil)
		Expect.equal(next(profile.Entitlements), nil)
		local casual = MatchResult.freeze(Fixtures.result("Casual", {
			Fixtures.entry(7, { score = 45, possession = 45, steals = 2 }),
			Fixtures.entry(2, { score = 10, possession = 10 }),
		}))
		MatchSettlement.settle(
			profile,
			casual,
			7,
			{ level = 8, graduated = true },
			nil,
			2,
			{ pass = passSeason }
		)
		Expect.truthy(profile.BattlePass.XP > 0, "Casual still earns Pass XP")
	end,
}
