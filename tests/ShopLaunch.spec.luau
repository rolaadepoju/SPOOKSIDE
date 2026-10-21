--!strict
-- The Curiosity Shop's launch catalog and purchase flow (Shop V2 completion): FEATURED built from
-- real items only, the Hub's focus request, honest acquisition labels (COINS / PREMIUM / MASTERY, no
-- buy ticket on a Mastery reward), the hidden ANIMATIONS / POSES shelf and the universal emote, the
-- six equal 600-Coin monsters with their ability line, and the premium (Robux) skin path end to
-- end: exact-once receipt, durable save before PurchaseGranted, rejoin persistence, an owned item
-- never offered again, and a product id of 0 never a purchase. The Coin-pack art table (TEMP,
-- id 0 until the lead uploads) is checked here too.
-- Product ids used below are TEST-ONLY numbers; no such product exists.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local DevTestGate = require(Shared.Flags.DevTestGate)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local ProductIds = require(Shared.Economy.ProductIds)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)
local ShopArt = require(Shared.UX.ShopArt)
local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local Server = game:GetService("ServerScriptService").Server
local PlatformServer = require(Server.Platform.PlatformServer)
local ReceiptRouter = require(Server.Platform.ReceiptRouter)

local DEFAULT = Fixtures.vampireOnlySkins()
local PREMIUM = "vampire_skin_premium" -- Curtain Call, FINAL, Robux
local SKIN = "vampire_skin_alt" -- Velvet Moth, FINAL, Coins
local EMOTE = "vampire_emote_coin" -- Cape Flourish, FINAL, Coins
local TEST_PRODUCT = 9101 -- TEST ONLY

local function profileOf(coins: number, owned: { string }?): any
	local profile: any = ProfileSchema.default()
	for _, id in owned or { "werewolf", "witch", "ghost", "skeleton", "vampire" } do
		profile.Inventory.Monsters[id] = true
	end
	profile.Wallet.Coins = coins
	profile.Progression.Level = 5
	return profile
end

local function hubState(): { [string]: any }
	return { store = { preview = true, coins = true }, profile = { coins = 1000 } }
end

local function shopOf(
	profile: any,
	catalog: LaunchCatalog.Catalog?,
	productIds: { [string]: number }?
): ShopSceneView.View
	local view: any = LaunchStore.view(profile, catalog or DEFAULT)
	for _, item in view.items do
		local id = if productIds then productIds[item.id] else nil
		item.robuxProductId = if item.owned == true then 0 else id or 0
	end
	return ShopSceneView.build(hubState(), { vampire = false, catalog = view })
end

local function entryOf(view: ShopSceneView.View, id: string): ShopCosmeticsView.Entry
	return ShopCosmeticsView.find(view.cosmetics, id) :: ShopCosmeticsView.Entry
end

local function idsOf(list: { ShopCosmeticsView.Entry }): { string }
	local out = {}
	for _, entry in list do
		table.insert(out, entry.id)
	end
	return out
end

-- The shipped catalog plus launch-shaped rows the shipped data does not have yet (a FINAL Mastery
-- skin, a Coin READY animation, a universal emote).
local function fixtureCatalog(): LaunchCatalog.Catalog
	local def = Fixtures.vampireOnlyDefinition()
	for _, item in def.items do
		if item.id == "vampire_skin_mastered" then
			Fakes.finish(item)
		end
	end
	table.insert(def.items, {
		id = "ghost_ready_fixture",
		kind = "readyAnim",
		scope = "MONSTER_SPECIFIC",
		monsterId = "ghost",
		displayName = "Ghost Wait",
		acquisition = { "COINS" },
		coins = 250,
		crateEligible = false,
		art = "FINAL",
	})
	table.insert(def.items, {
		id = "emote_bow",
		kind = "emote",
		scope = "UNIVERSAL",
		compatibility = { "witch", "vampire" },
		displayName = "Grand Bow",
		acquisition = { "COINS" },
		coins = 200,
		crateEligible = false,
		art = "FINAL",
	})
	return LaunchCatalog.new(def)
end

-- A premium receipt environment: the router's cosmetic products for a TEST id.
local function premiumEnv(): any
	local flags = FeatureFlags.resolve(nil)
	local env: any = PlatformServer.defaultEnvironment()
	env.products = ReceiptRouter.withCosmetics(
		env.products,
		ReceiptRouter.cosmeticProducts(flags, nil, function(itemId: string)
			return if itemId == PREMIUM then TEST_PRODUCT else 0
		end)
	)
	return env
