--!strict
-- The Coins tab of the Curiosity Shop (docs/architecture/LAUNCH_STORE.md): the Robux Coin packs
-- and the purchase flow's states. Pure; the client screen (Screens/Hub/CoinShopPanel) only draws
-- it and calls MarketplaceService.
--
--   Packs      come from Economy/CoinPacks, the single source of truth for names, Coins, Robux and
--              Developer Product ids. Nothing here hard-codes a number or an id.
--   Gate       `store.coins` in the Hub view: the server says so only while launchStore AND
--              launchReceipts are on, i.e. while ProcessReceipt is bound.
--   Coins      are NEVER awarded or shown on the prompt result. `PromptProductPurchaseFinished`
--              only moves the flow to WAITING FOR THE RECEIPT. The flow is CONFIRMED by exactly
--              two things the server produces after its save: the `store.coinsGranted` push, or a
--              published Coin balance above the one seen when the prompt opened.

--   Labels     HONEST, COMPUTED FROM THE PACK DATA, never asserted (`CoinShopView.labels`):
--                BEST VALUE    the pack with the most Coins per Robux (ties: the larger pack);
--                ROSTER VALUE  the single pack that is the CHEAPEST Robux route to the whole Coin
--                              roster (every LaunchCatalogPricing.COIN_MONSTERS at MONSTER_COINS),
--                              and only when one pack alone covers it at that minimum;
--                MOST POPULAR  only for `MOST_POPULAR_PACK`, which stays nil: SPOOKSIDE has no
--                              purchase data yet, so no pack may claim it (set it only from real
--                              purchase_granted counts, and document the source).
--              No discount, no "% OFF", no strike-through price, no "was" price, no Coins-per-Robux
--              number on screen: every pack shows its own Coins and its own Robux price, nothing else.

local Shared = script.Parent.Parent
local CoinPacks = require(Shared.Economy.CoinPacks)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local ProductIds = require(Shared.Economy.ProductIds)
local UiLayout = require(script.Parent.UiLayout)

local CoinShopView = {}

export type Tile = {
	id: string, -- the CoinPacks id (POCKET ...)
	name: string,
	coins: number,
	coinsText: string, -- "300 Coins"
	robux: number,
	priceText: string, -- "49 Robux"
	productId: number, -- from CoinPacks (this universe); the client passes it to MarketplaceService
	labels: { string }, -- the computed honest labels, in display order (may be empty)
	note: string?, -- the first label ("Best value", "Roster value"), or nil
	labelLine: string?, -- one plain sentence that says WHY the first label is true
}

export type View = {
	open: boolean,
	balance: number?,
	tiles: { Tile },
	note: string?,
}

export type Phase = "idle" | "prompting" | "waiting" | "confirmed" | "cancelled" | "failed"

export type Flow = {
	phase: Phase,
	packId: string?,
	baseline: number?, -- the Coin balance seen when the prompt opened
	coins: number?, -- the Coins of the confirmed pack
	message: string,
}

CoinShopView.BEST_VALUE = "Best value"
CoinShopView.ROSTER_VALUE = "Roster value"
CoinShopView.MOST_POPULAR = "Most popular"
-- The pack that may say MOST POPULAR. nil: there is no purchase data yet, so no pack claims it.
CoinShopView.MOST_POPULAR_PACK = nil :: string?
CoinShopView.BEST_VALUE_LINE = "The most Coins for the price of any pack on the counter."
CoinShopView.CLOSED_NOTE = "The Coin counter is shut."
CoinShopView.TITLE = "Coins"
CoinShopView.INTRO = "Coins are for monsters and looks. They never change how a match plays."

CoinShopView.MESSAGES = table.freeze({
	idle = "",
	prompting = "Opening the purchase window...",
	waiting = "Waiting for the receipt. Your Coins arrive in a moment.",
	slow = "Still waiting for the receipt. Your Coins are added the moment it clears.",
	cancelled = "Purchase cancelled. Nothing changed.",
	failed = "The purchase did not go through. Nothing changed. Try again in a moment.",
} :: { [string]: string })

