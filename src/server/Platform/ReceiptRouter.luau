--!strict
-- Routes a Developer Product receipt (MarketplaceService.ProcessReceipt) to the module that owns
-- the product: Battle Pass / cosmetic products to Platform/PurchaseEntitlements, launch Coin packs
-- to Meta/CoinPackReceipts. Roblox allows ONE ProcessReceipt callback, so this is the single
-- entry the platform binds.
--
-- Rules:
--   * the decision is "granted" only AFTER the profile save succeeded; anything else is
--     "notProcessed" and Roblox retries. A profile that is not loaded (the player left, or is
--     still loading) is "notProcessed", never a grant to nowhere;
--   * an unknown product id is "notProcessed" (it is not ours to acknowledge);
--   * a re-delivered receipt (same PurchaseId) never pays twice, and is re-acknowledged only once
--     the earlier grant is saved;
--   * the launch pack path is bound ONLY when the `launchReceipts` flag is on (default OFF) and a
--     pack has a real productId. Every shipped productId is 0, so nothing is bound and nothing
--     calls MarketplaceService.
-- docs/architecture/LAUNCH_STORE.md

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CoinPackReceipts = require(Shared.Meta.CoinPackReceipts)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Ports = require(script.Parent.Ports)
local PurchaseEntitlements = require(script.Parent.PurchaseEntitlements)

export type Decision = PurchaseEntitlements.Decision
export type Receipt = PurchaseEntitlements.Receipt

local ReceiptRouter = {}

ReceiptRouter.FLAG = "launchReceipts"

-- The launch product table: empty unless the flag is on. (Packs with productId 0 never map.)
function ReceiptRouter.launchProducts(
	flags: FeatureFlags.Flags,
	packs: { CoinPackReceipts.Pack }?
): CoinPackReceipts.ProductMap
	if flags[ReceiptRouter.FLAG] ~= true then
		return {}
	end
	return CoinPackReceipts.productMap(packs)
end

-- Whether the platform should take over ProcessReceipt in this place.
function ReceiptRouter.shouldBind(
	env: PurchaseEntitlements.Environment,
	launchProducts: CoinPackReceipts.ProductMap
): boolean
	return next(env.products) ~= nil or next(launchProducts) ~= nil
end

local function processPack(
	ctx: Ports.Context,
	products: CoinPackReceipts.ProductMap,
	receipt: Receipt
): (Decision, string?)
	local userId = receipt.PlayerId
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile or readOnly then
		return "notProcessed", "profileNotLoaded"
	end
	local outcome: CoinPackReceipts.Outcome? = nil
	local ok = ctx.profiles.update(userId, function(live)
		outcome = CoinPackReceipts.apply(live, products, receipt, ctx.clock.now())
		return nil
	end)
	local result = outcome :: CoinPackReceipts.Outcome?
	if not ok or not result then
		return "notProcessed", "profileNotLoaded"
	end
	if not result.ok then
		return "notProcessed", result.reason
	end
	-- Acknowledge only what is saved (a replay re-saves, in case the first save never landed).
	if not ctx.profiles.commit(userId) then
		return "notProcessed", "saveFailed"
	end
	if not result.replay then
		ctx.analytics.emit("purchase_granted", { userId = userId, productKind = "coinPack" })
	end
	return "granted", nil
end

function ReceiptRouter.process(
	ctx: Ports.Context,
	env: PurchaseEntitlements.Environment,
	launchProducts: CoinPackReceipts.ProductMap,
	receipt: Receipt
): (Decision, string?)
	if env.products[receipt.ProductId] then
		return PurchaseEntitlements.process(ctx, env, receipt)
	end
	if launchProducts[receipt.ProductId] then
		return processPack(ctx, launchProducts, receipt)
	end
	return "notProcessed", "unknownProduct"
end

return table.freeze(ReceiptRouter)
