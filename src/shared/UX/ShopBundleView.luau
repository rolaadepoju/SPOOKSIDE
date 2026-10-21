--!strict
-- The Curiosity Shop's BUNDLES shelf: the pure answers behind it. Nothing here touches the engine,
-- and nothing here invents a bundle: it reads the list the server's `store.catalog` answer carries
-- as `bundles` (absent when none is on sale, so the shelf is the honest "No bundles on sale yet" sign) and
-- shows exactly what each entry says.
--
-- A bundle entry is { id, name, items = { { id, name, owned } }, robuxPrice, productId,
-- separateTotal?, partiallyOwned? }. A saving is shown ONLY when the server gives `separateTotal`
-- (what the pieces cost bought one by one) and it is above the bundle's own price; there is no
-- other source for a saving, no timer and no scarcity word. Pieces the player already owns are
-- named as owned (a partly owned bundle says so; this file never changes the price). A bundle is a
-- Robux purchase and is a BUY only when the server's offer says `canBuy` AND gives a Developer
-- Product for this universe (`productId` > 0); anything else is never a BUY. A fully owned bundle
-- has no ticket. A PARTLY owned bundle is not sold (the server answers PARTLY_OWNED): it names the
-- pieces owned and points to the remaining pieces' own shelves, with no refund or credit wording.

local IdentityDisplayView = require(script.Parent.IdentityDisplayView)

local ShopBundleView = {}

ShopBundleView.NONE_TITLE = "No bundles on sale yet"
ShopBundleView.NONE_LINE = "Looks are sold one at a time for now."
ShopBundleView.KICKER = "BUNDLE"
ShopBundleView.COMING_SOON_LINE = "Coming soon. Looks only: it never changes a match."
ShopBundleView.PARTIAL_LINE = "Buy the remaining pieces separately."
ShopBundleView.PIECES_BUTTON = "SHOP THE REMAINING PIECES"
ShopBundleView.OWNED_LINE = "You own every piece."
ShopBundleView.PREMIUM_LINE = "Looks only: it never changes a match."
ShopBundleView.OWNED_STAMP = "OWNED"
ShopBundleView.PREMIUM_STAMP = "PREMIUM"

export type Piece = { id: string, name: string, owned: boolean }

export type Bundle = {
	id: string,
	name: string,
	items: { Piece },
	robuxPrice: number,
	productId: number, -- 0: not for sale (no product here, not finished, partly owned, fully owned)
	canBuy: boolean, -- the server's offer said so (BundleCatalog.Offer.canBuy)
	reason: string?, -- why not (NOT_FINISHED | NO_PRODUCT | PARTLY_OWNED | OWNED), when given
	separateTotal: number?, -- the pieces bought one by one, only when the server says so
	saving: number?, -- separateTotal - robuxPrice, only when that is above zero
	itemCount: number,
	ownedCount: number,
	owned: boolean, -- every piece is the player's
	partiallyOwned: boolean, -- some, not all
}

export type View = { bundles: { Bundle }, live: boolean }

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

