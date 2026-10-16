--!strict
-- The post-graduation loop for the Vampire with the DEV gate OPEN (a Studio session of the
-- private-dev Hub, docs/testing/POST_GRADUATION_LOOP_TEST.md): it is visible and buyable in the
-- store, the purchase is exact and idempotent, the server pushes `store.monsterUnlocked` after the
-- save, and an owned Vampire can be equipped in the Locker and worn by the Hub social body.
-- Headless there is no engine, so the gate is opened through DevTestGate's headless-only seam; every
-- spec closes it again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local DevCommands = require(ServerScriptService.Server.Dev.DevCommands)
local DevCoinsProfile = require(ServerScriptService.Server.Profile.DevCoinsProfile)
local DevTestGate = require(Shared.Flags.DevTestGate)
local DevTestProfile = require(ServerScriptService.Server.Profile.DevTestProfile)
local DevVampireSkin = require(ServerScriptService.Server.Dev.DevVampireSkin)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local StoreHandlers = require(ServerScriptService.Server.Platform.Handlers.StoreHandlers)

local PRICE = 600

-- Runs `body` with the gate open, always closing it again.
local function gateOpen(body: () -> ())
	DevTestGate.setHeadlessOverride(true)
	local ok, err = pcall(body)
	DevTestGate.setHeadlessOverride(nil)
	if not ok then
		error(err, 0)
	end
end

local function hubWith(coins: number, level: number): (any, any)
	local hub = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
	local profile: any = hub.join(1, function(p)
		p.Wallet.Coins = coins
		p.Progression.Level = level
	end)
	return hub, profile
end

local function buy(hub: any, requestId: string): any
	return hub.request(1, "store.buyMonster", { requestId = requestId, monsterId = "vampire" })
end

local function vampireEntry(hub: any): any
	for _, monster in hub.request(1, "store.catalog", {}).data.monsters do
		if monster.id == "vampire" then
			return monster
		end
	end
	return nil
end

