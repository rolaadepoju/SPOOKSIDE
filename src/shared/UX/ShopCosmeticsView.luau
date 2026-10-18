--!strict
-- The Curiosity Shop v2, slices D (SKINS) and E (ANIMATIONS / EMOTES): the pure answers behind the
-- wardrobe shelves (docs/design/SHOP_PRESENTATION_V2.md incl. the "Lead review"). Nothing here
-- touches the engine; Screens/Hub/ShopV2 draws it and Presentation/Shop/ShopScenePresenter plays the
-- hero. The server stays authoritative: this reads `store.catalog`'s answer and never decides
-- ownership, price or affordability itself.
--
--   Shelves   a shelf lists the Coin or Robux cosmetics of ONE kind (skins; emotes) for a monster the
--             player owns (or the DEV-gated Vampire while its gate is open). Items whose art is
--             still PLANNED, Mastery rewards (earned, never sold) and items of a gated monster whose
--             gate is closed never appear.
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
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SliceViews = require(script.Parent.SliceViews)

local ShopCosmeticsView = {}

-- "monsters": the Coin monsters (LaunchCatalog acquisition COINS: 600 Coins each from Level 5,
-- docs/architecture/LAUNCH_STORE.md). Each stands on the stage in its default look; BUY goes through
-- the paper confirm card to `store.buyMonster`, and the unlock reveal plays on the saved answer. An
-- owned monster is OWNED with a LOCKER ticket (equipping a monster is a loadout choice, made in the
-- Locker). Below Level 5 the price shows with a LEVEL 5 ticket that cannot be pressed.
export type Shelf = "skins" | "emotes" | "monsters"

ShopCosmeticsView.SHELVES = table.freeze({ "skins", "emotes", "monsters" })
ShopCosmeticsView.EMOTE_SLOTS = table.freeze({ "emote1", "emote2", "emote3", "emote4" })

ShopCosmeticsView.BUY = "BUY"
ShopCosmeticsView.EQUIP = "EQUIP"
ShopCosmeticsView.EQUIPPED = "EQUIPPED"
ShopCosmeticsView.WAITING = "WAITING"
ShopCosmeticsView.OWNED = "OWNED"
ShopCosmeticsView.PREVIEW_SOON = "Preview soon"
ShopCosmeticsView.NOT_FOR_SALE = "Not on the counter yet. It comes to the shop later."
ShopCosmeticsView.PREMIUM_LINE = "A premium look. Looks only: it never changes a match."

ShopCosmeticsView.LOCKER = "LOCKER"
ShopCosmeticsView.MONSTER_OWNED_LINE = "Yours. Pick it in the Locker."
ShopCosmeticsView.MONSTER_SIDEGRADE = "Different, never stronger."

local KICKER_OF: { [string]: string } = { skins = "SKIN", emotes = "EMOTE", monsters = "MONSTER" }
local LINE_OF: { [string]: string } = {
	skins = "A new coat for your monster.",
	emotes = "A flourish for the Hub.",
	monsters = "A new monster for your roster.",
}

-- The level-lock ticket word for a monster that opens at `level`.
function ShopCosmeticsView.levelWord(level: number): string
	return "LEVEL " .. tostring(level)
end

export type Options = {
	vampire: boolean?, -- the dev gate (Flags/DevTestGate.vampireTest) is open in this place
}

export type Entry = {
	id: string,
	shelf: Shelf,
	kind: string, -- "skin" | "emote" | "monster"
	minLevel: number?, -- a Coin monster: the account level it can first be bought at
	monsterId: string,
	monsterName: string,
	name: string,
	art: string,
	-- How it is acquired here: a Coin price, a Robux concept with no product yet, or neither.
	sale: "coins" | "robux" | "none",
	coins: number?, -- the Coin price (sale == "coins")
	robux: number?, -- the Robux price (sale == "robux")
	productId: number, -- the premium item's Developer Product here (0 = not for sale)
	owned: boolean,
	canBuy: boolean, -- the server's own answer
	reason: string?, -- OWNED | MONSTER_NOT_OWNED | INSUFFICIENT_COINS | nil
	equipped: boolean,
	slot: string, -- where EQUIP puts it
}

