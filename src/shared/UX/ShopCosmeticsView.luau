--!strict
-- The Curiosity Shop v2, slices D (SKINS) and E (ANIMATIONS / EMOTES): the pure answers behind the
-- wardrobe shelves (docs/design/SHOP_PRESENTATION_V2.md incl. the "Lead review"). Nothing here
-- touches the engine; Screens/Hub/ShopV2 draws it and Presentation/Shop/ShopScenePresenter plays the
-- hero. The server stays authoritative: this reads `store.catalog`'s answer and never decides
-- ownership, price or affordability itself.
--
--   Shelves   a shelf lists the cosmetics of its kinds (skins; emotes; animations and poses) for a
--             monster the player owns (or the DEV-gated Vampire while its gate is open). Only FINAL
--             art is real: a PLANNED, AUTHORED or IN_PROGRESS item never appears (no placeholder
--             shelves), nor does an item of a gated monster whose gate is closed. A UNIVERSAL item
--             (no monsterId) stands on the first owned monster it is proven for.
--             FEATURED is built from the other shelves: the real items the player does not own yet,
--             the ones that can be bought now first. No fake discount, no fake scarcity.
--   Labels    every cosmetic names HOW it is acquired: COINS, PREMIUM (Robux) or MASTERY. A Mastery
--             reward has NO buy ticket at all: the slip says EARNED THROUGH MASTERY.
--   Price     ONE price per view, on the ticket, in Coins with the Coin glyph. Owned items show an
--             OWNED stamp instead (no price). A Robux-only (premium) item is a buy ONLY when the
--             server's catalog gives it a product id for this universe (`robuxProductId` > 0: FINAL
--             art, a product created in Creator Hub, Economy/ProductIds); its ticket is then the Robux
--             glyph and price, and Screens/Hub/ShopPurchase opens Roblox's prompt. With id 0 it is
--             NEVER a buy: the slip says so in one calm line and the view carries no price at all.
--   Preview   the hero is the monster wearing the skin (or playing the emote) when that art exists
--             in this place; otherwise the default look with a paper tag "Preview soon".
--   Equip     skins go in `skin`; an emote goes in `emote1` unless it is taken, then the first free
--             emote slot (all taken: `emote1`, a deliberate replace).
--   Words     errors map to calm paper lines; no code, no backend word reaches the player.

local Shared = script.Parent.Parent
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SliceViews = require(script.Parent.SliceViews)

local ShopCosmeticsView = {}

-- "monsters": the Coin monsters (LaunchCatalog acquisition COINS: 600 Coins each from Level 5,
-- docs/architecture/LAUNCH_STORE.md). Each stands on the stage in its default look; BUY goes through
-- the paper confirm card to `store.buyMonster`, and the unlock reveal plays on the saved answer. An
-- owned monster is OWNED with a LOCKER ticket (equipping a monster is a loadout choice, made in the
-- Locker). Below Level 5 the price shows with a LEVEL 5 ticket that cannot be pressed.
--
-- The identity shelves (the owner's launch organisation): "tags" is TITLES & TAGS (a title is text
-- under the name, a nameplate is the "Tag" behind it) and "flair" is PROFILE FLAIR (banners / frames
-- and badges). Identity items are account-wide profile items: no monster stands on the stage for
-- them, the paper layer carries a plate preview, and EQUIP NOW fills a profile slot (the kind's own
-- name) with no monster. Only FINISHED items for sale are shelved, plus the ones the player already
-- owns (an earned title can be worn from here).
export type Shelf = "featured" | "skins" | "emotes" | "animations" | "monsters" | "tags" | "flair"

ShopCosmeticsView.SHELVES =
	table.freeze({ "featured", "skins", "emotes", "animations", "monsters", "tags", "flair" })
-- How many items FEATURED shows at most.
ShopCosmeticsView.FEATURED_MAX = 4
-- All six emote slots; the first BASE_EMOTE_SLOTS are free, the last two are Emote Wheel+ (the server's
-- limit, GamePassEntitlements.limits(...).emoteSlots, reaches the view as `Options.emoteSlots`).
ShopCosmeticsView.EMOTE_SLOTS =
	table.freeze({ "emote1", "emote2", "emote3", "emote4", "emote5", "emote6" })
ShopCosmeticsView.BASE_EMOTE_SLOTS = 4

