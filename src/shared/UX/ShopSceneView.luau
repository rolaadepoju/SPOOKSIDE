--!strict
-- The Curiosity Shop v2 (docs/design/SHOP_PRESENTATION_V2.md incl. the "Lead review", slices A
-- landing and B Coins): the pure answers the client's Screens/Hub/ShopV2 and
-- Presentation/Shop/ShopScenePresenter play. Nothing here touches the engine.
--
--   Monsters   the MONSTERS tag is live while the catalog lists a Coin monster (UX/ShopCosmeticsView
--              "monsters" shelf): the monster stands on the stage in its default look, the ticket is
--              its Coin price (LEVEL 5 below the gate), BUY, then EQUIP NOW / EQUIPPED once owned.
--   Rail       a SHORT top rail of up to six paper tags, in this order: FEATURED, MONSTERS,
--              COSMETICS, CRATES, COINS, BUNDLES (the phone-friendly hierarchy: never a long row of
--              tiny tabs). COSMETICS opens a SUB-RAIL of sub-shelves: SKINS, EMOTES, ANIMATIONS /
--              POSES, TITLES & TAGS (titles and nameplates), PROFILE FLAIR (banners / frames and
--              badges). A sub-shelf with no real launch content (FINAL, finished art) is HIDDEN, and
--              COSMETICS with it: never a "coming soon" tag, never a dead empty shelf. FEATURED and
--              COINS always exist. BUNDLES exists once the catalog is read: its shelf lists the
--              bundles in the catalog's `bundles` (UX/ShopBundleView) or is the honest "No bundles
--              on sale yet" sign. COINS is a sign ("The Coin counter is shut.") unless the server
--              says `store.coins` (launchStore AND launchReceipts); a restricted crate is a sign too.
--              `view.categories` is the flat list of LEAF shelves (what a state can select);
--              `topRail` / `subRail` are the two rails drawn from it.
--   Hero       the landing features ONE real, buyable thing a day (UX/ShopFeatured: a UTC-day
--              rotation over the Coin monsters, the skins and emotes for sale and one Coin pack,
--              skipping what the player owns); with no day or nothing to pick it is the first
--              real item, else the Coin pack. Copy says "Featured today", never a timer or a
--              discount. The Coins page features the selected pack; selecting another swaps the hero.
--   Price      ONE price per view, on the ticket: the official Robux glyph and the Robux number.
--              The slip carries the name and the Coins only. No Coins-per-Robux arithmetic and no
--              product id appears in any string here (ids stay in Economy/CoinPacks and reach the
--              client only through UX/CoinShopView).
--   Ticket     BUY is `ready` only for a real Coin pack while no purchase is in flight. A pack with
--              no product in this universe (Economy/ProductIds id 0) has NO ticket and no price, its
--              tray slot is hidden and it cannot be chosen on the Coins page.
--   Labels     the slip's stamp is the pack's first COMPUTED label (UX/CoinShopView.labels: BEST
--              VALUE, ROSTER VALUE), with the sentence that says why; this file never names one.
--   Confirm    only CoinShopView's confirmed phase (the server's `store.coinsGranted` push, or a
--              published balance above the baseline) plays the confirmation beat; a prompt result
--              never does (the flow never reaches `confirmed` from it).
--   Layout     a desktop composition and a purpose-designed phone one over the 3D scene; the tray's
--              hit targets sit on the projected tray slots (UX/ShopKitContract).

local CoinShopView = require(script.Parent.CoinShopView)
local ShopCrateView = require(script.Parent.ShopCrateView)
local ShopBundleView = require(script.Parent.ShopBundleView)
local ShopCosmeticsView = require(script.Parent.ShopCosmeticsView)
local ShopFeatured = require(script.Parent.ShopFeatured)
local ShopKitContract = require(script.Parent.ShopKitContract)
local ShopPassShelfView = require(script.Parent.ShopPassShelfView)
local UiLayout = require(script.Parent.UiLayout)

local ShopSceneView = {}

-- The official Robux glyph: Roblox's built-in private-use character U+E002, which Roblox fonts
-- (the Builder Sans companion face included) render as the Robux symbol. The project defines no
-- other Robux mark; this is the one place the choice is made (docs/ui/SHOP_V2_RUNTIME.md).
ShopSceneView.ROBUX_GLYPH = utf8.char(0xE002)

ShopSceneView.TITLE = "The Curiosity Shop"
ShopSceneView.FEATURED_PACK = "STASH"
ShopSceneView.BUY = "BUY"
ShopSceneView.WAITING = "WAITING"
ShopSceneView.PAID = "PAID"
ShopSceneView.TODAY = "FEATURED TODAY"
ShopSceneView.CLOSED_SIGN = "The Coin counter is shut."
ShopSceneView.ALL_MONSTERS_TITLE = "Every monster is yours."
ShopSceneView.ALL_MONSTERS_LINE = "Pick one in the Locker."

export type CategoryId =
	"featured"
	| "monsters"
	| "skins"
	| "emotes"
	| "animations"
	| "tags"
	| "flair"
	| "crates"
	| "coins"
	| "bundles"
	| "passes"

-- The short top rail's ids: every leaf shelf except the cosmetic sub-shelves, which share COSMETICS.
export type TopId =
	"featured"
	| "monsters"
	| "cosmetics"
	| "crates"
	| "coins"
	| "bundles"
	| "passes"

export type CategoryState = "live" | "closed"

export type Category = {
	id: CategoryId,
	label: string,
	state: CategoryState,
	signTitle: string?, -- the paper sign shown for `closed` (a shut counter, a restricted crate)
	signLine: string?,
}

-- The launch leaf shelves, in order: FEATURED, MONSTERS, SKINS, EMOTES, ANIMATIONS / POSES, TITLES &
-- TAGS, PROFILE FLAIR, CRATES, COINS, BUNDLES. A shelf with no real launch content is HIDDEN (never a
-- "coming soon" tag, never a dead empty shelf): it joins the rail the moment the catalog gives it
-- something real (finished art). BUNDLES shows once the catalog is read (a sign while it is empty).
local RAIL: { { id: CategoryId, label: string } } = {
	{ id = "featured", label = "Featured" },
	{ id = "monsters", label = "Monsters" },
	{ id = "skins", label = "Skins" },
	{ id = "emotes", label = "Emotes" },
	{ id = "animations", label = "Animations / Poses" },
	{ id = "tags", label = "Titles & Tags" },
	{ id = "flair", label = "Profile Flair" },
	{ id = "crates", label = "Crates" },
	{ id = "coins", label = "Coins" },
	{ id = "bundles", label = "Bundles" },
	-- The permanent Game Passes as objects on the Patron plinth (UX/ShopPassShelfView): shown while
	-- the server's passes section lists a pass for sale here or owned.
	{ id = "passes", label = ShopPassShelfView.LABEL },
}
ShopSceneView.SOON_TITLE = "Coming soon"
ShopSceneView.COSMETICS_LABEL = "Cosmetics"

local COSMETIC_LEAVES: { [string]: boolean } =
	{ skins = true, emotes = true, animations = true, tags = true, flair = true }