-- After this many seconds in WAITING the words change (the state does not: the receipt can still
-- land, and only the server can say so).
CoinShopView.SLOW_SECONDS = 20

local function titleCase(id: string): string
	return string.upper(string.sub(id, 1, 1)) .. string.lower(string.sub(id, 2))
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

-- The pack with the most Coins per Robux (ties: the larger pack), or nil. Compared by cross
-- multiplication, so no rounding can pick the wrong pack.
function CoinShopView.bestValue(packs: { ProductIds.Pack }): string?
	local best: ProductIds.Pack? = nil
	for _, pack in packs do
		if not best or pack.coins * best.robux >= best.coins * pack.robux then
			best = pack
		end
	end
	return best and best.id
end

-- The Coins that buy every Coin monster once (LaunchCatalogPricing: six at a flat price).
function CoinShopView.rosterCoins(): number
	return #LaunchCatalogPricing.COIN_MONSTERS * LaunchCatalogPricing.MONSTER_COINS
end

-- The fewest Robux that buy at least `target` Coins with any mix of `packs` (each pack may be
-- bought more than once), or math.huge when there is no pack.
function CoinShopView.cheapestRobuxFor(packs: { ProductIds.Pack }, target: number): number
	if target <= 0 then
		return 0
	end
	local best = table.create(target + 1, math.huge)
	best[1] = 0
	for coins = 1, target do
		for _, pack in packs do
			local from = math.max(0, coins - pack.coins)
			best[coins + 1] = math.min(best[coins + 1], best[from + 1] + pack.robux)
		end
	end
	return best[target + 1]
end

-- The single pack that is the cheapest Robux route to the whole Coin roster on its own (the
-- smallest such pack), or nil when no single pack does it at the minimum.
function CoinShopView.rosterValue(packs: { ProductIds.Pack }, target: number?): string?
	local need = target or CoinShopView.rosterCoins()
	local cheapest = CoinShopView.cheapestRobuxFor(packs, need)
	local pick: ProductIds.Pack? = nil
	for _, pack in packs do
		if pack.coins >= need and pack.robux == cheapest then
			if not pick or pack.robux < pick.robux then
				pick = pack
			end
		end
	end
	return pick and pick.id
end

-- Every computed label per pack id, in display order (BEST VALUE, ROSTER VALUE, MOST POPULAR).
-- Labels need a choice: a single pack never carries one.
function CoinShopView.labels(packs: { ProductIds.Pack }): { [string]: { string } }
	local out: { [string]: { string } } = {}
	for _, pack in packs do
		out[pack.id] = {}
	end
	if #packs < 2 then
		return out
	end
	local best = CoinShopView.bestValue(packs)
	if best then
		table.insert(out[best], CoinShopView.BEST_VALUE)
	end
	local roster = CoinShopView.rosterValue(packs)
	if roster then
		table.insert(out[roster], CoinShopView.ROSTER_VALUE)
	end
	local popular = CoinShopView.MOST_POPULAR_PACK
	if popular and out[popular] then
		table.insert(out[popular], CoinShopView.MOST_POPULAR)
	end
	return out
end

-- The plain sentence behind a label (numbers from the data, never a Coins-per-Robux figure).
function CoinShopView.labelLine(label: string?): string?
	if label == CoinShopView.BEST_VALUE then
		return CoinShopView.BEST_VALUE_LINE
	elseif label == CoinShopView.ROSTER_VALUE then
		return string.format(
			"Enough Coins for all %d Coin monsters (%s Coins).",
			#LaunchCatalogPricing.COIN_MONSTERS,
			group(CoinShopView.rosterCoins())
		)
	end
	return nil
end

