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
--   * the launch pack path is bound ONLY when the `launchReceipts` flag is on (default OFF) and a
--     pack has a real productId. With the flag off (production, today) nothing is bound and
--     nothing calls MarketplaceService; Platform/DevStoreSwitch turns it on in private dev only;
--   * after the decision it pushes `store.coinsGranted` to the buyer (the Coins tab's
--     confirmation) and emits analytics. Both run in pcall AFTER the decision and can never
--     change it; a push that arrives before the shop UI exists is ignored by the client;
--   * `handle` is the ProcessReceipt body: it never throws (any error is NotProcessedYet) and
--     logs one structured line per attempt.
-- docs/architecture/LAUNCH_STORE.md

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CoinPackReceipts = require(Shared.Meta.CoinPackReceipts)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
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
		decision, reason = PurchaseEntitlements.process(ctx, env, receipt)
		attempt.profileLoaded = reason ~= "profileNotLoaded"
		attempt.saveOk = decision == "granted"
		attempt.grantApplied = decision == "granted"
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