-- The top-rail group a leaf shelf belongs to.
function ShopSceneView.groupOf(id: CategoryId): TopId
	if COSMETIC_LEAVES[id] then
		return "cosmetics"
	end
	return id :: any
end

export type Options = {
	vampire: boolean?, -- the dev gate for a devOnly monster (none at launch: the Vampire is live)
	day: number?, -- the UTC day number (ShopFeatured.dayOf): rotates FEATURED; nil keeps the static order
	catalog: { [string]: any }?, -- the server's `store.catalog` answer (skins and emotes)
	worn: string?, -- the monster in the saved loadout, when the caller knows it fresher than `state`
	emoteSlots: number?, -- the server's emote slot limit (hub passes.limits.emoteSlots): 4 or 6
}

-- Today's FEATURED pick: a cosmetics entry (monster, skin, emote) by id, or a Coin pack by id.
export type FeaturedPick = { kind: "entry" | "pack", id: string }

export type View = {
	open: boolean, -- the server's `store.preview` flag
	coinsOpen: boolean, -- the server's `store.coins`
	categories: { Category },
	coins: CoinShopView.View, -- the pack tiles (the purchase backend's view)
	tiles: { CoinShopView.Tile }, -- the five packs, always (the picture does not need the counter)
	featuredPick: FeaturedPick?, -- today's FEATURED pick (nil: the static choice)
	balance: number?,
	cosmetics: ShopCosmeticsView.View, -- the SKINS and EMOTES shelves (empty until the catalog is read)
	-- The CRATES counter: the whole lineup (absent until the catalog reports it). The crate on the
	-- counter is `ShopSceneView.crateView(view, st)`.
	crates: ShopCrateView.Lineup,
	bundles: ShopBundleView.View, -- the BUNDLES shelf (empty until the catalog lists bundles)
	passShelf: ShopPassShelfView.View, -- the PATRON shelf (the Game Passes; empty until the server's passes arrive)
}

-- `cosmetic` remembers the last COSMETICS sub-shelf, so the COSMETICS tag returns to it.
-- `item` is also the crate on the CRATES counter; `monster` the Monster Trunk's chosen monster.
export type State = {
	category: CategoryId,
	pack: string,
	item: string?,
	cosmetic: CategoryId?,
	monster: string?,
}

-- The monster the player leads with (the saved loadout): the caller's fresher `options.worn`, else
-- the Hub view's locker. nil when neither names one.
function ShopSceneView.wornMonster(state: { [string]: any }?, options: Options?): string?
	if options and typeof(options.worn) == "string" then
		return options.worn
	end
	local locker = if state then state.locker else nil
	local loadout = if typeof(locker) == "table" then locker.loadout else nil
	local monster = if typeof(loadout) == "table" then loadout.Monster else nil
	return if typeof(monster) == "string" then monster else nil
end

-- The daily FEATURED pick over the real, buyable things (see UX/ShopFeatured). Moves a picked
-- entry to the front of the FEATURED shelf. nil: no day given, or nothing qualifies.
local function pickFeatured(
	cosmetics: ShopCosmeticsView.View,
	coins: CoinShopView.View,
	tiles: { CoinShopView.Tile },
	day: number?
): FeaturedPick?
	if day == nil then
		return nil
	end
	local candidates: { ShopFeatured.Candidate } = {}
	local picks: { FeaturedPick } = {}
	for _, entry in cosmetics.rotation do
		table.insert(candidates, {
			key = entry.id,
			owned = entry.owned,
			purchasable = ShopCosmeticsView.rotationBuyable(entry),
		})
		table.insert(picks, { kind = "entry", id = entry.id })
	end
	-- One Coin pack: the usual hero pack when it is sold here, else the first one sold here.
	local packTile: CoinShopView.Tile? = nil
	for _, tile in tiles do
		if tile.productId > 0 and (packTile == nil or tile.id == ShopSceneView.FEATURED_PACK) then
			packTile = tile
		end
	end
	if packTile then
		table.insert(candidates, {
			key = "pack:" .. packTile.id,
			owned = false,
			purchasable = coins.open,
		})
		table.insert(picks, { kind = "pack", id = packTile.id })
	end
	local index = ShopFeatured.pick(candidates, day)
	local pick = if index then picks[index] else nil
	if pick and pick.kind == "entry" then
		local entry = ShopCosmeticsView.find(cosmetics, pick.id)
		if entry then
			local list: { ShopCosmeticsView.Entry } = { entry }
			for _, other in cosmetics.featured do
				if other.id ~= entry.id and #list < ShopCosmeticsView.FEATURED_MAX then
					table.insert(list, other)
				end
			end
			cosmetics.featured = list
		end
	end
	return pick
end

function ShopSceneView.build(state: { [string]: any }?, options: Options?, packs: { any }?): View
	local store = if state and typeof(state.store) == "table" then state.store else nil
	local coins = CoinShopView.build(state, packs)
	local cosmetics = ShopCosmeticsView.build(if options then options.catalog else nil, {
		vampire = options ~= nil and options.vampire == true,
		worn = ShopSceneView.wornMonster(state, options),
		emoteSlots = if options then options.emoteSlots else nil,
	})
	local tiles = CoinShopView.tiles(packs)
	local featuredPick = pickFeatured(cosmetics, coins, tiles, if options then options.day else nil)
	local crates = ShopCrateView.lineup(if options then options.catalog else nil)
	local bundles = ShopBundleView.build(if options then options.catalog else nil)
	local passShelf = ShopPassShelfView.build(state)
	local catalogRead = options ~= nil and typeof(options.catalog) == "table"
	local categories: { Category } = {}
	for _, entry in RAIL do
		local category: Category = { id = entry.id, label = entry.label, state = "live" }
		local shown = true
		if entry.id == "featured" then
			category.state = "live" -- the real items, else the Coin-pack hero: never empty
		elseif entry.id == "coins" then
			if not coins.open then
				category.state = "closed"
				category.signTitle = ShopSceneView.CLOSED_SIGN
				category.signLine = "Come back when the counter opens."
			end
		elseif entry.id == "crates" then
			if crates.live then
				-- The catalog reports the lineup: the counter (a crate that cannot be opened says why).
				category.state = "live"
			elseif crates.restricted then
				-- Paid-random policy: no crate, no odds; everything in it is bought directly.
				category.state = "closed"
				category.signTitle = ShopCrateView.RESTRICTED_TITLE
				category.signLine = ShopCrateView.RESTRICTED_LINE
			else
				shown = false -- no real crate content: hidden
			end
		elseif entry.id == "bundles" then
			-- Shown once the catalog has been read: the bundles, or the honest "none on sale" sign.
			shown = catalogRead
			if not bundles.live then
				category.state = "closed"
				category.signTitle = ShopBundleView.NONE_TITLE
				category.signLine = ShopBundleView.NONE_LINE
			end
		elseif entry.id == "passes" then
			shown = #passShelf.entries > 0 -- a shelf with no pass for sale or owned is hidden
		else
			-- MONSTERS (each Coin monster: BUY, or OWNED with EQUIP NOW), SKINS, EMOTES and
			-- ANIMATIONS / POSES: live only with real (FINAL art) content for a usable monster.
			local shelf = ShopCosmeticsView.shelfOf(entry.id)
			shown = shelf ~= nil and #cosmetics[shelf] > 0
		end
		if shown then
			table.insert(categories, category)
		end
	end
	return {
		open = store ~= nil and store.preview == true,
		coinsOpen = coins.open,
		categories = categories,
		coins = coins,
		tiles = tiles,
		featuredPick = featuredPick,
		balance = coins.balance,
		cosmetics = cosmetics,
		crates = crates,
		bundles = bundles,
		passShelf = passShelf,
	}
end

function ShopSceneView.initial(): State
	return { category = "featured", pack = ShopSceneView.FEATURED_PACK }
end

-- The rail's category ids joined: the screen rebuilds its rail when this changes (the catalog
-- arriving adds the shelves that have real content).
function ShopSceneView.railSignature(view: View): string
	local ids = {}
	for _, category in view.categories do
		table.insert(ids, category.id .. ":" .. category.state)
	end
	return table.concat(ids, ",")
end

function ShopSceneView.category(view: View, id: CategoryId): Category?
	for _, category in view.categories do
		if category.id == id then
			return category
		end
	end
	return nil
end

export type TopTag = { id: TopId, label: string, state: CategoryState }

-- The short top rail: every leaf shelf that is not a cosmetic sub-shelf, and COSMETICS once any
-- sub-shelf has real content. In rail order.
function ShopSceneView.topRail(view: View): { TopTag }
	local out: { TopTag } = {}
	local seen: { [string]: boolean } = {}
	for _, category in view.categories do
		local group: TopId = ShopSceneView.groupOf(category.id)
		if seen[group] then
			continue
		end
		seen[group] = true
		local tag: TopTag = { id = group, label = category.label, state = category.state }
		if group == "cosmetics" then
			tag = { id = group, label = ShopSceneView.COSMETICS_LABEL, state = "live" }
		end
		table.insert(out, tag)
	end
	return out
end

-- The COSMETICS sub-rail: the sub-shelves that have real content, in order.
function ShopSceneView.subRail(view: View): { Category }
	local out: { Category } = {}
	for _, category in view.categories do
		if ShopSceneView.groupOf(category.id) == "cosmetics" then
			table.insert(out, category)
		end
	end
	return out
end

-- The top-rail tag that is lit for a state.
function ShopSceneView.activeTop(st: State): TopId
	return ShopSceneView.groupOf(st.category)
end

function ShopSceneView.tile(view: View, packId: string): CoinShopView.Tile?
	for _, tile in view.tiles do
		if tile.id == packId then
			return tile
		end
	end
	return nil
end

-- A new state with `id` selected, or the same state when it is unknown / already selected.
function ShopSceneView.selectCategory(view: View, st: State, id: CategoryId): State
	if st.category == id or not ShopSceneView.category(view, id) then
		return st
	end
	local cosmetic: CategoryId? = if COSMETIC_LEAVES[id] then id else st.cosmetic
	return {
		category = id,
		pack = st.pack,
		item = st.item,
		cosmetic = cosmetic,
		monster = st.monster,
	}
end

-- A new state for a TOP-rail tag: a plain shelf selects itself; COSMETICS opens the sub-shelf the
-- player last used (else the first one that has content). The same state when it is already open
-- or has nothing to open.
function ShopSceneView.selectGroup(view: View, st: State, id: TopId): State
	if id ~= "cosmetics" then
		return ShopSceneView.selectCategory(view, st, id :: CategoryId)
	end
	if ShopSceneView.groupOf(st.category) == "cosmetics" then
		return st
	end
	local remembered: CategoryId? = st.cosmetic
	if remembered ~= nil and ShopSceneView.category(view, remembered :: CategoryId) then
		return ShopSceneView.selectCategory(view, st, remembered :: CategoryId)
	end
	local first = ShopSceneView.subRail(view)[1]
	if not first then
		return st
	end
	return ShopSceneView.selectCategory(view, st, first.id)
end

-- Whether a pack is for sale in this universe (a real product id): only those stand in the tray.
function ShopSceneView.sellable(view: View, packId: string): boolean
	local tile = ShopSceneView.tile(view, packId)
	return tile ~= nil and tile.productId > 0
end

-- The pack ids hidden from the tray (no product in this universe).
function ShopSceneView.hiddenPacks(view: View): { [string]: boolean }
	local hidden: { [string]: boolean } = {}
	for _, tile in view.tiles do
		if tile.productId <= 0 then
			hidden[tile.id] = true
		end
	end
	return hidden
end

function ShopSceneView.selectPack(view: View, st: State, packId: string): State
	if st.pack == packId or not ShopSceneView.sellable(view, packId) then
		return st
	end
	return {
		category = st.category,
		pack = packId,
		item = st.item,
		cosmetic = st.cosmetic,
		monster = st.monster,
	}
end

-- The cosmetic shelf a category shows (SKINS, EMOTES), or nil.
function ShopSceneView.shelf(view: View, id: CategoryId): ShopCosmeticsView.Shelf?
	local category = ShopSceneView.category(view, id)
	if category and category.state == "live" then
		return ShopCosmeticsView.shelfOf(id)
	end
	return nil
end

-- The cosmetic the state points at on its shelf (the first one until the player chooses), or nil
-- on a category that is not a live shelf.
function ShopSceneView.entry(view: View, st: State): ShopCosmeticsView.Entry?
	local shelf: ShopCosmeticsView.Shelf? = ShopSceneView.shelf(view, st.category)
	if not shelf then
		return nil
	end
	-- Today's pick is a Coin pack: no cosmetic stands on the FEATURED stage until one is chosen.
	local pick = view.featuredPick
	if shelf == "featured" and st.item == nil and pick ~= nil and pick.kind == "pack" then
		return nil
	end
	return ShopCosmeticsView.selected(view.cosmetics, shelf, st.item)
end

function ShopSceneView.selectItem(view: View, st: State, itemId: string): State
	local shelf: ShopCosmeticsView.Shelf? = ShopSceneView.shelf(view, st.category)
	if ShopSceneView.crateOn(view, st) then
		-- The CRATES counter: the item is the crate. Choosing the Monster Trunk keeps the monster
		-- already picked when it is still on offer, else preselects the first usable one.
		if st.item == itemId or not ShopSceneView.hasCrate(view, itemId) then
			return st
		end
		local monster: string? = st.monster
		if not ShopSceneView.hasMonsterChoice(view, itemId, monster) then
			monster = ShopCrateView.defaultMonster(view.crates, itemId)
		end
		return {
			category = st.category,
			pack = st.pack,
			item = itemId,
			cosmetic = st.cosmetic,
			monster = monster,
		}
	end
	if st.item == itemId then
		return st
	end
	if not shelf then
		if
			ShopSceneView.bundlesOn(view, st)
			and ShopBundleView.find(view.bundles, itemId) ~= nil
		then
			return {
				category = st.category,
				pack = st.pack,
				item = itemId,
				cosmetic = st.cosmetic,
				monster = st.monster,
			}
		end
		return st
	end
	for _, entry in view.cosmetics[shelf] do
		if entry.id == itemId then
			return {
				category = st.category,
				pack = st.pack,
				item = itemId,
				cosmetic = st.cosmetic,
				monster = st.monster,
			}
		end
	end
	return st
end

-- True when the open category is the PATRON shelf (the Game Passes on the plinth).
function ShopSceneView.passesOn(view: View, st: State): boolean
	local category = ShopSceneView.category(view, "passes")
	return st.category == "passes" and category ~= nil and category.state == "live"
end

-- True when the open category is the BUNDLES shelf with bundles on it.
function ShopSceneView.bundlesOn(view: View, st: State): boolean
	local category = ShopSceneView.category(view, "bundles")
	return st.category == "bundles" and category ~= nil and category.state == "live"
end

-- The bundle the state points at (the first until the player chooses), or nil off the shelf.
function ShopSceneView.bundle(view: View, st: State): ShopBundleView.Bundle?
	if not ShopSceneView.bundlesOn(view, st) then
		return nil
	end
	return ShopBundleView.selected(view.bundles, st.item)
end

export type Row = { id: string, name: string, quiet: boolean }

-- The wardrobe row under the hero: one paper tag per cosmetic on the open shelf (or per bundle on
-- BUNDLES). `quiet` tags read dimmer (nothing to buy or wear yet).
function ShopSceneView.rows(view: View, st: State): { Row }
	local out: { Row } = {}
	if ShopSceneView.crateOn(view, st) then
		-- The CRATES counter: one tag per crate of the lineup (the unsold one reads quieter).
		for _, product in view.crates.products do
			table.insert(out, { id = product.id, name = product.tag, quiet = product.soon })
		end
		return out
	end
	if ShopSceneView.bundlesOn(view, st) then
		for _, bundle in view.bundles.bundles do
			table.insert(out, { id = bundle.id, name = bundle.name, quiet = bundle.owned })
		end
		return out
	end
	local shelf: ShopCosmeticsView.Shelf? = ShopSceneView.shelf(view, st.category)
	if shelf then
		for _, entry in view.cosmetics[shelf] do
			table.insert(out, {
				id = entry.id,
				name = entry.name,
				quiet = not (entry.owned or entry.sale == "coins"),
			})
		end
	end
	return out
end

-- True when the open category is the live CRATES counter (the lineup: the open crate's model on the
-- stage, its slip, odds and ticket).
function ShopSceneView.crateOn(view: View, st: State): boolean
	local category = ShopSceneView.category(view, "crates")
	return st.category == "crates" and category ~= nil and category.state == "live"
end

-- Whether the lineup has a crate `id`.
function ShopSceneView.hasCrate(view: View, id: string): boolean
	for _, product in view.crates.products do
		if product.id == id then
			return true
		end
	end
	return false
end

-- Whether `monsterId` is one of the Monster Trunk's (owned) monsters for crate `crateId`.
function ShopSceneView.hasMonsterChoice(view: View, crateId: string, monsterId: string?): boolean
	if monsterId == nil then
		return false
	end
	for _, product in view.crates.products do
		if product.id == crateId then
			for _, choice in product.monsters do
				if choice.id == monsterId then
					return true
				end
			end
		end
	end
	return false
end

-- The crate on the counter: the chosen one (`st.item`), else the Curio Trunk, else the first.
function ShopSceneView.crateId(view: View, st: State): string
	if st.item ~= nil and ShopSceneView.hasCrate(view, st.item) then
		return st.item
	end
	if ShopSceneView.hasCrate(view, ShopCrateView.DEFAULT_CRATE) then
		return ShopCrateView.DEFAULT_CRATE
	end
	local first = view.crates.products[1]
	return if first then first.id else ShopCrateView.DEFAULT_CRATE
end

-- The Monster Trunk's monster on the counter: the one picked, else the first usable (so the trunk
-- never opens on "pick a monster" when a monster could be chosen for the player).
function ShopSceneView.crateMonster(view: View, st: State): string?
	local id = ShopSceneView.crateId(view, st)
	if ShopSceneView.hasMonsterChoice(view, id, st.monster) then
		return st.monster
	end
	return ShopCrateView.defaultMonster(view.crates, id)