ShopCosmeticsView.BUY = "BUY"
ShopCosmeticsView.EQUIP = "EQUIP NOW"
ShopCosmeticsView.EQUIPPED = "EQUIPPED"
ShopCosmeticsView.WAITING = "WAITING"
ShopCosmeticsView.OWNED = "OWNED"
ShopCosmeticsView.PREVIEW_SOON = "Preview soon"
ShopCosmeticsView.NOT_FOR_SALE = "Not on the counter yet. It comes to the shop later."
ShopCosmeticsView.PREMIUM_LINE = "A premium look. Looks only: it never changes a match."
-- A premium item whose Developer Product does not exist in this universe yet (productId 0): never a
-- live BUY, only this line.
ShopCosmeticsView.COMING_SOON = "Coming soon"
ShopCosmeticsView.COMING_SOON_LINE = "Coming soon. Looks only: it never changes a match."
ShopCosmeticsView.MASTERY_LINE = "EARNED THROUGH MASTERY"
-- The candle-10 MASTERED skin of a monster is shown to everyone as a locked, previewable goal: never a
-- price, never a buy.
ShopCosmeticsView.MASTERED_LOCKED_LINE = "MASTERED — Unlock at Candle 10"
ShopCosmeticsView.MASTERED_CANDLE = 10
-- The acquisition words (the slip's stamp).
ShopCosmeticsView.ACQUIRE_COINS = "COINS"
ShopCosmeticsView.ACQUIRE_PREMIUM = "PREMIUM"
ShopCosmeticsView.ACQUIRE_MASTERY = "MASTERY"

ShopCosmeticsView.LOCKER = "LOCKER"
ShopCosmeticsView.MONSTER_OWNED_LINE = "Yours. Pick it in the Locker."
ShopCosmeticsView.MONSTER_SIDEGRADE = "Different, never stronger."

local KICKER_OF: { [string]: string } = {
	skin = "SKIN",
	emote = "EMOTE",
	monster = "MONSTER",
	readyAnim = "READY ANIMATION",
	selectAnim = "SELECT ANIMATION",
	resultPose = "RESULT POSE",
	socialIdle = "SOCIAL IDLE",
	title = "TITLE",
	nameplate = "TAG",
	banner = "BANNER",
	badge = "BADGE",
	pumpkinSkin = "PUMPKIN SKIN",
}
local LINE_OF: { [string]: string } = {
	skin = "A new coat for your monster.",
	emote = "A flourish for the Hub.",
	monster = "A new monster for your roster.",
	readyAnim = "How your monster waits for the round.",
	selectAnim = "How your monster steps up at Monster Select.",
	resultPose = "How your monster stands when the round is over.",
	socialIdle = "How your monster idles in the Hub.",
	title = "A title under your name.",
	nameplate = "A tag behind your name.",
	banner = "A banner for your profile.",
	badge = "A badge for your profile.",
	pumpkinSkin = "A new coat for the pumpkin. You see it in your own matches.",
}

-- The shelf a LaunchCatalog kind stands on (kinds with no shelf are not sold here).
local SHELF_OF_KIND: { [string]: Shelf } = {
	skin = "skins",
	emote = "emotes",
	readyAnim = "animations",
	selectAnim = "animations",
	resultPose = "animations",
	socialIdle = "animations",
	title = "tags",
	nameplate = "tags",
	banner = "flair",
	badge = "flair",
	pumpkinSkin = "flair", -- account-wide, equipped in the profile slot of the same name
}

-- The kinds that are account-wide profile identity (no monster, no figure on the stage).
local IDENTITY_KIND: { [string]: boolean } = {
	title = true,
	nameplate = true,
	banner = true,
	badge = true,
	pumpkinSkin = true,
}

-- Whether a catalog kind is a profile identity item.
function ShopCosmeticsView.isIdentityKind(kind: any): boolean
	return typeof(kind) == "string" and IDENTITY_KIND[kind] == true
end

-- The level-lock ticket word for a monster that opens at `level`.
function ShopCosmeticsView.levelWord(level: number): string
	return "LEVEL " .. tostring(level)
end

export type Options = {
	vampire: boolean?, -- the dev gate (Flags/DevTestGate.vampireTest) is open in this place
	worn: string?, -- the monster in the saved loadout (the Hub view's locker), for EQUIPPED
	emoteSlots: number?, -- the server's emote slot limit for this player (4 base, 6 with Emote Wheel+)
}

export type Acquire = "COINS" | "PREMIUM" | "MASTERY" | "EARNED" | "NONE"

export type Entry = {
	id: string,
	shelf: Shelf,
	kind: string, -- "skin" | "emote" | "monster" | "readyAnim" | "selectAnim" | "resultPose" | "socialIdle" | "title" | "nameplate" | "banner" | "badge"
	identity: boolean, -- a profile identity item: account-wide, no stage figure, no monster on EQUIP
	scopeLabel: string?, -- LaunchCatalog.scopeLabel as the store row carries it (UNIVERSAL, VAMPIRE ONLY, ...)
	previewRef: string?, -- an identity item's "style:<key>" (Catalog/IdentityStyles)
	minLevel: number?, -- a Coin monster: the account level it can first be bought at
	monsterId: string, -- "" for an account-wide identity item
	monsterName: string,
	name: string,
	art: string,
	-- How it is acquired here: a Coin price, a Robux concept with no product yet, or neither.
	sale: "coins" | "robux" | "mastery" | "none",
	acquire: Acquire, -- the word on the slip: COINS / PREMIUM / MASTERY (a monster: COINS)
	universal: boolean, -- no monsterId in the catalog: it stands on the first monster it fits
	coins: number?, -- the Coin price (sale == "coins")
	robux: number?, -- the Robux price (sale == "robux")
	productId: number, -- the premium item's Developer Product here (0 = not for sale)
	owned: boolean,
	canBuy: boolean, -- the server's own answer
	reason: string?, -- OWNED | MONSTER_NOT_OWNED | INSUFFICIENT_COINS | nil
	equipped: boolean,
	slot: string, -- where EQUIP puts it
	-- A candle-10 MASTERED skin the player has not earned: shelved as a previewable goal. It has no
	-- price, no ticket and no equip; the slip names the candle (and the monster when not owned).
	masteredLocked: boolean?,
	monsterOwned: boolean?, -- the monster the item belongs to is on the player's roster
}

export type View = {
	balance: number?,
	featured: { Entry }, -- real items not owned yet (the same entries as the shelves), buyable first
	skins: { Entry },
	emotes: { Entry },
	animations: { Entry }, -- READY, Monster Select, result pose, social idle (cosmetic only)
	tags: { Entry }, -- TITLES & TAGS: titles and nameplates
	flair: { Entry }, -- PROFILE FLAIR: banners / frames and badges
	monsters: { Entry }, -- the Coin monsters: not owned first (catalog order), then owned
	-- The daily FEATURED rotation's entries in a FIXED order (Coin monsters in catalog order, then
	-- the skins and emotes that are for sale), owned ones included so the cycle does not shift
	-- when the player buys something. UX/ShopFeatured picks from it; see `rotationBuyable`.
	rotation: { Entry },
}

-- True when a monster's items may be shown in this place: a DEV-gated monster (the Vampire) only
-- while its gate is open (ShopSceneView's `vampire` option). The server filters the catalog the
-- same way; this is the second, independent guard.
local function gateOpen(monsterId: string, options: Options?): boolean
	local def = MonsterCatalog.get(monsterId)
	if def and def.devOnly == true then
		return monsterId == "vampire" and options ~= nil and options.vampire == true
	end
	return true
end

local function has(list: any, value: string): boolean
	return typeof(list) == "table" and table.find(list, value) ~= nil
end

-- The slot EQUIP puts `entry` in, given the monster's equipped map ({ slot -> item id }).
function ShopCosmeticsView.slotFor(
	entry: Entry,
	equipped: { [string]: any }?,
	emoteSlots: number?
): string
	if entry.kind ~= "emote" then
		-- A skin goes in `skin`; an animation or pose kind is a slot of its own name
		-- (LaunchCatalog.MONSTER_SLOTS).
		return if entry.kind == "skin" or entry.kind == "monster" then "skin" else entry.kind
	end
	local map: { [string]: any } = equipped or {}
	for _, slot in ShopCosmeticsView.EMOTE_SLOTS do
		if map[slot] == entry.id then
			return slot -- already equipped there
		end
	end
	-- The first EMPTY slot this player may fill (4, or 6 with Emote Wheel+).
	local limit = math.clamp(
		math.floor(emoteSlots or ShopCosmeticsView.BASE_EMOTE_SLOTS),
		1,
		#ShopCosmeticsView.EMOTE_SLOTS
	)
	for index = 1, limit do
		local slot = ShopCosmeticsView.EMOTE_SLOTS[index]
		if map[slot] == nil then
			return slot
		end
	end
	return ShopCosmeticsView.EMOTE_SLOTS[1]
end

local function isEquipped(entry: Entry, equipped: { [string]: any }?): boolean
	local map: { [string]: any } = equipped or {}
	if entry.kind == "emote" then
		for _, slot in ShopCosmeticsView.EMOTE_SLOTS do
			if map[slot] == entry.id then
				return true
			end
		end
		return false
	end
	return map[ShopCosmeticsView.slotFor(entry, nil)] == entry.id
end

-- The monster a UNIVERSAL item stands on: the first owned monster (catalog order) the item is proven
-- for, whose gate is open. nil: the player has no monster it fits (not shown).
local function stageMonsterFor(
	item: { [string]: any },
	monsters: { { [string]: any } },
	options: Options?
): string?
	local compat = item.compatibility
	for _, monster in monsters do
		local id = monster.id
		if
			typeof(id) == "string"
			and monster.owned == true
			and gateOpen(id, options)
			and (typeof(compat) ~= "table" or table.find(compat, id) ~= nil)
		then
			return id
		end
	end
	return nil
end

local SALE_RANK: { [string]: number } = { coins = 1, robux = 2, mastery = 3, none = 4 }

-- Builds the shelves from the `store.catalog` answer (nil: the store is not open here).
function ShopCosmeticsView.build(catalog: { [string]: any }?, options: Options?): View
	local view: View = {
		featured = {},
		skins = {},
		emotes = {},
		animations = {},
		tags = {},
		flair = {},
		monsters = {},
		rotation = {},
	}
	if typeof(catalog) ~= "table" or typeof(catalog.items) ~= "table" then
		return view
	end
	view.balance = if typeof(catalog.coins) == "number" then catalog.coins else nil
	local monsters: { [string]: any } = {}
	local monsterList: { { [string]: any } } = {}
	if typeof(catalog.monsters) == "table" then
		for _, monster in catalog.monsters do
			if typeof(monster) == "table" and typeof(monster.id) == "string" then
				monsters[monster.id] = monster
				table.insert(monsterList, monster)
			end
		end
	end
	local equippedBy: { [string]: any } = if typeof(catalog.equipped) == "table"
		then catalog.equipped
		else {}
	for _, item in catalog.items do
		if typeof(item) ~= "table" or typeof(item.id) ~= "string" then
			continue
		end
		local shelf: Shelf? = if typeof(item.kind) == "string"
			then SHELF_OF_KIND[item.kind]
			else nil
		-- Only FINAL art is real: a planned, authored or half-integrated item never appears.
		if not shelf or not CosmeticReadiness.isFinished(item :: any) then
			continue
		end
		local monsterId: any = item.monsterId
		-- The candle-10 MASTERED skin: shown while locked as a goal (monster owned or not).
		local masteredGoal = item.kind == "skin"
			and has(item.acquisition, "MASTERY")
			and item.candle == ShopCosmeticsView.MASTERED_CANDLE
			and typeof(monsterId) == "string"
			and item.owned ~= true
		local universal = false
		local identity = IDENTITY_KIND[item.kind] == true
		if identity then
			-- Account-wide: no monster stands for it, so none has to be owned or playable.
			universal = typeof(monsterId) ~= "string"
			monsterId = if typeof(monsterId) == "string" then monsterId else ""
		elseif typeof(monsterId) == "string" then
			if not gateOpen(monsterId, options) then
				continue
			end
			local def = MonsterCatalog.get(monsterId)
			local entryOf = monsters[monsterId]
			-- Owned (or playable in the DEV-gated place). A monster the catalog does not list is
			-- not shown.
			local playable = (entryOf ~= nil and entryOf.owned == true)
				or (def ~= nil and def.devOnly == true and entryOf ~= nil)
				or (masteredGoal and entryOf ~= nil)
			if not playable then
				continue
			end
		else
			-- A universal cosmetic stands on the first owned monster it is proven for.
			monsterId = stageMonsterFor(item, monsterList, options)
			if typeof(monsterId) ~= "string" then
				continue
			end
			universal = true
		end
		local def = MonsterCatalog.get(monsterId)
		local sale: "coins" | "robux" | "mastery" | "none" = "none"
		local acquire: Acquire = "NONE"
		if has(item.acquisition, "MASTERY") then
			-- Earned, never sold: no price, no ticket (a claimed one is owned and can be worn).
			sale, acquire = "mastery", "MASTERY"
		elseif typeof(item.coins) == "number" and has(item.acquisition, "COINS") then
			sale, acquire = "coins", "COINS"
		elseif has(item.acquisition, "ROBUX") then
			sale, acquire = "robux", "PREMIUM"
		elseif item.owned == true and (identity or has(item.acquisition, "PASS")) then
			-- a Ranked / Level / event title the player holds, or a Battle Pass reward they claimed:
			-- wearable, never sold
			acquire = "EARNED"
		end
		-- A Mastery reward (a candle 2-10 clip or the candle-10 MASTERED skin) is shelved only once it is the
		-- player's (claimed, so wearable): the shop never lists an earn-only item nobody holds, however finished
		-- its art (the Mastery shrine shows it where it is earned).
		-- The one exception: the candle-10 MASTERED skin is a visible, locked goal.
		if sale == "mastery" and item.owned ~= true and not masteredGoal then
			continue
		end
		-- A Battle Pass reward is never on a shop shelf until it is the player's (it is shown, with
		-- its tier, in the Pass Book): no shelf entry for something the shop cannot sell.
		if
			sale == "none"
			and not identity
			and has(item.acquisition, "PASS")
			and item.owned ~= true
		then
			continue
		end
		-- An identity item is shelved only when it is for sale or already the player's: the shop
		-- never lists an earned title nobody holds (it is shown where it is earned).
		if identity and sale ~= "coins" and sale ~= "robux" and item.owned ~= true then
			continue
		end
		local equippedMap = if identity then catalog.profileEquipped else equippedBy[monsterId]
		local entry: Entry = {
			id = item.id,
			shelf = shelf,
			kind = item.kind,
			identity = identity,
			scopeLabel = if typeof(item.scopeLabel) == "string" then item.scopeLabel else nil,
			previewRef = if typeof(item.previewRef) == "string" then item.previewRef else nil,
			monsterId = monsterId,
			monsterName = (def and def.displayName) or monsterId,
			name = if typeof(item.displayName) == "string" then item.displayName else item.id,
			art = item.art,
			sale = sale,
			acquire = acquire,
			universal = universal,
			coins = if sale == "coins" then item.coins else nil,
			robux = if sale == "robux" and typeof(item.robuxPrice) == "number"
				then item.robuxPrice
				else nil,
			productId = if sale == "robux"
					and item.owned ~= true
					and typeof(item.robuxProductId) == "number"
					and item.robuxProductId > 0
				then item.robuxProductId
				else 0,
			owned = item.owned == true,
			canBuy = item.canBuy == true,
			reason = if typeof(item.reason) == "string" then item.reason else nil,
			equipped = false,
			slot = "skin",
			masteredLocked = if masteredGoal and sale == "mastery" then true else nil,
			monsterOwned = not identity
				and monsters[monsterId] ~= nil
				and monsters[monsterId].owned == true,
		}
		entry.equipped = entry.owned and isEquipped(entry, equippedMap)
		entry.slot = ShopCosmeticsView.slotFor(
			entry,
			equippedMap,
			if options then options.emoteSlots else nil
		)
		table.insert(view[shelf :: Shelf], entry)
	end
	-- A stable order: the monster, then Coin items before Robux ones before Mastery, then the name.
	for _, list in { view.skins, view.emotes, view.animations, view.tags, view.flair } do
		table.sort(list, function(a: Entry, b: Entry)
			-- Locked MASTERED goals sit after everything the player can act on.
			if (a.masteredLocked == true) ~= (b.masteredLocked == true) then
				return b.masteredLocked == true
			end
			if a.monsterId ~= b.monsterId then
				return a.monsterId < b.monsterId
			end
			if a.sale ~= b.sale then
				return SALE_RANK[a.sale] < SALE_RANK[b.sale]
			end
			return a.name < b.name
		end)
	end
	-- FEATURED: real items the player does not own yet and that are for sale (Coins or Robux),
	-- the ones that can be bought right now first, then a premium item whose product is not
	-- created yet ("Coming soon"). Skins, then emotes, then animations within a group.
	local candidates: { { entry: Entry, group: number, order: number } } = {}
	for shelfIndex, list in { view.skins, view.emotes, view.animations, view.tags, view.flair } do
		for index, entry in list do
			if entry.owned or (entry.sale ~= "coins" and entry.sale ~= "robux") then
				continue
			end
			local group = if entry.sale == "coins" and entry.reason ~= "MONSTER_NOT_OWNED"
				then 1
				elseif ShopCosmeticsView.robuxForSale(entry) then 1
				else 2
			table.insert(
				candidates,
				{ entry = entry, group = group, order = shelfIndex * 1000 + index }
			)
		end
	end
	table.sort(candidates, function(a, b)
		if a.group ~= b.group then
			return a.group < b.group
		end
		return a.order < b.order
	end)
	for _, candidate in candidates do
		if #view.featured >= ShopCosmeticsView.FEATURED_MAX then
			break
		end
		table.insert(view.featured, candidate.entry)
	end
	-- The Coin monsters, straight from the server's answer (price, level gate, ownership, canBuy).
	local orderOf: { [string]: number } = {}
	for index, monster in monsterList do
		if
			monster.acquisition ~= "COINS"
			or typeof(monster.coins) ~= "number"
			or not gateOpen(monster.id, options)
		then
			continue
		end
		local def = MonsterCatalog.get(monster.id)
		local name = (def and def.displayName) or monster.id
		orderOf[monster.id] = if typeof(monster.order) == "number" then monster.order else index
		local owned = monster.owned == true
		table.insert(view.monsters, {
			id = monster.id,
			shelf = "monsters",
			kind = "monster",
			identity = false,
			minLevel = if typeof(monster.minLevel) == "number" then monster.minLevel else nil,
			monsterId = monster.id,
			monsterName = name,
			name = name,
			art = "FINAL",
			sale = "coins",
			acquire = "COINS",
			universal = false,
			coins = monster.coins,
			robux = nil,
			productId = 0,
			owned = owned,
			canBuy = monster.canBuy == true,
			reason = if typeof(monster.reason) == "string" then monster.reason else nil,
			equipped = owned and options ~= nil and options.worn == monster.id,
			slot = "monster",
		})
	end
	table.sort(view.monsters, function(a: Entry, b: Entry)
		if a.owned ~= b.owned then
			return not a.owned
		end
		return (orderOf[a.id] or 0) < (orderOf[b.id] or 0)
	end)
	-- The rotation list: catalog-ordered Coin monsters, then skins, then emotes that are for sale.
	for _, entry in view.monsters do
		table.insert(view.rotation, entry)
	end
	table.sort(view.rotation, function(a: Entry, b: Entry)
		return (orderOf[a.id] or 0) < (orderOf[b.id] or 0)
	end)
	for _, list in { view.skins, view.emotes, view.tags, view.flair } do
		for _, entry in list do
			if entry.sale == "coins" or entry.sale == "robux" then
				table.insert(view.rotation, entry)
			end
		end
	end
	return view
end

-- Whether a rotation entry can be bought here right now: a Coin monster at or above its level
-- gate, a Coin cosmetic of a monster the player owns, or a Premium cosmetic with a live product.
-- (The server still decides every purchase; this only keeps the shelf honest.)
function ShopCosmeticsView.rotationBuyable(entry: Entry): boolean
	if entry.kind == "monster" then
		return entry.reason ~= "LEVEL_LOCKED"
	end
	if entry.sale == "coins" then
		return entry.reason ~= "MONSTER_NOT_OWNED"
	end
	return ShopCosmeticsView.robuxForSale(entry)
end

-- Whether any Coin monster on the shelf is not owned yet (the MONSTERS shelf is open for sale).
function ShopCosmeticsView.monstersForSale(view: View): boolean
	for _, entry in view.monsters do
		if not entry.owned then
			return true
		end
	end
	return false
end

function ShopCosmeticsView.entries(view: View, shelf: Shelf): { Entry }
	return view[shelf]
end

function ShopCosmeticsView.shelfOf(categoryId: string): Shelf?
	if
		categoryId == "featured"
		or categoryId == "skins"
		or categoryId == "emotes"
		or categoryId == "animations"
		or categoryId == "monsters"
		or categoryId == "tags"
		or categoryId == "flair"
	then
		return categoryId :: Shelf
	end
	return nil
end

function ShopCosmeticsView.find(view: View, id: string): Entry?
	for _, list in
		{ view.skins, view.emotes, view.animations, view.tags, view.flair, view.monsters }
	do
		for _, entry in list do
			if entry.id == id then
				return entry
			end
		end
	end
	return nil
end

-- The chosen entry of a shelf: `itemId` when it is on that shelf, else the first one.
function ShopCosmeticsView.selected(view: View, shelf: Shelf, itemId: string?): Entry?
	local list = view[shelf]
	for _, entry in list do
		if entry.id == itemId then
			return entry
		end
	end
	return list[1]
end

-- Where a focus id (a monster id like "patchwork", or a LaunchCatalog item id) lives: the shelf
-- the shop opens on and the entry previewed. nil: not on any shelf (a starter monster, an item with
-- no real art, an item of a monster the player does not own).
function ShopCosmeticsView.locate(view: View, focusId: any): (Shelf?, Entry?)
	if typeof(focusId) ~= "string" then
		return nil, nil
	end
	for _, entry in view.monsters do
		if entry.id == focusId then
			return "monsters", entry
		end
	end
	for _, shelf in { "skins", "emotes", "animations", "tags", "flair" } do
		for _, entry in view[shelf :: Shelf] do
			if entry.id == focusId then
				return shelf :: Shelf, entry
			end
		end
	end
	return nil, nil
end

-- The paper slip: the name and one calm line. Never a price (ONE price per view, on the ticket).
-- `previewReady`: the stage can show this item's own art (the skin template or the emote clip exists
-- in this place); when it cannot, the slip carries the tag "Preview soon". `stamp` names how the
-- item is acquired (COINS / PREMIUM / MASTERY).
export type Slip = {
	kicker: string,
	name: string,
	line: string,
	tag: string?,
	stamp: string?,
}