export type View = {
	balance: number?,
	skins: { Entry },
	emotes: { Entry },
	monsters: { Entry }, -- the Coin monsters: not owned first (catalog order), then owned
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
function ShopCosmeticsView.slotFor(entry: Entry, equipped: { [string]: any }?): string
	if entry.kind ~= "emote" then
		return "skin"
	end
	local map: { [string]: any } = equipped or {}
	for _, slot in ShopCosmeticsView.EMOTE_SLOTS do
		if map[slot] == entry.id then
			return slot -- already equipped there
		end
	end
	for _, slot in ShopCosmeticsView.EMOTE_SLOTS do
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
	return map.skin == entry.id
end

-- Builds both shelves from the `store.catalog` answer (nil: the store is not open here).
function ShopCosmeticsView.build(catalog: { [string]: any }?, options: Options?): View
	local view: View = { skins = {}, emotes = {}, monsters = {} }
	if typeof(catalog) ~= "table" or typeof(catalog.items) ~= "table" then
		return view
	end
	view.balance = if typeof(catalog.coins) == "number" then catalog.coins else nil
	local monsters: { [string]: any } = {}
	if typeof(catalog.monsters) == "table" then
		for _, monster in catalog.monsters do
			if typeof(monster) == "table" and typeof(monster.id) == "string" then
				monsters[monster.id] = monster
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
		local shelf: Shelf? = nil
		if item.kind == "skin" then
			shelf = "skins"
		elseif item.kind == "emote" then
			shelf = "emotes"
		end
		local monsterId = item.monsterId
		if
			not shelf
			or typeof(monsterId) ~= "string" -- a universal cosmetic has no monster to stand on the stage
			or item.art == "PLANNED"
			or has(item.acquisition, "MASTERY") -- earned, never sold
			or not gateOpen(monsterId, options)
		then
			continue
		end
		local def = MonsterCatalog.get(monsterId)
		local entryOf = monsters[monsterId]
		-- Owned (or playable in the DEV-gated place). A monster the catalog does not list is not shown.
		local playable = (entryOf ~= nil and entryOf.owned == true)
			or (def ~= nil and def.devOnly == true and entryOf ~= nil)
		if not playable then
			continue
		end
		local sale: "coins" | "robux" | "none" = "none"
		if typeof(item.coins) == "number" and has(item.acquisition, "COINS") then
			sale = "coins"
		elseif has(item.acquisition, "ROBUX") then
			sale = "robux"
		end
		local equippedMap = equippedBy[monsterId]
		local entry: Entry = {
			id = item.id,
			shelf = shelf,
			kind = item.kind,
			monsterId = monsterId,
			monsterName = (def and def.displayName) or monsterId,
			name = if typeof(item.displayName) == "string" then item.displayName else item.id,
			art = item.art,
			sale = sale,
			coins = if sale == "coins" then item.coins else nil,
			robux = if sale == "robux" and typeof(item.robuxPrice) == "number"
				then item.robuxPrice
				else nil,
			productId = if sale == "robux"
					and typeof(item.robuxProductId) == "number"
					and item.robuxProductId > 0
				then item.robuxProductId
				else 0,
			owned = item.owned == true,
			canBuy = item.canBuy == true,
			reason = if typeof(item.reason) == "string" then item.reason else nil,
			equipped = false,
			slot = "skin",
		}
		entry.equipped = entry.owned and isEquipped(entry, equippedMap)
		entry.slot = ShopCosmeticsView.slotFor(entry, equippedMap)
		table.insert(view[shelf], entry)
	end
	-- A stable order: the monster, then Coin items before Robux ones, then the name.
	for _, list in { view.skins, view.emotes } do
		table.sort(list, function(a: Entry, b: Entry)
			if a.monsterId ~= b.monsterId then
				return a.monsterId < b.monsterId
			end
			if a.sale ~= b.sale then
				return a.sale == "coins"
			end
			return a.name < b.name
		end)
	end
	-- The Coin monsters, straight from the server's answer (price, level gate, ownership, canBuy).
	local orderOf: { [string]: number } = {}
	if typeof(catalog.monsters) == "table" then
		for index, monster in catalog.monsters do
			if
				typeof(monster) ~= "table"
				or typeof(monster.id) ~= "string"
				or monster.acquisition ~= "COINS"
				or typeof(monster.coins) ~= "number"
				or not gateOpen(monster.id, options)
			then
				continue
			end
			local def = MonsterCatalog.get(monster.id)
			local name = (def and def.displayName) or monster.id
			orderOf[monster.id] = if typeof(monster.order) == "number" then monster.order else index
			table.insert(view.monsters, {
				id = monster.id,
				shelf = "monsters",
				kind = "monster",
				minLevel = if typeof(monster.minLevel) == "number" then monster.minLevel else nil,
				monsterId = monster.id,
				monsterName = name,
				name = name,
				art = "FINAL",
				sale = "coins",
				coins = monster.coins,
				robux = nil,
				productId = 0,
				owned = monster.owned == true,
				canBuy = monster.canBuy == true,
				reason = if typeof(monster.reason) == "string" then monster.reason else nil,
				equipped = false,
				slot = "monster",
			})
		end
	end
	table.sort(view.monsters, function(a: Entry, b: Entry)
		if a.owned ~= b.owned then
			return not a.owned
		end
		return (orderOf[a.id] or 0) < (orderOf[b.id] or 0)
	end)
	return view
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
	if categoryId == "skins" then
		return "skins"
	elseif categoryId == "emotes" then
		return "emotes"
	elseif categoryId == "monsters" then
		return "monsters"
	end
	return nil
end

function ShopCosmeticsView.find(view: View, id: string): Entry?
	for _, list in { view.skins, view.emotes, view.monsters } do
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

-- The paper slip: the name and one calm line. Never a price (ONE price per view, on the ticket).
-- `previewReady`: the stage can show this item's own art (the skin template or the emote clip exists
-- in this place); when it cannot, the slip carries the tag "Preview soon".
export type Slip = {
	kicker: string,
	name: string,
	line: string,
	tag: string?,
}

