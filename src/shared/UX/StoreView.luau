--!strict
-- LEGACY prototype model of the Curiosity Shop. The live shelves are UX/ShopSceneView.RAIL (FEATURED,
-- MONSTERS, SKINS, EMOTES, ANIMATIONS / POSES, CRATES, COINS, BUNDLES, hidden when empty); this
-- module stays as the `store.preview` gate (Books) and the internal table tester's view.
-- The Curiosity Shop PROTOTYPE (docs/architecture/STORE_PROTOTYPE.md): a crooked monster shop of
-- display shelves, hanging tags, a paper catalog and a dressing mirror. Pure and read-only: the
-- view comes from the server's Hub view (query.hub `store`, `locker`), sells nothing and asks the
-- server for nothing.
--
--   Gate       `store.preview` (the server's `storePreview` flag, OFF by default). Without it the
--              shop is closed and has no entry point.
--   Shelves    only the categories real content supports. Today that is MONSTER LOOKS (the
--              SkinCatalog skins); EMOTES, RESULT POSES and PROFILE/TITLES appear only when the
--              CosmeticCatalog holds live cosmetics of their kind; FEATURED and BUNDLES have no
--              schema yet and never show.
--   States     OWNED, EQUIPPED, LOCKED (the monster is not unlocked yet), UNAVAILABLE (switched
--              off or retired). PREVIEW is the mirror's state, never a saved one. FUTURE PRODUCT
--              SLOT is internal (StoreView.futureSlots): it is never drawn for players.
--   Price      a DEV ONLY placeholder, never a Robux amount. The purchase action is always
--              disabled: "Not available in this test".

local Shared = script.Parent.Parent
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SkinCatalog = require(Shared.Catalog.SkinCatalog)
local RosterView = require(script.Parent.RosterView)
local UiLayout = require(script.Parent.UiLayout)

local StoreView = {}

export type CategoryId =
	"featured"
	| "monsterLooks"
	| "emotes"
	| "resultPoses"
	| "titles"
	| "bundles"

export type OwnState = "owned" | "equipped" | "locked" | "unavailable" | "futureSlot"

export type Price = {
	devOnly: boolean, -- always true in the prototype
	text: string, -- never a Robux amount
}

export type Purchase = { enabled: boolean, label: string }

export type Item = {
	id: string, -- the catalog id (SkinCatalog or CosmeticCatalog), never renamed
	kind: "skin" | "cosmetic",
	category: CategoryId,
	monster: string?, -- skins: the monster that wears it
	monsterName: string?,
	displayName: string,
	tag: string, -- the hanging tag's number ("No. 01")
	state: OwnState,
	stateLabel: string, -- the tag's stamp word
	note: string, -- one plain line under the name
	price: Price,
	purchase: Purchase,
}

export type Category = { id: CategoryId, label: string, items: { Item } }

export type View = {
	open: boolean,
	categories: { Category },
	note: string?, -- when the shop is open but has nothing to show
}

-- The shelf order and the shop's words for each category.
StoreView.CATEGORIES = table.freeze({
	{ id = "featured", label = "Featured" },
	{ id = "monsterLooks", label = "Monster Looks" },
	{ id = "emotes", label = "Emotes" },
	{ id = "resultPoses", label = "Result Poses" },
	{ id = "titles", label = "Profile & Titles" },
	{ id = "bundles", label = "Bundles" },
} :: { { id: CategoryId, label: string } })

-- Cosmetic categories each shelf shows (FEATURED and BUNDLES have no schema: no entry).
local COSMETIC_SHELVES: { [string]: { [string]: boolean } } = {
	emotes = { Emote = true },
	resultPoses = { VictoryPose = true, PodiumEffect = true },
	titles = { Title = true, Banner = true, ProfileBadge = true },
}

StoreView.PRICE_PLACEHOLDER = "DEV ONLY · no price"
StoreView.NOT_AVAILABLE = "Not available in this test"
StoreView.CLOSED_NOTE = "The Curiosity Shop is shut."
StoreView.EMPTY_NOTE = "The shelves are bare for now."

StoreView.STATE_LABELS = table.freeze({
	owned = "Owned",
	equipped = "Equipped",
	locked = "Locked",
	unavailable = "Unavailable",
	futureSlot = "Empty hook",
} :: { [OwnState]: string })

local function placeholderPrice(): Price
	return { devOnly = true, text = StoreView.PRICE_PLACEHOLDER }
end

local function noPurchase(): Purchase
	return { enabled = false, label = StoreView.NOT_AVAILABLE }
end

local function asTable(value: any): { [any]: any }?
	return if typeof(value) == "table" then value else nil
end

-- A table to iterate (empty for anything else).
local function entries(value: any): { [any]: any }
	return if typeof(value) == "table" then value else {}
end

-- The skin `monsterId` wears now: its per-monster pick, the saved loadout's when that is this
-- monster, else its default skin.
function StoreView.wornSkin(locker: any, monsterId: string): string?
	local loadout = asTable(asTable(locker) and locker.loadout)
	if loadout then
		local per = asTable(asTable(loadout.PerMonster) and loadout.PerMonster[monsterId])
		if per and typeof(per.Skin) == "string" then
			return per.Skin
		end
		if loadout.Monster == monsterId and typeof(loadout.Skin) == "string" then
			return loadout.Skin
		end
	end
	local def = MonsterCatalog.get(monsterId)
	return def and def.defaultSkin
end

local function ownedSkins(locker: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, id in entries(asTable(locker) and locker.skins) do
		if typeof(id) == "string" then
			out[id] = true
		end
	end
	return out
end

local function tagNumber(index: number): string
	return string.format("No. %02d", index)
end

local function skinItems(locker: any, disabled: { [string]: boolean }): { Item }
	local roster = asTable(locker) and locker.roster
	local monstersOwned = RosterView.owned(roster) -- nil: every monster counts as owned
	local lines = RosterView.lines(roster)
	local skins = ownedSkins(locker)
	local items: { Item } = {}
	for _, monster in MonsterCatalog.playable() do
		for _, skin in SkinCatalog.forMonster(monster.id) do
			local state: OwnState
			local note: string
			local flagOff = skin.featureFlag ~= nil and disabled[skin.featureFlag] == true
			if skin.status ~= "live" or flagOff then
				state, note = "unavailable", "Off the shelf for now"
			elseif monstersOwned and not monstersOwned[monster.id] then
				state = "locked"
				note = lines[monster.id] or RosterView.LOCKED
			elseif not (skin.starter or skins[skin.id]) then
				-- A look nobody can own yet: no way to get it in this build.
				state, note = "unavailable", "Not in this build"
			elseif StoreView.wornSkin(locker, monster.id) == skin.id then
				state, note = "equipped", "Your " .. monster.displayName .. " wears this look"
			else
				state, note = "owned", "Yours. Wear it from the Locker"
			end
			table.insert(items, {
				id = skin.id,
				kind = "skin",
				category = "monsterLooks",
				monster = monster.id,
				monsterName = monster.displayName,
				displayName = skin.displayName,
				tag = tagNumber(#items + 1),
				state = state,
				stateLabel = StoreView.STATE_LABELS[state],
				note = note,
				price = placeholderPrice(),
				purchase = noPurchase(),
			})
		end
	end
	return items
end

local function equippedCosmetics(locker: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local loadout = asTable(asTable(locker) and locker.loadout)
	for _, id in entries(loadout and loadout.Cosmetics) do
		if typeof(id) == "string" then
			out[id] = true
		end
	end
	return out
end

local function ownedCosmetics(locker: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, list in entries(asTable(locker) and locker.cosmetics) do
		for _, id in entries(list) do
			if typeof(id) == "string" then
				out[id] = true
			end
		end
	end
	return out
end

local function cosmeticItems(
	shelf: CategoryId,
	catalog: CosmeticCatalog.Catalog,
	locker: any,
	disabled: { [string]: boolean }
): { Item }
	local kinds = COSMETIC_SHELVES[shelf]
	if not kinds then
		return {}
	end
	local owned = ownedCosmetics(locker)
	local equipped = equippedCosmetics(locker)
	local items: { Item } = {}
	for _, def in catalog.list do
		if not kinds[def.category] or def.status == "planned" then
			continue
		end
		local flagOff = def.featureFlag ~= nil and disabled[def.featureFlag] == true
		local state: OwnState
		local note: string
		if (def.status ~= "live" and not owned[def.id]) or flagOff then
			state, note = "unavailable", "Off the shelf for now"
		elseif equipped[def.id] then
			state, note = "equipped", "You wear this now"
		elseif owned[def.id] or def.starter then
			state, note = "owned", "Yours. Wear it from the Locker"
		else
			state, note = "unavailable", "Not in this build"
		end
		table.insert(items, {
			id = def.id,
			kind = "cosmetic",
			category = shelf,
			monster = def.monster,
			monsterName = nil,
			displayName = def.displayName,
			tag = tagNumber(#items + 1),
			state = state,
			stateLabel = StoreView.STATE_LABELS[state],
			note = note,
			price = placeholderPrice(),
			purchase = noPurchase(),
		})
	end
	return items
end

export type Options = {
	catalog: CosmeticCatalog.Catalog?, -- default CosmeticCatalog.DEFAULT (empty at launch)
	disabled: { [string]: boolean }?, -- flags switched off (FeatureFlags.disabledSet)
}

-- The shop from the Hub view. Closed (no shelves) unless the server says `store.preview`.
function StoreView.build(state: { [string]: any }?, options: Options?): View
	local store = asTable(state and state.store)
	if not (store and store.preview == true) then
		return { open = false, categories = {}, note = StoreView.CLOSED_NOTE }
	end
	local catalog = (options and options.catalog) or CosmeticCatalog.DEFAULT
	local disabled = (options and options.disabled) or {}
	local locker = state and state.locker
	local categories: { Category } = {}
	for _, spec in StoreView.CATEGORIES do
		local items = if spec.id == "monsterLooks"
			then skinItems(locker, disabled)
			else cosmeticItems(spec.id, catalog, locker, disabled)
		if #items > 0 then
			table.insert(categories, { id = spec.id, label = spec.label, items = items })
		end
	end
	return {
		open = true,
		categories = categories,
		note = if #categories == 0 then StoreView.EMPTY_NOTE else nil,
	}
end

function StoreView.find(view: View, id: string): Item?
	for _, category in view.categories do
		for _, item in category.items do
			if item.id == id then
				return item
			end
		end
	end
	return nil
end

-- The first item the mirror shows: the equipped look of the player's monster, else the first.
function StoreView.initial(view: View, locker: any): Item?
	local loadout = asTable(asTable(locker) and locker.loadout)
	local monster = loadout and loadout.Monster
	if typeof(monster) == "string" then
		local worn = StoreView.wornSkin(locker, monster)
		local item = worn and StoreView.find(view, worn)
		if item then
			return item
		end
	end
	local first = view.categories[1]
	return first and first.items[1]
end

export type Mirror = {
	item: Item,
	kicker: string, -- "PREVIEW · OWNED"
	currentSkin: string?, -- the look this monster wears now (the mirror's small inset)
	sameAsCurrent: boolean,
	compare: string, -- the inset's caption
}

-- What the dressing mirror shows for `item`: the preview, and what its monster wears now.
function StoreView.mirror(item: Item, locker: any): Mirror
	local current = if item.kind == "skin" and item.monster
		then StoreView.wornSkin(locker, item.monster)
		else nil
	local same = current == item.id
	local currentDef = current and SkinCatalog.get(current)
	return {
		item = item,
		kicker = "Preview · " .. item.stateLabel,
		currentSkin = current,
		sameAsCurrent = same,
		compare = if same
			then "Wearing now"
			elseif currentDef then "Wearing now: " .. currentDef.displayName
			else "Wearing now",
	}
end

-- Internal FUTURE PRODUCT SLOTS: the empty hooks a shelf reserves for looks that do not exist
-- yet (MONETIZATION_GROUNDWORK §6). Planning data for the doc and specs; never drawn.
function StoreView.futureSlots(): { { slot: string, kind: string, status: string } }
	local out = {}
	for _, monster in MonsterCatalog.playable() do
		table.insert(out, {
			slot = "skin." .. monster.id .. ".<theme>",
			kind = "monsterLook",
			status = "futureSlot",
		})
	end
	table.insert(out, { slot = "emote.<name>", kind = "emote", status = "futureSlot" })
	table.insert(out, { slot = "bundle.<season>", kind = "bundle", status = "futureSlot" })
	return out
end

-- Layout ---------------------------------------------------------------------------------------

export type Layout = {
	compact: boolean,
	shelfAxis: "x" | "y", -- the tags hang in a row (x) or a column (y)
	header: UiLayout.Rect, -- kicker and title
	close: UiLayout.Rect,
	tabs: UiLayout.Rect?, -- the Looks / Coins tabs left of the close seal (only with Coins)
	body: UiLayout.Rect, -- the whole area under the header (the Coins tab fills it)
	mirror: UiLayout.Rect, -- the dressing mirror (3D preview)
	turnLeft: UiLayout.Rect, -- inside the mirror's foot
	turnRight: UiLayout.Rect,
	shelf: UiLayout.Rect, -- the hanging tags rail
	detail: UiLayout.Rect, -- the catalog page for the previewed look
	action: UiLayout.Rect, -- inside the detail page (always disabled)
	tag: { w: number, h: number }, -- one hanging tag on the shelf
}

-- Canvas px the two header tabs (Looks / Coins) need.
StoreView.TABS_WIDTH = 248

-- Canvas px the catalog page needs above its action: the kicker, the name, the line, the price.
StoreView.PAGE_WORDS = 130

local function rect(x: number, y: number, w: number, h: number): UiLayout.Rect
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

-- The shop over the safe canvas: the mirror on the left, then the shelf and the catalog page.
--   rows     the shelf's tags hang in a row above the page (desktop, tablet, roomy phones)
--   columns  short canvases (a phone at a large UI size) cannot stack both: the tags hang in a
--            column between the mirror and the page instead, and scroll vertically
-- `compact` (< 760 canvas px tall) tightens the header, the gaps and the tags.
-- With `withTabs` (the Coins tab is on) the header reserves room for two tabs by the close seal.
function StoreView.layout(c: UiLayout.Canvas, withTabs: boolean?): Layout
	local mx, my = UiLayout.margins(c)
	local compact = c.h < 760
	local minTouch = if c.touch then math.ceil(UiLayout.TOUCH_MIN / c.s) else 0
	local closeSize = math.max(56, minTouch)
	local headerH = math.max(if compact then 56 else 72, closeSize)
	local gap = if compact then 12 else 24
	local top = my + headerH + gap
	local bottom = c.h - my
	local innerW = c.w - 2 * mx
	local actionH = math.max(56, minTouch)
	local turn = math.max(52, minTouch)
	local pageMin = actionH + StoreView.PAGE_WORDS
	local tagH = if compact then 164 else 236
	local axis: "x" | "y" = if bottom - top - (tagH + 20) - gap >= pageMin then "x" else "y"
	local mirrorShare = if axis == "y" then 0.36 elseif compact then 0.42 else 0.44
	local mirrorW = math.floor((innerW - gap) * mirrorShare)
	local mirror = rect(mx, top, mirrorW, bottom - top)
	local rightX = mx + mirrorW + gap
	local rightW = c.w - mx - rightX
	local shelf, detail, tagW
	if axis == "x" then
		tagW = math.floor(tagH * 0.62)
		shelf = rect(rightX, top, rightW, tagH + 20)
		local detailY = shelf.y + shelf.h + gap
		detail = rect(rightX, detailY, rightW, bottom - detailY)
	else
		local shelfW = math.clamp(math.floor(innerW * 0.17), 120, 180)
		tagW = shelfW - 24
		tagH = math.floor(tagW / 0.62)
		shelf = rect(rightX, top, shelfW, bottom - top)
		local detailX = rightX + shelfW + gap
		detail = rect(detailX, top, c.w - mx - detailX, bottom - top)
	end
	local actionW = math.min(detail.w - 32, 360)
	local action = rect(detail.x + 16, detail.y + detail.h - actionH - 16, actionW, actionH)
	local foot = mirror.y + mirror.h - turn - 12
	local tabsW = if withTabs then StoreView.TABS_WIDTH else 0
	local tabsRect: UiLayout.Rect? = if withTabs
		then rect(c.w - mx - closeSize - gap - tabsW, my, tabsW, closeSize)
		else nil
	local headerW = innerW - closeSize - gap - (if withTabs then tabsW + gap else 0)
	return {
		compact = compact,
		shelfAxis = axis,
		header = rect(mx, my, headerW, headerH),
		close = rect(c.w - mx - closeSize, my, closeSize, closeSize),
		tabs = tabsRect,
		body = rect(mx, top, innerW, bottom - top),
		mirror = mirror,
		turnLeft = rect(mirror.x + 12, foot, turn, turn),
		turnRight = rect(mirror.x + mirror.w - 12 - turn, foot, turn, turn),
		shelf = shelf,
		detail = detail,
		action = action,
		tag = { w = tagW, h = tagH },
	}
end

-- The laid-out items the specs check (UiLayout.problems): the four blocks never overlap; the
-- controls inside them are checked for size and containment by `StoreView.layoutProblems`.
function StoreView.layoutItems(l: Layout): { UiLayout.Item }
	local items: { UiLayout.Item } = {
		{ name = "header", rect = l.header },
		{ name = "close", rect = l.close, touch = true },
		{ name = "mirror", rect = l.mirror },
		{ name = "shelf", rect = l.shelf },
		{ name = "detail", rect = l.detail },
	}
	if l.tabs then
		table.insert(items, { name = "tabs", rect = l.tabs, touch = true })
	end
	return items
end

local function contains(outer: UiLayout.Rect, inner: UiLayout.Rect): boolean
	return inner.x >= outer.x
		and inner.y >= outer.y
		and inner.x + inner.w <= outer.x + outer.w
		and inner.y + inner.h <= outer.y + outer.h
end

function StoreView.layoutProblems(c: UiLayout.Canvas, l: Layout): { string }
	-- The shop is a modal book: the Roblox touch controls are not in play under it.
	local problems = UiLayout.problems(c, StoreView.layoutItems(l), true)
	local inner: { { name: string, rect: UiLayout.Rect, parent: UiLayout.Rect } } = {
		{ name = "action", rect = l.action, parent = l.detail },
		{ name = "turnLeft", rect = l.turnLeft, parent = l.mirror },
		{ name = "turnRight", rect = l.turnRight, parent = l.mirror },
	}
	for _, entry in inner do
		if not contains(entry.parent, entry.rect) then
			table.insert(problems, entry.name .. " leaves its block")
		end
		if c.touch and math.min(entry.rect.w, entry.rect.h) * c.s < UiLayout.TOUCH_MIN - 0.01 then
			table.insert(problems, entry.name .. " is under the touch minimum")
		end
	end
	if UiLayout.overlaps(l.turnLeft, l.turnRight) then
		table.insert(problems, "the turn buttons overlap")
	end
	if l.detail.h < l.action.h + StoreView.PAGE_WORDS then
		table.insert(problems, "the catalog page is too short for its words and the action")
	end
	if l.detail.w < 260 then
		table.insert(problems, "the catalog page is too narrow")
	end
	if l.mirror.h < 240 then
		table.insert(problems, "the mirror is too small to read the look")
	end
	return problems
end

return table.freeze(StoreView)
