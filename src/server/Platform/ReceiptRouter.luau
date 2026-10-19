--!strict
-- Routes a Developer Product receipt (MarketplaceService.ProcessReceipt) to the module that owns
-- the product: Battle Pass / cosmetic products to Platform/PurchaseEntitlements, launch Coin packs
-- to Meta/CoinPackReceipts. Roblox allows ONE ProcessReceipt callback, so this is the single
-- entry the platform binds.
--
-- Rules:
--   * PurchaseGranted is answered ONLY after all of: the product is recognised; the player's
--     profile is resolved and writable; the receipt is new, or already granted AND (re)saved;
--     the grant is applied; the profile is durably committed (ProfileService.commit, with
--     retries); the ledger records the completion (CoinPackReceipts writes ledger + receipt in the
--     same update). Anything else is NotProcessedYet and Roblox re-delivers;
--   * a profile that is not loaded (the player left, or is still loading) is "notProcessed",
--     never a grant to nowhere. For a player who IS here the callback waits a bounded time for the
--     profile first (it may yield). Roblox retries a NotProcessedYet receipt on the player's next
--     join and on later receipt deliveries, NOT on a timer, so a receipt that missed can stay
--     pending until a rejoin;
--   * an unknown product id is "notProcessed" (it is not ours to acknowledge);
--   * a re-delivered receipt (same PurchaseId) never pays twice, and is re-acknowledged only once
--     the earlier grant is saved;
--   * the launch pack path is bound ONLY when the `launchReceipts` flag is on (ON for launch; the
--     live config can switch it off) and a pack has a real productId FOR THIS UNIVERSE
--     (Economy/ProductIds). A universe whose ids are all 0 (production until the lead creates the
--     products) maps nothing, so its receipts are "unknownProduct" -> NotProcessedYet, logged;
--   * premium (Robux) cosmetics join the Product table through `cosmeticProducts` (FINAL art,
--     ROBUX acquisition, a real id for this universe) and are granted by PurchaseEntitlements;
--   * after the decision it pushes `store.coinsGranted` to the buyer (the Coins tab's
--     confirmation) and emits analytics. Both run in pcall AFTER the decision and can never
--     change it; a push that arrives before the shop UI exists is ignored by the client;
--   * `handle` is the ProcessReceipt body: it never throws (any error is NotProcessedYet) and
--     logs one structured line per attempt.
-- docs/architecture/LAUNCH_STORE.md

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CoinPackReceipts = require(Shared.Meta.CoinPackReceipts)
local DevTestGate = require(Shared.Flags.DevTestGate)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local ProductIds = require(Shared.Economy.ProductIds)
local Ports = require(script.Parent.Ports)
local PurchaseEntitlements = require(script.Parent.PurchaseEntitlements)

export type Decision = PurchaseEntitlements.Decision
export type Receipt = PurchaseEntitlements.Receipt

-- One structured record per attempt. No secrets: ids, counts and flags only.
export type Attempt = {
	purchaseId: string,
	productId: number,
	playerId: number?,
	coins: number?,
	profileLoaded: boolean,
	duplicate: boolean,
	grantApplied: boolean,
	saveOk: boolean,
	decision: Decision,
	reason: string?,
}

export type Options = {
	-- Gets the structured log line (one per attempt).
	log: ((line: string) -> ())?,
	-- With `sleep`, a receipt for a player who IS here but whose profile is still loading waits up
	-- to `waitSeconds` for it (the callback may yield) before answering NotProcessedYet.
	waitSeconds: number?,
	sleep: ((seconds: number) -> ())?,
}

local ReceiptRouter = {}

ReceiptRouter.FLAG = "launchReceipts"
-- The push topic (PlatformPush) that confirms a saved Coin-pack grant to the buyer's client.
ReceiptRouter.PUSH_COINS_GRANTED = "store.coinsGranted"
-- The push topic that confirms a saved premium (Robux) cosmetic grant: { items }.
ReceiptRouter.PUSH_COSMETIC_GRANTED = "store.cosmeticGranted"
-- Seconds a receipt waits for a still-loading profile of a present player. TUNABLE.
ReceiptRouter.PROFILE_WAIT_SECONDS = 8
ReceiptRouter.PROFILE_WAIT_STEP = 0.5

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