return {
	["a closed headless gate stays closed without the seam; the seam cannot leak"] = function()
		Expect.equal(DevTestGate.vampireTest(), false)
		gateOpen(function()
			Expect.equal(DevTestGate.vampireTest(), true)
			Expect.truthy(MonsterCatalog.isPlayable("vampire"))
		end)
		Expect.equal(DevTestGate.vampireTest(), false, "closed again")
		Expect.equal(FeatureFlags.resolve({ vampireTest = true }).vampireTest, false)
	end,

	["with the gate open the Vampire is in the store catalog, buyable at Level 5 with 600"] = function()
		gateOpen(function()
			local hub = hubWith(PRICE, 5)
			local entry = vampireEntry(hub)
			Expect.truthy(entry ~= nil, "listed")
			Expect.equal(entry.coins, PRICE)
			Expect.equal(entry.minLevel, 5)
			Expect.truthy(entry.canBuy)
			Expect.falsy(entry.owned)
		end)
	end,

	["600 buys it exactly: 600 off, owned once, saved, then pushed"] = function()
		gateOpen(function()
			local hub, profile = hubWith(PRICE + 25, 5)
			local before = hub.ctx.profiles.commits
			local result = buy(hub, "vamp-buy-1")
			Expect.truthy(result.ok, tostring(result.code))
			Expect.equal(result.data.spent, PRICE)
			Expect.equal(result.data.balance, 25)
			Expect.equal(profile.Wallet.Coins, 25)
			Expect.equal(profile.Inventory.Monsters.vampire, true)
			Expect.equal(hub.ctx.profiles.commits, before + 1, "committed once")
			Expect.falsy(hub.ctx.profiles.dirty[1], "nothing left unsaved")
			local reloaded: any = ProfileMigrations.load(profile).profile
			Expect.equal(reloaded.Inventory.Monsters.vampire, true, "survives a reload")
			Expect.equal(reloaded.Wallet.Coins, 25)
			local push = hub.ctx.push.last(1, "store.monsterUnlocked")
			Expect.truthy(push ~= nil, "pushed after the commit")
			Expect.equal(push.monsterId, "vampire")
			Expect.equal(push.replay, false)
			Expect.equal(StoreHandlers.PUSH_MONSTER_UNLOCKED, "store.monsterUnlocked")
			Expect.equal(hub.ctx.analytics.count("store_purchase"), 1)
		end)
	end,

	["599 is refused with no change; exactly 600 leaves zero, never negative"] = function()
		gateOpen(function()
			local hub, profile = hubWith(PRICE - 1, 5)
			local commits = hub.ctx.profiles.commits
			local result = buy(hub, "vamp-599")
			Expect.falsy(result.ok)
			Expect.equal(result.code, "INSUFFICIENT_COINS")
			Expect.equal(profile.Wallet.Coins, PRICE - 1)
			Expect.falsy(profile.Inventory.Monsters.vampire)
			Expect.equal(hub.ctx.profiles.commits, commits, "no save")
			Expect.equal(hub.ctx.push.last(1, "store.monsterUnlocked"), nil, "no reveal")
			Expect.equal(hub.ctx.analytics.count("store_purchase"), 0)

			local exact, exactProfile = hubWith(PRICE, 5)
			Expect.truthy(buy(exact, "vamp-600").ok)
			Expect.equal(exactProfile.Wallet.Coins, 0)
			Expect.truthy(exactProfile.Wallet.Coins >= 0)
			local poor, poorProfile = hubWith(0, 5)
			Expect.falsy(buy(poor, "vamp-0").ok)
			Expect.equal(poorProfile.Wallet.Coins, 0)
		end)
	end,

	["below Level 5 it is LEVEL_LOCKED however many Coins"] = function()
		gateOpen(function()
			local hub, profile = hubWith(9999, 4)
			local entry = vampireEntry(hub)
			Expect.falsy(entry.canBuy)
			local result = buy(hub, "vamp-l4")
			Expect.falsy(result.ok)
			Expect.equal(result.code, "LEVEL_LOCKED")
			Expect.equal(profile.Wallet.Coins, 9999)
			Expect.falsy(profile.Inventory.Monsters.vampire)
			Expect.equal(hub.ctx.push.last(1, "store.monsterUnlocked"), nil)
		end)
	end,

	["a duplicate request is a replay: no second charge, no second grant"] = function()
		gateOpen(function()
			local hub, profile = hubWith(PRICE * 2, 5)
			Expect.truthy(buy(hub, "vamp-dup").ok)
			local again = buy(hub, "vamp-dup")
			Expect.truthy(again.ok)
			Expect.equal(again.data.replay, true)
			Expect.equal(profile.Wallet.Coins, PRICE, "charged once")
			Expect.equal(hub.ctx.analytics.count("store_purchase"), 1)
			local push = hub.ctx.push.last(1, "store.monsterUnlocked")
			Expect.equal(push.replay, true, "the retry re-pushes, flagged as a replay")
			-- A NEW request for an owned monster is refused and charges nothing.
			local owned = buy(hub, "vamp-new-id")
			Expect.falsy(owned.ok)
			Expect.equal(profile.Wallet.Coins, PRICE)
		end)
	end,

	["a failed save is not acknowledged and the retry completes it exactly once"] = function()
		gateOpen(function()
			local hub, profile = hubWith(PRICE, 5)
			hub.ctx.profiles.commitFails = true
			local failed = buy(hub, "vamp-save")
			Expect.falsy(failed.ok)
			Expect.equal(
				hub.ctx.push.last(1, "store.monsterUnlocked"),
				nil,
				"no reveal before the save"
			)
			hub.ctx.profiles.commitFails = false
			local retry = buy(hub, "vamp-save")
			Expect.truthy(retry.ok)
			Expect.equal(profile.Wallet.Coins, 0, "charged once")
			Expect.truthy(hub.ctx.push.last(1, "store.monsterUnlocked") ~= nil)
		end)
	end,

	["an owned Vampire can be equipped in the Locker and the Hub body wears it"] = function()
		gateOpen(function()
			local hub, profile = hubWith(PRICE, 5)
			local request = { monster = "vampire", attack = "bat_burst", skin = "vampire_default" }
			local early = hub.request(1, "loadout.save", request)
			Expect.falsy(early.ok)
			Expect.equal(early.code, "MONSTER_NOT_OWNED", "not before buying it")
			Expect.truthy(buy(hub, "vamp-eq").ok)
			local result = hub.request(1, "loadout.save", request)
			Expect.truthy(result.ok, tostring(result.code))
			Expect.truthy(result.data.worn)
			Expect.equal(profile.Loadout.Monster, "vampire")
			Expect.equal(profile.Loadout.Attack, "bat_burst")
			Expect.deepEqual(
				hub.ctx.bodies.worn,
				{ { userId = 1, monster = "vampire", skin = "vampire_default" } }
			)
			local state = hub.request(1, "query.hub").data
			Expect.equal(state.locker.roster.equipped, "vampire")
			local listed = false
			for _, monster in state.locker.roster.monsters do
				if monster.id == "vampire" then
					listed = monster.owned
				end
			end
			Expect.truthy(listed, "the Locker roster lists the owned Vampire")
		end)
	end,

	["Monster Select needs a deliberate pick of the owned Vampire (no auto-select)"] = function()
		gateOpen(function()
			local owned = { werewolf = true, vampire = true }
			local selection = MonsterSelectView.newSelection(owned, "werewolf")
			Expect.equal(selection.selected, "werewolf", "starts on the current monster")
			MonsterSelectView.preview(selection, "vampire")
			Expect.equal(MonsterSelectView.shown(selection), "vampire", "hover previews it")
			Expect.equal(selection.selected, "werewolf", "a preview never selects")
			Expect.equal(MonsterSelectView.ready(selection), "werewolf")
			local changed = MonsterSelectView.select(selection, "vampire")
			Expect.truthy(changed, "a deliberate pick selects it")
			Expect.equal(MonsterSelectView.ready(selection), "vampire")
			local locked, why = MonsterSelectView.select(selection, "witch")
			Expect.falsy(locked)
			Expect.equal(why, "locked", "unowned stays closed")
		end)
		local selection = MonsterSelectView.newSelection({ werewolf = true, vampire = true }, nil)
		local changed, why = MonsterSelectView.select(selection, "vampire")
		Expect.falsy(changed)
		Expect.equal(why, "unknown", "with the gate closed the Vampire cannot be picked")
	end,

	["/spk test-coins <n> parses one whole number; anything else is malformed"] = function()
		Expect.deepEqual(DevCommands.parse("/spk test-coins 599"), { kind = "coins", amount = 599 })
		Expect.deepEqual(DevCommands.parse("/SPK Test-Coins 0"), { kind = "coins", amount = 0 })
		for _, text in
			{
				"/spk test-coins",
				"/spk test-coins -5",
				"/spk test-coins 6.5",
				"/spk test-coins abc",
				"/spk test-coins 600 700",
				"/spk test-coins 100001",
				"/spk test-coins 99999999",
			}
		do
			Expect.deepEqual(
				DevCommands.parse(text),
				{ kind = "help", problem = "malformed" },
				text
			)
		end
		Expect.deepEqual(DevCommands.parse("/spk test-level5"), { kind = "level5" }, "unchanged")
		Expect.equal(
			DevCommands.parse("/spk test-vampire 5").kind,
			"help",
			"other commands still take no arguments"
		)
	end,

	["/spk test-coins sets the speaker's own balance, then 599 refuses and 600 buys"] = function()
		gateOpen(function()
			local hub, profile = hubWith(0, 5)
			local port = {
				get = function(userId: number)
					return hub.ctx.profiles.get(userId)
				end,
				update = function(userId: number, mutate: (any) -> any)
					return hub.ctx.profiles.update(userId, mutate)
				end,
				commit = function(userId: number)
					return hub.ctx.profiles.commit(userId)
				end,
			}
			local lines: { string } = {}
			local deps: DevCoinsProfile.Deps = {
				studio = true,
				gameId = 0,
				storeName = "memory",
				port = port,
				log = function(line: string)
					table.insert(lines, line)
				end,
			}
			local set = DevCoinsProfile.run(deps, 1, 599)
			Expect.truthy(set.ok, set.summary)
			Expect.equal(profile.Wallet.Coins, 599)
			Expect.equal(buy(hub, "tc-599").code, "INSUFFICIENT_COINS")
			Expect.truthy(DevCoinsProfile.run(deps, 1, 600).ok)
			Expect.truthy(buy(hub, "tc-600").ok)
			Expect.equal(profile.Wallet.Coins, 0)
			Expect.equal(#lines, 2)
			-- The isolated Studio scope may too; the dev store in Studio and a bad amount may not.
			local isolated = table.clone(deps)
			isolated.storeName = DevTestProfile.STUDIO_ISOLATED_STORE
			Expect.truthy(DevCoinsProfile.run(isolated, 1, 10).ok)
			local live = table.clone(deps)
			live.storeName = DevTestProfile.STORE_NAME
			Expect.equal(DevCoinsProfile.run(live, 1, 5).code, "studio")
			Expect.equal(profile.Wallet.Coins, 10, "refusals change nothing")
			Expect.equal(DevCoinsProfile.run(deps, 1, -1).code, "badAmount")
			Expect.equal(DevCoinsProfile.run(deps, 1, 2.5).code, "badAmount")
			Expect.equal(profile.Wallet.Coins, 10)
		end)
	end,

	["the skin template install plan: gate, Studio, source"] = function()
		local function plan(change: { [string]: any }): string
			local deps: { [string]: any } =
				{ gate = true, studio = true, alreadyMounted = false, sourceFound = true }
			for key, value in change do
				deps[key] = value
			end
			return DevVampireSkin.plan(deps :: any)
		end
		Expect.equal(plan({}), "install")
		Expect.equal(plan({ gate = false }), "gateClosed")
		Expect.equal(plan({ studio = false }), "notStudio")
		Expect.equal(plan({ alreadyMounted = true }), "alreadyMounted")
		Expect.equal(plan({ sourceFound = false }), "noSource")
		Expect.equal(plan({ gate = false, sourceFound = false }), "gateClosed")
	end,
}