end

-- The selected crate's view (price, pool, odds, ticket, reason): the one the slip, the odds slip,
-- the ticket and OPEN all read.
function ShopSceneView.crateView(view: View, st: State): ShopCrateView.View
	local id = ShopSceneView.crateId(view, st)
	return ShopCrateView.pick(view.crates, id, ShopSceneView.crateMonster(view, st))
end

-- The Monster Trunk's monster picker: its owned monsters, when the Monster Trunk is open on the
-- counter (empty otherwise).
function ShopSceneView.monsterChoices(view: View, st: State): { ShopCrateView.Choice }
	if not ShopSceneView.crateOn(view, st) then
		return {}
	end
	local id = ShopSceneView.crateId(view, st)
	for _, product in view.crates.products do
		if product.id == id and product.targeted then
			return product.monsters
		end
	end
	return {}
end

-- A new state with the Monster Trunk's monster picked (the same state when it is not on offer).
function ShopSceneView.selectMonster(view: View, st: State, monsterId: string): State
	local id = ShopSceneView.crateId(view, st)
	if st.monster == monsterId and st.item == id then
		return st
	end
	if not ShopSceneView.hasMonsterChoice(view, id, monsterId) then
		return st
	end
	return {
		category = st.category,
		pack = st.pack,
		item = id,
		cosmetic = st.cosmetic,
		monster = monsterId,
	}