-- The premium (Robux) cosmetic products of this universe, in the PurchaseEntitlements shape
-- (kind "cosmetics"): empty unless `launchReceipts` is on. An item joins ONLY when all hold:
--   * it is a LaunchCatalog item acquired with ROBUX (never a Mastery reward, never a crate item);
--   * its art is FINAL (uploaded under RolaWorks and assembled; a PLANNED/AUTHORED item never sells);
--   * its monster is not behind a closed DEV gate (Flags/DevTestGate);
--   * Economy/ProductIds has a real product id for it in `universe` (0 = hidden, nothing maps).
--   `idOf` is injectable for specs (default: this universe's id from Economy/ProductIds).
function ReceiptRouter.cosmeticProducts(
	flags: FeatureFlags.Flags,
	catalog: LaunchCatalog.Catalog?,
	idOf: ((itemId: string) -> number)?
): { [number]: PurchaseEntitlements.Product }
	local map: { [number]: PurchaseEntitlements.Product } = {}
	if flags[ReceiptRouter.FLAG] ~= true then
		return map
	end
	local where = ProductIds.currentUniverse()
	local lookup = idOf
		or function(itemId: string): number
			return ProductIds.cosmetic(where, itemId)
		end
	for _, item in (catalog or LaunchCatalog.DEFAULT).items do
		if
			not LaunchCatalog.has(item, "ROBUX")
			or LaunchCatalog.has(item, "MASTERY")
			or item.crateEligible
			or not CosmeticReadiness.isFinished(item)
		then
			continue
		end
		local def = if item.monsterId then MonsterCatalog.get(item.monsterId) else nil
		if def and def.devOnly == true and not DevTestGate.open(def.featureFlag) then
			continue
		end
		local productId = lookup(item.id)
		if
			typeof(productId) == "number"
			and productId > 0
			and productId == math.floor(productId)
		then
			map[productId] = { kind = "cosmetics", cosmetics = { item.id } }
		end
	end
	return map
end

-- Pass premium and bundle products configured for this universe (Economy/ProductIds), each bound
-- to its OWN manifest (pass id; bundle id + version). Mapped whenever a product id exists, even
-- after sales close, so a delayed receipt always resolves; whether a prompt may open is the
-- shop's gate (PassCatalog.premiumSellable / BundleCatalog.offer). Empty unless launchReceipts.
function ReceiptRouter.passAndBundleProducts(
	flags: FeatureFlags.Flags,
	universe: number?
): { [number]: PurchaseEntitlements.Product }
	local map: { [number]: PurchaseEntitlements.Product } = {}
	if flags[ReceiptRouter.FLAG] ~= true then
		return map
	end
	local where = universe or ProductIds.currentUniverse()
	for _, def in PassCatalog.PASSES do
		local productId = ProductIds.pass(where, def.productKey)
		if productId > 0 then
			map[productId] = { kind = "battlePassPremium", passId = def.id }
		end
	end
	for _, bundle in BundleCatalog.BUNDLES do
		local productId = ProductIds.bundle(where, bundle.productKey)
		if productId > 0 then
			map[productId] =
				{ kind = "bundle", bundleId = bundle.id, bundleVersion = bundle.version }
		end
	end
	return map
end

-- `base` (configured products) with the premium cosmetic products added (base wins on a clash).
function ReceiptRouter.withCosmetics(
	base: { [number]: PurchaseEntitlements.Product },
	cosmetics: { [number]: PurchaseEntitlements.Product }
): { [number]: PurchaseEntitlements.Product }
	local out = table.clone(base)
	for productId, product in cosmetics do
		if out[productId] == nil then
			out[productId] = product
		end
	end
	return out
end

-- Whether the platform should take over ProcessReceipt in this place.
function ReceiptRouter.shouldBind(
	env: PurchaseEntitlements.Environment,
	launchProducts: CoinPackReceipts.ProductMap
): boolean
	return next(env.products) ~= nil or next(launchProducts) ~= nil
end

function ReceiptRouter.formatAttempt(a: Attempt): string
	return string.format(
		"[Platform] receipt purchaseId=%s productId=%s playerId=%s coins=%s profileLoaded=%s "
			.. "duplicate=%s grantApplied=%s saveOk=%s decision=%s reason=%s",
		tostring(a.purchaseId),
		tostring(a.productId),
		tostring(a.playerId),
		tostring(a.coins),
		tostring(a.profileLoaded),
		tostring(a.duplicate),
		tostring(a.grantApplied),
		tostring(a.saveOk),
		a.decision,
		tostring(a.reason)
	)
end

local function newAttempt(receipt: any): Attempt
	local isTable = typeof(receipt) == "table"
	return {
		purchaseId = if isTable and typeof(receipt.PurchaseId) == "string"
			then receipt.PurchaseId
			else "?",
		productId = if isTable and typeof(receipt.ProductId) == "number"
			then receipt.ProductId
			else -1,
		playerId = if isTable and typeof(receipt.PlayerId) == "number"
			then receipt.PlayerId
			else nil,
		coins = nil,
		profileLoaded = false,
		duplicate = false,
		grantApplied = false,
		saveOk = false,
		decision = "notProcessed",
		reason = nil,
	}
end

-- The decision only. Returns the follow-up (analytics, confirmation push) to run AFTER the
-- decision is final; the follow-up can never change it.
local function decidePack(
	ctx: Ports.Context,
	products: CoinPackReceipts.ProductMap,
	receipt: Receipt,
	options: Options,
	attempt: Attempt
): (Decision, string?, (() -> ())?)
	local userId = receipt.PlayerId
	local profile, readOnly = ctx.profiles.get(userId)
	local sleep = options.sleep
	if not profile and sleep and ctx.players.isHere(userId) then
		-- The player is here and the profile is still arriving: wait for it (bounded).
		local budget = options.waitSeconds or ReceiptRouter.PROFILE_WAIT_SECONDS
		local waited = 0
		while not profile and waited < budget and ctx.players.isHere(userId) do
			sleep(ReceiptRouter.PROFILE_WAIT_STEP)
			waited += ReceiptRouter.PROFILE_WAIT_STEP
			profile, readOnly = ctx.profiles.get(userId)
		end
	end
	if not profile or readOnly then
		return "notProcessed", "profileNotLoaded", nil
	end
	attempt.profileLoaded = true
	local outcome: CoinPackReceipts.Outcome? = nil
	local ok = ctx.profiles.update(userId, function(live)
		outcome = CoinPackReceipts.apply(live, products, receipt, ctx.clock.now())
		return nil
	end)
	local result = outcome :: CoinPackReceipts.Outcome?
	if not ok or not result then
		return "notProcessed", "profileNotWritable", nil
	end
	if not result.ok then
		return "notProcessed", result.reason, nil
	end
	local pack = products[receipt.ProductId]
	local replay = result.replay == true
	attempt.duplicate = replay
	attempt.grantApplied = not replay
	attempt.coins = pack.coins
	-- Acknowledge only what is saved (a replay re-saves, in case the first save never landed).
	if not ctx.profiles.commit(userId) then
		return "notProcessed", "saveFailed", nil
	end
	attempt.saveOk = true
	local function after()
		if not replay then
			ctx.analytics.emit("purchase_granted", { userId = userId, productKind = "coinPack" })
		end
		-- The confirmation the Coins tab waits for: sent only once the grant is SAVED, with the
		-- saved balance. A re-delivered receipt sends it again with `replay = true`; the client
		-- treats it as idempotent.
		local saved = ctx.profiles.get(userId)
		ctx.push.send(userId, ReceiptRouter.PUSH_COINS_GRANTED, {
			packId = pack.id,
			coins = pack.coins,
			balance = if saved then saved.Wallet.Coins else nil,
			replay = replay,
		})
	end
	return "granted", nil, after
end

-- Decides, logs one line, THEN runs the follow-up in pcall.
function ReceiptRouter.process(
	ctx: Ports.Context,
	env: PurchaseEntitlements.Environment,
	launchProducts: CoinPackReceipts.ProductMap,
	receipt: Receipt,
	options: Options?
): (Decision, string?)
	local opts: Options = options or {}
	local attempt = newAttempt(receipt)
	local decision: Decision = "notProcessed"
	local reason: string? = nil
	local after: (() -> ())? = nil
	if typeof(receipt) ~= "table" then
		reason = "badReceipt"
	elseif env.products[receipt.ProductId] then
		local product = env.products[receipt.ProductId]
		decision, reason = PurchaseEntitlements.process(ctx, env, receipt)
		attempt.profileLoaded = reason ~= "profileNotLoaded"
		attempt.saveOk = decision == "granted"
		attempt.grantApplied = decision == "granted"
		if
			decision == "granted"
			and (product.kind == "bundle" or product.kind == "battlePassPremium")
		then
			-- The shop's and the pass book's confirmation, sent only once the grant is SAVED: the
			-- pending purchase key is the bundle id, or "battle_pass" for a pass's premium.
			local userId = receipt.PlayerId
			local key = if product.kind == "bundle" then product.bundleId or "" else "battle_pass"
			after = function()
				ctx.push.send(userId, ReceiptRouter.PUSH_COSMETIC_GRANTED, { items = { key } })
			end
		elseif decision == "granted" and product.kind == "cosmetics" then
			-- The shop's confirmation for a premium cosmetic: sent only once the grant is SAVED.
			local userId = receipt.PlayerId
			after = function()
				ctx.push.send(userId, ReceiptRouter.PUSH_COSMETIC_GRANTED, {
					items = table.clone(product.cosmetics or {}),
				})
			end
		end
	elseif launchProducts[receipt.ProductId] then
		decision, reason, after = decidePack(ctx, launchProducts, receipt, opts, attempt)
	else
		reason = "unknownProduct"
	end
	attempt.decision = decision
	attempt.reason = reason
	local log = opts.log
	if log then
		pcall(log, ReceiptRouter.formatAttempt(attempt))
	end
	if after then
		local ok, problem = (pcall :: any)(after)
		if not ok and log then
			pcall(
				log,
				"[Platform] receipt follow-up failed (decision unchanged): " .. tostring(problem)
			)
		end
	end
	return decision, reason
end

-- The ProcessReceipt body: never throws. Any error is NotProcessedYet (Roblox re-delivers the
-- receipt; a re-delivery of an already-saved grant only re-saves, it never pays twice).
function ReceiptRouter.handle(
	ctx: Ports.Context,
	env: PurchaseEntitlements.Environment,
	launchProducts: CoinPackReceipts.ProductMap,
	receipt: Receipt,
	options: Options?
): (Decision, string?)
	local ok, decision, reason = (pcall :: any)(
		ReceiptRouter.process,
		ctx,
		env,
		launchProducts,
		receipt,
		options
	)
	if ok then
		return decision, reason
	end
	local log = if options then options.log else nil
	if log then
		pcall(log, "[Platform] receipt handler error (NotProcessedYet): " .. tostring(decision))
	end
	return "notProcessed", "handlerError"
end

return table.freeze(ReceiptRouter)
