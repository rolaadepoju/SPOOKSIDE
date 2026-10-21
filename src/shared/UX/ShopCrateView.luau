--!strict
-- The Curiosity Shop v2, slice F (CRATES): the pure answers behind the crate counter
-- (docs/design/SHOP_PRESENTATION_V2.md, docs/design/CRATE_AND_COSMETICS_RULES.md section 3,
-- docs/design/CRATE_FAMILY.md "The lineup"). Nothing here touches the engine; Screens/Hub/ShopV2
-- draws it. The server stays authoritative: this reads `store.catalog`'s `crates` block (the lineup:
-- each crate's price, pool description, eligibility and odds) and never decides the roll, the
-- charge or the pool itself.
--
--   Lineup      the crates the counter offers, one product each: Curio Trunk, Monster Trunk, Paper &
--               Ink Parcel, Seasonal Parcel (COMING SOON, never for sale). Each has its OWN price,
--               pool description, eligibility and odds. The Monster Trunk is aimed at one OWNED
--               monster the player picks; it is disabled with a reason while that monster has fewer
--               than the minimum unowned cosmetics left (Meta/Crate, the server's decision).
--   Odds slip   the rules' hard requirement: BEFORE the confirm step the screen prints, as plain
--               text, the pool size, that owned items are skipped, that every item is equally
--               likely, the odds list version and every item's own percentage. It is built from the
--               selected crate's `odds` (Meta/Crate.odds) and nowhere else, so what the player reads
--               is what the server rolls over. No tiers and no rarity words exist; there are none.
--   Price       ONE price per view: the ticket's Coin glyph + number. The odds slip never prints
--               it; the confirm card (its own paper layer) restates it once.
--   States      open (OPEN lit) | short (the price, OPEN dimmed, a calm line) | busy (WAITING) |
--               disabled with a reason (coming soon, pick a monster, too few left, all owned) |
--               restricted (no crate at all).
--   Words       errors map to calm paper lines; no code and no casino word reaches the player.

local CrateRevealView = require(script.Parent.CrateRevealView)
local MonsterCatalog = require(script.Parent.Parent.Catalog.MonsterCatalog)
local ShopCosmeticsView = require(script.Parent.ShopCosmeticsView)
local SliceViews = require(script.Parent.SliceViews)

local ShopCrateView = {}

ShopCrateView.NAME = "The Curio Trunk" -- the default crate's name (the counter opens on it)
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
ShopCrateView.SOON_STAMP = "COMING SOON"
ShopCrateView.PICK_TITLE = "OPEN IT FOR"
ShopCrateView.PICK_LINE = "Pick one of your monsters first."
-- The Monster Trunk when the player owns no monster yet (nothing to pick from).
ShopCrateView.NO_MONSTER_LINE =
	"Own a monster first. This trunk holds cosmetics for monsters you have."
-- The disclosure (owner launch directive): some trunk items cost less bought directly than one crate.
-- It is printed ONLY when the pool really holds such an item (a direct Coin price below the crate's),
-- carries no number (the slip never prints the price) and is followed by a way to the shelves.
ShopCrateView.DIRECT_LINE = "Some items in the trunk cost less to buy directly than one crate."
ShopCrateView.DIRECT_BUTTON = "SHOP THE SHELVES"
ShopCrateView.RESTRICTED_BUTTON = "SHOP THE SHELVES"
-- The request key of a crate opening (the pending-id rule is the cosmetics buy's, keyed on this).
ShopCrateView.PENDING_KEY = "crate"
ShopCrateView.DEFAULT_CRATE = "curio"

-- The kinds' plural words for the "what can come out" line, in the order they are listed.
local KIND_WORDS: { { kind: string, one: string, many: string } } = {
	{ kind = "skin", one = "skin", many = "skins" },
	{ kind = "inkwork", one = "Inkwork", many = "Inkwork" },
	{ kind = "emote", one = "emote", many = "emotes" },
	{ kind = "socialIdle", one = "social idle", many = "social idles" },
	{ kind = "selectAnim", one = "select pose", many = "select poses" },
	{ kind = "readyAnim", one = "READY animation", many = "READY animations" },
	{ kind = "resultPose", one = "result pose", many = "result poses" },
	{ kind = "abilityVfx", one = "effect", many = "effects" },
	{ kind = "title", one = "title", many = "titles" },
	{ kind = "nameplate", one = "nameplate", many = "nameplates" },
	{ kind = "banner", one = "banner", many = "banners" },
	{ kind = "badge", one = "badge", many = "badges" },
	{ kind = "stamp", one = "stamp", many = "stamps" },
}

-- Why a crate cannot be opened, as one calm line (the reason is Meta/Crate.Reason).
local REASON_LINES: { [string]: string } = {
	COMING_SOON = "Coming soon. Nothing is for sale yet.",
	RETIRED = "This trunk is no longer sold.",
	NEEDS_MONSTER = ShopCrateView.PICK_LINE,
	NO_MONSTERS = ShopCrateView.NO_MONSTER_LINE,
	MONSTER_NOT_OWNED = "That monster is not yours yet.",
	NOTHING_TO_ROLL = ShopCrateView.NOTHING_LEFT,
}

export type Row = {
	id: string,
	name: string,
	bps: number,
	percentText: string,
	kind: string?, -- the item's kind (the "possible items" preview names it)
	kindLabel: string?,
}

export type View = {
	present: boolean, -- the catalog reported a lineup at all
	restricted: boolean, -- the paid-random policy keeps this player out (no odds, no ticket)
	live: boolean, -- the CRATES tag opens a counter (present, not restricted)
	canOpen: boolean,
	price: number,
	balance: number?,
	affordable: boolean,
	pool: number, -- items that can be rolled right now
	skipped: number, -- eligible items left out because the player owns them
	version: number?,
	-- The server's odds snapshot (Meta/Crate): sent back with OPEN so the roll uses these odds. It
	-- names the crate type and chosen monster, so it cannot open another crate.
	snapshot: string?,
	rows: { Row },
	wornMonster: string?, -- the monster a universal item's EQUIP targets
	-- The pool items that can be bought directly for fewer Coins than one crate, in odds order.
	directIds: { string },
	-- The selected crate.
	crateType: string,
	crateName: string,
	poolLine: string, -- what this crate holds, in plain words
	kindsLine: string?, -- "8 titles, 4 badges" of what can come out right now
	targeted: boolean, -- the Monster Trunk
	soon: boolean, -- COMING SOON: not for sale
	needsMonster: boolean, -- targeted and no monster chosen
	monsterId: string?, -- the chosen monster (Monster Trunk)
	monsterName: string?,
	reason: string?, -- why it cannot be opened (a Meta/Crate.Reason), when it cannot
	reasonLine: string?, -- that reason as a calm line
	minPool: number?, -- the Monster Trunk's minimum pool
}

export type Choice = {
	id: string,
	name: string,
	label: string, -- "Vampire · 3 left" / "Ghost · all owned": the picker tag, honest about the state
	pool: number,
	canOpen: boolean,
	reason: string?,
	reasonLine: string?,
}

export type Product = {
	id: string,
	name: string,
	soon: boolean,
	targeted: boolean,
	tag: string, -- the short row label
	priceText: string?, -- the Coin number; nil while not for sale
	monsters: { Choice }, -- the Monster Trunk's owned monsters (empty for the others)
}

export type Lineup = {
	present: boolean,
	restricted: boolean,
	live: boolean,
	products: { Product },
	views: { [string]: View }, -- "<crate>" or "<crate>|<monster>"
	balance: number?,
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

local function kindLabel(kind: string?): string?
	for _, word in KIND_WORDS do
		if word.kind == kind then
			return string.upper(string.sub(word.one, 1, 1)) .. string.sub(word.one, 2)
		end
	end
	return nil
end

-- "8 titles, 4 badges, 2 skins": what can come out right now, by kind.
local function kindsLine(rows: { Row }): string?
	if #rows == 0 then
		return nil
	end
	local counts: { [string]: number } = {}
	for _, row in rows do
		if row.kind then
			counts[row.kind] = (counts[row.kind] or 0) + 1
		end
	end
	local parts: { string } = {}
	for _, word in KIND_WORDS do
		local count = counts[word.kind]
		if count then
			table.insert(parts, string.format("%d %s", count, plural(count, word.one, word.many)))
		end
	end
	return if #parts > 0 then table.concat(parts, ", ") else nil
end

local function monsterName(id: string): string
	local def = MonsterCatalog.get(id)
	return (def and def.displayName) or id
end

local EMPTY_VIEW: View = table.freeze({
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
	crateType = ShopCrateView.DEFAULT_CRATE,
	crateName = ShopCrateView.NAME,
	poolLine = "",
	targeted = false,
	soon = false,
	needsMonster = false,
})

local EMPTY_LINEUP: Lineup = table.freeze({
	present = false,
	restricted = false,
	live = false,
	products = table.freeze({}) :: any,
	views = table.freeze({}) :: any,
})

-- One selected crate's view from its lineup block (and, for the Monster Trunk, its monster).
local function viewOf(
	block: { [string]: any },
	monster: { [string]: any }?,
	restricted: boolean,
	balance: number?,
	names: { [string]: string },
	kinds: { [string]: string },
	directPrice: { [string]: number },
	worn: string?
): View
	local price = if typeof(block.priceCoins) == "number" then block.priceCoins else 0
	local soon = block.status == "COMING_SOON" or block.status == "RETIRED"
	local targeted = block.targeted == true
	local source: { [string]: any } = if monster then monster else block
	local odds: { [string]: any } = if typeof(source.odds) == "table" then source.odds else {}
	local pool = if typeof(odds.pool) == "number" then odds.pool else 0
	local skipped = if typeof(odds.skippedOwned) == "number" then odds.skippedOwned else 0
	local rows: { Row } = {}
	local directIds: { string } = {}
	if not restricted and not soon and typeof(odds.entries) == "table" then
		for _, entry in odds.entries do
			if typeof(entry) == "table" and typeof(entry.id) == "string" then
				local bps = if typeof(entry.bps) == "number" then entry.bps else 0
				local direct = directPrice[entry.id]
				if direct ~= nil and direct < price then
					table.insert(directIds, entry.id)
				end
				table.insert(rows, {
					id = entry.id,
					name = names[entry.id] or ShopCrateView.UNKNOWN_ITEM,
					bps = bps,
					percentText = ShopCrateView.percentText(bps),
					kind = kinds[entry.id],
					kindLabel = kindLabel(kinds[entry.id]),
				})
			end
		end
	end
	local needsMonster = targeted and monster == nil
	local reason: string? = nil
	if soon then
		reason = block.status
	elseif needsMonster then
		-- nothing to pick from: the player owns no monster yet
		local none = typeof(block.monsters) == "table" and #block.monsters == 0
		reason = if none then "NO_MONSTERS" else "NEEDS_MONSTER"
	elseif monster and typeof(monster.reason) == "string" then
		reason = monster.reason
	elseif not targeted and typeof(block.reason) == "string" then
		reason = block.reason
	end
	local minPool = if typeof(block.minPool) == "number" then block.minPool else nil
	local reasonLine: string? = nil
	if reason == "POOL_TOO_SMALL" then
		local who = if monster then monsterName(monster.id) else "That monster"
		if pool == 0 then
			reasonLine = string.format(
				"Nothing is ready for %s yet. The trunk needs at least %d.",
				who,
				minPool or 0
			)
		else
			reasonLine = string.format(
				"%s has only %d %s left. The trunk needs at least %d. Buy %s directly on the shelves.",
				who,
				pool,
				plural(pool, "cosmetic", "cosmetics"),
				minPool or 0,
				plural(pool, "it", "them")
			)
		end
	elseif reason then
		reasonLine = REASON_LINES[reason]
	end
	local canOpen = not restricted
		and not soon
		and not needsMonster
		and source.canOpen == true
		and pool > 0
		and reason == nil
	local balanceValue = balance
	return {
		present = true,
		restricted = restricted,
		live = not restricted,
		canOpen = canOpen,
		price = price,
		balance = balanceValue,
		affordable = balanceValue ~= nil and balanceValue >= price and price > 0,
		pool = pool,
		skipped = skipped,
		version = if typeof(odds.manifestVersion) == "number" then odds.manifestVersion else nil,
		snapshot = if typeof(odds.snapshot) == "string" then odds.snapshot else nil,
		rows = rows,
		wornMonster = worn,
		directIds = directIds,
		crateType = if typeof(block.id) == "string" then block.id else ShopCrateView.DEFAULT_CRATE,
		crateName = if typeof(block.name) == "string" then block.name else ShopCrateView.NAME,
		poolLine = if typeof(block.poolLine) == "string" then block.poolLine else "",
		kindsLine = kindsLine(rows),
		targeted = targeted,
		soon = soon,
		needsMonster = needsMonster,
		monsterId = if monster then monster.id else nil,
		monsterName = if monster then monsterName(monster.id) else nil,
		reason = reason,
		reasonLine = reasonLine,
		minPool = minPool,
	}
end

local function key(crateId: string, monsterId: string?): string
	return if monsterId then crateId .. "|" .. monsterId else crateId
end

-- Builds the whole lineup from the `store.catalog` answer (nil: the store is not open here).
function ShopCrateView.lineup(catalog: { [string]: any }?): Lineup
	if typeof(catalog) ~= "table" or typeof(catalog.crates) ~= "table" then
		return EMPTY_LINEUP
	end
	local block: { [string]: any } = catalog.crates
	if typeof(block.lineup) ~= "table" or #block.lineup == 0 then
		return EMPTY_LINEUP
	end
	local restricted = block.restricted == true
	local names: { [string]: string } = {}
	local kinds: { [string]: string } = {}
	local directPrice: { [string]: number } = {}
	if typeof(catalog.items) == "table" then
		for _, item in catalog.items do
			if typeof(item) == "table" and typeof(item.id) == "string" then
				if typeof(item.coins) == "number" and item.owned ~= true then
					directPrice[item.id] = item.coins
				end
				names[item.id] = if typeof(item.displayName) == "string"
					then item.displayName
					else ShopCrateView.UNKNOWN_ITEM
				if typeof(item.kind) == "string" then
					kinds[item.id] = item.kind
				end
			end
		end
	end
	local worn: string? = nil
	if typeof(catalog.monsters) == "table" then
		for _, monster in catalog.monsters do
			if
				typeof(monster) == "table"
				and monster.owned == true
				and typeof(monster.id) == "string"
			then
				worn = monster.id
				break
			end
		end
	end
	local balance = if typeof(catalog.coins) == "number" then catalog.coins else nil
	local products: { Product } = {}
	local views: { [string]: View } = {}
	for _, crate in block.lineup do
		if typeof(crate) ~= "table" or typeof(crate.id) ~= "string" then
			continue
		end
		local id: string = crate.id
		local soon = crate.status == "COMING_SOON" or crate.status == "RETIRED"
		local choices: { Choice } = {}
		views[key(id, nil)] =
			viewOf(crate, nil, restricted, balance, names, kinds, directPrice, worn)
		if crate.targeted == true and typeof(crate.monsters) == "table" then
			for _, monster in crate.monsters do
				if typeof(monster) == "table" and typeof(monster.id) == "string" then
					local view = viewOf(
						crate,
						monster,
						restricted,
						balance,
						names,
						kinds,
						directPrice,
						monster.id
					)
					views[key(id, monster.id)] = view
					local name = monsterName(monster.id)
					local note = if view.canOpen
						then string.format("%d left", view.pool)
						elseif view.reason == "POOL_TOO_SMALL" then "too few left"
						elseif view.reason == "NOTHING_TO_ROLL" then "all owned"
						else "unavailable"
					table.insert(choices, {
						id = monster.id,
						name = name,
						label = name .. " · " .. note,
						pool = view.pool,
						canOpen = view.canOpen,
						reason = view.reason,
						reasonLine = view.reasonLine,
					})
				end
			end
		end
		table.insert(products, {
			id = id,
			name = if typeof(crate.name) == "string" then crate.name else id,
			tag = if typeof(crate.tag) == "string" then crate.tag else id,
			soon = soon,
			targeted = crate.targeted == true,
			priceText = if soon or typeof(crate.priceCoins) ~= "number"
				then nil
				else group(crate.priceCoins),
			monsters = choices,
		})
	end
	return {
		present = #products > 0,
		restricted = restricted,
		live = #products > 0 and not restricted,
		products = products,
		views = views,
		balance = balance,
	}
end

-- The selected crate's view: `crateId` (default: the Curio Trunk) and, for the Monster Trunk, the
-- chosen `monsterId`. An unknown crate falls back to the default; an unknown monster to none chosen.
function ShopCrateView.pick(lineup: Lineup, crateId: string?, monsterId: string?): View
	if not lineup.present then
		return EMPTY_VIEW
	end
	local wanted = crateId or ShopCrateView.DEFAULT_CRATE
	if lineup.views[key(wanted, nil)] == nil then
		wanted = lineup.products[1].id
	end
	if monsterId and lineup.views[key(wanted, monsterId)] then
		return lineup.views[key(wanted, monsterId)]
	end
	return lineup.views[key(wanted, nil)]
end

-- Builds the view of one crate (default: the Curio Trunk) from the `store.catalog` answer.
function ShopCrateView.build(
	catalog: { [string]: any }?,
	crateId: string?,
	monsterId: string?
): View
	return ShopCrateView.pick(ShopCrateView.lineup(catalog), crateId, monsterId)
end

-- The Monster Trunk's monster to preselect: the first owned monster whose trunk can be opened, else
-- the first owned one (so a disabled trunk still names its reason), else none.
function ShopCrateView.defaultMonster(lineup: Lineup, crateId: string): string?
	for _, product in lineup.products do
		if product.id == crateId and product.targeted then
			for _, choice in product.monsters do
				if choice.canOpen then
					return choice.id
				end
			end
			return if #product.monsters > 0 then product.monsters[1].id else nil
		end
	end
	return nil
end

-- The calm line of the paper slip when something is in the way of opening, else nil.
function ShopCrateView.statusLine(view: View): string?
	if view.restricted then
		return ShopCrateView.RESTRICTED_LINE
	elseif view.reasonLine then
		return view.reasonLine
	elseif not view.canOpen then
		return ShopCrateView.NOTHING_LEFT
	elseif not view.affordable then
		return ShopCrateView.SHORT_LINE
	end
	return nil
end

export type Slip = { kicker: string, name: string, line: string, stamp: string? }

-- The paper slip: the crate's name and one calm line: why it cannot be opened, else what it holds
-- (the Monster Trunk names the monster it is for). Never a price (ONE price per view).
function ShopCrateView.slip(view: View): Slip
	local line = ShopCrateView.statusLine(view)
	if line == nil then
		line = view.poolLine
		if view.targeted and view.monsterName then
			line = "For " .. view.monsterName .. ". " .. (view.kindsLine or view.poolLine)
		elseif view.kindsLine then
			line = view.poolLine .. " Right now: " .. view.kindsLine .. "."
		end
	end
	return {
		kicker = ShopCrateView.KICKER,
		name = view.crateName,
		line = line :: string,
		stamp = if view.soon then ShopCrateView.SOON_STAMP else nil,
	}
end

-- The summary sentences shared by the odds slip and the confirm card, from the odds alone.
function ShopCrateView.summary(view: View): { string }
	local lines: { string } = {}
	if view.soon then
		table.insert(lines, view.reasonLine or REASON_LINES.COMING_SOON)
		return lines
	end
	if view.needsMonster then
		table.insert(lines, view.reasonLine or ShopCrateView.PICK_LINE)
		table.insert(lines, ShopCrateView.OWNED_RULE)
		return lines
	end
	if view.targeted and view.monsterName then
		table.insert(lines, "Only cosmetics made for " .. view.monsterName .. " can come out.")
	end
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
	elseif view.reason == "POOL_TOO_SMALL" and view.reasonLine then
		table.insert(lines, view.reasonLine) -- nothing finished for this monster yet
	else
		table.insert(lines, ShopCrateView.NOTHING_LEFT)
	end
	table.insert(lines, ShopCrateView.OWNED_RULE)
	if view.reason == "POOL_TOO_SMALL" and view.pool > 0 and view.reasonLine then
		table.insert(lines, view.reasonLine)
	end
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
		title = if view.monsterName and view.targeted
			then "Open the trunk for " .. view.monsterName .. "?"
			else ShopCrateView.CONFIRM_TITLE,
		priceText = group(view.price),
		lines = ShopCrateView.summary(view),
		open = ShopCrateView.CONFIRM_OPEN,
		back = ShopCrateView.CONFIRM_BACK,
	}
end

-- What OPEN sends: the crate type and, for the Monster Trunk, the chosen monster. The server checks
-- both; the snapshot names them too.
function ShopCrateView.request(view: View): { crateType: string, monsterId: string? }
	return {
		crateType = view.crateType,
		monsterId = if view.targeted then view.monsterId else nil,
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
	CRATE_UNAVAILABLE = "There is not enough left in that trunk for this monster. Nothing was spent.",
	NOT_FOR_SALE = "That trunk is not for sale. Nothing was spent.",
	MONSTER_NOT_OWNED = "That monster is not yours yet. Nothing was spent.",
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
-- The pending id is kept PER CRATE (and monster): a retry of one crate never reuses another's id.
function ShopCrateView.requestFor(
	pending: ShopCosmeticsView.Pending?,
	fresh: string,
	view: View?
): string
	return ShopCosmeticsView.requestFor(pending, ShopCrateView.pendingKey(view), fresh)
end

function ShopCrateView.pendingKey(view: View?): string
	if view == nil then
		return ShopCrateView.PENDING_KEY
	end
	return ShopCrateView.PENDING_KEY .. ":" .. view.crateType .. ":" .. (view.monsterId or "-")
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

-- The paper ticket, or nil when nothing can be opened (coming soon, no monster chosen, an empty or
-- too-small pool, a restricted player, no crate).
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
		ShopCrateView.PICK_TITLE,
		ShopCrateView.PICK_LINE,
		ShopCrateView.NO_MONSTER_LINE,
		view.crateName,
		view.poolLine,
	}
	if view.kindsLine then
		table.insert(out, view.kindsLine)
	end
	local slip = ShopCrateView.slip(view)
	table.insert(out, slip.line)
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
