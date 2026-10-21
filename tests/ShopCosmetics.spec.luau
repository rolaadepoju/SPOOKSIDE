--!strict
-- The Curiosity Shop v2, slices D (SKINS) and E (ANIMATIONS / EMOTES): the shelves, the DEV gate,
-- the not-yet-purchasable Robux skin, OWNED / EQUIP / EQUIPPED, ONE Coin price per view, the emote
-- slot choice, the figure the stage shows, the request id and the calm error words, and the wardrobe
-- row on every test device. The server's own answer (LaunchStore.view) is the input throughout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local Shared = ReplicatedStorage.Shared
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local SkinTemplates = require(Shared.Catalog.SkinTemplates)
local UiLayout = require(Shared.UX.UiLayout)

local CATALOG = Fixtures.vampireOnlySkins()
local SKIN = "vampire_skin_alt" -- Velvet Moth, AUTHORED, Coins
local PREMIUM = "vampire_skin_premium" -- Curtain Call, AUTHORED, Robux, productId 0
local EMOTE = "vampire_emote_coin" -- Cape Flourish, FINAL, Coins
local MASTERED = "vampire_skin_mastered" -- the candle-10 Night-Gold skin: a locked goal until earned

local function profileOf(coins: number, vampire: boolean): any
	local profile: any = ProfileSchema.default()
	for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
		profile.Inventory.Monsters[id] = true
	end
	if vampire then
		profile.Inventory.Monsters.vampire = true
	end
	profile.Wallet.Coins = coins
	profile.Progression.Level = 5
	return profile
end

local function hubState(): { [string]: any }
	return { store = { preview = true, coins = true }, profile = { coins = 1000 } }
end

local function shopOf(profile: any, gate: boolean): ShopSceneView.View
	return ShopSceneView.build(
		hubState(),
		{ vampire = gate, catalog = LaunchStore.view(profile, CATALOG) }
	)
end

local function entryOf(view: ShopSceneView.View, id: string): ShopCosmeticsView.Entry
	return ShopCosmeticsView.find(view.cosmetics, id) :: ShopCosmeticsView.Entry
end

local function ids(list: { ShopCosmeticsView.Entry }): { string }
	local out = {}
	for _, entry in list do
		table.insert(out, entry.id)
	end
	return out
end

-- The shelf entries a player can act on: the locked MASTERED goals stand apart.
local function actionable(list: { ShopCosmeticsView.Entry }): { ShopCosmeticsView.Entry }
	local out = {}
	for _, entry in list do
		if not entry.masteredLocked then
			table.insert(out, entry)
		end
	end
	return out
end

