--!strict
-- Launch monetization (docs/architecture/LAUNCH_STORE.md, "Launch monetization"): per-universe
-- product ids (Economy/ProductIds), the Coin ladder's value curve, the computed honest labels, and
-- the premium (Robux) cosmetic receipt path that stays hidden while its product id is 0.
-- Product ids used in the receipt cases are TEST-ONLY numbers; no such product exists.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local CoinPackReceipts = require(Shared.Meta.CoinPackReceipts)
local CoinPacks = require(Shared.Economy.CoinPacks)
local CoinShopView = require(Shared.UX.CoinShopView)
local DevTestGate = require(Shared.Flags.DevTestGate)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local ProductIds = require(Shared.Economy.ProductIds)
local Server = game:GetService("ServerScriptService").Server
local PlatformServer = require(Server.Platform.PlatformServer)
local ReceiptRouter = require(Server.Platform.ReceiptRouter)

local DEV_IDS = {
	POCKET = 3718880151,
	POUCH = 3718880279,
	STASH = 3718880384,
	HAUL = 3718880495,
	VAULT = 3718880623,
}

local function strip(packs: { ProductIds.Pack }): { { any } }
	local out = {}
	for _, pack in packs do
		table.insert(out, { pack.id, pack.coins, pack.robux })
	end
	return out
end