-- Builds the bundle list from the `store.catalog` answer. A malformed entry is dropped whole: a
-- bundle that cannot be described honestly is not shown. nil / no list: an empty view.
function ShopBundleView.build(catalog: { [string]: any }?): View
	local bundles: { Bundle } = {}
	local list = if typeof(catalog) == "table" then catalog.bundles else nil
	if typeof(list) == "table" then
		for _, raw in list do
			if
				typeof(raw) ~= "table"
				or typeof(raw.id) ~= "string"
				or typeof(raw.name) ~= "string"
				or typeof(raw.robuxPrice) ~= "number"
				or raw.robuxPrice <= 0
				or typeof(raw.items) ~= "table"
			then
				continue
			end
			local pieces: { Piece } = {}
			local ownedCount = 0
			for _, piece in raw.items do
				if typeof(piece) == "table" and typeof(piece.id) == "string" then
					local owned = piece.owned == true
					if owned then
						ownedCount += 1
					end
					table.insert(pieces, {
						id = piece.id,
						name = if typeof(piece.name) == "string" then piece.name else piece.id,
						owned = owned,
					})
				end
			end
			if #pieces == 0 then
				continue
			end
			local total = raw.separateTotal
			local separate: number? = if typeof(total) == "number" and total > 0 then total else nil
			local saving: number? = if separate and separate > raw.robuxPrice
				then separate - raw.robuxPrice
				else nil
			local allOwned = ownedCount == #pieces
			table.insert(bundles, {
				id = raw.id,
				name = raw.name,
				items = pieces,
				robuxPrice = raw.robuxPrice,
				productId = if raw.canBuy == true
						and typeof(raw.productId) == "number"
						and raw.productId > 0
						and not allOwned
					then raw.productId
					else 0,
				canBuy = raw.canBuy == true and not allOwned,
				reason = if typeof(raw.reason) == "string" then raw.reason else nil,
				separateTotal = separate,
				saving = saving,
				itemCount = #pieces,
				ownedCount = ownedCount,
				owned = allOwned,
				partiallyOwned = ownedCount > 0 and not allOwned,
			})
		end
	end
	return { bundles = bundles, live = #bundles > 0 }
end

-- The pieces the player still lacks, for a partly owned bundle (the shop points to their shelves).
function ShopBundleView.remaining(bundle: Bundle): { Piece }
	local out: { Piece } = {}
	if bundle.partiallyOwned then
		for _, piece in bundle.items do
			if not piece.owned then
				table.insert(out, piece)
			end
		end
	end
	return out
end

function ShopBundleView.find(view: View, id: string?): Bundle?
	for _, bundle in view.bundles do
		if bundle.id == id then
			return bundle
		end
	end
	return nil
end

-- The chosen bundle: `id` when it is listed, else the first one.
function ShopBundleView.selected(view: View, id: string?): Bundle?
	return ShopBundleView.find(view, id) or view.bundles[1]
end

-- Whether the bundle can be bought here: a product exists and something is still missing.
function ShopBundleView.forSale(bundle: Bundle): boolean
	return bundle.productId > 0 and not bundle.owned
end

-- What the purchase flow takes for a bundle: its id and the Developer Product behind it (the screen
-- never reads a product id itself; ShopPurchase owns the prompt).
function ShopBundleView.offer(bundle: Bundle): { id: string, productId: number }
	return { id = bundle.id, productId = bundle.productId }
end

-- The value line: a saving, ONLY when the server gave the separate total (every piece sold alone for
-- Robux, BundleCatalog.separateTotal) and it is above the bundle's own price. Never an invented
-- discount: nil when there is nothing true to say, and nil once the bundle is owned.
function ShopBundleView.valueLine(bundle: Bundle): string?
	if bundle.saving and not bundle.owned then
		return string.format("Saves %s Robux.", group(bundle.saving))
	end
	return nil
end

-- The pieces of a bundle as the physical showcase lays them out (UX/IdentityDisplayView). `lookup`
-- answers a LaunchCatalog item by id (the pieces of a bundle are not always on a shelf of their own);
-- a piece it does not know is shown as a plain card with the server's name. The names and the owned
-- flags are the server's.
function ShopBundleView.displayPieces(
	bundle: Bundle,
	lookup: (id: string) -> IdentityDisplayView.Item?
): { IdentityDisplayView.Piece }
	local out: { IdentityDisplayView.Piece } = {}
	for _, piece in bundle.items do
		local item = lookup(piece.id)
		local display: IdentityDisplayView.Piece
		if item then
			display = IdentityDisplayView.pieceOfItem(item, piece.owned, piece.name)
			display.name = piece.name
		else
			display = {
				id = piece.id,
				kind = "other",
				name = piece.name,
				styleKey = nil,
				premium = true,
				owned = piece.owned,
				monsterId = nil,
			}
		end
		table.insert(out, display)
	end
	return out
end

-- The honest value breakdown (the bundle stage's "what is in it" sheet). Every row says how that
-- piece is otherwise obtained, from the catalog item the caller looks up: "Only in this bundle",
-- "<n> Coins" or "<n> Robux" (sold alone), or its other source. The bottom line is a saving ONLY
-- when the server gave the separate total (see valueLine); otherwise it says plainly that none is
-- claimed (Coin pieces have no Robux price to add up) or that every piece is exclusive.
export type ItemLike = {
	acquisition: { string },
	coins: number?,
	robux: { price: number }?,
	kind: string?,
}

export type BreakdownRow = {
	id: string,
	name: string,
	owned: boolean,
	exclusive: boolean, -- sold only inside a bundle
	how: string,
}

export type Breakdown = {
	rows: { BreakdownRow },
	count: number,
	ownedCount: number,
	exclusiveCount: number,
	countLine: string, -- "5 pieces" / "5 pieces, 2 owned"
	valueLine: string, -- the honest bottom line
}

function ShopBundleView.breakdown(bundle: Bundle, lookup: (id: string) -> ItemLike?): Breakdown
	local rows: { BreakdownRow } = {}
	local exclusive = 0
	for _, piece in bundle.items do
		local item = lookup(piece.id)
		local how = "In this bundle"
		local only = false
		if item then
			local alone = false
			if table.find(item.acquisition, "COINS") and item.coins then
				how = string.format("%s Coins alone", group(item.coins))
				alone = true
			elseif table.find(item.acquisition, "ROBUX") and item.robux then
				how = string.format("%s Robux alone", group(item.robux.price))
				alone = true
			end
			if not alone then
				only = table.find(item.acquisition, "BUNDLE") ~= nil
				how = if only then "Only in this bundle" else "Earned or sold elsewhere"
			end
		end
		if only then
			exclusive += 1
		end
		table.insert(rows, {
			id = piece.id,
			name = piece.name,
			owned = piece.owned,
			exclusive = only,
			how = how,
		})
	end
	local count = #bundle.items
	local countLine = if bundle.ownedCount > 0
		then string.format("%d pieces, %d owned", count, bundle.ownedCount)
		else string.format("%d pieces", count)
	local value = ShopBundleView.valueLine(bundle)
	if value == nil then
		if bundle.owned then
			value = ShopBundleView.OWNED_LINE
		elseif exclusive == count then
			value = "Every piece is sold only in this bundle. No saving is claimed."
		else
			value = "Some pieces are also sold apart. No saving is claimed."
		end
	end
	return {
		rows = rows,
		count = count,
		ownedCount = bundle.ownedCount,
		exclusiveCount = exclusive,
		countLine = countLine,
		valueLine = value :: string,
	}
end

export type Slip = { kicker: string, name: string, line: string, stamp: string? }

-- The paper slip: the pieces, what the player already owns, a saving only if the server gave the
-- separate total. Never the price (ONE price per view, on the ticket).
function ShopBundleView.slip(bundle: Bundle): Slip
	local names: { string } = {}
	for _, piece in bundle.items do
		table.insert(names, if piece.owned then piece.name .. " (owned)" else piece.name)
	end
	local parts: { string } = { "Includes " .. table.concat(names, ", ") .. "." }
	if bundle.owned then
		parts = { ShopBundleView.OWNED_LINE }
	elseif bundle.partiallyOwned then
		table.insert(parts, string.format("You own %d of %d.", bundle.ownedCount, bundle.itemCount))
	end
	local value = ShopBundleView.valueLine(bundle)
	if value then
		table.insert(parts, value)
	end
	if not bundle.owned then
		table.insert(
			parts,
			if ShopBundleView.forSale(bundle)
				then ShopBundleView.PREMIUM_LINE
				elseif bundle.partiallyOwned then ShopBundleView.PARTIAL_LINE
				else ShopBundleView.COMING_SOON_LINE
		)
	end
	return {
		kicker = ShopBundleView.KICKER,
		name = bundle.name,
		line = table.concat(parts, " "),
		stamp = if bundle.owned
			then ShopBundleView.OWNED_STAMP
			elseif ShopBundleView.forSale(bundle) then ShopBundleView.PREMIUM_STAMP
			else nil,
	}
end

export type Ticket = {
	state: "buy" | "busy",
	action: "robuxBuy",
	currency: "robux",
	priceText: string,
	label: string,
	enabled: boolean,
	owned: boolean,
}

-- The Robux ticket, or nil when nothing can be bought (fully owned, or no product here).
function ShopBundleView.ticket(bundle: Bundle, busy: boolean): Ticket?
	if not ShopBundleView.forSale(bundle) then
		return nil
	end
	return {
		state = if busy then "busy" else "buy",
		action = "robuxBuy",
		currency = "robux",
		priceText = group(bundle.robuxPrice),
		label = if busy then "WAITING" else "BUY",
		enabled = not busy,
		owned = false,
	}
end

return table.freeze(ShopBundleView)
