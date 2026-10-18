--!strict
-- The launch store (Meta/LaunchStore core + Platform/Handlers/StoreHandlers): all ten ownership
-- states, Coin earn and spend, exactly-once purchases, persistence across a reload, cosmetic
-- ownership, equip, Mastery claims, and the flag that keeps it all OFF by default.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local DevTestGate = require(Shared.Flags.DevTestGate)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)

local CATALOG = LaunchCatalog.DEFAULT
local COIN_MONSTERS = { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" }

-- The launch monsters (Patchwork ...) are DEV-gated (Flags/DevTestGate `launchMonsterTest`): these
-- specs exercise the store as the production-test place sees it, so they open the gate through the
-- headless seam (tests/LaunchMonsterGate.spec.luau covers the closed gate).
local function withLaunchGate(body: () -> ()): () -> ()
	return function()
		DevTestGate.setLaunchHeadlessOverride(true)
		local ok, err = pcall(body)
		DevTestGate.setLaunchHeadlessOverride(nil)
		if not ok then
			error(err, 0)
		end
	end
end

local function veteran(coins: number?, level: number?): any
	local profile: any = ProfileSchema.default()
	for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
		profile.Inventory.Monsters[id] = true
	end
	profile.Wallet.Coins = coins or 0
	profile.Progression.Level = level or 5
	return profile
end

local function platform(coins: number?, level: number?, flagOn: boolean?)
	local hub = Fakes.platform({
		role = "Hub",
		flags = { launchStore = if flagOn == false then false else true },
	})
	local profile: any = hub.join(1, function(p)
		p.Wallet.Coins = coins or 0
		p.Progression.Level = level or 5
	end)
	return hub, profile
end

local function setMastery(profile: any, monster: string, candles: number)
	local xp = if candles == 0 then 0 else MasteryConfig.LEVEL_XP[candles]
	profile.MonsterMastery[monster] = { XP = xp, Level = candles + 1, Claimed = {} }
end

return {
	["the launchStore kill switch (live override OFF) refuses every store intent"] = function()
		Expect.equal(FeatureFlags.DEFAULTS.launchStore, true, "ON for the launch build")
		local hub = Fakes.platform({ role = "Hub", flags = { launchStore = false } })
		hub.join(1, function(p)
			p.Wallet.Coins = 5000
		end)
		for intent, payload in
			{
				["store.catalog"] = {},
				["store.buyMonster"] = { requestId = "r1", monsterId = "vampire" },
				["store.buyCosmetic"] = { requestId = "r2", itemId = "vampire_emote_coin" },
				["store.equip"] = { slot = "banner" },
				["store.claimMastery"] = { monsterId = "werewolf", candle = 1 },
			} :: { [string]: any }
		do
			local result = hub.request(1, intent, payload)
			Expect.falsy(result.ok, intent)
			Expect.equal(result.code, "FEATURE_DISABLED", intent)
		end
		local profile = hub.ctx.profiles.loaded[1]
		Expect.equal(profile.Wallet.Coins, 5000)
		Expect.falsy(profile.Inventory.Monsters.vampire)
	end,

	["store intents exist only on the Hub"] = function()
		local match = Fakes.platform({ role = "Match", flags = { launchStore = true } })
		match.join(1)
		Expect.equal(match.request(1, "store.catalog", {}).code, "NOT_AVAILABLE_HERE")
	end,

	["all ten ownership states: the four earned, six from the store"] = function()
		local profile = veteran(600 * 6, 5)
		local before = LaunchStore.ownership(profile, CATALOG)
		local count = 0
		for _ in before do
			count += 1
		end
		Expect.equal(count, 10)
		for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
			Expect.truthy(before[id], id)
		end
		for index, id in COIN_MONSTERS do
			Expect.falsy(before[id], id .. " starts unowned")
			local result = LaunchStore.buyMonster(profile, CATALOG, "buy" .. index, id, 10)
			Expect.truthy(result.ok, id)
			Expect.truthy(LaunchStore.ownership(profile, CATALOG)[id], id .. " owned after")
		end
		Expect.equal(profile.Wallet.Coins, 0, "6 x 600 spent exactly")
		for _, owned in LaunchStore.ownership(profile, CATALOG) do
			Expect.truthy(owned)
		end
	end,

	["Coin earn and spend: earned Coins carry over and buy a monster"] = function()
		local profile = veteran(0, 4)
		RewardLedger.grant(profile, "match:m1:1", "match", { coins = 400 }, 1)
		RewardLedger.grant(profile, "match:m2:1", "match", { coins = 250 }, 2)
		Expect.equal(profile.Wallet.Coins, 650)
		profile.Progression.Level = 5 -- graduation never resets Coins
		Expect.equal(profile.Wallet.Coins, 650)
		local result = LaunchStore.buyMonster(profile, CATALOG, "a1", "mummy", 3)
		Expect.truthy(result.ok)
		Expect.equal(result.spent, 600)
		Expect.equal(profile.Wallet.Coins, 50)
	end,

	["monster rules: never the launch four, never before Level 5, never unaffordable"] = function()
		local profile = veteran(5000, 4)
		Expect.equal(
			LaunchStore.buyMonster(profile, CATALOG, "a", "werewolf", 1).reason,
			"NOT_FOR_SALE"
		)
		Expect.equal(
			LaunchStore.buyMonster(profile, CATALOG, "b", "dragon", 1).reason,
			"NOT_FOR_SALE"
		)
		Expect.equal(
			LaunchStore.buyMonster(profile, CATALOG, "c", "vampire", 1).reason,
			"LEVEL_LOCKED"
		)
		profile.Progression.Level = 5
		profile.Wallet.Coins = 599
		Expect.equal(
			LaunchStore.buyMonster(profile, CATALOG, "d", "vampire", 1).reason,
			"INSUFFICIENT_COINS"
		)
		Expect.equal(profile.Wallet.Coins, 599, "a refusal never charges")
		Expect.falsy(profile.Inventory.Monsters.vampire)
		profile.Wallet.Coins = 600
		Expect.truthy(LaunchStore.buyMonster(profile, CATALOG, "e", "vampire", 1).ok)
		Expect.equal(LaunchStore.buyMonster(profile, CATALOG, "f", "vampire", 1).reason, "OWNED")
		Expect.equal(profile.Wallet.Coins, 0)
	end,

	["a monster is bought exactly once: a replayed request id never charges twice"] = withLaunchGate(
		function()
			local hub, profile = platform(1500, 5)
			local first =
				hub.request(1, "store.buyMonster", { requestId = "req-1", monsterId = "patchwork" })
			Expect.truthy(first.ok, tostring(first.code))
			Expect.equal(first.data.spent, 600)
			Expect.equal(first.data.replay, false)
			local again =
				hub.request(1, "store.buyMonster", { requestId = "req-1", monsterId = "patchwork" })
			Expect.truthy(again.ok)
			Expect.equal(again.data.replay, true)
			Expect.equal(profile.Wallet.Coins, 900, "charged once")
			-- A fresh request id for the same monster: already owned.
			local other =
				hub.request(1, "store.buyMonster", { requestId = "req-2", monsterId = "patchwork" })
			Expect.equal(other.code, "ALREADY_OWNED")
			Expect.equal(profile.Wallet.Coins, 900)
			-- The same id for a different purchase is refused, never repurposed.
			local reused =
				hub.request(1, "store.buyMonster", { requestId = "req-1", monsterId = "scarecrow" })
			Expect.equal(reused.code, "REQUEST_INVALID")
			Expect.falsy(profile.Inventory.Monsters.scarecrow)
			Expect.equal(hub.ctx.analytics.count("store_purchase"), 1, "one purchase event")
		end
	),

	["a purchase persists across a save and reload and cannot be repeated"] = withLaunchGate(
		function()
			local hub, profile = platform(1200, 5)
			Expect.truthy(
				hub.request(1, "store.buyMonster", { requestId = "r1", monsterId = "slime" }).ok
			)
			Expect.truthy(hub.ctx.profiles.commits >= 1, "saved before the answer")
			local reloaded: any = ProfileMigrations.load(profile).profile
			Expect.truthy(reloaded.Inventory.Monsters.slime)
			Expect.equal(reloaded.Wallet.Coins, 600)
			Expect.equal(
				LaunchStore.buyMonster(reloaded, CATALOG, "r2", "slime", 9).reason,
				"OWNED"
			)
			-- The old request id still replays after the reload.
			local replay = LaunchStore.buyMonster(reloaded, CATALOG, "r1", "slime", 9)
			Expect.truthy(replay.ok)
			Expect.truthy(replay.replay)
			Expect.equal(reloaded.Wallet.Coins, 600)
		end
	),

	["a failed save is never acknowledged, and retrying the same request id does not double charge"] = withLaunchGate(
		function()
			local hub, profile = platform(1200, 5)
			hub.ctx.profiles.commitFails = true
			local failed =
				hub.request(1, "store.buyMonster", { requestId = "r1", monsterId = "ghoulless" })
			Expect.falsy(failed.ok)
			local down =
				hub.request(1, "store.buyMonster", { requestId = "r2", monsterId = "patchwork" })
			Expect.falsy(down.ok)
			Expect.equal(down.code, "SERVICE_UNAVAILABLE")
			hub.ctx.profiles.commitFails = false
			local retry =
				hub.request(1, "store.buyMonster", { requestId = "r2", monsterId = "patchwork" })
			Expect.truthy(retry.ok)
			Expect.equal(
				profile.Wallet.Coins,
				600,
				"charged once across the failed save and the retry"
			)
		end
	),

	["cosmetics: bought with Coins, owned, not repeatable, monster must be owned"] = function()
		local profile = veteran(1000, 5)
		local id = "werewolf_emote_coin"
		local price = (CATALOG.byId[id] :: LaunchCatalog.Item).coins :: number
		Expect.equal(
			LaunchStore.buyCosmetic(profile, CATALOG, "c1", "vampire_emote_coin", 1).reason,
			"MONSTER_NOT_OWNED"
		)
		local bought = LaunchStore.buyCosmetic(profile, CATALOG, "c2", id, 1)
		Expect.truthy(bought.ok)
		Expect.equal(profile.Wallet.Coins, 1000 - price)
		Expect.truthy(profile.Inventory.Cosmetics[id])
		Expect.equal(LaunchStore.buyCosmetic(profile, CATALOG, "c3", id, 1).reason, "OWNED")
		Expect.equal(profile.Wallet.Coins, 1000 - price, "no second charge")
		Expect.truthy(LaunchStore.buyCosmetic(profile, CATALOG, "c2", id, 1).replay)
		profile.Wallet.Coins = 10
		Expect.equal(
			LaunchStore.buyCosmetic(profile, CATALOG, "c4", "title_gravedigger", 1).reason,
			"INSUFFICIENT_COINS"
		)
	end,

	["not for sale: Robux-only, Event-only and every Mastery reward"] = function()
		local profile = veteran(100000, 5)
		Expect.equal(
			LaunchStore.buyCosmetic(profile, CATALOG, "x1", "werewolf_skin_premium", 1).reason,
			"NOT_FOR_SALE"
		)
		Expect.equal(
			LaunchStore.buyCosmetic(profile, CATALOG, "x2", "nameplate_harvest_event", 1).reason,
			"NOT_FOR_SALE"
		)
		for _, item in CATALOG.items do
			if LaunchCatalog.has(item, "MASTERY") and item.monsterId == "werewolf" then
				Expect.equal(
					LaunchStore.buyCosmetic(profile, CATALOG, "m" .. item.id, item.id, 1).reason,
					"NOT_FOR_SALE",
					item.id
				)
			end
		end
		Expect.equal(profile.Wallet.Coins, 100000, "nothing was charged")
		Expect.equal(
			LaunchStore.buyCosmetic(profile, CATALOG, "x3", "nope", 1).reason,
			"NOT_FOR_SALE"
		)
	end,

	["equip: owned only, skin and animation slots, per monster"] = function()
		local profile = veteran(2000, 5)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "werewolf_skin_alt", "werewolf").reason,
			"NOT_OWNED"
		)
		Expect.truthy(LaunchStore.buyCosmetic(profile, CATALOG, "e1", "werewolf_skin_alt", 1).ok)
		Expect.truthy(
			LaunchStore.equip(profile, CATALOG, "skin", "werewolf_skin_alt", "werewolf").ok
		)
		Expect.equal(profile.Store.Equipped.werewolf.skin, "werewolf_skin_alt")
		-- An animation slot: grant a socialIdle through the ledger (a Mastery claim does this) and equip.
		setMastery(profile, "werewolf", 6)
		for candle = 1, 6 do
			Expect.truthy(LaunchStore.claimMastery(profile, CATALOG, "werewolf", candle, 2).ok)
		end
		Expect.truthy(
			LaunchStore.equip(profile, CATALOG, "socialIdle", "werewolf_idle_mastery", "werewolf").ok
		)
		Expect.equal(profile.Store.Equipped.werewolf.socialIdle, "werewolf_idle_mastery")
		-- Wrong slot, wrong monster, unknown slot, unowned monster.
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "inkwork", "werewolf_skin_alt", "werewolf").reason,
			"WRONG_SLOT"
		)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "werewolf_skin_alt", "witch").reason,
			"WRONG_SLOT"
		)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "cape", "werewolf_skin_alt", "werewolf").reason,
			"UNKNOWN_SLOT"
		)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "vampire_skin_alt", "vampire").reason,
			"MONSTER_NOT_OWNED"
		)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "nothing", "werewolf").reason,
			"UNKNOWN_ITEM"
		)
		-- Clearing a slot.
		Expect.truthy(LaunchStore.equip(profile, CATALOG, "skin", nil, "werewolf").ok)
		Expect.equal(profile.Store.Equipped.werewolf.skin, nil)
	end,

	["profile cosmetics equip on the profile, not on a monster"] = function()
		local profile = veteran(1000, 5)
		Expect.truthy(
			LaunchStore.buyCosmetic(profile, CATALOG, "p1", "banner_midnight_paper", 1).ok
		)
		Expect.truthy(
			LaunchStore.equip(profile, CATALOG, "banner", "banner_midnight_paper", nil).ok
		)
		Expect.equal(profile.Store.ProfileEquipped.banner, "banner_midnight_paper")
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "title", "banner_midnight_paper", nil).reason,
			"WRONG_SLOT"
		)
	end,

	["Mastery rewards: claimed once, earned by candle, equipped only when earned, never bought"] = function()
		local profile = veteran(0, 5)
		setMastery(profile, "witch", 2)
		-- Not earned yet.
		Expect.equal(
			LaunchStore.claimMastery(profile, CATALOG, "witch", 3, 1).reason,
			"MASTERY_NOT_EARNED"
		)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "title", "witch_title_mastery", nil).reason,
			"MASTERY_NOT_EARNED"
		)
		-- Candle 2 earns the emote; an unclaimed reward does not equip.
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "emote1", "witch_emote_mastery", "witch").reason,
			"NOT_OWNED"
		)
		local claim = LaunchStore.claimMastery(profile, CATALOG, "witch", 2, 5)
		Expect.truthy(claim.ok)
		Expect.deepEqual(claim.granted, { "witch_emote_mastery" })
		Expect.equal(profile.Wallet.Coins, 0, "Mastery rewards cost and pay nothing")
		Expect.truthy(profile.Inventory.Cosmetics.witch_emote_mastery)
		Expect.equal(
			LaunchStore.claimMastery(profile, CATALOG, "witch", 2, 6).reason,
			"ALREADY_CLAIMED"
		)
		Expect.truthy(
			LaunchStore.equip(profile, CATALOG, "emote2", "witch_emote_mastery", "witch").ok
		)
		Expect.equal(profile.Store.Equipped.witch.emote2, "witch_emote_mastery")
		-- Candle 10 grants the MASTERED skin and pose together.
		setMastery(profile, "witch", 10)
		local last = LaunchStore.claimMastery(profile, CATALOG, "witch", 10, 7)
		Expect.truthy(last.ok)
		local granted = table.clone(last.granted :: { string })
		table.sort(granted)
		Expect.deepEqual(granted, { "witch_pose_mastered", "witch_skin_mastered" })
		Expect.truthy(
			LaunchStore.equip(profile, CATALOG, "skin", "witch_skin_mastered", "witch").ok
		)
		-- A monster the player does not own has no claim.
		setMastery(profile, "vampire", 3)
		Expect.equal(
			LaunchStore.claimMastery(profile, CATALOG, "vampire", 1, 8).reason,
			"MONSTER_NOT_OWNED"
		)
		Expect.equal(LaunchStore.claimMastery(profile, CATALOG, "witch", 11, 8).reason, "INVALID")
	end,

	["Mastery claims through the intent are server-checked and persist"] = function()
		local hub, profile = platform(0, 5)
		setMastery(profile, "ghost", 1)
		Expect.equal(
			hub.request(1, "store.claimMastery", { monsterId = "ghost", candle = 2 }).code,
			"MASTERY_NOT_EARNED"
		)
		local ok = hub.request(1, "store.claimMastery", { monsterId = "ghost", candle = 1 })
		Expect.truthy(ok.ok, tostring(ok.code))
		Expect.deepEqual(ok.data.granted, { "ghost_stamp" })
		Expect.equal(
			hub.request(1, "store.claimMastery", { monsterId = "ghost", candle = 1 }).code,
			"REWARD_ALREADY_CLAIMED"
		)
		local reloaded: any = ProfileMigrations.load(profile).profile
		Expect.truthy(reloaded.Store.MasteryClaims.ghost["1"])
		Expect.truthy(reloaded.Inventory.Cosmetics.ghost_stamp)
		Expect.equal(
			hub.request(
				1,
				"store.equip",
				{ slot = "stamp", itemId = "ghost_stamp", monsterId = "ghost" }
			).ok,
			true
		)
	end,

	["store.catalog returns catalog, ownership, prices and what can be bought"] = withLaunchGate(
		function()
			local hub = platform(700, 5)
			local result = hub.request(1, "store.catalog", {})
			Expect.truthy(result.ok)
			local view = result.data
			Expect.equal(view.coins, 700)
			Expect.equal(
				#view.monsters,
				8,
				"the DEV-ONLY Vampire and Mummy are not in the store (launch gate open)"
			)
			local byId = {}
			for _, monster in view.monsters do
				byId[monster.id] = monster
			end
			Expect.truthy(byId.werewolf.owned)
			Expect.equal(byId.werewolf.canBuy, false)
			Expect.equal(byId.vampire, nil)
			Expect.equal(byId.mummy, nil)
			Expect.equal(byId.patchwork.coins, 600)
			Expect.equal(byId.patchwork.canBuy, true)
			local visibleItems = 0
			for _, item in CATALOG.items do
				if item.monsterId ~= "vampire" and item.monsterId ~= "mummy" then
					visibleItems += 1
				end
			end
			Expect.equal(#view.items, visibleItems, "no Vampire cosmetics either")
			for _, item in view.items do
				Expect.truthy(item.monsterId ~= "vampire", item.id)
			end
			for _, item in view.items do
				if item.id == "vampire_skin_premium" then
					Expect.equal(item.robuxPrice, 399)
					Expect.equal(item.coins, nil)
				end
				Expect.equal(item.productId, nil, "no product ids reach the client")
			end
			-- Read-only: asking changes nothing.
			Expect.equal(hub.ctx.profiles.loaded[1].Wallet.Coins, 700)
		end
	),

	["payloads cannot name prices, balances or ownership"] = function()
		local hub = platform(5000, 5)
		Expect.equal(
			hub.request(
				1,
				"store.buyMonster",
				{ requestId = "r", monsterId = "vampire", coins = 0 }
			).code,
			"REQUEST_INVALID"
		)
		Expect.equal(
			hub.request(1, "store.buyCosmetic", { requestId = "r", itemId = "x", price = 1 }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(
			hub.request(1, "store.buyMonster", { monsterId = "vampire" }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(hub.ctx.profiles.loaded[1].Wallet.Coins, 5000)
	end,

	["store intents are rate limited"] = function()
		local hub = platform(0, 5)
		local limited = false
		for index = 1, 40 do
			local result = hub.request(
				1,
				"store.buyCosmetic",
				{ requestId = "spam" .. index, itemId = "title_gravedigger" }
			)
			if result.code == "RATE_LIMITED" then
				limited = true
				break
			end
		end
		Expect.truthy(limited)
	end,

	["receipts keep only the newest request ids"] = function()
		local profile = veteran(0, 5)
		for index = 1, LaunchStore.MAX_REQUEST_RECEIPTS + 20 do
			LaunchStore.recordReceipt(profile, "req:r" .. index, "cosmetic", "x", index)
		end
		profile.Store.Receipts["robux:keep"] =
			{ Result = "granted", At = 0, Kind = "coinPack", Ref = "POCKET" }
		LaunchStore.compactReceipts(profile)
		local requests = 0
		for key in profile.Store.Receipts do
			if string.sub(key, 1, 4) == "req:" then
				requests += 1
			end
		end
		Expect.equal(requests, LaunchStore.MAX_REQUEST_RECEIPTS)
		Expect.truthy(profile.Store.Receipts["robux:keep"], "Robux receipts are permanent")
		Expect.equal(profile.Store.Receipts["req:r1"], nil)
	end,
}
