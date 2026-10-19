--!strict
-- The Curiosity Shop v2, slice F (CRATES): the pure answers behind the wardrobe trunk's counter
-- (docs/design/SHOP_PRESENTATION_V2.md, docs/design/CRATE_AND_COSMETICS_RULES.md section 3,
-- docs/design/CRATE_REVEAL.md "Hook for the Shop's CRATES tab"). Nothing here touches the engine;
-- Screens/Hub/ShopV2 draws it. The server stays authoritative: this reads `store.catalog`'s
-- `crate` block (price, restricted, canOpen, odds) and never decides the roll, the charge or the
-- pool itself.
--
--   Odds slip   the rules' hard requirement: BEFORE the confirm step the screen prints, as plain
--               text, the pool size, that owned items are skipped, that every item is equally
--               likely, the odds list version and every item's own percentage. It is built from
--               `crate.odds` (Meta/Crate.odds) and nowhere else, so what the player reads is what
--               the server rolls over. No tiers and no rarity words exist; there are none to print.
--   Price       ONE price per view: the ticket's Coin glyph + number. The odds slip never prints
--               it; the confirm card (its own paper layer) restates it once.
--   States      open (OPEN lit) | short (the price, OPEN dimmed, a calm line) | busy (WAITING) |
--               empty pool (no ticket, a calm line) | restricted / not reported (no crate at all).
--   Words       errors map to calm paper lines; no code and no casino word reaches the player.

local CrateRevealView = require(script.Parent.CrateRevealView)
local ShopCosmeticsView = require(script.Parent.ShopCosmeticsView)
local SliceViews = require(script.Parent.SliceViews)

local ShopCrateView = {}

ShopCrateView.NAME = "The Wardrobe Trunk"
ShopCrateView.KICKER = "CRATE"
ShopCrateView.LINE = "A trunk of cosmetics. Open it to see what is inside."
ShopCrateView.OPEN = "OPEN"
ShopCrateView.WAITING = "WAITING"
ShopCrateView.SHORT_LINE = "Not enough Coins yet."
ShopCrateView.NOTHING_LEFT = CrateRevealView.NOTHING_LEFT
ShopCrateView.RESTRICTED_TITLE = "Crates are closed"
ShopCrateView.RESTRICTED_LINE =
	"Crates are not available for this account. Everything in them can be bought directly."
