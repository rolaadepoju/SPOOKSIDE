--!strict
-- Receipt processing for developer products (MarketplaceService.ProcessReceipt). The ONLY path
-- that can grant a purchased entitlement: a client pressing Buy only opens Roblox's own prompt,
-- and Roblox calls the server with a receipt. Battle Pass PremiumOwned and purchased cosmetics
-- are written here and nowhere else.
--
-- Rules:
--   * product ids come from server config (`products`), never from code constants or clients;
--     the default catalog is EMPTY until real products exist;
--   * idempotent by PurchaseId (ledger key `purchase:<PurchaseId>`): Roblox may deliver a
--     receipt more than once;
--   * "granted" is returned only after the profile save succeeded, otherwise Roblox retries;
--   * no product may grant gameplay power (RewardClaim refuses attacks; there is no field for
--     RP, stats or multipliers).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BattlePass = require(Shared.Seasons.BattlePass)
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local Ports = require(script.Parent.Ports)

-- `passId`: the pass a premium product belongs to (Seasons/PassCatalog), never "the current one".
-- `bundleId` + `bundleVersion`: the immutable bundle manifest a bundle product sells.
export type Product = {
	kind: "battlePassPremium" | "cosmetics" | "bundle",
	cosmetics: { string }?,
	passId: string?,
	bundleId: string?,
	bundleVersion: number?,
}

export type Receipt = {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
}

export type Decision = "granted" | "notProcessed"

-- Server facts the grant needs.
export type Environment = {
	products: { [number]: Product },
	currentPass: BattlePass.Pass?, -- the active season's pass
	passDef: PassCatalog.Definition?,
	passWindow: PassCatalog.Window?,
	isCosmetic: (id: string) -> boolean, -- catalog check
}

local PurchaseEntitlements = {}

-- Purchases already counted by analytics, per server context (weak): a save that failed and was
-- re-delivered is counted once, when it is finally acknowledged, and never again after that.
local counted: { [any]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

function PurchaseEntitlements.key(purchaseId: string): string
	return "purchase:" .. purchaseId
end

-- Problems with a product catalog (run when config loads).
function PurchaseEntitlements.validate(
	products: { [number]: Product },
	isCosmetic: (string) -> boolean
): { string }
	local problems = {}
	for productId, product in products do
		if
			typeof(productId) ~= "number"
			or productId <= 0
			or math.floor(productId) ~= productId
		then
			table.insert(problems, "bad product id " .. tostring(productId))
		end
		if product.kind == "cosmetics" then
			local ids: { string } = product.cosmetics or {}
			if #ids == 0 then
				table.insert(problems, productId .. ": no cosmetics")
			end
			for _, id in ids do
				if not isCosmetic(id) then
					table.insert(problems, productId .. ": unknown cosmetic " .. id)
				end
			end
		elseif product.kind == "battlePassPremium" then
			if product.passId and not PassCatalog.get(product.passId) then
				table.insert(problems, productId .. ": unknown pass " .. product.passId)
			end
		elseif product.kind == "bundle" then
			if not BundleCatalog.get(product.bundleId or "", product.bundleVersion) then
				table.insert(problems, productId .. ": unknown bundle")
			end
		else
			table.insert(problems, productId .. ": unknown kind")
		end
	end
	return problems
end

function PurchaseEntitlements.process(
	ctx: Ports.Context,
	env: Environment,
	receipt: Receipt
): (Decision, string?)
	local purchaseId = receipt.PurchaseId
	if typeof(purchaseId) ~= "string" or #purchaseId == 0 or #purchaseId > 100 then
		return "notProcessed", "badReceipt"
	end
	local product = env.products[receipt.ProductId]
	if not product then
		return "notProcessed", "unknownProduct"
	end
	local profile, readOnly = ctx.profiles.get(receipt.PlayerId)
	if not profile or readOnly then
		return "notProcessed", "profileNotLoaded" -- Roblox retries when the player is back
	end
	local key = PurchaseEntitlements.key(purchaseId)
	local reason: string? = nil

	if not RewardLedger.has(profile, key) then
		local ok = ctx.profiles.update(receipt.PlayerId, function(p)
			if product.kind == "battlePassPremium" then
				local def = if product.passId then PassCatalog.get(product.passId) else nil
				if def then
					-- The product's own pass, whether or not it is still running (a delayed
					-- receipt for an ended pass still grants what was earned on it).
					local now = ctx.clock.now()
					local window = env.passWindow
					local ended = env.passDef ~= nil
						and env.passDef.id == def.id
						and window ~= nil
						and now >= window.endsAt
					PassCatalog.grantPremium(p, def, purchaseId, nil, now, ended)
				else
					-- Legacy product without a pass id: only the running pass, as before.
					local pass = env.currentPass
					if not pass then
						reason = "noActivePass"
						return nil
					end
					BattlePass.grantPremium(p, pass, purchaseId, ctx.clock.now())
				end
			elseif product.kind == "bundle" then
				local bundle = BundleCatalog.get(product.bundleId or "", product.bundleVersion)
				if not bundle then
					reason = "unknownBundle"
					return nil
				end
				-- Every listed piece of THIS version; pieces already owned are a no-op, and the
				-- purchase is never discarded because ownership changed after the prompt.
				local result = RewardClaim.grant(
					p,
					key,
					"purchase",
					{ cosmetics = table.clone(bundle.items) },
					ctx.clock.now()
				)
				if not result.ok and result.reason ~= "alreadyClaimed" then
					reason = result.reason
				end
			else
				local ids: { string } = product.cosmetics or {}
				for _, id in ids do
					if not env.isCosmetic(id) then
						reason = "unknownCosmetic"
						return nil
					end
				end
				local result =
					RewardClaim.grant(p, key, "purchase", { cosmetics = ids }, ctx.clock.now())
				if not result.ok and result.reason ~= "alreadyClaimed" then
					reason = result.reason
				end
			end
			return nil
		end)
		if not ok then
			return "notProcessed", "profileNotLoaded"
		end
		if reason then
			return "notProcessed", reason
		end
	end
	if not ctx.profiles.commit(receipt.PlayerId) then
		return "notProcessed", "saveFailed"
	end
	-- Analytics is reported AFTER the decision is final and can never change it, and once per
	-- purchase: a re-delivery of an already granted receipt is re-acknowledged, not re-counted.
	local book = counted[ctx]
	if not book then
		book = {}
		counted[ctx] = book
	end
	if not book[purchaseId] then
		book[purchaseId] = true
		pcall(ctx.analytics.emit, "purchase_granted", {
			userId = receipt.PlayerId,
			productKind = product.kind,
		})
	end
	return "granted", nil
end

return table.freeze(PurchaseEntitlements)