-- The tiles, in the CoinPacks order (all five: the shop's picture shows the whole ladder). `packs`
-- is injectable for specs.
function CoinShopView.tiles(packs: { CoinPacks.Pack }?): { Tile }
	local list = packs or CoinPacks.PACKS
	local labels = CoinShopView.labels(list)
	local out: { Tile } = {}
	for _, pack in list do
		local own = labels[pack.id] or {}
		table.insert(out, {
			id = pack.id,
			name = titleCase(pack.id),
			coins = pack.coins,
			coinsText = group(pack.coins) .. " Coins",
			robux = pack.robux,
			priceText = group(pack.robux) .. " Robux",
			productId = pack.productId,
			labels = own,
			note = own[1],
			labelLine = CoinShopView.labelLine(own[1]),
		})
	end
	return out
end

-- The tiles that are FOR SALE in this universe (a real product id), with labels computed over
-- those packs only. A pack whose id is 0 here is hidden.
function CoinShopView.sellableTiles(packs: { CoinPacks.Pack }?): { Tile }
	return CoinShopView.tiles(ProductIds.sellable(packs or CoinPacks.PACKS))
end

function CoinShopView.find(view: View, packId: string): Tile?
	for _, tile in view.tiles do
		if tile.id == packId then
			return tile
		end
	end
	return nil
end

-- The Coins tab from the Hub view. Closed unless the server says `store.coins` AND at least one
-- pack is for sale in this universe; only the packs for sale are tiles.
function CoinShopView.build(state: { [string]: any }?, packs: { CoinPacks.Pack }?): View
	local store = if state and typeof(state.store) == "table" then state.store else nil
	local tiles = CoinShopView.sellableTiles(packs)
	if not (store and store.coins == true) or #tiles == 0 then
		return { open = false, tiles = {}, note = CoinShopView.CLOSED_NOTE }
	end
	local profile = if state and typeof(state.profile) == "table" then state.profile else nil
	local coins = profile and profile.coins
	return {
		open = true,
		balance = if typeof(coins) == "number" then coins else nil,
		tiles = tiles,
	}
end

-- The purchase flow ----------------------------------------------------------------------------

function CoinShopView.idle(): Flow
	return { phase = "idle", message = CoinShopView.MESSAGES.idle }
end

-- Whether a pack may be pressed now (never while a purchase is in flight).
function CoinShopView.canBuy(flow: Flow): boolean
	return flow.phase ~= "prompting" and flow.phase ~= "waiting"
end

-- A pack was pressed. `balance` is the Coin balance on screen now (the baseline for confirmation).
function CoinShopView.begin(flow: Flow, packId: string, balance: number?): Flow
	if not CoinShopView.canBuy(flow) then
		return flow
	end
	return {
		phase = "prompting",
		packId = packId,
		baseline = balance,
		message = CoinShopView.MESSAGES.prompting,
	}
end

-- MarketplaceService.PromptProductPurchaseFinished(isPurchased). A true value means Roblox took
-- the purchase, NOT that the Coins arrived: the flow only waits for the receipt.
function CoinShopView.promptFinished(flow: Flow, isPurchased: boolean): Flow
	if flow.phase ~= "prompting" then
		return flow -- already confirmed by the server's push, or not ours
	end
	if isPurchased then
		return {
			phase = "waiting",
			packId = flow.packId,
			baseline = flow.baseline,
			message = CoinShopView.MESSAGES.waiting,
		}
	end
	return { phase = "cancelled", message = CoinShopView.MESSAGES.cancelled }
end

-- The prompt call itself errored (no prompt opened).
function CoinShopView.promptFailed(flow: Flow): Flow
	if flow.phase ~= "prompting" then
		return flow
	end
	return { phase = "failed", message = CoinShopView.MESSAGES.failed }
end

local function confirmed(flow: Flow, packId: string?, coins: number?): Flow
	local text = if coins then "+" .. group(coins) .. " Coins. Thank you." else "Coins added."
	return { phase = "confirmed", packId = packId or flow.packId, coins = coins, message = text }
end

-- The server's `store.coinsGranted { packId, coins }` push (sent after the save). Confirms a
-- purchase in flight; a push with no purchase in flight (an earlier receipt re-delivered) is not a
-- result of this screen's flow and leaves it alone.
function CoinShopView.granted(flow: Flow, push: any): Flow
	if flow.phase ~= "prompting" and flow.phase ~= "waiting" then
		return flow
	end
	if typeof(push) ~= "table" or typeof(push.packId) ~= "string" then
		return flow
	end
	if flow.packId ~= nil and push.packId ~= flow.packId then
		return flow
	end
	local coins = if typeof(push.coins) == "number" then push.coins else nil
	return confirmed(flow, push.packId, coins)
end

-- A freshly published Coin balance (query.hub). Confirms only a purchase the player has already
-- paid for (WAITING) and only when the balance rose above the baseline.
function CoinShopView.balanceSeen(flow: Flow, balance: number?, packs: { CoinPacks.Pack }?): Flow
	if flow.phase ~= "waiting" or typeof(balance) ~= "number" then
		return flow
	end
	local baseline = flow.baseline
	if baseline == nil or balance <= baseline then
		return flow
	end
	local pack = flow.packId
		and CoinShopView.find({ open = true, tiles = CoinShopView.tiles(packs) }, flow.packId)
	return confirmed(flow, flow.packId, if pack then pack.coins else balance - baseline)
end

-- The words while waiting: they soften after SLOW_SECONDS. Other phases keep their message.
function CoinShopView.words(flow: Flow, waitedSeconds: number): string
	if flow.phase == "waiting" and waitedSeconds >= CoinShopView.SLOW_SECONDS then
		return CoinShopView.MESSAGES.slow
	end
	return flow.message
end

-- Layout ---------------------------------------------------------------------------------------

export type Layout = {
	panel: UiLayout.Rect, -- the whole Coins page
	intro: UiLayout.Rect, -- balance and one plain line
	status: UiLayout.Rect, -- the purchase flow's calm message
	list: UiLayout.Rect, -- the scrolling pack rows
	rowH: number,
	buy: { w: number, h: number }, -- the price button inside a row
}

local function rect(x: number, y: number, w: number, h: number): UiLayout.Rect
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

-- The Coins page over the shop's body area (`panel` from StoreView.layout).
function CoinShopView.layout(c: UiLayout.Canvas, panel: UiLayout.Rect): Layout
	local compact = c.h < 760
	local minTouch = if c.touch then math.ceil(UiLayout.TOUCH_MIN / c.s) else 0
	local pad = if compact then 12 else 20
	local introH = if compact then 40 else 56
	local statusH = if compact then 32 else 40
	local rowH = math.max(if compact then 72 else 92, minTouch + 16)
	local buyH = math.max(if compact then 52 else 56, minTouch)
	local buyW = math.min(220, math.max(140, math.floor(panel.w * 0.28)))
	local inner = rect(panel.x + pad, panel.y + pad, panel.w - 2 * pad, panel.h - 2 * pad)
	local intro = rect(inner.x, inner.y, inner.w, introH)
	local status = rect(inner.x, inner.y + inner.h - statusH, inner.w, statusH)
	local listY = intro.y + intro.h + pad
	local list = rect(inner.x, listY, inner.w, status.y - pad - listY)
	return {
		panel = panel,
		intro = intro,
		status = status,
		list = list,
		rowH = rowH,
		buy = { w = buyW, h = buyH },
	}
end

function CoinShopView.layoutProblems(c: UiLayout.Canvas, l: Layout): { string }
	local problems = {}
	local items: { UiLayout.Item } = {
		{ name = "intro", rect = l.intro },
		{ name = "list", rect = l.list },
		{ name = "status", rect = l.status },
	}
	for _, p in UiLayout.problems(c, items, true) do
		table.insert(problems, p)
	end
	if l.list.h < l.rowH then
		table.insert(problems, "the pack list is shorter than one row")
	end
	if l.buy.h > l.rowH then
		table.insert(problems, "the price button is taller than its row")
	end
	if c.touch and math.min(l.buy.w, l.buy.h) * c.s < UiLayout.TOUCH_MIN - 0.01 then
		table.insert(problems, "the price button is under the touch minimum")
	end
	return problems
end

return table.freeze(CoinShopView)