end

-- What the 3D scene shows ---------------------------------------------------------------------------

export type Hero = {
	kind: "pack" | "figure" | "crate" | "none",
	packId: string?,
	framing: "stage" | "pack",
	tray: boolean, -- the five-pack tray is part of the picture
	hidden: { [string]: boolean }?, -- tray packs not for sale in this universe (not drawn)
	-- "figure": a monster on the stage wearing a cosmetic skin or playing an emote clip.
	monsterId: string?,
	skinItem: string?, -- a LaunchCatalog skin item the monster wears (its template, else the default look)
	emoteItem: string?, -- a LaunchCatalog emote item the monster plays, looping with a pause
	-- A READY animation, result pose or social idle the monster plays in place of its idle (a
	-- registered clip: Mastery, Midnight Mail or Monster Collection), with the role it plays under.
	clipItem: string?,
	clipRole: ("ready" | "result" | "idle")?,
	-- An identity item (title, nameplate, banner, badge) under preview: no figure stands on the
	-- stage (kind "none"); the paper layer draws its plate (ShopV2's identity preview).
	identityItem: string?,
	-- "crate": a crate of the lineup stands on the stage (its imported Model, Presentation/Crate/CrateTempKit).
	crateType: string?,
}

-- The role each animation cosmetic kind plays on the stage figure.
local CLIP_ROLE_OF_KIND: { [string]: "ready" | "result" | "idle" } = {
	readyAnim = "ready",
	resultPose = "result",
	socialIdle = "idle",
}

-- The stage for a chosen cosmetic: a monster in its skin / emote, or (an identity item) an empty
-- stage with the item named for the paper preview.
local function heroOfEntry(entry: ShopCosmeticsView.Entry): Hero
	if entry.identity then
		return { kind = "none", framing = "pack", tray = false, identityItem = entry.id }
	end
	return {
		kind = "figure",
		framing = "stage",
		tray = false,
		monsterId = entry.monsterId,
		skinItem = if entry.kind == "skin" then entry.id else nil,
		emoteItem = if entry.kind == "emote" then entry.id else nil,
		clipItem = if CLIP_ROLE_OF_KIND[entry.kind] then entry.id else nil,
		clipRole = CLIP_ROLE_OF_KIND[entry.kind],
	}
end

function ShopSceneView.hero(view: View, st: State): Hero
	local category = ShopSceneView.category(view, st.category)
	if not category then
		return { kind = "none", framing = "pack", tray = false }
	end
	if category.id == "featured" then
		-- Today's pick first (UX/ShopFeatured), else the first real item; the previewed one stands
		-- on the stage. Nothing to feature (all owned, no catalog yet): the Coin pack.
		local featured = ShopSceneView.entry(view, st)
		if featured then
			return heroOfEntry(featured)
		end
		local pick = view.featuredPick
		return {
			kind = "pack",
			packId = if pick ~= nil and pick.kind == "pack"
				then pick.id
				else ShopSceneView.FEATURED_PACK,
			framing = "pack",
			tray = false,
		}
	end
	if category.id == "coins" and category.state == "live" then
		-- The chosen pack, or the first pack for sale when the chosen one is not sold here.
		local packId = st.pack
		if not ShopSceneView.sellable(view, packId) then
			local first = view.coins.tiles[1]
			packId = if first then first.id else packId
		end
		return {
			kind = "pack",
			packId = packId,
			framing = "pack",
			tray = true,
			hidden = ShopSceneView.hiddenPacks(view),
		}
	end
	if category.id == "crates" and ShopSceneView.crateOn(view, st) then
		-- The CRATES counter: the open crate's own model stands on the stage.
		return {
			kind = "crate",
			framing = "stage",
			tray = false,
			crateType = ShopSceneView.crateId(view, st),
		}
	end
	local entry = ShopSceneView.entry(view, st)
	if entry then
		return heroOfEntry(entry)
	end
	return { kind = "none", framing = "pack", tray = false }
end

-- The paper sign for a category that is not for sale (or nil for a live one).
function ShopSceneView.sign(view: View, st: State): { title: string, line: string }?
	local category = ShopSceneView.category(view, st.category)
	if category and category.state ~= "live" and category.signTitle then
		return { title = category.signTitle, line = category.signLine or "" }
	end
	return nil
end

export type Slip = {
	kicker: string,
	name: string,
	coinsText: string?, -- "300 Coins" (a pack); never a price
	line: string,
	stamp: string?, -- a pack's computed label, or a cosmetic's acquisition (COINS / PREMIUM / MASTERY)
	tag: string?, -- a cosmetic whose own art is not on the stage yet: "Preview soon"
	packId: string?, -- a Coin pack's id: the slip may show its icon (UX/ShopArt, hidden at id 0)
}

-- The paper slip: the name and the Coins. Never a price (ONE price per view, on the ticket).
-- `previewReady(itemId)`: the stage can show that cosmetic's own art in this place (the engine side
-- answers; nil means yes).
function ShopSceneView.slip(
	view: View,
	st: State,
	previewReady: ((itemId: string) -> boolean)?
): Slip?
	local hero = ShopSceneView.hero(view, st)
	if hero.kind == "figure" or hero.identityItem ~= nil then
		local entry = ShopSceneView.entry(view, st)
		if not entry then
			return nil
		end
		-- A monster always stands in its default look; an identity item is drawn as a paper plate;
		-- only the other cosmetics can lack their own art here.
		local ready = entry.kind == "monster"
			or entry.identity
			or previewReady == nil
			or previewReady(entry.id)
		local cosmetic = ShopCosmeticsView.slip(entry, ready)
		local pick = view.featuredPick
		local isToday = st.category == "featured"
			and pick ~= nil
			and pick.kind == "entry"
			and pick.id == entry.id
		return {
			-- Today's pick reads FEATURED TODAY alone: with the item's own kicker it overran the
			-- slip on a phone; the name and line below already say what it is.
			kicker = if isToday then ShopSceneView.TODAY else cosmetic.kicker,
			name = cosmetic.name,
			line = cosmetic.line,
			tag = cosmetic.tag,
			stamp = cosmetic.stamp,
		}
	end
	if ShopSceneView.crateOn(view, st) then
		local crate = ShopCrateView.slip(ShopSceneView.crateView(view, st))
		return { kicker = crate.kicker, name = crate.name, line = crate.line, stamp = crate.stamp }
	end
	local bundle = ShopSceneView.bundle(view, st)
	if bundle then
		local slip = ShopBundleView.slip(bundle)
		return { kicker = slip.kicker, name = slip.name, line = slip.line, stamp = slip.stamp }
	end
	local tile = hero.packId and ShopSceneView.tile(view, hero.packId)
	if hero.kind == "pack" and tile then
		-- A pack for sale carries its first computed label (and the sentence that says why).
		local forSale = tile.productId > 0
		return {
			kicker = if st.category == "coins"
				then "COINS"
				elseif
					view.featuredPick ~= nil and view.featuredPick.kind == "pack"
				then ShopSceneView.TODAY
				else "FEATURED",
			name = tile.name,
			coinsText = tile.coinsText,
			line = if forSale and tile.labelLine then tile.labelLine else CoinShopView.INTRO,
			stamp = if forSale then tile.note else nil,
			packId = tile.id,
		}
	end
	return nil