end

local function receipt(purchaseId: string, productId: number): any
	return { PlayerId = 5, ProductId = productId, PurchaseId = purchaseId }
end

return {
	-- FEATURED ---------------------------------------------------------------------------------------
	["FEATURED lists only real items the player does not own: buyable first, Curtain Call coming soon"] = function()
		local view = shopOf(profileOf(1000))
		local featured = idsOf(view.cosmetics.featured)
		-- Buyable first: the skin and the emote, then the next buyable Coin pieces (the Monster Collection
		-- clips); Curtain Call (coming soon, no product here) comes after everything buyable, so the four
		-- places fill before it.
		Expect.deepEqual({ featured[1], featured[2] }, { SKIN, EMOTE })
		Expect.equal(#featured, ShopCosmeticsView.FEATURED_MAX)
		Expect.equal((entryOf(view, featured[3]) :: ShopCosmeticsView.Entry).sale, "coins")
		Expect.equal((entryOf(view, featured[4]) :: ShopCosmeticsView.Entry).sale, "coins")
		Expect.falsy(table.find(featured, PREMIUM))
		-- Everything on it is real (FINAL art), unowned, and for sale in coins or premium.
		for _, entry in view.cosmetics.featured do
			Expect.equal(entry.art, "FINAL", entry.id)
			Expect.falsy(entry.owned, entry.id)
			Expect.truthy(entry.sale == "coins" or entry.sale == "robux", entry.id)
		end
		-- The landing opens on the first item, standing on the stage; no pack hero while it has items.
		local landing = ShopSceneView.initial()
		Expect.equal((ShopSceneView.entry(view, landing) :: any).id, SKIN)
		local hero = ShopSceneView.hero(view, landing)
		Expect.equal(hero.kind, "figure")
		Expect.equal(hero.monsterId, "vampire")
		Expect.equal(hero.skinItem, SKIN)
		-- Curtain Call has no product here: coming soon, no price, no ticket.
		local premium = entryOf(view, PREMIUM)
		Expect.equal(ShopCosmeticsView.ticket(premium, ShopCosmeticsView.idle()), nil)
		Expect.equal(ShopCosmeticsView.statusLine(premium), ShopCosmeticsView.COMING_SOON_LINE)
		-- Owned items leave FEATURED; with nothing left it falls back to the Coin-pack hero.
		local owned = profileOf(1000)
		owned.Inventory.Cosmetics[SKIN] = true
		owned.Inventory.Cosmetics[EMOTE] = true
		owned.Inventory.Cosmetics[PREMIUM] = true
		-- What is left to feature: the Monster Collection clips and identity items.
		local ANIMATION_KINDS = { socialIdle = true, readyAnim = true, resultPose = true }
		local all = shopOf(owned)
		for _, entry in all.cosmetics.featured do
			Expect.truthy(
				entry.identity or ANIMATION_KINDS[entry.kind],
				entry.id .. " is left to feature"
			)
		end
		-- Own everything for sale (identity items included): nothing is left, the Coin pack leads.
		for _, item in DEFAULT.items do
			owned.Inventory.Cosmetics[item.id] = true
		end
		local everything = shopOf(owned)
		Expect.equal(#everything.cosmetics.featured, 0)
		Expect.equal(ShopSceneView.hero(everything, landing).kind, "pack")
		-- A player without the Vampire has no Vampire piece to feature; the starters' Collection clips
		-- and identity items remain.
		local none = shopOf(profileOf(1000, { "werewolf", "witch", "ghost", "skeleton" }))
		for _, entry in none.cosmetics.featured do
			Expect.truthy(entry.identity or ANIMATION_KINDS[entry.kind], entry.id)
			Expect.falsy(entry.monsterId == "vampire", entry.id)
		end
	end,

	["a buyable premium item is featured with the buyable ones; no discount, scarcity or fake label anywhere"] = function()
		local view = shopOf(profileOf(1000), nil, { [PREMIUM] = TEST_PRODUCT })
		local ids = idsOf(view.cosmetics.featured)
		Expect.deepEqual({ ids[1], ids[2], ids[3] }, { SKIN, PREMIUM, EMOTE })
		local words = {}
		for _, entry in view.cosmetics.featured do
			local slip = ShopCosmeticsView.slip(entry, true)
			table.insert(
				words,
				slip.kicker .. " " .. slip.name .. " " .. slip.line .. " " .. (slip.stamp or "")
			)
			local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle())
			if ticket then
				table.insert(words, ticket.label .. " " .. (ticket.priceText or ""))
			end
		end
		local text = string.lower(table.concat(words, "\n"))
		for _, banned in
			{
				"% off",
				"sale",
				"discount",
				"limited",
				"only ",
				"hurry",
				"last chance",
				"was ",
				"best value",
				"most popular",
			}
		do
			Expect.falsy(string.find(text, banned, 1, true), banned)
		end
	end,

	["FEATURED never holds more than its cap"] = function()
		local def = LaunchCatalog.seed()
		for index = 1, 6 do
			table.insert(def.items, {
				id = "vampire_extra_" .. index,
				kind = "emote",
				scope = "MONSTER_SPECIFIC",
				monsterId = "vampire",
				displayName = "Extra " .. index,
				acquisition = { "COINS" },
				coins = 200,
				crateEligible = false,
				art = "FINAL",
			})
		end
		local view = shopOf(profileOf(5000), LaunchCatalog.new(def))
		Expect.equal(#view.cosmetics.featured, ShopCosmeticsView.FEATURED_MAX)
	end,

	-- Focus --------------------------------------------------------------------------------------------
	["the Hub's focus opens the right category with the item previewed, and changes nothing else"] = function()
		local profile = profileOf(1000, { "werewolf", "witch", "ghost", "skeleton" })
		local view = shopOf(profile)
		local landing = ShopSceneView.initial()
		-- A monster id opens MONSTERS on that monster.
		local patch = ShopSceneView.focusState(view, landing, "patchwork")
		Expect.equal((patch :: any).category, "monsters")
		Expect.equal((patch :: any).item, "patchwork")
		Expect.equal((ShopSceneView.entry(view, patch :: any) :: any).id, "patchwork")
		Expect.equal(ShopSceneView.hero(view, patch :: any).monsterId, "patchwork")
		-- An item id opens its own shelf with it previewed.
		local rich = shopOf(profileOf(1000))
		local skin = ShopSceneView.focusState(rich, landing, SKIN)
		Expect.equal((skin :: any).category, "skins")
		Expect.equal((skin :: any).item, SKIN)
		local emote = ShopSceneView.focusState(rich, landing, EMOTE)
		Expect.equal((emote :: any).category, "emotes")
		Expect.equal(ShopSceneView.hero(rich, emote :: any).emoteItem, EMOTE)
		local premium = ShopSceneView.focusState(rich, landing, PREMIUM)
		Expect.equal((premium :: any).category, "skins")
		Expect.equal((ShopSceneView.entry(rich, premium :: any) :: any).id, PREMIUM)
		-- The pack the player had chosen is kept.
		Expect.equal((skin :: any).pack, landing.pack)
		-- Nothing real behind the id: no change (a starter monster, a planned item, nonsense, nil).
		Expect.equal(ShopSceneView.focusState(rich, landing, "werewolf"), nil)
		Expect.equal(ShopSceneView.focusState(rich, landing, "witch_skin_alt"), nil)
		Expect.equal(ShopSceneView.focusState(rich, landing, "nope"), nil)
		Expect.equal(ShopSceneView.focusState(rich, landing, nil), nil)
		-- An item of a monster the player does not own is not on a shelf.
		Expect.equal(ShopSceneView.focusState(view, landing, SKIN), nil)
		-- Focus is a selection: it bought and equipped nothing.
		Expect.equal(profile.Wallet.Coins, 1000)
		Expect.equal(profile.Inventory.Monsters.patchwork, nil)
	end,

	-- Acquisition labels ----------------------------------------------------------------------------------
	["every skin names how it is acquired: COINS, PREMIUM or MASTERY, and a Mastery reward has no buy ticket"] = function()
		local catalog = fixtureCatalog()
		local profile = profileOf(100000)
		local view = shopOf(profile, catalog)
		Expect.equal(entryOf(view, SKIN).acquire, "COINS")
		Expect.equal(entryOf(view, PREMIUM).acquire, "PREMIUM")
		-- The candle-10 MASTERED skin nobody holds is shelved as a LOCKED goal: no price, VIEW MASTERY.
		local locked = entryOf(view, "vampire_skin_mastered")
		Expect.truthy(locked.masteredLocked)
		Expect.falsy(locked.owned)
		local lockedTicket = ShopCosmeticsView.ticket(locked, ShopCosmeticsView.idle()) :: any
		Expect.equal(lockedTicket.action, "viewMastery") -- the way to earn it, never a buy
		Expect.equal(lockedTicket.priceText, nil)
		-- The server refuses to sell it, whatever the client shows.
		Expect.equal(
			LaunchStore.buyCosmetic(profile, catalog, "m1", "vampire_skin_mastered", 1).reason,
			"NOT_FOR_SALE"
		)
		-- Once earned and claimed it is owned: shelved, labelled MASTERY, wearable, never priced.
		profile.Inventory.Cosmetics.vampire_skin_mastered = true
		view = shopOf(profile, catalog)
		local mastered = entryOf(view, "vampire_skin_mastered")
		Expect.equal(mastered.acquire, "MASTERY")
		Expect.equal(mastered.sale, "mastery")
		-- No price and no buy: its only ticket is EQUIP NOW.
		Expect.equal(ShopCosmeticsView.priceCount(mastered, ShopCosmeticsView.idle()), 0)
		Expect.falsy(mastered.canBuy)
		Expect.equal(mastered.coins, nil)
		Expect.equal(mastered.robux, nil)
		Expect.equal(mastered.productId, 0)
		-- The slip carries the label.
		local st = { category = "skins", pack = "STASH", item = "vampire_skin_mastered" }
		local slip = ShopSceneView.slip(view, st) :: ShopSceneView.Slip
		Expect.equal(slip.stamp, "MASTERY")
		Expect.equal(
			(ShopSceneView.slip(view, { category = "skins", pack = "STASH", item = SKIN }) :: any).stamp,
			"COINS"
		)
		-- A Mastery reward never reaches FEATURED (it is not for sale).
		for _, entry in view.cosmetics.featured do
			Expect.falsy(entry.acquire == "MASTERY", entry.id)
		end
		local ticket = ShopCosmeticsView.ticket(mastered, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "equip")
		Expect.equal(ticket.label, "EQUIP NOW")
	end,

	["the shipped Mastery rewards are PLANNED, so no Mastery item is on any shelf today"] = function()
		local view = shopOf(profileOf(1000))
		for _, list in { view.cosmetics.skins, view.cosmetics.emotes, view.cosmetics.animations } do
			for _, entry in list do
				-- only the candle-10 MASTERED skin, locked, may stand as a goal
				Expect.falsy(entry.acquire == "MASTERY" and not entry.masteredLocked, entry.id)
			end
		end
	end,

	-- ANIMATIONS / POSES and universal emotes -------------------------------------------------------------
	["ANIMATIONS / POSES shows only real (FINAL) animations, which equip into their own slot"] = function()
		-- The shipped catalog: the Monster Collection clips of the owned monster stand on the shelf.
		local view = shopOf(profileOf(1000))
		Expect.truthy(#view.cosmetics.animations > 0)
		Expect.equal((ShopSceneView.category(view, "animations") :: any).state, "live")
		for _, entry in view.cosmetics.animations do
			Expect.equal(entry.art, "FINAL", entry.id)
		end
		local catalog = fixtureCatalog()
		local profile = profileOf(1000)
		local live = shopOf(profile, catalog)
		Expect.equal((ShopSceneView.category(live, "animations") :: any).state, "live")
		local anim = entryOf(live, "ghost_ready_fixture")
		Expect.equal(anim.shelf, "animations")
		Expect.equal(anim.slot, "readyAnim")
		Expect.equal(anim.acquire, "COINS")
		local slip = ShopCosmeticsView.slip(anim, false)
		Expect.truthy(string.find(slip.kicker, "READY ANIMATION", 1, true) == 1, slip.kicker)
		Expect.equal(slip.tag, ShopCosmeticsView.PREVIEW_SOON)
		-- Buy, then EQUIP NOW into readyAnim, then EQUIPPED.
		Expect.truthy(LaunchStore.buyCosmetic(profile, catalog, "a1", "ghost_ready_fixture", 1).ok)
		local owned = entryOf(shopOf(profile, catalog), "ghost_ready_fixture")
		Expect.equal(
			(ShopCosmeticsView.ticket(owned, ShopCosmeticsView.idle()) :: any).action,
			"equip"
		)
		Expect.truthy(LaunchStore.equip(profile, catalog, owned.slot, owned.id, "ghost").ok)
		Expect.truthy(entryOf(shopOf(profile, catalog), "ghost_ready_fixture").equipped)
		-- A PLANNED animation (the shipped Mastery ladder) never shows.
		Expect.equal(ShopCosmeticsView.find(live.cosmetics, "vampire_ready_mastery"), nil)
	end,

	["a universal emote stands on the first owned monster it fits and is worn there"] = function()
		local catalog = fixtureCatalog()
		local profile = profileOf(1000)
		local view = shopOf(profile, catalog)
		local bow = entryOf(view, "emote_bow")
		Expect.truthy(bow.universal)
		Expect.equal(
			bow.monsterId,
			"witch",
			"catalog order: the first owned monster in its compatibility"
		)
		local slip = ShopCosmeticsView.slip(bow, true)
		Expect.truthy(string.find(slip.kicker, "UNIVERSAL", 1, true) ~= nil, slip.kicker)
		Expect.equal(
			ShopSceneView.hero(view, { category = "emotes", pack = "STASH", item = "emote_bow" }).emoteItem,
			"emote_bow"
		)
		-- Bought once, worn on the stage monster through the equip intent.
		Expect.truthy(LaunchStore.buyCosmetic(profile, catalog, "u1", "emote_bow", 1).ok)
		Expect.truthy(LaunchStore.equip(profile, catalog, "emote1", "emote_bow", "witch").ok)
		Expect.truthy(LaunchStore.equip(profile, catalog, "emote1", "emote_bow", "vampire").ok)
		-- Nobody it fits: not shown at all.
		local plain = shopOf(profileOf(1000, { "werewolf", "ghost" }), catalog)
		Expect.equal(ShopCosmeticsView.find(plain.cosmetics, "emote_bow"), nil)
		-- The confirm card for a Coin cosmetic restates the price; a universal one says so.
		local confirm = ShopCosmeticsView.confirm(bow)
		Expect.equal(confirm.priceText, "200")
		Expect.truthy(string.find(confirm.lines[1], "every monster it fits", 1, true) ~= nil)
	end,

	-- MONSTERS ---------------------------------------------------------------------------------------------
	["the six Coin monsters are listed equal: 600 Coins, an ability line, BUY, then EQUIP NOW"] = function()
		local profile = profileOf(5000, { "werewolf", "witch", "ghost", "skeleton" })
		local view = shopOf(profile)
		Expect.equal(#view.cosmetics.monsters, 6)
		Expect.deepEqual(
			idsOf(view.cosmetics.monsters),
			{ "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" }
		)
		for _, entry in view.cosmetics.monsters do
			Expect.equal(entry.coins, 600, entry.id)
			Expect.equal(entry.sale, "coins")
			Expect.falsy(entry.owned)
			local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
			Expect.equal(ticket.label, "BUY", entry.id)
			Expect.equal(ticket.priceText, "600", entry.id)
			-- Name, ability summary and the sidegrade promise; no rank, no power claim.
			local slip = ShopCosmeticsView.slip(entry, true)
			Expect.truthy(#slip.name > 0)
			local ability = ShopCosmeticsView.abilitySummary(entry.id)
			Expect.truthy(ability ~= nil and #(ability :: string) > 8, entry.id)
			Expect.truthy(string.find(slip.line, ability :: string, 1, true) ~= nil, slip.line)
			Expect.truthy(
				#slip.line <= 150,
				entry.id .. " slip line fits the paper: " .. #slip.line
			)
			Expect.truthy(string.find(slip.line, "never stronger", 1, true) ~= nil)
			local words = string.lower(slip.kicker .. " " .. slip.line)
			for _, banned in { "strongest", "best monster", "rare", "legendary", "epic", "tier" } do
				Expect.falsy(string.find(words, banned, 1, true), entry.id .. " " .. banned)
			end
			-- Each is a real, live roster monster with a stage look.
			Expect.truthy(MonsterCatalog.get(entry.id) ~= nil)
		end
		-- 599 is refused, 600 buys and EQUIP NOW follows on the next catalog read.
		local poor = profileOf(599, { "werewolf", "witch", "ghost", "skeleton" })
		local refused = LaunchStore.buyMonster(poor, DEFAULT, "r1", "patchwork", 1)
		Expect.falsy(refused.ok)
		Expect.equal(refused.reason, "INSUFFICIENT_COINS")
		Expect.equal(poor.Wallet.Coins, 599)
		poor.Wallet.Coins = 600
		Expect.truthy(LaunchStore.buyMonster(poor, DEFAULT, "r2", "patchwork", 2).ok)
		Expect.equal(poor.Wallet.Coins, 0)
		local reloaded: any = ProfileMigrations.load(poor).profile
		Expect.truthy(reloaded.Inventory.Monsters.patchwork, "ownership persists in the profile")
		local owned = entryOf(shopOf(reloaded), "patchwork")
		local ticket = ShopCosmeticsView.ticket(owned, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "equipMonster")
		Expect.equal(ticket.label, "EQUIP NOW")
	end,

	-- Premium (Robux) skin: the receipt path ----------------------------------------------------------------
	["a premium skin receipt grants once, only after the durable save, and again-delivered is idempotent"] = function()
		DevTestGate.setHeadlessOverride(false)
		local ctx = Fakes.context()
		local profile: any = ctx.profiles.add(5, function(p)
			p.Inventory.Monsters.vampire = true
		end)
		local env = premiumEnv()
		-- The save fails: nothing is acknowledged, no confirmation reaches the buyer.
		ctx.profiles.commitFails = true
		local decision, why = ReceiptRouter.process(ctx, env, {}, receipt("R1", TEST_PRODUCT))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "saveFailed")
		Expect.equal(#ctx.push.sent, 0)
		-- Roblox re-delivers; the save works now: granted once.
		ctx.profiles.commitFails = false
		Expect.equal((ReceiptRouter.process(ctx, env, {}, receipt("R1", TEST_PRODUCT))), "granted")
		Expect.truthy(profile.Inventory.Cosmetics[PREMIUM])
		Expect.truthy(RewardLedger.has(profile, "purchase:R1"))
		Expect.equal(ctx.analytics.count("purchase_granted"), 1)
		local commits = ctx.profiles.commits
		-- The same receipt again, any number of times: still granted, nothing doubled.
		for _ = 1, 3 do
			Expect.equal(
				(ReceiptRouter.process(ctx, env, {}, receipt("R1", TEST_PRODUCT))),
				"granted"
			)
		end
		Expect.equal(
			ctx.analytics.count("purchase_granted"),
			1,
			"a re-delivery is re-acknowledged, never re-counted"
		)
		Expect.truthy(ctx.profiles.commits >= commits, "a re-delivery only re-saves")
		local owned = 0
		for id in profile.Inventory.Cosmetics do
			if id == PREMIUM then
				owned += 1
			end
		end
		Expect.equal(owned, 1)
		DevTestGate.setHeadlessOverride(nil)
	end,

	["the premium grant survives a rejoin (reload) and still blocks a second grant of that receipt"] = function()
		DevTestGate.setHeadlessOverride(false)
		local ctx = Fakes.context()
		local profile: any = ctx.profiles.add(5)
		local env = premiumEnv()
		Expect.equal((ReceiptRouter.process(ctx, env, {}, receipt("R2", TEST_PRODUCT))), "granted")
		local reloaded: any = ProfileMigrations.load(profile).profile
		Expect.truthy(reloaded.Inventory.Cosmetics[PREMIUM], "ownership persists in the profile")
		Expect.truthy(RewardLedger.has(reloaded, "purchase:R2"))
		-- The rejoined player's catalog reads it owned.
		local view = shopOf(profileOf(0), nil, { [PREMIUM] = TEST_PRODUCT })
		Expect.falsy(entryOf(view, PREMIUM).owned)
		reloaded.Progression.Level = 5
		reloaded.Inventory.Monsters.vampire = true
		local after = shopOf(reloaded, nil, { [PREMIUM] = TEST_PRODUCT })
		Expect.truthy(entryOf(after, PREMIUM).owned)
		DevTestGate.setHeadlessOverride(nil)
	end,

	["an owned premium item is never offered again: no product id, no BUY, only EQUIP NOW"] = function()
		DevTestGate.setHeadlessOverride(false)
		local hub = Fakes.platform({
			launchCatalog = DEFAULT,
			role = "Hub",
			flags = { launchStore = true },
		})
		-- The test universe has its own product for Curtain Call (TEST_PRODUCT).
		local serverEnv: any = hub.server.env
		serverEnv.cosmeticProductIdOf = function(itemId: string): number
			return if itemId == PREMIUM then TEST_PRODUCT else 0
		end
		local profile: any = hub.join(1, function(p)
			p.Inventory.Monsters.vampire = true
			p.Progression.Level = 5
		end)
		local function premiumRow(): any
			local view = hub.request(1, "store.catalog", {}).data
			for _, item in view.items do
				if item.id == PREMIUM then
					return item
				end
			end
			return nil
		end
		local before = premiumRow()
		Expect.equal(before.robuxProductId, TEST_PRODUCT)
		Expect.equal(before.robuxPrice, LaunchCatalogPricing.CURTAIN_CALL_ROBUX)
		Expect.falsy(before.owned)
		-- The receipt arrives (Roblox's prompt took the Robux): the profile owns it.
		local env = premiumEnv()
		Expect.equal(
			(
				ReceiptRouter.process(
					hub.ctx,
					env,
					{},
					{ PlayerId = 1, ProductId = TEST_PRODUCT, PurchaseId = "R3" }
				)
			),
			"granted"
		)
		Expect.truthy(profile.Inventory.Cosmetics[PREMIUM])
		local after = premiumRow()
		Expect.truthy(after.owned)
		Expect.equal(after.robuxProductId, 0, "no product offered for an item already owned")
		-- And the shop shows OWNED / EQUIP NOW, never a Robux BUY, whatever else it is shown.
		local view = ShopSceneView.build(hubState(), {
			vampire = false,
			catalog = hub.request(1, "store.catalog", {}).data,
		})
		local entry = entryOf(view, PREMIUM)
		Expect.falsy(ShopCosmeticsView.robuxForSale(entry))
		local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "equip")
		Expect.equal(ticket.currency, "coins", "no Robux ticket on an owned item")
		-- Even a stray second receipt cannot duplicate it (the player is only never charged by us).
		Expect.equal(
			(
				ReceiptRouter.process(
					hub.ctx,
					env,
					{},
					{ PlayerId = 1, ProductId = TEST_PRODUCT, PurchaseId = "R4" }
				)
			),
			"granted"
		)
		Expect.truthy(profile.Inventory.Cosmetics[PREMIUM])
		DevTestGate.setHeadlessOverride(nil)
	end,

	["productId 0 is never purchasable: nothing maps, the shop says Coming soon, a stray receipt is not ours"] = function()
		DevTestGate.setHeadlessOverride(false)
		local flags = FeatureFlags.resolve(nil)
		-- A universe where Curtain Call has no product (id 0): nothing maps.
		local function unconfigured(_itemId: string): number
			return 0
		end
		Expect.deepEqual(ReceiptRouter.cosmeticProducts(flags, nil, unconfigured), {})
		-- The server's catalog offers no product id for it.
		local hub = Fakes.platform({
			launchCatalog = DEFAULT,
			role = "Hub",
			flags = { launchStore = true },
		})
		local serverEnv: any = hub.server.env
		serverEnv.cosmeticProductIdOf = unconfigured
		hub.join(1, function(p)
			p.Inventory.Monsters.vampire = true
			p.Progression.Level = 5
		end)
		for _, item in hub.request(1, "store.catalog", {}).data.items do
			Expect.equal(item.robuxProductId, 0, item.id)
		end
		-- The view: no ticket, no price, "Coming soon".
		local view = ShopSceneView.build(hubState(), {
			vampire = false,
			catalog = hub.request(1, "store.catalog", {}).data,
		})
		local entry = entryOf(view, PREMIUM)
		Expect.equal(entry.productId, 0)
		Expect.falsy(ShopCosmeticsView.robuxForSale(entry))
		Expect.equal(ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()), nil)
		Expect.equal(ShopCosmeticsView.priceCount(entry, ShopCosmeticsView.idle()), 0)
		Expect.equal(ShopCosmeticsView.COMING_SOON, "Coming soon")
		Expect.truthy(
			string.find(ShopCosmeticsView.statusLine(entry) :: string, "Coming soon", 1, true) == 1
		)
		-- A receipt for product 0 (or any id nobody mapped) is NotProcessedYet and grants nothing.
		local ctx = Fakes.context()
		local profile: any = ctx.profiles.add(5)
		local env: any = PlatformServer.defaultEnvironment()
		for _, productId in { 0, TEST_PRODUCT } do
			local decision, why =
				ReceiptRouter.process(ctx, env, {}, receipt("Z" .. productId, productId))
			Expect.equal(decision, "notProcessed")
			Expect.equal(why, "unknownProduct")
		end
		Expect.equal(profile.Inventory.Cosmetics[PREMIUM], nil)
		-- A premium item whose art is not FINAL, or a Mastery reward, can never gain a product.
		local mapped = ReceiptRouter.cosmeticProducts(flags, DEFAULT, function()
			return 8000 -- every item "has" the same id: only the Robux, FINAL ones can map
		end)
		local count = 0
		for _, product in mapped do
			count += 1
			Expect.deepEqual(product, { kind = "cosmetics", cosmetics = { PREMIUM } })
		end
		Expect.equal(count, 1)
		DevTestGate.setHeadlessOverride(nil)
	end,

	["the premium skin price is 149 R$ in config, inside the 99-199 band"] = function()
		local item = LaunchCatalog.get(DEFAULT, PREMIUM) :: LaunchCatalog.Item
		Expect.equal((item.robux :: LaunchCatalog.RobuxOffer).price, 149)
		Expect.equal(LaunchCatalogPricing.CURTAIN_CALL_ROBUX, 149)
		Expect.equal(LaunchCatalogPricing.PREMIUM_SKIN_ROBUX.min, 99)
		Expect.equal(LaunchCatalogPricing.PREMIUM_SKIN_ROBUX.max, 199)
		for _, other in DEFAULT.items do
			if LaunchCatalog.has(other, "ROBUX") then
				local price = (other.robux :: LaunchCatalog.RobuxOffer).price
				Expect.truthy(price >= 99 and price <= 199, other.id)
			end
		end
	end,

	-- Founder / First Night is not for sale -------------------------------------------------------------------
	["Founder / First Night is never for sale: no catalog item, no product, no shop card"] = function()
		local function founderish(text: string): boolean
			local lower = string.lower(text)
			return string.find(lower, "founder", 1, true) ~= nil
				or string.find(lower, "first_night", 1, true) ~= nil
				or string.find(lower, "first night", 1, true) ~= nil
				or string.find(lower, "firstnight", 1, true) ~= nil
		end
		for _, item in DEFAULT.items do
			if LaunchCatalog.has(item, "ROBUX") or LaunchCatalog.has(item, "COINS") then
				Expect.falsy(founderish(item.id) or founderish(item.displayName), item.id)
			end
		end
		for universe, table_ in ProductIds.UNIVERSES do
			for key in table_.cosmetics do
				Expect.falsy(founderish(key), universe .. " " .. key)
			end
			for key in table_.coinPacks do
				Expect.falsy(founderish(key), universe .. " " .. key)
			end
		end
		-- Nothing on a full shop's rail or shelves is Founder.
		local view = shopOf(profileOf(1000))
		for _, category in view.categories do
			Expect.falsy(founderish(category.label) or founderish(category.id))
		end
		for _, list in { view.cosmetics.featured, view.cosmetics.skins, view.cosmetics.emotes } do
			for _, entry in list do
				Expect.falsy(founderish(entry.id) or founderish(entry.name))
				Expect.falsy(entry.sale == "robux" and entry.id ~= PREMIUM, entry.id)
			end
		end
	end,

	-- Coin-pack art (TEMP) ------------------------------------------------------------------------------------
	["the Coin-pack art table: five packs x icon, card, render, all uploaded"] = function()
		Expect.deepEqual(ShopArt.validate(), {})
		Expect.equal(#ShopArt.files(), 15)
		Expect.equal(#ShopArt.pending(), 0, "every Coin-pack image is uploaded (RolaWorks)")
		for _, packId in ShopArt.PACK_ORDER do
			for _, kind in ShopArt.KINDS do
				Expect.truthy(ShopArt.image(packId, kind :: any) ~= nil, packId .. kind)
			end
		end
		Expect.equal(ShopArt.image("NOPE", "icon"), nil)
		for _, file in ShopArt.files() do
			Expect.truthy(
				string.find(file, "art/launch/monetization/coin_packs/", 1, true) == 1,
				file
			)
		end
		-- The packs here are the five Coin packs, in ladder order.
		local CoinPacks = require(Shared.Economy.CoinPacks)
		local ids = {}
		for _, pack in CoinPacks.LADDER do
			table.insert(ids, pack.id)
		end
		Expect.deepEqual(ids, ShopArt.PACK_ORDER)
	end,

	["the Coin pack slip names its pack so the icon can show once uploaded"] = function()
		local view = ShopSceneView.build(hubState(), { vampire = false })
		local slip =
			ShopSceneView.slip(view, { category = "coins", pack = "STASH" }) :: ShopSceneView.Slip
		Expect.equal(slip.packId, "STASH")
	end,
}