-- A monster's ability in one plain line: "<Attack>: <its first sentence>". nil without an attack.
function ShopCosmeticsView.abilitySummary(monsterId: string): string?
	local def = MonsterCatalog.get(monsterId)
	local attack = if def and def.starterAttack then AttackCatalog.get(def.starterAttack) else nil
	if not attack then
		return nil
	end
	local sentence = string.match(attack.description, "^[^%.]*%.") or attack.description
	return attack.displayName .. ": " .. sentence
end

-- The `loadout.save` payload for EQUIP NOW on an owned monster: the monster, with the attack and
-- skin the player last picked for it (the Hub view's locker, `loadout.PerMonster`), else its
-- starter attack and default skin (the same defaults the unlock reveal's EQUIP uses). The server
-- validates ownership, the attack and the skin; this only names them.
function ShopCosmeticsView.loadoutRequest(
	monsterId: string,
	locker: any
): { monster: string, attack: string, skin: string }
	local def = MonsterCatalog.get(monsterId)
	local loadout = if typeof(locker) == "table" then locker.loadout else nil
	local per = if typeof(loadout) == "table" and typeof(loadout.PerMonster) == "table"
		then loadout.PerMonster[monsterId]
		else nil
	local attack = if typeof(per) == "table" and typeof(per.Attack) == "string"
		then per.Attack
		else (def and def.starterAttack) or ""
	local skin = if typeof(per) == "table" and typeof(per.Skin) == "string"
		then per.Skin
		else (def and def.defaultSkin) or ""
	return { monster = monsterId, attack = attack, skin = skin }
end

function ShopCosmeticsView.statusLine(entry: Entry): string?
	if entry.kind == "monster" then
		if entry.owned then
			return nil -- the ticket says OWNED / EQUIP NOW; the slip keeps the ability
		elseif entry.reason == "LEVEL_LOCKED" then
			return string.format("Opens at Level %d, after graduation.", entry.minLevel or 5)
		elseif entry.reason == "INSUFFICIENT_COINS" then
			return "Not enough Coins yet."
		end
		return nil
	end
	if entry.owned then
		return nil
	elseif entry.masteredLocked == true then
		local line = ShopCosmeticsView.MASTERED_LOCKED_LINE
		if entry.monsterOwned ~= true then
			line ..= "\nUnlock the " .. entry.monsterName .. " first."
		end
		return line
	elseif entry.sale == "mastery" then
		return ShopCosmeticsView.MASTERY_LINE
	elseif ShopCosmeticsView.robuxForSale(entry) then
		return ShopCosmeticsView.PREMIUM_LINE
	elseif entry.sale == "robux" then
		-- A premium item with no Developer Product in this universe: never a live BUY.
		return ShopCosmeticsView.COMING_SOON_LINE
	elseif entry.sale == "none" then
		return ShopCosmeticsView.NOT_FOR_SALE
	elseif entry.reason == "MONSTER_NOT_OWNED" then
		return "Unlock the " .. entry.monsterName .. " first."
	elseif entry.reason == "INSUFFICIENT_COINS" then
		return "Not enough Coins yet."
	end
	return nil
end

function ShopCosmeticsView.slip(entry: Entry, previewReady: boolean): Slip
	if entry.kind == "monster" then
		-- The monster's role in the kicker, its ability and the sidegrade promise in the line.
		local def = MonsterCatalog.get(entry.id)
		local role = if def
				and typeof(def.role) == "string"
				and #def.role > 0
			then " · " .. string.upper(def.role)
			else ""
		local ability = ShopCosmeticsView.abilitySummary(entry.id)
		return {
			kicker = KICKER_OF.monster .. role,
			name = entry.name,
			line = ShopCosmeticsView.statusLine(entry)
				or (if ability then ability .. " " else "")
					.. ShopCosmeticsView.MONSTER_SIDEGRADE,
			tag = nil, -- the stage always has a monster's default look
		}
	end
	local who = if entry.universal then "UNIVERSAL" else string.upper(entry.monsterName)
	-- A theme-set piece names its set (LaunchCatalog.scopeLabel); the plain scopes read the same
	-- as the monster or UNIVERSAL above, so the kicker stays short.
	if entry.scopeLabel and string.find(entry.scopeLabel, " SET", 1, true) then
		who = entry.scopeLabel
	end
	return {
		kicker = (KICKER_OF[entry.kind] or "COSMETIC") .. " · " .. who,
		name = entry.name,
		line = ShopCosmeticsView.statusLine(entry) or LINE_OF[entry.kind] or "",
		tag = if previewReady then nil else ShopCosmeticsView.PREVIEW_SOON,
		stamp = if entry.acquire == "NONE" then nil else entry.acquire,
	}
end

-- The `store.equip` payload for EQUIP NOW on `entry`. An identity item fills a profile slot (the
-- kind's own name) and names no monster; every other item names the monster it is worn on.
function ShopCosmeticsView.equipRequest(
	entry: Entry
): { slot: string, itemId: string, monsterId: string? }
	return {
		slot = entry.slot,
		itemId = entry.id,
		monsterId = if entry.identity then nil else entry.monsterId,
	}
end

-- The flow of one cosmetic action ----------------------------------------------------------------

export type Flow = { phase: "idle" | "working" | "failed", itemId: string?, message: string }

function ShopCosmeticsView.idle(): Flow
	return { phase = "idle", message = "" }
end

function ShopCosmeticsView.working(itemId: string): Flow
	return { phase = "working", itemId = itemId, message = "" }
end

local ERRORS: { [string]: string } = {
	INSUFFICIENT_COINS = "Not enough Coins yet.",
	NOT_FOR_SALE = "That one is not on the counter yet.",
	ALREADY_OWNED = "You already have that one.",
	MONSTER_NOT_OWNED = "Unlock that monster first.",
	COSMETIC_NOT_OWNED = "You don't have that one yet.",
	FEATURE_DISABLED = "The counter is shut for now.",
	SERVICE_UNAVAILABLE = "Couldn't reach the shop. Nothing changed. Try again in a moment.",
	REQUEST_INVALID = "That didn't work. Nothing changed. Try again.",
}

-- A calm paper line for a refusal's code (the shared error copy for everything else).
function ShopCosmeticsView.errorText(code: string?): string
	return (code and ERRORS[code]) or SliceViews.errorText(code)
end

function ShopCosmeticsView.failed(itemId: string, code: string?): Flow
	return { phase = "failed", itemId = itemId, message = ShopCosmeticsView.errorText(code) }
end

-- The request id of a buy: a retry of the same item after a save that could not be confirmed
-- (SERVICE_UNAVAILABLE) reuses the earlier id so the server replays instead of charging twice;
-- anything else is a fresh purchase with a fresh id.
export type Pending = { itemId: string, requestId: string }

function ShopCosmeticsView.requestFor(pending: Pending?, itemId: string, fresh: string): string
	if pending and pending.itemId == itemId then
		return pending.requestId
	end
	return fresh
end

function ShopCosmeticsView.keepPending(code: string?): boolean
	return code == "SERVICE_UNAVAILABLE"
end

-- The ticket ---------------------------------------------------------------------------------------

export type TicketState = "buy" | "short" | "busy" | "equip" | "equipped" | "locked"

export type Ticket = {
	state: TicketState,
	-- "buy" asks for the paper confirm card, then spends Coins (store.buyCosmetic); "robuxBuy"
	-- opens Roblox's purchase prompt for the premium item's product (Screens/Hub/ShopPurchase);
	-- "equip" equips the item (store.equip); "buyMonster" asks for the confirm card, then
	-- `store.buyMonster`; "equipMonster" saves the monster as the lead of the loadout (EQUIP NOW);
	-- "viewMastery" opens that monster's Mastery track (a locked MASTERED goal: nothing is bought).
	action: "buy" | "robuxBuy" | "equip" | "buyMonster" | "equipMonster" | "viewMastery" | nil,
	currency: "coins" | "robux",
	priceText: string?, -- the number alone ("200"); nil on an owned item (the OWNED stamp)
	label: string, -- BUY / EQUIP NOW / EQUIPPED / WAITING
	enabled: boolean,
	owned: boolean, -- the OWNED stamp shows on the stub
}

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

-- A Coin monster's ticket: OWNED with EQUIP NOW (the loadout's lead, then EQUIPPED); BUY at its
-- Coin price (the paper confirm card comes first); the price with a LEVEL 5 word below the level
-- gate; a dimmed BUY when the Coins are short.
function ShopCosmeticsView.monsterTicket(entry: Entry, busy: boolean): Ticket
	if entry.owned then
		if entry.equipped then
			return {
				state = "equipped",
				action = nil,
				currency = "coins",
				label = ShopCosmeticsView.EQUIPPED,
				enabled = false,
				owned = true,
			}
		end
		return {
			state = if busy then "busy" else "equip",
			action = "equipMonster",
			currency = "coins",
			label = if busy then ShopCosmeticsView.WAITING else ShopCosmeticsView.EQUIP,
			enabled = not busy,
			owned = true,
		}
	end
	local price = group(entry.coins or 0)
	if entry.reason == "LEVEL_LOCKED" then
		return {
			state = "locked",
			action = nil,
			currency = "coins",
			priceText = price,
			label = ShopCosmeticsView.levelWord(entry.minLevel or 5),
			enabled = false,
			owned = false,
		}
	end
	if entry.canBuy then
		return {
			state = if busy then "busy" else "buy",
			action = "buyMonster",
			currency = "coins",
			priceText = price,
			label = if busy then ShopCosmeticsView.WAITING else ShopCosmeticsView.BUY,
			enabled = not busy,
			owned = false,
		}
	end
	return {
		state = "short",
		action = nil,
		currency = "coins",
		priceText = price,
		label = ShopCosmeticsView.BUY,
		enabled = false,
		owned = false,
	}
end

export type MonsterConfirm = {
	title: string,
	priceText: string,
	lines: { string },
	open: string,
	back: string,
}

-- The paper confirm card for buying `entry` (a Coin monster): the price restated, plain words.
function ShopCosmeticsView.monsterConfirm(entry: Entry): MonsterConfirm
	return {
		title = "Buy the " .. entry.name .. "?",
		priceText = group(entry.coins or 0),
		lines = {
			"It joins your roster for good.",
			"Every monster is a sidegrade: different, never stronger.",
		},
		open = ShopCosmeticsView.BUY,
		back = "NOT YET",
	}
end

-- The paper confirm card for buying a Coin cosmetic: the one confirm step before the receipt.
function ShopCosmeticsView.itemConfirm(entry: Entry): MonsterConfirm
	local fits = if entry.universal then "every monster it fits" else entry.monsterName
	return {
		title = "Buy " .. entry.name .. "?",
		priceText = group(entry.coins or 0),
		lines = {
			"It is yours for good, for " .. fits .. ".",
			"Looks only: it never changes a match.",
		},
		open = ShopCosmeticsView.BUY,
		back = "NOT YET",
	}
end

-- The confirm card for whichever Coin purchase `entry` is.
function ShopCosmeticsView.confirm(entry: Entry): MonsterConfirm
	if entry.kind == "monster" then
		return ShopCosmeticsView.monsterConfirm(entry)
	end
	return ShopCosmeticsView.itemConfirm(entry)
end

-- Whether a premium (Robux) item can be bought here: a product exists for it in this universe.
function ShopCosmeticsView.robuxForSale(entry: Entry): boolean
	return entry.sale == "robux" and entry.productId > 0 and entry.robux ~= nil and not entry.owned
end

-- The purchase ticket for `entry`, or nil when nothing can be bought or equipped (a Robux item with
-- no product, a monster the player has not unlocked): the slip's line says why.
function ShopCosmeticsView.ticket(entry: Entry, flow: Flow): Ticket?
	local busy = flow.phase == "working"
	if entry.kind == "monster" then
		return ShopCosmeticsView.monsterTicket(entry, busy)
	end
	if entry.masteredLocked == true and not entry.owned then
		-- A locked goal: no price, no buy, no equip (the slip names the candle). Its one action is the
		-- way to earn it: that monster's Mastery track.
		return {
			state = "locked",
			action = "viewMastery",
			currency = "coins",
			priceText = nil,
			label = "MASTERY", -- fits the round seal (VIEW MASTERY ran over it)
			enabled = entry.monsterId ~= "",
			owned = false,
		}
	end
	if entry.owned then
		if entry.equipped then
			return {
				state = "equipped",
				action = nil,
				currency = "coins",
				label = ShopCosmeticsView.EQUIPPED,
				enabled = false,
				owned = true,
			}
		end
		return {
			state = if busy then "busy" else "equip",
			action = "equip",
			currency = "coins",
			label = if busy then ShopCosmeticsView.WAITING else ShopCosmeticsView.EQUIP,
			enabled = not busy,
			owned = true,
		}
	end
	if ShopCosmeticsView.robuxForSale(entry) then
		-- Roblox's prompt takes the Robux; the item arrives only with the server's saved receipt.
		return {
			state = if busy then "busy" else "buy",
			action = "robuxBuy",
			currency = "robux",
			priceText = group(entry.robux :: number),
			label = if busy then ShopCosmeticsView.WAITING else ShopCosmeticsView.BUY,
			enabled = not busy,
			owned = false,
		}
	end
	if entry.sale ~= "coins" or entry.coins == nil or entry.reason == "MONSTER_NOT_OWNED" then
		return nil
	end
	local price = group(entry.coins)
	if entry.canBuy then
		return {
			state = if busy then "busy" else "buy",
			action = "buy",
			currency = "coins",
			priceText = price,
			label = if busy then ShopCosmeticsView.WAITING else ShopCosmeticsView.BUY,
			enabled = not busy,
			owned = false,
		}
	end
	return {
		state = "short",
		action = nil,
		currency = "coins",
		priceText = price,
		label = ShopCosmeticsView.BUY,
		enabled = false,
		owned = false,
	}
end

-- How many prices the entry's view shows: the ticket's one, or none.
function ShopCosmeticsView.priceCount(entry: Entry, flow: Flow): number
	local ticket = ShopCosmeticsView.ticket(entry, flow)
	return if ticket and ticket.priceText then 1 else 0
end

return table.freeze(ShopCosmeticsView)