end

-- Where a focus id (a monster id like "patchwork", or a LaunchCatalog item id) opens the shop: the
-- category it lives on with it previewed. nil: it is not on a real shelf here (a starter monster, an
-- item with no FINAL art, an item of a monster the player does not own); the caller keeps its state.
-- A focus never changes anything but the selection: nothing is bought or equipped by it.
function ShopSceneView.focusState(view: View, st: State, focusId: any): State?
	local shelf, entry = ShopCosmeticsView.locate(view.cosmetics, focusId)
	if not shelf or not entry then
		return nil
	end
	local category = ShopSceneView.category(view, shelf :: CategoryId)
	if not category or category.state ~= "live" then
		return nil
	end
	local leaf: CategoryId = shelf :: any
	local cosmetic: CategoryId? = if COSMETIC_LEAVES[leaf] then leaf else st.cosmetic
	local focused: State = { category = leaf, pack = st.pack, item = entry.id, cosmetic = cosmetic }
	return focused
end

-- A partly owned bundle: the shelf of the first missing piece that is on a real shelf here (it is
-- previewed, nothing is bought). nil: not a partly owned bundle, or no honest shelf to send them to.
function ShopSceneView.piecesState(view: View, st: State): State?
	local bundle = ShopSceneView.bundle(view, st)
	if not bundle then
		return nil
	end
	for _, piece in ShopBundleView.remaining(bundle) do
		local state = ShopSceneView.focusState(view, st, piece.id)
		if state then
			return state
		end
	end
	return nil
end