function ShopCosmeticsView.statusLine(entry: Entry): string?
	if entry.kind == "monster" then
		if entry.owned then
			return ShopCosmeticsView.MONSTER_OWNED_LINE
		elseif entry.reason == "LEVEL_LOCKED" then
			return string.format("Opens at Level %d, after graduation.", entry.minLevel or 5)
		elseif entry.reason == "INSUFFICIENT_COINS" then
			return "Not enough Coins yet."
		end
		return nil
	end
	if entry.owned then
		return nil
	elseif ShopCosmeticsView.robuxForSale(entry) then
		return ShopCosmeticsView.PREMIUM_LINE
	elseif entry.sale == "robux" or entry.sale == "none" then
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
		-- The monster's own role from the catalog, and the sidegrade promise.
		local def = MonsterCatalog.get(entry.id)
		local role = if def
				and typeof(def.role) == "string"
				and #def.role > 0
			then def.role .. ". "
			else ""
		return {
			kicker = KICKER_OF.monsters,
			name = entry.name,
			line = ShopCosmeticsView.statusLine(entry)
				or (role .. ShopCosmeticsView.MONSTER_SIDEGRADE),
			tag = nil, -- the stage always has a monster's default look
		}
	end
	return {
		kicker = KICKER_OF[entry.shelf] .. " · " .. string.upper(entry.monsterName),
		name = entry.name,
		line = ShopCosmeticsView.statusLine(entry) or LINE_OF[entry.shelf],
		tag = if previewReady then nil else ShopCosmeticsView.PREVIEW_SOON,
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

export type TicketState = "buy" | "short" | "busy" | "equip" | "equipped" | "locked" | "locker"

export type Ticket = {
	state: TicketState,
	-- "buy" spends Coins (store.buyCosmetic); "robuxBuy" opens Roblox's purchase prompt for the
	-- premium item's product (Screens/Hub/ShopPurchase); "equip" equips.
	-- "buyMonster" opens the paper confirm card, then `store.buyMonster`; "locker" returns to the
	-- Locker (an owned monster is picked there).
	action: "buy" | "robuxBuy" | "equip" | "buyMonster" | "locker" | nil,
	currency: "coins" | "robux",
	priceText: string?, -- the number alone ("200"); nil on an owned item (the OWNED stamp)
	label: string, -- BUY / EQUIP / EQUIPPED / WAITING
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

-- A Coin monster's ticket: OWNED with LOCKER (back to the Locker, where a monster is picked);
-- BUY at its Coin price (the paper confirm card comes first); the price with a LEVEL 5 word below
-- the level gate; a dimmed BUY when the Coins are short.
function ShopCosmeticsView.monsterTicket(entry: Entry, busy: boolean): Ticket
	if entry.owned then
		return {
			state = "locker",
			action = "locker",
			currency = "coins",
			label = ShopCosmeticsView.LOCKER,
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