return {
	["without a catalog the shelves are empty and their tags are hidden, not 'coming soon'"] = function()
		local view = ShopSceneView.build(hubState(), { vampire = true })
		Expect.equal(#view.cosmetics.skins, 0)
		Expect.equal(#view.cosmetics.emotes, 0)
		Expect.equal(#view.cosmetics.featured, 0)
		for _, id in { "skins", "emotes", "animations", "monsters", "bundles" } do
			Expect.equal(ShopSceneView.category(view, id :: any), nil, id .. " is hidden")
		end
	end,

	["the Vampire is live everywhere: an owner sees its items without any DEV gate"] = function()
		local view = shopOf(profileOf(1000, true), false)
		Expect.deepEqual(ids(actionable(view.cosmetics.skins)), { SKIN, PREMIUM })
		Expect.truthy(entryOf(view, MASTERED).masteredLocked)
		Expect.deepEqual(ids(view.cosmetics.emotes), { EMOTE })
		Expect.equal((ShopSceneView.category(view, "skins") :: any).state, "live")
		Expect.equal((ShopSceneView.category(view, "emotes") :: any).state, "live")
	end,

	["an open gate shows the Vampire's first real cosmetics and nothing planned or earned"] = function()
		local view = shopOf(profileOf(1000, true), true)
		-- Coin item first, then the Robux one.
		Expect.deepEqual(ids(actionable(view.cosmetics.skins)), { SKIN, PREMIUM })
		Expect.truthy(entryOf(view, MASTERED).masteredLocked)
		Expect.deepEqual(ids(view.cosmetics.emotes), { EMOTE })
		Expect.equal((ShopSceneView.category(view, "skins") :: any).state, "live")
		Expect.equal((ShopSceneView.category(view, "emotes") :: any).state, "live")
		-- Werewolf and the others are owned but their art is PLANNED: no shelf entry; the Mastery
		-- rewards (earned, never sold) are not on a shelf either.
		for _, list in { actionable(view.cosmetics.skins), view.cosmetics.emotes } do
			for _, entry in list do
				Expect.equal(entry.monsterId, "vampire")
				Expect.truthy(entry.art ~= "PLANNED")
				Expect.falsy(string.find(entry.id, "mastery", 1, true))
			end
		end
		Expect.equal(entryOf(view, SKIN).name, "Velvet Moth")
		Expect.equal(entryOf(view, PREMIUM).name, "Curtain Call")
		Expect.equal(entryOf(view, EMOTE).name, "Cape Flourish")
	end,

	["a monster the player does not own has no shelf, with or without the DEV gate option"] = function()
		local profile = profileOf(1000, false)
		local catalog = LaunchStore.view(profile, CATALOG)
		for _, gate in { false, true } do
			local view = ShopSceneView.build(hubState(), { vampire = gate, catalog = catalog })
			Expect.equal(ShopCosmeticsView.find(view.cosmetics, SKIN), nil, "no Velvet Moth shelf")
			Expect.equal(ShopCosmeticsView.find(view.cosmetics, EMOTE), nil, "no emote shelf")
		end
	end,

	["the Robux premium skin is never a buy: no ticket, no price, one calm line"] = function()
		local view = shopOf(profileOf(100000, true), true)
		local premium = entryOf(view, PREMIUM)
		Expect.equal(premium.sale, "robux")
		Expect.equal(premium.art, "FINAL")
		Expect.falsy(premium.canBuy)
		Expect.equal(ShopCosmeticsView.ticket(premium, ShopCosmeticsView.idle()), nil)
		Expect.equal(ShopCosmeticsView.priceCount(premium, ShopCosmeticsView.idle()), 0)
		local st = ShopSceneView.selectItem(view, { category = "skins", pack = "STASH" }, PREMIUM)
		Expect.equal((ShopSceneView.entry(view, st) :: any).id, PREMIUM)
		local slip = ShopSceneView.slip(view, st) :: ShopSceneView.Slip
		-- productId 0 here: "Coming soon", never a live BUY.
		Expect.equal(slip.line, ShopCosmeticsView.COMING_SOON_LINE)
		Expect.truthy(string.find(slip.line, "Coming soon", 1, true) == 1)
		Expect.equal(slip.stamp, "PREMIUM")
		Expect.equal(slip.name, "Curtain Call")
		-- The shop's ticket for a Coin pack does not exist here either.
		Expect.equal(ShopSceneView.ticket(view, st, require(Shared.UX.CoinShopView).idle()), nil)
	end,

	["a premium skin with a product id here is a Robux buy: one Robux price, WAITING until the receipt"] = function()
		-- The server's catalog with a TEST-ONLY product id (no such product exists).
		local catalog = LaunchStore.view(profileOf(0, true), CATALOG)
		for _, item in catalog.items do
			item.robuxProductId = if item.id == PREMIUM then 9101 else 0
		end
		local view = ShopSceneView.build(hubState(), { vampire = true, catalog = catalog })
		local premium = entryOf(view, PREMIUM)
		Expect.equal(premium.productId, 9101)
		Expect.truthy(ShopCosmeticsView.robuxForSale(premium))
		local ticket = ShopCosmeticsView.ticket(premium, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "robuxBuy")
		Expect.equal(ticket.currency, "robux")
		Expect.equal(ticket.priceText, "149")
		Expect.truthy(ticket.enabled)
		Expect.equal(ShopCosmeticsView.priceCount(premium, ShopCosmeticsView.idle()), 1)
		Expect.equal(ShopCosmeticsView.statusLine(premium), ShopCosmeticsView.PREMIUM_LINE)
		-- No Coins needed (0 Coins here), and in flight it waits.
		local busy = ShopCosmeticsView.ticket(premium, ShopCosmeticsView.working(PREMIUM)) :: any
		Expect.equal(busy.label, "WAITING")
		Expect.falsy(busy.enabled)
		-- Owned (the saved receipt): OWNED / EQUIP, never a second buy.
		for _, item in catalog.items do
			if item.id == PREMIUM then
				item.owned = true
			end
		end
		local after = ShopSceneView.build(hubState(), { vampire = true, catalog = catalog })
		local owned =
			ShopCosmeticsView.ticket(entryOf(after, PREMIUM), ShopCosmeticsView.idle()) :: any
		Expect.equal(owned.action, "equip")
	end,

	["a Coin skin sells for ONE price on the ticket, in Coins, with the glyph on neither the slip nor the line"] = function()
		local view = shopOf(profileOf(1000, true), true)
		local skin = entryOf(view, SKIN)
		local flow = ShopCosmeticsView.idle()
		local ticket = ShopCosmeticsView.ticket(skin, flow) :: ShopCosmeticsView.Ticket
		Expect.equal(ticket.state, "buy")
		Expect.equal(ticket.action, "buy")
		Expect.equal(ticket.label, "BUY")
		Expect.truthy(ticket.enabled)
		Expect.falsy(ticket.owned)
		Expect.equal(ticket.priceText, tostring(skin.coins))
		Expect.equal(ShopCosmeticsView.priceCount(skin, flow), 1)
		-- The slip never carries a price or the Robux glyph.
		local st = { category = "skins", pack = "STASH", item = SKIN }
		local slip = ShopSceneView.slip(view, st) :: ShopSceneView.Slip
		Expect.falsy(slip.coinsText)
		Expect.falsy(string.find(slip.line, ShopSceneView.ROBUX_GLYPH, 1, true))
		Expect.falsy(string.find(slip.kicker, tostring(skin.coins), 1, true))
		-- A purchase in flight is WAITING and not pressable.
		local busy = ShopCosmeticsView.ticket(skin, ShopCosmeticsView.working(SKIN)) :: any
		Expect.equal(busy.state, "busy")
		Expect.equal(busy.label, "WAITING")
		Expect.falsy(busy.enabled)
	end,

	["too few Coins shows the price, a dimmed BUY and a calm line"] = function()
		local view = shopOf(profileOf(5, true), true)
		local skin = entryOf(view, SKIN)
		Expect.equal(skin.reason, "INSUFFICIENT_COINS")
		local ticket = ShopCosmeticsView.ticket(skin, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.state, "short")
		Expect.falsy(ticket.enabled)
		Expect.equal(ticket.priceText, tostring(skin.coins))
		Expect.equal(ShopCosmeticsView.statusLine(skin), "Not enough Coins yet.")
	end,

	["buying through the server core turns BUY into OWNED and EQUIP, then EQUIPPED"] = function()
		local profile = profileOf(1000, true)
		local before = entryOf(shopOf(profile, true), SKIN)
		local result = LaunchStore.buyCosmetic(profile, CATALOG, "req-1", SKIN, 1000)
		Expect.truthy(result.ok)
		local owned = entryOf(shopOf(profile, true), SKIN)
		Expect.truthy(owned.owned)
		Expect.falsy(owned.equipped)
		local ticket = ShopCosmeticsView.ticket(owned, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.state, "equip")
		Expect.equal(ticket.action, "equip")
		Expect.equal(ticket.label, "EQUIP NOW")
		Expect.truthy(ticket.owned)
		-- OWNED shows the stamp instead of a price: no price at all.
		Expect.equal(ticket.priceText, nil)
		Expect.equal(ShopCosmeticsView.priceCount(owned, ShopCosmeticsView.idle()), 0)
		Expect.equal(owned.slot, "skin")
		Expect.truthy(before.coins == owned.coins)
		-- The same request id replays and does not charge twice.
		local coins = profile.Wallet.Coins
		local replay = LaunchStore.buyCosmetic(profile, CATALOG, "req-1", SKIN, 1001)
		Expect.truthy(replay.ok and replay.replay)
		Expect.equal(profile.Wallet.Coins, coins)
		-- EQUIP, then the same shelf reads EQUIPPED.
		local equipped = LaunchStore.equip(profile, CATALOG, owned.slot, SKIN, "vampire")
		Expect.truthy(equipped.ok)
		local after = entryOf(shopOf(profile, true), SKIN)
		Expect.truthy(after.equipped)
		local done = ShopCosmeticsView.ticket(after, ShopCosmeticsView.idle()) :: any
		Expect.equal(done.state, "equipped")
		Expect.equal(done.label, "EQUIPPED")
		Expect.falsy(done.enabled)
		Expect.truthy(done.owned)
	end,

	["an emote goes in emote1, else the first free slot, else it replaces emote1"] = function()
		local profile = profileOf(1000, true)
		local view = shopOf(profile, true)
		local emote = entryOf(view, EMOTE)
		Expect.equal(emote.slot, "emote1")
		Expect.equal(ShopCosmeticsView.slotFor(emote, {}), "emote1")
		Expect.equal(ShopCosmeticsView.slotFor(emote, { emote1 = "other" }), "emote2")
		Expect.equal(
			ShopCosmeticsView.slotFor(emote, { emote1 = "a", emote2 = "b", emote3 = "c" }),
			"emote4"
		)
		Expect.equal(
			ShopCosmeticsView.slotFor(
				emote,
				{ emote1 = "a", emote2 = "b", emote3 = "c", emote4 = "d" }
			),
			"emote1"
		)
		-- Already equipped where it is: that slot.
		Expect.equal(ShopCosmeticsView.slotFor(emote, { emote1 = "a", emote2 = EMOTE }), "emote2")
		-- Real server flow: buy, equip into the offered slot, read EQUIPPED.
		Expect.truthy(LaunchStore.buyCosmetic(profile, CATALOG, "req-e", EMOTE, 1000).ok)
		local owned = entryOf(shopOf(profile, true), EMOTE)
		Expect.truthy(LaunchStore.equip(profile, CATALOG, owned.slot, EMOTE, "vampire").ok)
		Expect.truthy(entryOf(shopOf(profile, true), EMOTE).equipped)
		-- A skin always uses the skin slot.
		Expect.equal(ShopCosmeticsView.slotFor(entryOf(view, SKIN), { emote1 = "x" }), "skin")
	end,

	["the stage shows the monster in the skin or the emote, and 'Preview soon' when its art is absent"] = function()
		local view = shopOf(profileOf(1000, true), true)
		local skinHero = ShopSceneView.hero(view, { category = "skins", pack = "STASH" })
		Expect.equal(skinHero.kind, "figure")
		Expect.equal(skinHero.monsterId, "vampire")
		Expect.equal(skinHero.skinItem, SKIN)
		Expect.equal(skinHero.emoteItem, nil)
		Expect.equal(skinHero.framing, "stage")
		Expect.falsy(skinHero.tray)
		-- The template name the stage looks for is the one naming rule.
		Expect.equal(SkinTemplates.templateName(SKIN), "SS_Vampire_Skin_Alt_FBX")
		local emoteHero = ShopSceneView.hero(view, { category = "emotes", pack = "STASH" })
		Expect.equal(emoteHero.kind, "figure")
		Expect.equal(emoteHero.emoteItem, EMOTE)
		Expect.equal(emoteHero.skinItem, nil)
		local st = { category = "skins", pack = "STASH", item = SKIN }
		local missing = ShopSceneView.slip(view, st, function()
			return false
		end) :: ShopSceneView.Slip
		Expect.equal(missing.tag, "Preview soon")
		local present = ShopSceneView.slip(view, st, function()
			return true
		end) :: ShopSceneView.Slip
		Expect.equal(present.tag, nil)
		Expect.equal(present.name, "Velvet Moth")
		Expect.truthy(string.find(present.kicker, "VAMPIRE", 1, true))
	end,

	["choosing items and switching shelves keeps the state valid"] = function()
		local view = shopOf(profileOf(1000, true), true)
		local st = ShopSceneView.selectCategory(view, ShopSceneView.initial(), "skins")
		Expect.equal((ShopSceneView.entry(view, st) :: any).id, SKIN) -- the first until chosen
		st = ShopSceneView.selectItem(view, st, PREMIUM)
		Expect.equal((ShopSceneView.entry(view, st) :: any).id, PREMIUM)
		-- An unknown or other-shelf id changes nothing.
		Expect.equal(ShopSceneView.selectItem(view, st, "nope"), st)
		Expect.equal(ShopSceneView.selectItem(view, st, EMOTE), st)
		-- On the emote shelf, a skin id left in the state falls back to the shelf's first entry.
		local emotes = ShopSceneView.selectCategory(view, st, "emotes")
		Expect.equal((ShopSceneView.entry(view, emotes) :: any).id, EMOTE)
		-- Featured shows the real items the player does not own yet (buyable first); Coins are
		-- unchanged by the shelves.
		Expect.equal((ShopSceneView.entry(view, ShopSceneView.initial()) :: any).id, SKIN)
		Expect.equal(
			ShopSceneView.hero(view, ShopSceneView.selectCategory(view, st, "coins")).kind,
			"pack"
		)
	end,

	["a retry of the same item after an unconfirmed save reuses the request id; anything else is fresh"] = function()
		Expect.equal(ShopCosmeticsView.requestFor(nil, SKIN, "fresh"), "fresh")
		Expect.equal(
			ShopCosmeticsView.requestFor({ itemId = SKIN, requestId = "old" }, SKIN, "fresh"),
			"old"
		)
		Expect.equal(
			ShopCosmeticsView.requestFor({ itemId = SKIN, requestId = "old" }, EMOTE, "fresh"),
			"fresh"
		)
		Expect.truthy(ShopCosmeticsView.keepPending("SERVICE_UNAVAILABLE"))
		Expect.falsy(ShopCosmeticsView.keepPending("INSUFFICIENT_COINS"))
		-- A fresh id passes the server's own request-id check.
		Expect.truthy(LaunchStore.validRequestId("shop-3f2a9c1e4b7d41f08a6c2b9d5e7f1a30"))
	end,

	["every refusal becomes a calm line with no code in it"] = function()
		for _, code in
			{
				"INSUFFICIENT_COINS",
				"NOT_FOR_SALE",
				"ALREADY_OWNED",
				"MONSTER_NOT_OWNED",
				"COSMETIC_NOT_OWNED",
				"COSMETIC_INVALID",
				"FEATURE_DISABLED",
				"SERVICE_UNAVAILABLE",
				"REQUEST_INVALID",
				"RATE_LIMITED",
				"SOMETHING_UNKNOWN",
			}
		do
			local text = ShopCosmeticsView.errorText(code)
			Expect.truthy(#text > 0, code)
			Expect.falsy(string.find(text, "_", 1, true), code .. ": " .. text)
		end
		local failed = ShopCosmeticsView.failed(SKIN, "INSUFFICIENT_COINS")
		Expect.equal(failed.phase, "failed")
		Expect.equal(failed.message, "Not enough Coins yet.")
	end,

	-- The MONSTERS shelf -------------------------------------------------------------------------------
	["MONSTERS is live with the six Coin monsters the player does not own, at 600 Coins"] = function()
		local view = shopOf(profileOf(1000, false), false)
		local category = ShopSceneView.category(view, "monsters") :: ShopSceneView.Category
		Expect.equal(category.state, "live")
		local shelf = view.cosmetics.monsters
		Expect.equal(#shelf, 6)
		for _, entry in shelf do
			Expect.falsy(entry.owned, entry.id)
			Expect.equal(entry.coins, 600, entry.id)
			Expect.equal(entry.kind, "monster")
			Expect.falsy(
				table.find({ "werewolf", "witch", "ghost", "skeleton" }, entry.id),
				"a level monster is never sold"
			)
		end
		-- The first one stands on the stage in its default look, with its role on the slip.
		local st = ShopSceneView.selectCategory(view, ShopSceneView.initial(), "monsters")
		local hero = ShopSceneView.hero(view, st)
		Expect.equal(hero.kind, "figure")
		Expect.equal(hero.monsterId, shelf[1].id)
		Expect.equal(hero.skinItem, nil)
		local slip = ShopSceneView.slip(view, st, function()
			return false -- no cosmetic art matters: a monster has its default look
		end) :: ShopSceneView.Slip
		Expect.truthy(string.find(slip.kicker, "MONSTER", 1, true) == 1, slip.kicker)
		Expect.equal(slip.tag, nil)
		Expect.truthy(string.find(slip.line, "never stronger", 1, true) ~= nil, slip.line)
		-- BUY at the Coin price; the confirm card restates it.
		local ticket = ShopCosmeticsView.ticket(shelf[1], ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "buyMonster")
		Expect.equal(ticket.priceText, "600")
		Expect.truthy(ticket.enabled)
		local confirm = ShopCosmeticsView.monsterConfirm(shelf[1])
		Expect.equal(confirm.priceText, "600")
		Expect.truthy(string.find(confirm.title, shelf[1].name, 1, true) ~= nil)
		Expect.equal(ShopCosmeticsView.priceCount(shelf[1], ShopCosmeticsView.idle()), 1)
		-- In flight: WAITING, not pressable.
		local busy =
			ShopCosmeticsView.ticket(shelf[1], ShopCosmeticsView.working(shelf[1].id)) :: any
		Expect.equal(busy.label, "WAITING")
		Expect.falsy(busy.enabled)
	end,

	["below Level 5 the monsters show their price with a LEVEL 5 lock that cannot be pressed"] = function()
		local profile = profileOf(5000, false)
		profile.Progression.Level = 3
		local view = shopOf(profile, false)
		Expect.equal((ShopSceneView.category(view, "monsters") :: any).state, "live")
		local entry = view.cosmetics.monsters[1]
		Expect.equal(entry.reason, "LEVEL_LOCKED")
		local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.state, "locked")
		Expect.equal(ticket.label, "LEVEL 5")
		Expect.equal(ticket.priceText, "600")
		Expect.falsy(ticket.enabled)
		Expect.equal(ShopCosmeticsView.statusLine(entry), "Opens at Level 5, after graduation.")
		-- Short of Coins at Level 5: a dimmed BUY and a calm line.
		local poor = shopOf(profileOf(100, false), false).cosmetics.monsters[1]
		Expect.equal(poor.reason, "INSUFFICIENT_COINS")
		local short = ShopCosmeticsView.ticket(poor, ShopCosmeticsView.idle()) :: any
		Expect.equal(short.state, "short")
		Expect.falsy(short.enabled)
	end,

	["an owned monster is OWNED with EQUIP NOW, then EQUIPPED; the shelf stays open when all are owned"] = function()
		local profile = profileOf(1000, true) -- owns the Vampire
		local view = shopOf(profile, true)
		local shelf = view.cosmetics.monsters
		local vampire = ShopCosmeticsView.find(view.cosmetics, "vampire") :: ShopCosmeticsView.Entry
		Expect.truthy(vampire.owned)
		Expect.equal(shelf[#shelf].id, "vampire", "owned monsters sit after the ones for sale")
		local ticket = ShopCosmeticsView.ticket(vampire, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "equipMonster")
		Expect.equal(ticket.label, "EQUIP NOW")
		Expect.truthy(ticket.enabled)
		Expect.truthy(ticket.owned)
		Expect.equal(ticket.priceText, nil)
		Expect.equal(ShopCosmeticsView.statusLine(vampire), nil)
		-- The monster in the saved loadout reads EQUIPPED and cannot be pressed again.
		local worn = ShopSceneView.build(hubState(), {
			vampire = true,
			catalog = LaunchStore.view(profile, CATALOG),
			worn = "vampire",
		})
		local lead = ShopCosmeticsView.find(worn.cosmetics, "vampire") :: ShopCosmeticsView.Entry
		Expect.truthy(lead.equipped)
		local done = ShopCosmeticsView.ticket(lead, ShopCosmeticsView.idle()) :: any
		Expect.equal(done.label, "EQUIPPED")
		Expect.falsy(done.enabled)
		Expect.equal(done.action, nil)
		-- The Hub view's own locker names the lead too.
		local fromHub = ShopSceneView.build({
			store = { preview = true, coins = true },
			locker = { loadout = { Monster = "vampire" } },
		}, { vampire = true, catalog = LaunchStore.view(profile, CATALOG) })
		Expect.truthy((ShopCosmeticsView.find(fromHub.cosmetics, "vampire") :: any).equipped)
		Expect.falsy((ShopCosmeticsView.find(fromHub.cosmetics, "mummy") :: any).equipped)
		-- EQUIP NOW names the monster with its own attack and skin (defaults, else the player's pick).
		local request = ShopCosmeticsView.loadoutRequest("vampire", nil)
		Expect.equal(request.monster, "vampire")
		Expect.equal(request.attack, "bat_burst")
		Expect.equal(request.skin, "vampire_default")
		local picked = ShopCosmeticsView.loadoutRequest("vampire", {
			loadout = {
				PerMonster = { vampire = { Attack = "bat_burst", Skin = "vampire_skin_alt" } },
			},
		})
		Expect.equal(picked.skin, "vampire_skin_alt")
		-- Every Coin monster owned: the shelf stays open (each is EQUIP NOW), no sign.
		for _, id in { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" } do
			profile.Inventory.Monsters[id] = true
		end
		local all = shopOf(profile, true)
		local category = ShopSceneView.category(all, "monsters") :: ShopSceneView.Category
		Expect.equal(category.state, "live")
		Expect.equal(category.signTitle, nil)
		for _, entry in all.cosmetics.monsters do
			Expect.truthy(entry.owned, entry.id)
		end
	end,

	["the wardrobe row holds on every test device and UI size, clear of the paper layer"] = function()
		local view = shopOf(profileOf(1000, true), true)
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local c = UiLayout.canvasFor(device, setting)
				local l = ShopSceneView.layout(c, view)
				local problems = ShopSceneView.layoutProblems(c, l, "wardrobe")
				Expect.deepEqual(
					problems,
					{},
					device.name
						.. " at "
						.. tostring(setting)
						.. ": "
						.. table.concat(problems, "; ")
				)
				Expect.truthy(l.wardrobe.w >= l.chipH * 2, device.name .. " row is wide enough")
				for _, other in { l.slip, l.ticket, l.rail, l.close, l.balance, l.note } do
					Expect.falsy(UiLayout.overlaps(l.wardrobe, other), device.name)
				end
				if c.touch then
					Expect.truthy(
						l.chipH * c.s >= UiLayout.TOUCH_MIN - 0.01,
						device.name .. " chip"
					)
				end
			end
		end
	end,
}