-- Where "SHOP THE SHELVES" on the CRATES counter leads: the shelf of the first trunk item that costs
-- less bought directly (previewed), else, for a restricted player, the first cosmetic sub-shelf.
-- nil: there is nowhere honest to send them.
function ShopSceneView.directState(view: View, st: State): State?
	if st.category == "bundles" then
		return ShopSceneView.piecesState(view, st)
	end
	for _, id in ShopSceneView.crateView(view, st).directIds do
		local state = ShopSceneView.focusState(view, st, id)
		if state then
			return state
		end
	end
	if view.crates.restricted then
		local first = ShopSceneView.subRail(view)[1]
		if first then
			return ShopSceneView.selectCategory(view, st, first.id)
		end
	end
	return nil
end

local function group(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local grouped, n = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if n == 0 then
			return text
		end
	end
end

export type TicketState = "ready" | "busy" | "disabled"

export type Ticket = {
	state: TicketState,
	glyph: string, -- the Robux glyph
	priceText: string, -- the Robux number alone ("49")
	label: string, -- BUY / WAITING
	enabled: boolean,
	packId: string,
}

-- The purchase ticket for the hero pack, or nil when nothing is for sale here (the Vampire, a
-- sign, a closed counter). `flow` is the purchase flow (CoinShopView).
function ShopSceneView.ticket(view: View, st: State, flow: CoinShopView.Flow): Ticket?
	local hero = ShopSceneView.hero(view, st)
	local tile = hero.packId and ShopSceneView.tile(view, hero.packId)
	if hero.kind ~= "pack" or not tile or tile.productId <= 0 then
		return nil -- not sold in this universe: no ticket, no price
	end
	local canBuy = view.coinsOpen and CoinShopView.canBuy(flow)
	local busy = view.coinsOpen and not CoinShopView.canBuy(flow)
	local text = group(tile.robux)
	return {
		state = if canBuy then "ready" elseif busy then "busy" else "disabled",
		glyph = ShopSceneView.ROBUX_GLYPH,
		priceText = text,
		label = if busy then ShopSceneView.WAITING else ShopSceneView.BUY,
		enabled = canBuy,
		packId = tile.id,
	}
end

-- The pack tile the ticket buys (the purchase backend's own Tile, product id included).
function ShopSceneView.buyTile(view: View, st: State): CoinShopView.Tile?
	local hero = ShopSceneView.hero(view, st)
	if hero.kind ~= "pack" or not hero.packId then
		return nil
	end
	return CoinShopView.find(view.coins, hero.packId)
end

-- How many prices the view shows: the ticket's one, or none. The slip never has one.
function ShopSceneView.priceCount(view: View, st: State, flow: CoinShopView.Flow): number
	return if ShopSceneView.ticket(view, st, flow) then 1 else 0
end

-- The flow --------------------------------------------------------------------------------------

export type Note = { kind: "none" | "wait" | "calm" | "paid", text: string }

-- The paper note under the ticket: waiting words, a calm line on cancel or failure, the thanks.
function ShopSceneView.note(flow: CoinShopView.Flow, waitedSeconds: number): Note
	local text = CoinShopView.words(flow, waitedSeconds)
	if flow.phase == "waiting" or flow.phase == "prompting" then
		return { kind = "wait", text = text }
	elseif flow.phase == "cancelled" or flow.phase == "failed" then
		return { kind = "calm", text = text }
	elseif flow.phase == "confirmed" then
		return { kind = "paid", text = text }
	end
	return { kind = "none", text = "" }
end

-- What changed between two flow states: "confirm" plays the confirmation beat, "knock" is the
-- single calm wood knock of a cancel or failure. Anything else (a prompt result, a wait) is nil.
function ShopSceneView.beat(
	prev: CoinShopView.Flow,
	next: CoinShopView.Flow
): "confirm" | "knock" | nil
	local before = prev.phase :: string
	local after = next.phase :: string
	if after == "cancelled" or after == "failed" then
		return if before ~= after then "knock" else nil
	end
	if after == "confirmed" and before ~= "confirmed" then
		return "confirm"
	end
	return nil
end

-- The Coins the receipt slip names ("+300 Coins") once confirmed.
function ShopSceneView.receipt(flow: CoinShopView.Flow): string?
	if flow.phase ~= "confirmed" then
		return nil
	end
	if flow.coins then
		local tile = flow.packId
			and CoinShopView.find({ open = true, tiles = CoinShopView.tiles() }, flow.packId)
		if tile then
			return tile.coinsText
		end
	end
	return nil
end

-- Layout ---------------------------------------------------------------------------------------

export type Layout = {
	phone: boolean,
	compact: boolean,
	rail: UiLayout.Rect, -- the small top-level category strip
	-- The COSMETICS sub-rail: a second strip right under the top rail (drawn only while a cosmetic
	-- sub-shelf is open), kept left of the right-hand column.
	subRail: UiLayout.Rect,
	subRailMore: boolean,
	-- "SHOP THE SHELVES" on the CRATES counter / restricted sign: the wardrobe row's place.
	direct: UiLayout.Rect,
	-- The CRATES counter: "SHOP THE SHELVES" and the Monster Trunk monster picker share the row above
	-- the crate tags (the wardrobe row).
	crateDirect: UiLayout.Rect,
	picker: UiLayout.Rect,
	close: UiLayout.Rect,
	balance: UiLayout.Rect,
	slip: UiLayout.Rect,
	ticket: UiLayout.Rect,
	note: UiLayout.Rect, -- the paper note under (desktop) or above (phone) the ticket
	sign: UiLayout.Rect, -- the coming-soon sign (over the hero's side)
	-- The PHYSICAL display of an identity item or a bundle (Presentation/Shop/IdentityDisplay): the
	-- hero's side from under the sub-rail to above the wardrobe row, left of the right-hand column
	-- (and of the large phone ticket). `focus` is the bundle's previous / next strip along its
	-- bottom; the display's viewport is both rects together (ShopSceneView.showcaseRect).
	showcase: UiLayout.Rect,
	focus: UiLayout.Rect,
	tray: { UiLayout.Rect }, -- the five tray hit targets, on the projected slots
	-- The wardrobe row (SKINS, EMOTES): the cosmetic tags in one scrolling row along the bottom,
	-- left of the ticket. It takes the tray's place (the two are never on screen together).
	wardrobe: UiLayout.Rect,
	chipH: number,
	-- The CRATES counter: the odds slip (left of the hero) and the paper confirm card.
	odds: UiLayout.Rect,
	confirm: UiLayout.Rect,
	confirmBody: UiLayout.Rect,
	confirmOpen: UiLayout.Rect,
	confirmBack: UiLayout.Rect,
	camera: "main" | "phone",
	railMore: boolean, -- the strip scrolls: show the "more" affordance
	tagH: number,
}

local function rect(x: number, y: number, w: number, h: number): UiLayout.Rect
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

-- Phones are touch devices whose safe area is under 520 device points tall (landscape).
function ShopSceneView.isPhone(c: UiLayout.Canvas): boolean
	return c.touch and c.h * c.s < 520
end

-- A paper tag's width for its word, in canvas pixels (the rail reads at 14-15 px caps).
function ShopSceneView.tagWidth(label: string, c: UiLayout.Canvas): number
	local minTouch = if c.touch then math.ceil(UiLayout.TOUCH_MIN / c.s) else 0
	local perLetter = if ShopSceneView.isPhone(c) then 15 elseif c.touch then 11 else 9.5
	return math.max(
		math.ceil(#label * perLetter + (if ShopSceneView.isPhone(c) then 48 else 30)),
		minTouch
	)
end

-- The width of the short top rail's tags.
function ShopSceneView.railWidth(view: View, c: UiLayout.Canvas): number
	local total = 0
	for _, tag in ShopSceneView.topRail(view) do
		total += ShopSceneView.tagWidth(tag.label, c) + 8
	end
	return total
end

-- The width of the COSMETICS sub-rail's tags.
function ShopSceneView.subRailWidth(view: View, c: UiLayout.Canvas): number
	local total = 0
	for _, category in ShopSceneView.subRail(view) do
		total += ShopSceneView.tagWidth(category.label, c) + 8
	end
	return total
end

-- The scene's camera for a canvas and a hero, as the pure ShopKitContract camera.
function ShopSceneView.cameraFor(
	c: UiLayout.Canvas,
	hero: Hero,
	cameras: { [string]: ShopKitContract.Camera }?
): ShopKitContract.Camera
	return ShopSceneView.cameraForComposition(ShopSceneView.isPhone(c), hero, cameras)
end

function ShopSceneView.cameraForComposition(
	phone: boolean,
	hero: Hero,
	cameras: { [string]: ShopKitContract.Camera }?
): ShopKitContract.Camera
	local set = cameras or ShopKitContract.TEMP_LAYOUT.cameras
	local base = if phone then set.phone else set.main
	local layout = ShopKitContract.TEMP_LAYOUT
	if hero.framing == "stage" then
		-- An authored kit frames its stage with its own camera (CameraStage).
		local stage = set.stage
		if stage then
			return stage
		end
		local a = layout.stageAdjust
		return ShopKitContract.adjusted(base, a.dolly, a.pitch, a.lift)
	end
	local adjust = hero.packId and layout.adjust[hero.packId]
	if adjust then
		return ShopKitContract.adjusted(base, adjust.dolly, adjust.pitch)
	end
	return base
end

export type KitFrame = {
	anchors: { [string]: ShopKitContract.Vec },
	cameras: { [string]: ShopKitContract.Camera },
}

-- `kit`: the scene's anchors and cameras (the authored kit's, or the TEMP layout's).
function ShopSceneView.layout(c: UiLayout.Canvas, view: View, kit: KitFrame?): Layout
	local mx, my = UiLayout.margins(c)
	local phone = ShopSceneView.isPhone(c)
	local compact = c.h < 760
	local minTouch = if c.touch then math.ceil(UiLayout.TOUCH_MIN / c.s) else 0
	local gap = if compact then 10 else 16
	local closeSize = math.max(if phone then 44 else 52, minTouch)
	local tagH = math.max(if phone then 36 else 38, minTouch)
	local close = rect(c.w - mx - closeSize, my, closeSize, closeSize)

	local balanceW = if phone then 150 else 200
	local balanceH = math.max(34, minTouch - 8)
	local balance: UiLayout.Rect
	local rail: UiLayout.Rect
	if phone then
		-- The strip takes the whole top row; the Coins on hand hang under the close seal.
		rail = rect(mx, my, close.x - gap - mx, tagH)
		balance = rect(c.w - mx - balanceW, close.y + close.h + gap / 2, balanceW, balanceH)
	else
		balance = rect(close.x - gap - balanceW, my, balanceW, balanceH)
		rail = rect(mx, my, balance.x - gap - mx, tagH)
	end
	local railMore = ShopSceneView.railWidth(view, c) > rail.w

	local colW = math.clamp(
		math.floor(c.w * (if phone then 0.34 else 0.27)),
		if phone then 220 else 300,
		if phone then 340 else 420
	)
	local colX = c.w - mx - colW
	local subRail =
		rect(mx, rail.y + rail.h + 6, math.max(math.min(rail.w, colX - gap - mx), 120), tagH)
	local subRailMore = ShopSceneView.subRailWidth(view, c) > subRail.w
	local slipH = if phone then 150 elseif compact then 170 else 220
	local ticketH = math.max(if phone then 84 else 92, minTouch + 24)
	local slipY: number
	local ticket: UiLayout.Rect
	local note: UiLayout.Rect
	local noteH = if compact then 44 else 56
	if phone then
		slipY = balance.y + balance.h + gap
		local ticketW = math.max(math.floor(c.w * 0.46), 280)
		ticket = rect(c.w - mx - ticketW, c.h - my - ticketH, ticketW, ticketH)
		note = rect(colX, ticket.y - gap - noteH, colW, noteH)
		slipH = math.min(slipH, note.y - gap - slipY)
	else
		slipY = math.max(rail.y + rail.h + gap * 2, math.floor(c.h * 0.26))
		ticket = rect(colX, slipY + slipH + gap, colW, ticketH)
		note = rect(colX, ticket.y + ticket.h + gap, colW, noteH)
	end
	local slip = rect(colX, slipY, colW, slipH)
	-- The coming-soon sign sits in the hero's space, on the left of the right-hand column.
	local sign = rect(mx, math.floor(c.h * 0.32), math.max(280, math.floor(c.w * 0.3)), 150)

	-- The tray's hit targets: on the projected Slot anchors through the scene's camera.
	local tray: { UiLayout.Rect } = {}
	local points = if kit then kit.anchors else ShopKitContract.TEMP_LAYOUT.anchors
	-- The hit targets sit on the tray seen through the BASE camera; the per-pack adjust is small
	-- enough that every slot stays inside its target (headless-tested).
	local camera = ShopSceneView.cameraForComposition(
		phone,
		{ kind = "none", framing = "pack", tray = true },
		if kit then kit.cameras else nil
	)
	local aspect = c.w / math.max(c.h, 1)
	local centers: { { number } } = {}
	local spacing = math.huge
	for index = 1, #ShopKitContract.PACK_ORDER do
		local point = points[ShopKitContract.slotName(index)]
		local x, y = nil, nil
		if point then
			x, y = ShopKitContract.project(camera, aspect, point)
		end
		table.insert(centers, { (x or 0.5) * c.w, (y or 0.7) * c.h })
		if index > 1 then
			spacing = math.min(spacing, centers[index][1] - centers[index - 1][1])
		end
	end
	-- Targets are as large as the spacing allows (never under the touch minimum, never touching).
	local wanted = if phone then 88 else 96
	local slotSize = math.max(minTouch, math.min(wanted, spacing - 6))
	for _, center in centers do
		table.insert(
			tray,
			rect(center[1] - slotSize / 2, center[2] - slotSize / 2, slotSize, slotSize)
		)
	end
	if phone then
		-- The large ticket never crowds the tray: where they share a row it starts right of it.
		local trayRight, trayBottom = 0, 0
		for _, slot in tray do
			trayRight = math.max(trayRight, slot.x + slot.w)
			trayBottom = math.max(trayBottom, slot.y + slot.h)
		end
		if ticket.y < trayBottom + gap and ticket.x < trayRight + gap then
			local x = math.floor(trayRight + gap)
			ticket = rect(x, ticket.y, c.w - mx - x, ticket.h)
		end
	end
	local chipH = math.max(if phone then 44 else 52, minTouch)
	-- On a phone the row ends where the (large) ticket starts; on a desktop where the right column does.
	local wardrobeRight = if phone then ticket.x - gap else colX - gap
	local wardrobe = rect(mx, c.h - my - chipH, math.max(wardrobeRight - mx, 120), chipH)
	-- The odds slip takes the hero's side: from under the rail to the bottom, left of the right-hand
	-- column (and of the large phone ticket).
	local oddsTop = if phone then rail.y + rail.h + gap else slip.y
	-- The showcase: under the sub-rail, above the wardrobe row, left of the column and the ticket.
	local showTop = subRail.y + subRail.h + gap
	local showRight = math.min(colX, ticket.x) - gap
	local focusH = math.max(if phone then 40 else 44, minTouch)
	local showBottom = wardrobe.y - gap
	local showW = math.max(showRight - mx, 160)
	local focus = rect(mx, math.max(showBottom - focusH, showTop), showW, focusH)
	local showcase = rect(mx, showTop, showW, math.max(focus.y - math.floor(gap / 2) - showTop, 60))
	local directW = math.min(320, wardrobe.w)
	local direct = rect(mx, wardrobe.y, directW, chipH)
	-- The CRATES counter: the crate tags take the wardrobe row; one row above holds "SHOP THE
	-- SHELVES" (left) and the Monster Trunk's monster picker (right of it).
	local crateRowY = wardrobe.y - 6 - chipH
	local crateDirectW = math.min(if phone then 190 else 250, wardrobe.w)
	local crateDirect = rect(mx, crateRowY, crateDirectW, chipH)
	local pickerX = mx + crateDirectW + gap
	local picker = rect(pickerX, crateRowY, math.max(wardrobeRight - pickerX, 120), chipH)
	local oddsRight = math.min(colX, ticket.x) - gap
	-- On a phone the odds slip leaves the rest of the hero's side to the crate standing on the stage.
	local oddsW = if phone
		then math.clamp(math.floor((oddsRight - mx) * 0.6), 180, math.max(oddsRight - mx, 180))
		else math.clamp(math.floor(c.w * 0.3), 300, math.max(oddsRight - mx, 300))
	-- Its bottom stops above the crate row.
	local odds = rect(mx, oddsTop, oddsW, math.max(crateRowY - gap - oddsTop, 120))
	-- The confirm card: a paper card centred over the shop (its own modal layer).
	local cardW = math.min(if phone then 560 else 540, c.w - mx * 2)
	local cardH = math.min(if phone then 300 else 360, c.h - my * 2)
	local card = rect((c.w - cardW) / 2, (c.h - cardH) / 2, cardW, cardH)
	local cardPad = if phone then 14 else 22
	local buttonH = math.max(if phone then 52 else 60, minTouch)
	local buttonGap = 12
	local buttonW = (card.w - cardPad * 2 - buttonGap) / 2
	local buttonY = card.y + card.h - cardPad - buttonH
	local confirmOpen = rect(card.x + cardPad, buttonY, buttonW, buttonH)
	local confirmBack = rect(card.x + cardPad + buttonW + buttonGap, buttonY, buttonW, buttonH)
	local confirmBody = rect(
		card.x + cardPad,
		card.y + cardPad,
		card.w - cardPad * 2,
		buttonY - card.y - cardPad * 2
	)
	return {
		phone = phone,
		compact = compact,
		odds = odds,
		confirm = card,
		confirmBody = confirmBody,
		confirmOpen = confirmOpen,
		confirmBack = confirmBack,
		rail = rail,
		subRail = subRail,
		subRailMore = subRailMore,
		direct = direct,
		crateDirect = crateDirect,
		picker = picker,
		close = close,
		balance = balance,
		slip = slip,
		ticket = ticket,
		note = note,
		sign = sign,
		showcase = showcase,
		focus = focus,
		tray = tray,
		wardrobe = wardrobe,
		chipH = chipH,
		camera = if phone then "phone" else "main",
		railMore = railMore,
		tagH = tagH,
	}
end

-- The rect the physical display's viewport fills: the showcase and the strip under it. A bundle's
-- previous / next strip is drawn over the strip's part of it (the camera keeps the picture above).
function ShopSceneView.showcaseRect(l: Layout): UiLayout.Rect
	local s, f = l.showcase, l.focus
	return {
		x = s.x,
		y = s.y,
		w = s.w,
		h = math.max(f.y + f.h - s.y, s.h),
	}
end

export type Mode = "coins" | "wardrobe" | "crates" | "crateConfirm"

-- `mode`: "coins" (default) has the tray's five hit targets; "wardrobe" has the cosmetic row.
function ShopSceneView.layoutItems(l: Layout, mode: Mode?): { UiLayout.Item }
	if mode == "crateConfirm" then
		-- The confirm card is a modal: only its own pieces compete for the canvas.
		return {
			{ name = "confirmBody", rect = l.confirmBody },
			{ name = "confirmOpen", rect = l.confirmOpen, touch = true },
			{ name = "confirmBack", rect = l.confirmBack, touch = true },
		}
	end
	local items: { UiLayout.Item } = {
		{ name = "rail", rect = l.rail, touch = true },
		{ name = "close", rect = l.close, touch = true },
		{ name = "balance", rect = l.balance },
		{ name = "slip", rect = l.slip },
		{ name = "ticket", rect = l.ticket, touch = true },
		{ name = "note", rect = l.note },
	}
	if mode == "wardrobe" then
		table.insert(items, { name = "wardrobe", rect = l.wardrobe, touch = true })
		table.insert(items, { name = "subRail", rect = l.subRail, touch = true })
		table.insert(items, { name = "showcase", rect = l.showcase })
		table.insert(items, { name = "focus", rect = l.focus, touch = true })
		return items
	end
	if mode == "crates" then
		table.insert(items, { name = "odds", rect = l.odds })
		table.insert(items, { name = "crateDirect", rect = l.crateDirect, touch = true })
		table.insert(items, { name = "picker", rect = l.picker, touch = true })
		table.insert(items, { name = "wardrobe", rect = l.wardrobe, touch = true })
		return items
	end
	for index, slot in l.tray do
		table.insert(items, { name = "slot" .. tostring(index), rect = slot, touch = true })
	end
	return items
end

function ShopSceneView.layoutProblems(c: UiLayout.Canvas, l: Layout, mode: Mode?): { string }
	-- The shop is a modal book: the Roblox touch controls are not in play under it.
	local problems = UiLayout.problems(c, ShopSceneView.layoutItems(l, mode), true)
	-- The paper layer stays small: the rail is at most 8% of the frame height (lead review 1).
	if l.rail.h > c.h * 0.08 + 0.5 and not c.touch then
		table.insert(problems, "the category rail is heavier than 8% of the frame")
	end
	if mode == "crateConfirm" then
		return problems
	end
	if l.phone then
		if l.ticket.w < c.w * 0.4 then
			table.insert(problems, "the phone ticket is not the large purchase target")
		end
	end
	return problems
end

return table.freeze(ShopSceneView)