return {
	-- Per-universe product ids ---------------------------------------------------------------------
	["product ids resolve per universe from one table, with the same ladder everywhere"] = function()
		Expect.deepEqual(ProductIds.validate(), {})
		Expect.equal(ProductIds.PRIVATE_DEV, 10770745836)
		Expect.equal(ProductIds.PRODUCTION, 10771775715)
		local dev = ProductIds.resolvePacks(CoinPacks.LADDER, ProductIds.PRIVATE_DEV)
		for _, pack in dev do
			Expect.equal(pack.productId, DEV_IDS[pack.id], pack.id .. " keeps its dev product")
		end
		-- Studio's unpublished places (GameId 0) and the headless specs behave as before: dev ids.
		Expect.deepEqual(ProductIds.resolvePacks(CoinPacks.LADDER, 0), dev)
		Expect.deepEqual(CoinPacks.PACKS, dev, "the specs run as an unpublished place")
		-- Production: the same names, Coins and Robux; never a dev id.
		local prod = ProductIds.resolvePacks(CoinPacks.LADDER, ProductIds.PRODUCTION)
		Expect.deepEqual(strip(prod), strip(dev))
		for _, pack in prod do
			Expect.truthy(pack.productId >= 0, pack.id)
			Expect.truthy(pack.productId ~= DEV_IDS[pack.id], pack.id .. " reuses the dev id")
		end
		-- Any other universe sells nothing.
		for _, pack in ProductIds.resolvePacks(CoinPacks.LADDER, 123456789) do
			Expect.equal(pack.productId, 0, pack.id)
		end
		Expect.equal(ProductIds.cosmetic(123456789, "vampire_skin_premium"), 0)
	end,

	["product-id universes are exactly the PlaceConfig environments of the same name"] = function()
		local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
		local PlaceDirectory = require(Server.Platform.PlaceDirectory)
		for universe in ProductIds.UNIVERSES do
			local env = PlaceDirectory.environmentFor(PlaceConfig, universe)
			Expect.truthy(env ~= nil, tostring(universe) .. " has no PlaceConfig environment")
			Expect.equal((env :: any).name, ProductIds.ENVIRONMENT_OF[universe])
		end
		for universe in PlaceConfig do
			Expect.truthy(
				ProductIds.UNIVERSES[universe] ~= nil,
				tostring(universe) .. " has no ids"
			)
		end
		Expect.equal(ProductIds.ENVIRONMENT_OF[ProductIds.PRODUCTION], "production")
		-- Production sells the five packs and Curtain Call (created 2026-10-18), with ids of its
		-- own (never the dev universe's).
		for _, pack in ProductIds.resolvePacks(CoinPacks.LADDER, ProductIds.PRODUCTION) do
			Expect.truthy(pack.productId > 0, pack.id)
		end
		local prodSkin = ProductIds.cosmetic(ProductIds.PRODUCTION, "vampire_skin_premium")
		Expect.truthy(prodSkin > 0)
		Expect.truthy(
			prodSkin ~= ProductIds.cosmetic(ProductIds.PRIVATE_DEV, "vampire_skin_premium")
		)
	end,

	["a pack with no product in a universe is hidden there and never mapped by ProcessReceipt"] = function()
		local flags = FeatureFlags.resolve(nil)
		local prod = ProductIds.resolvePacks(CoinPacks.LADDER, ProductIds.PRODUCTION)
		local map = ReceiptRouter.launchProducts(flags, prod)
		local configured = 0
		for _, pack in prod do
			if pack.productId > 0 then
				configured += 1
				Expect.equal(map[pack.productId], pack)
			end
		end
		local mapped = 0
		for _ in map do
			mapped += 1
		end
		Expect.equal(mapped, configured, "only configured packs map")
		Expect.equal(map[0], nil)
		-- The Coins counter opens only with at least one pack for sale, and shows only those.
		local state = { store = { preview = true, coins = true }, profile = { coins = 10 } }
		local view = CoinShopView.build(state, prod)
		Expect.equal(view.open, configured > 0)
		Expect.equal(#view.tiles, configured)
		local none = ProductIds.resolvePacks(CoinPacks.LADDER, 123456789)
		Expect.falsy(CoinShopView.build(state, none).open)
		-- A receipt for an id this universe does not sell is NotProcessedYet and grants nothing.
		local ctx = Fakes.context()
		local profile: any = ctx.profiles.add(5, function(p)
			p.Wallet.Coins = 100
		end)
		local env: any = {
			products = {},
			isCosmetic = function()
				return false
			end,
		}
		local decision, reason = ReceiptRouter.process(
			ctx,
			env,
			ReceiptRouter.launchProducts(flags, none),
			{ PlayerId = 5, ProductId = DEV_IDS.POCKET, PurchaseId = "X1" } :: any
		)
		Expect.equal(decision, "notProcessed")
		Expect.equal(reason, "unknownProduct")
		Expect.equal(profile.Wallet.Coins, 100)
	end,

	-- The value curve and the labels ---------------------------------------------------------------
	["Coins per Robux never decreases as the price grows"] = function()
		local ladder = CoinPacks.LADDER
		Expect.equal(#ladder, 5)
		for index = 2, #ladder do
			local a, b = ladder[index - 1], ladder[index]
			Expect.truthy(b.robux > a.robux, b.id .. " costs more than " .. a.id)
			Expect.truthy(b.coins > a.coins, b.id .. " gives more Coins than " .. a.id)
			-- b.coins / b.robux >= a.coins / a.robux, without floating point.
			Expect.truthy(b.coins * a.robux >= a.coins * b.robux, b.id .. " gives worse value")
		end
		Expect.deepEqual(CoinPackReceipts.validate(CoinPacks.PACKS), {})
	end,

	["labels are computed from the pack data: BEST VALUE on VAULT, ROSTER VALUE on HAUL"] = function()
		local packs = CoinPacks.PACKS
		-- BEST VALUE: the highest Coins per Robux, checked against every other pack.
		local best = CoinShopView.bestValue(packs)
		Expect.equal(best, "VAULT")
		local vault = CoinPacks.BY_ID.VAULT
		for _, pack in packs do
			Expect.truthy(vault.coins * pack.robux >= pack.coins * vault.robux, pack.id)
		end
		-- ROSTER VALUE: one HAUL (3,750) covers all six 600-Coin monsters (3,600), STASH (1,750)
		-- does not, and no mix of packs reaches 3,600 for fewer Robux than one HAUL.
		local roster = CoinShopView.rosterCoins()
		Expect.equal(
			roster,
			#LaunchCatalogPricing.COIN_MONSTERS * LaunchCatalogPricing.MONSTER_COINS
		)
		Expect.equal(roster, 3600)
		Expect.truthy(CoinPacks.BY_ID.HAUL.coins >= roster)
		Expect.truthy(CoinPacks.BY_ID.STASH.coins < roster)
		Expect.equal(CoinShopView.cheapestRobuxFor(packs, roster), CoinPacks.BY_ID.HAUL.robux)
		Expect.equal(CoinShopView.rosterValue(packs), "HAUL")
		local labels = CoinShopView.labels(packs)
		Expect.deepEqual(labels.VAULT, { CoinShopView.BEST_VALUE })
		Expect.deepEqual(labels.HAUL, { CoinShopView.ROSTER_VALUE })
		for _, id in { "POCKET", "POUCH", "STASH" } do
			Expect.deepEqual(labels[id], {}, id)
		end
		-- MOST POPULAR needs real purchase data: nothing claims it.
		Expect.equal(CoinShopView.MOST_POPULAR_PACK, nil)
		-- The sentences say why, from the data, never a Coins-per-Robux figure or a discount.
		local line = CoinShopView.labelLine(CoinShopView.ROSTER_VALUE) :: string
		Expect.truthy(string.find(line, "3,600", 1, true) ~= nil, line)
		Expect.truthy(string.find(line, "6", 1, true) ~= nil, line)
		for _, label in { CoinShopView.BEST_VALUE, CoinShopView.ROSTER_VALUE } do
			local words = string.lower(label .. " " .. (CoinShopView.labelLine(label) or ""))
			for _, banned in { "%", " off", "save", "was ", "per robux", "discount", "limited" } do
				Expect.falsy(string.find(words, banned, 1, true), label .. ": " .. banned)
			end
		end
	end,

	["a label is never asserted: change the data and it moves or disappears"] = function()
		-- A ladder whose biggest pack is worse value loses BEST VALUE to the better pack.
		local worse = {
			{ id = "A", coins = 100, robux = 10, productId = 1 },
			{ id = "B", coins = 1000, robux = 50, productId = 2 },
			{ id = "C", coins = 4000, robux = 400, productId = 3 },
		}
		local labels = CoinShopView.labels(worse)
		Expect.deepEqual(labels.B, { CoinShopView.BEST_VALUE })
		-- 3,600 Coins: four B (R$200) beat one C (R$400), so C is NOT roster value.
		Expect.equal(CoinShopView.rosterValue(worse), nil)
		Expect.deepEqual(labels.C, {})
		-- One pack alone: no labels at all.
		Expect.deepEqual(CoinShopView.labels({ worse[1] }).A, {})
	end,

	-- Premium (Robux) cosmetics -------------------------------------------------------------------
	["premium cosmetics map only FINAL Robux items with a real id, and stay hidden at 0"] = function()
		DevTestGate.setHeadlessOverride(true) -- the Vampire's items are visible in this case
		local flags = FeatureFlags.resolve(nil)
		-- A universe with no premium ids (0): nothing maps.
		Expect.deepEqual(
			ReceiptRouter.cosmeticProducts(flags, nil, function()
				return 0
			end),
			{}
		)
		-- The shipped universes each have their own Curtain Call product (created 2026-10-18).
		for universe in ProductIds.UNIVERSES do
			Expect.truthy(ProductIds.cosmetic(universe, "vampire_skin_premium") > 0, universe)
		end
		-- With ids, only FINAL ROBUX items map: every uploaded premium skin, never a Coin item.
		local function idOf(itemId: string): number
			return if itemId == "vampire_skin_premium"
				then 9101
				elseif itemId == "witch_skin_premium" then 9102
				elseif itemId == "vampire_skin_alt" then 9103
				else 0
		end
		Expect.deepEqual(ReceiptRouter.cosmeticProducts(flags, nil, idOf), {
			[9101] = { kind = "cosmetics", cosmetics = { "vampire_skin_premium" } },
			[9102] = { kind = "cosmetics", cosmetics = { "witch_skin_premium" } },
		})
		local premium = LaunchCatalog.get(LaunchCatalog.DEFAULT, "vampire_skin_premium") :: any
		Expect.equal(premium.art, "FINAL")
		Expect.truthy(LaunchCatalog.has(premium, "ROBUX"))
		-- A PLANNED premium never maps, even with an id.
		local def = LaunchCatalog.seed()
		for _, item in def.items do
			if item.id == "witch_skin_premium" then
				item.art = "PLANNED"
				item.previewRef = nil
			end
		end
		Expect.deepEqual(
			ReceiptRouter.cosmeticProducts(flags, LaunchCatalog.new(def), idOf),
			{ [9101] = { kind = "cosmetics", cosmetics = { "vampire_skin_premium" } } }
		)
		-- The kill switch maps nothing.
		local off = FeatureFlags.resolve({ launchReceipts = false })
		Expect.deepEqual(
			ReceiptRouter.cosmeticProducts(off, nil, function()
				return 9101
			end),
			{}
		)
		-- The Vampire is live for launch (no dev gate): its premium skin maps with the gate closed.
		DevTestGate.setHeadlessOverride(false)
		Expect.deepEqual(
			ReceiptRouter.cosmeticProducts(flags, nil, function(itemId: string)
				return if itemId == "vampire_skin_premium" then 9101 else 0
			end),
			{ [9101] = { kind = "cosmetics", cosmetics = { "vampire_skin_premium" } } }
		)
		DevTestGate.setHeadlessOverride(nil)
	end,

	["a premium cosmetic receipt grants once, after the save, and confirms with a push"] = function()
		DevTestGate.setHeadlessOverride(true)
		local flags = FeatureFlags.resolve(nil)
		local ctx = Fakes.context()
		local profile: any = ctx.profiles.add(5)
		local env: any = PlatformServer.defaultEnvironment()
		env.products = ReceiptRouter.withCosmetics(
			env.products,
			ReceiptRouter.cosmeticProducts(flags, nil, function(itemId: string)
				return if itemId == "vampire_skin_premium" then 9101 else 0
			end)
		)
		local receipt: any = { PlayerId = 5, ProductId = 9101, PurchaseId = "C1" }
		ctx.profiles.commitFails = true
		Expect.equal((ReceiptRouter.process(ctx, env, {}, receipt)), "notProcessed")
		Expect.equal(#ctx.push.sent, 0, "no push before the save")
		ctx.profiles.commitFails = false
		Expect.equal((ReceiptRouter.process(ctx, env, {}, receipt)), "granted")
		Expect.truthy(profile.Inventory.Cosmetics.vampire_skin_premium)
		local push = ctx.push.last(5, ReceiptRouter.PUSH_COSMETIC_GRANTED)
		Expect.deepEqual(push.items, { "vampire_skin_premium" })
		-- A re-delivery never grants twice and is acknowledged again.
		Expect.equal((ReceiptRouter.process(ctx, env, {}, receipt)), "granted")
		local count = 0
		for key in profile.Entitlements do
			if key == "purchase:C1" then
				count += 1
			end
		end
		Expect.equal(count, 1)
		DevTestGate.setHeadlessOverride(nil)
	end,
}