ShopCrateView.ODDS_TITLE = "THE ODDS"
ShopCrateView.OWNED_RULE = "Items you already own are skipped."
ShopCrateView.EQUAL_RULE = "Each item is equally likely."
ShopCrateView.CONFIRM_TITLE = "Open the trunk?"
ShopCrateView.CONFIRM_OPEN = "OPEN"
ShopCrateView.CONFIRM_BACK = "NOT YET"
ShopCrateView.UNKNOWN_ITEM = "A cosmetic"
-- The disclosure (owner launch directive): some trunk items cost less bought directly than one crate.
-- It is printed ONLY when the pool really holds such an item (a direct Coin price below the crate's),
-- carries no number (the slip never prints the price) and is followed by a way to the shelves.
ShopCrateView.DIRECT_LINE = "Some items in the trunk cost less to buy directly than one crate."
ShopCrateView.DIRECT_BUTTON = "SHOP THE SHELVES"
ShopCrateView.RESTRICTED_BUTTON = "SHOP THE SHELVES"
-- The request key of a crate opening (the pending-id rule is the cosmetics buy's, keyed on this).
ShopCrateView.PENDING_KEY = "crate"

export type Row = { id: string, name: string, bps: number, percentText: string }

export type View = {
	present: boolean, -- the catalog reported a crate at all
	restricted: boolean, -- the paid-random policy keeps this player out (no odds, no ticket)
	live: boolean, -- the CRATES tag opens a counter (present, not restricted, something to show)
	canOpen: boolean,
	price: number,
	balance: number?,
	affordable: boolean,
	pool: number, -- items that can be rolled right now
	skipped: number, -- eligible items left out because the player owns them
	version: number?,
	-- The server's odds snapshot (Meta/Crate): sent back with OPEN so the roll uses these odds.
	snapshot: string?,
	rows: { Row },
	wornMonster: string?, -- the monster a universal item's EQUIP targets
	-- The pool items that can be bought directly for fewer Coins than one crate, in odds order.
	directIds: { string },
}

local function plural(count: number, one: string, many: string): string
	return if count == 1 then one else many
end

-- Basis points as a percentage with at least one decimal and never a lost digit: 833 -> "8.33%",
-- 1000 -> "10.0%". Exact, so a list of equal shares prints values that add up.
function ShopCrateView.percentText(bps: number): string
	local whole = math.floor(bps / 100)
	local rest = bps % 100
	local text = string.format("%d.%02d", whole, rest)
	if string.sub(text, -1) == "0" then
		text = string.sub(text, 1, -2)
	end
	return text .. "%"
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

local EMPTY: View = table.freeze({
	present = false,
	restricted = false,
	live = false,
	canOpen = false,
	price = 0,
	affordable = false,
	pool = 0,
	skipped = 0,
	rows = table.freeze({}) :: any,
	directIds = table.freeze({}) :: any,
})

-- Builds the crate view from the `store.catalog` answer (nil: the store is not open here).
function ShopCrateView.build(catalog: { [string]: any }?): View
	if typeof(catalog) ~= "table" or typeof(catalog.crate) ~= "table" then
		return EMPTY
	end
	local crate: { [string]: any } = catalog.crate
	if typeof(crate.priceCoins) ~= "number" then
		return EMPTY
	end
	local restricted = crate.restricted == true
	local odds: { [string]: any } = if typeof(crate.odds) == "table" then crate.odds else {}
	local pool = if typeof(odds.pool) == "number" then odds.pool else 0
	local skipped = if typeof(odds.skippedOwned) == "number" then odds.skippedOwned else 0
	local names: { [string]: string } = {}
	local directPrice: { [string]: number } = {}
	local monsters: { any } = {}
	if typeof(catalog.items) == "table" then
		for _, item in catalog.items do
			if typeof(item) == "table" and typeof(item.id) == "string" then
				if typeof(item.coins) == "number" and item.owned ~= true then
					directPrice[item.id] = item.coins
				end
				names[item.id] = if typeof(item.displayName) == "string"
					then item.displayName
					else ShopCrateView.UNKNOWN_ITEM
			end
		end
	end
	if typeof(catalog.monsters) == "table" then
		monsters = catalog.monsters
	end
	local rows: { Row } = {}
	local directIds: { string } = {}
	if not restricted and typeof(odds.entries) == "table" then
		for _, entry in odds.entries do
			if typeof(entry) == "table" and typeof(entry.id) == "string" then
				local bps = if typeof(entry.bps) == "number" then entry.bps else 0
				local direct = directPrice[entry.id]
				if direct ~= nil and direct < crate.priceCoins then
					table.insert(directIds, entry.id)
				end
				table.insert(rows, {
					id = entry.id,
					name = names[entry.id] or ShopCrateView.UNKNOWN_ITEM,
					bps = bps,
					percentText = ShopCrateView.percentText(bps),
				})
			end
		end
	end
	local balance = if typeof(catalog.coins) == "number" then catalog.coins else nil
	local worn: string? = nil
	for _, monster in monsters do
		if
			typeof(monster) == "table"
			and monster.owned == true
			and typeof(monster.id) == "string"
		then
			worn = monster.id
			break
		end
	end
	return {
		present = true,
		restricted = restricted,
		live = not restricted and (pool > 0 or skipped > 0),
		canOpen = not restricted and crate.canOpen == true and pool > 0,
		price = crate.priceCoins,
		balance = balance,
		affordable = balance ~= nil and balance >= crate.priceCoins,
		pool = pool,
		skipped = skipped,
		version = if typeof(odds.manifestVersion) == "number" then odds.manifestVersion else nil,
		snapshot = if typeof(odds.snapshot) == "string" then odds.snapshot else nil,
		rows = rows,
		wornMonster = worn,
		directIds = directIds,
	}
end

-- The calm line of the paper slip when something is in the way of opening, else nil.
function ShopCrateView.statusLine(view: View): string?
	if view.restricted then
		return ShopCrateView.RESTRICTED_LINE
	elseif not view.canOpen then
		return ShopCrateView.NOTHING_LEFT
	elseif not view.affordable then
		return ShopCrateView.SHORT_LINE
	end
	return nil
end

export type Slip = { kicker: string, name: string, line: string }

-- The paper slip: the trunk's name and one calm line. Never a price (ONE price per view).
function ShopCrateView.slip(view: View): Slip
	return {
		kicker = ShopCrateView.KICKER,
		name = ShopCrateView.NAME,
		line = ShopCrateView.statusLine(view) or ShopCrateView.LINE,
	}
end

-- The summary sentences shared by the odds slip and the confirm card, from the odds alone.
function ShopCrateView.summary(view: View): { string }
	local lines: { string } = {}
	if view.pool > 0 then
		table.insert(
			lines,
			string.format(
				"%d %s you do not own yet can come out.",
				view.pool,
				plural(view.pool, "item", "items")
			)
		)
		table.insert(lines, ShopCrateView.EQUAL_RULE)
	else
		table.insert(lines, ShopCrateView.NOTHING_LEFT)
	end
	table.insert(lines, ShopCrateView.OWNED_RULE)
	if #view.directIds > 0 then
		table.insert(lines, ShopCrateView.DIRECT_LINE)
	end
	if view.skipped > 0 then
		table.insert(
			lines,
			string.format(
				"%d you already own %s left out.",
				view.skipped,
				plural(view.skipped, "is", "are")
			)
		)
	end
	if view.version ~= nil then
		table.insert(lines, string.format("Odds list v%d.", view.version))
	end
	return lines
end

export type OddsSlip = { title: string, lines: { string }, rows: { Row } }

-- The odds slip the rules require BEFORE the confirm step. Never carries the price.
function ShopCrateView.oddsSlip(view: View): OddsSlip
	return {
		title = ShopCrateView.ODDS_TITLE,
		lines = ShopCrateView.summary(view),
		rows = view.rows,
	}
end

export type Confirm = {
	title: string,
	priceText: string, -- the Coin number alone, restated once on the confirm card
	lines: { string }, -- the odds line, restated
	open: string,
	back: string,
}

function ShopCrateView.confirm(view: View): Confirm
	return {
		title = ShopCrateView.CONFIRM_TITLE,
		priceText = group(view.price),
		lines = ShopCrateView.summary(view),
		open = ShopCrateView.CONFIRM_OPEN,
		back = ShopCrateView.CONFIRM_BACK,
	}
end

-- The flow of one opening ----------------------------------------------------------------------------

export type Flow = { phase: "idle" | "working" | "failed", message: string }

function ShopCrateView.idle(): Flow
	return { phase = "idle", message = "" }
end

function ShopCrateView.working(): Flow
	return { phase = "working", message = "" }
end

local ERRORS: { [string]: string } = {
	INSUFFICIENT_COINS = "Not enough Coins yet.",
	NOTHING_TO_ROLL = ShopCrateView.NOTHING_LEFT,
	CRATE_NOTHING_TO_ROLL = ShopCrateView.NOTHING_LEFT, -- the code the server answers with
	CRATE_ODDS_CHANGED = "The trunk changed since you looked. Nothing was spent. Here are the new odds.",
	RANDOM_ITEMS_RESTRICTED = ShopCrateView.RESTRICTED_LINE,
	FEATURE_DISABLED = "The counter is shut for now.",
	SERVICE_UNAVAILABLE = "Couldn't reach the shop. Nothing changed. Try again in a moment.",
	REQUEST_INVALID = "That didn't work. Nothing changed. Try again.",
	PROFILE_NOT_READY = "Loading your stuff...",
}

-- A calm paper line for a refusal's code (the shared error copy for everything else).
function ShopCrateView.errorText(code: string?): string
	return (code and ERRORS[code]) or SliceViews.errorText(code)
end

function ShopCrateView.failed(code: string?): Flow
	return { phase = "failed", message = ShopCrateView.errorText(code) }
end

-- A retry after a save that could not be confirmed (SERVICE_UNAVAILABLE) reuses the earlier id so
-- the server replays instead of charging twice; anything else is a fresh opening with a fresh id.
function ShopCrateView.requestFor(pending: ShopCosmeticsView.Pending?, fresh: string): string
	return ShopCosmeticsView.requestFor(pending, ShopCrateView.PENDING_KEY, fresh)
end

function ShopCrateView.keepPending(code: string?): boolean
	return ShopCosmeticsView.keepPending(code)
end

-- The ticket ---------------------------------------------------------------------------------------

export type TicketState = "open" | "short" | "busy"

export type Ticket = {
	state: TicketState,
	priceText: string, -- the Coin number alone ("300")
	label: string, -- OPEN / WAITING
	enabled: boolean,
}

-- The paper ticket, or nil when nothing can be opened (an empty pool, a restricted player, no crate).
function ShopCrateView.ticket(view: View, flow: Flow): Ticket?
	if not view.canOpen then
		return nil
	end
	local busy = flow.phase == "working"
	local price = group(view.price)
	if not view.affordable then
		return { state = "short", priceText = price, label = ShopCrateView.OPEN, enabled = false }
	end
	return {
		state = if busy then "busy" else "open",
		priceText = price,
		label = if busy then ShopCrateView.WAITING else ShopCrateView.OPEN,
		enabled = not busy,
	}
end

-- How many prices the counter view shows: the ticket's one, or none. The slip and the odds never do.
function ShopCrateView.priceCount(view: View, flow: Flow): number
	return if ShopCrateView.ticket(view, flow) then 1 else 0
end

-- Every fixed text the counter can show, for the banned-copy and price checks.
function ShopCrateView.allText(view: View): { string }
	local out: { string } = {
		ShopCrateView.NAME,
		ShopCrateView.LINE,
		ShopCrateView.ODDS_TITLE,
		ShopCrateView.DIRECT_LINE,
		ShopCrateView.DIRECT_BUTTON,
	}
	table.insert(out, ShopCrateView.slip(view).line)
	for _, line in ShopCrateView.summary(view) do
		table.insert(out, line)
	end
	local confirm = ShopCrateView.confirm(view)
	table.insert(out, confirm.title)
	table.insert(out, confirm.open)
	table.insert(out, confirm.back)
	for code in ERRORS do
		table.insert(out, ShopCrateView.errorText(code))
	end
	return out
end

return table.freeze(ShopCrateView)
