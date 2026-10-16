--!strict
-- The pure core of Robux -> Coins pack receipts (docs/architecture/LAUNCH_STORE.md). It maps a
-- Developer Product id to a grant and applies it to a loaded profile, idempotently by PurchaseId:
--
--   * a receipt is recorded under `robux:<PurchaseId>` in Store.Receipts AND under the ledger key
--     `purchase:<PurchaseId>` (the same key Platform/PurchaseEntitlements uses), so Roblox
--     re-delivering a receipt, a crash between grant and save, or two code paths can never pay twice;
--   * the product table comes from CoinPacks, and only packs with a REAL productId (> 0) are
--     sellable. Every shipped pack has productId 0 (final review pending), so the table is empty
--     and nothing is ever granted by default;
--   * Coins from a pack are ordinary Coins: no gameplay power, no Mastery.
--
-- The caller (Platform/ReceiptRouter) owns "profile not loaded -> NotProcessedYet" and "granted
-- only after the save"; this module only mutates the profile it is handed.

local Shared = script.Parent.Parent
local CoinPacks = require(Shared.Economy.CoinPacks)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Pack = CoinPacks.Pack
export type Receipt = { PlayerId: number, ProductId: number, PurchaseId: string }
export type ProductMap = { [number]: Pack }

-- A hard ceiling per pack, so a typo in pack data cannot mint an economy event.
local MAX_PACK_COINS = 50000

export type Outcome = {
	ok: boolean,
	reason: string?, -- "badReceipt" | "unknownProduct" | "badPack"
	replay: boolean?, -- the receipt was already applied; nothing changed
	coins: number?, -- Coins granted now
	pack: string?,
}

local CoinPackReceipts = {}

CoinPackReceipts.MAX_PACK_COINS = MAX_PACK_COINS

function CoinPackReceipts.receiptKey(purchaseId: string): string
	return "robux:" .. purchaseId
end

function CoinPackReceipts.ledgerKey(purchaseId: string): string
	return "purchase:" .. purchaseId
end

-- productId -> pack, for packs that have a real product id. Pack ids 0 (placeholders) are skipped.
function CoinPackReceipts.productMap(packs: { Pack }?): ProductMap
	local map: ProductMap = {}
	for _, pack in packs or CoinPacks.PACKS do
		if pack.productId > 0 then
			map[pack.productId] = pack
		end
	end
	return map
end

-- Problems with pack data (checked when a map is installed).
function CoinPackReceipts.validate(packs: { Pack }): { string }
	local problems = {}
	local seenProduct: { [number]: string } = {}
	local seenId: { [string]: boolean } = {}
	for _, pack in packs do
		if seenId[pack.id] then
			table.insert(problems, pack.id .. ": duplicate pack id")
		end
		seenId[pack.id] = true
		if
			math.floor(pack.coins) ~= pack.coins
			or pack.coins < 1
			or pack.coins > MAX_PACK_COINS
		then
			table.insert(problems, pack.id .. ": coins out of range")
		end
		if math.floor(pack.robux) ~= pack.robux or pack.robux < 1 then
			table.insert(problems, pack.id .. ": robux must be a positive integer")
		end
		if pack.productId > 0 then
			if seenProduct[pack.productId] then
				table.insert(
					problems,
					pack.id .. ": product id shared with " .. seenProduct[pack.productId]
				)
			end
			seenProduct[pack.productId] = pack.id
		end
	end
	return problems
end

function CoinPackReceipts.applied(profile: ProfileSchema.Profile, purchaseId: string): boolean
	return profile.Store.Receipts[CoinPackReceipts.receiptKey(purchaseId)] ~= nil
		or RewardLedger.has(profile, CoinPackReceipts.ledgerKey(purchaseId))
end

-- Applies a receipt to the profile once. Unknown products and malformed receipts change nothing.
function CoinPackReceipts.apply(
	profile: ProfileSchema.Profile,
	products: ProductMap,
	receipt: Receipt,
	now: number
): Outcome
	local purchaseId = receipt.PurchaseId
	if typeof(purchaseId) ~= "string" or #purchaseId == 0 or #purchaseId > 100 then
		return { ok = false, reason = "badReceipt" }
	end
	local pack = products[receipt.ProductId]
	if not pack then
		return { ok = false, reason = "unknownProduct" }
	end
	if math.floor(pack.coins) ~= pack.coins or pack.coins < 1 or pack.coins > MAX_PACK_COINS then
		return { ok = false, reason = "badPack" }
	end
	if CoinPackReceipts.applied(profile, purchaseId) then
		return { ok = true, replay = true, pack = pack.id }
	end
	-- Ledger first (the only step that can refuse), then the receipt record.
	if
		not RewardLedger.grant(
			profile,
			CoinPackReceipts.ledgerKey(purchaseId),
			"purchase",
			{ coins = pack.coins },
			now
		)
	then
		return { ok = true, replay = true, pack = pack.id }
	end
	profile.Store.Receipts[CoinPackReceipts.receiptKey(purchaseId)] =
		{ Result = "granted", At = now, Kind = "coinPack", Ref = pack.id }
	return { ok = true, replay = false, coins = pack.coins, pack = pack.id }
end

return table.freeze(CoinPackReceipts)
