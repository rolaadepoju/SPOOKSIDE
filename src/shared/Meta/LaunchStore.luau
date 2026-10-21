--!strict
-- The server-authoritative launch store core (docs/architecture/LAUNCH_STORE.md). Pure: it takes
-- a loaded profile and the LaunchCatalog and either refuses with a stable reason or changes the
-- profile. Platform/Handlers/StoreHandlers is the thin wrapper that loads, saves and answers.
--
-- Exactly-once, on every spend:
--   * a request id (`req:<id>`) is recorded in Store.Receipts, so a retried request answers
--     "replay" and never charges or grants twice; the same id for a DIFFERENT purchase is refused;
--   * a ledger key per thing (`store:monster:<id>`, `store:cosmetic:<id>`) means two different
--     request ids still cannot buy the same item twice (the second hears OWNED);
--   * everything is validated first, then the debit, the grant and the receipt happen in one
--     synchronous profile mutation (Meta/CoinSpend: ledger first, debit after, nothing yields).
--
-- Rules are the owner-locked ones: monsters 1-4 are never sold; monsters 5-10 are a flat 600 Coins
-- from Level 5; Mastery rewards are earned (a candle) and claimed, never bought; cosmetics never
-- change gameplay.

local Shared = script.Parent.Parent
local CoinSpend = require(script.Parent.CoinSpend)
local Crate = require(script.Parent.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local GamePassEntitlements = require(Shared.Entitlements.GamePassEntitlements)
local MonsterMastery = require(script.Parent.MonsterMastery)
local MonsterStore = require(script.Parent.MonsterStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)

type Profile = ProfileSchema.Profile

-- Reasons are stable strings; Platform/ErrorCodes maps them (domain "store").
--   NOT_FOR_SALE         not a Coin item (monsters 1-4, Mastery rewards, Robux-only, unknown ids)
--   LEVEL_LOCKED         monsters 5-10 before Level 5
--   OWNED                already owned
--   INSUFFICIENT_COINS   the wallet cannot cover the price
--   MONSTER_NOT_OWNED    an item or equip for a monster the player does not own
--   MASTERY_NOT_EARNED   the candle is not lit yet
--   NOT_OWNED            equip of something not owned (or a Mastery reward not claimed yet)
--   ALREADY_CLAIMED      a Mastery claim made before
--   UNKNOWN_SLOT / UNKNOWN_ITEM / WRONG_SLOT   equip shape problems
--   SLOT_LOCKED          an emote slot beyond the player's Emote Wheel limit (needs Emote Wheel+)
--   REQUEST_REUSED       a request id already used for a different purchase
--   NOTHING_TO_ROLL      a crate with every eligible item already owned (nothing is charged)
--   ODDS_CHANGED         the pool the player was shown is not the pool the roll would use now
--                        (an item was bought or granted since): nothing is charged, odds re-shown
--   CRATE_UNAVAILABLE    a Monster Trunk below its minimum pool (nothing is charged)
--   INVALID              a malformed value
export type Reason =
	"NOT_FOR_SALE"
	| "LEVEL_LOCKED"
	| "OWNED"
	| "INSUFFICIENT_COINS"
	| "MONSTER_NOT_OWNED"
	| "MASTERY_NOT_EARNED"
	| "NOT_OWNED"
	| "ALREADY_CLAIMED"
	| "UNKNOWN_SLOT"
	| "UNKNOWN_ITEM"
	| "WRONG_SLOT"
	| "SLOT_LOCKED"
	| "REQUEST_REUSED"
	| "NOTHING_TO_ROLL"
	| "ODDS_CHANGED"
	| "CRATE_UNAVAILABLE"
	| "INVALID"

export type Result = {
	ok: boolean,
	reason: Reason?,
	replay: boolean?, -- true when this request was already applied
	kind: string?,
	ref: string?, -- what was bought or equipped
	crateType: string?, -- a crate opening: which crate of the lineup
	spent: number?,
	balance: number?, -- Coins after
	granted: { string }?, -- cosmetic ids granted by a Mastery claim
}

local LaunchStore = {}

-- Request-id receipts kept per profile (oldest evicted). Robux receipts are never evicted.
LaunchStore.MAX_REQUEST_RECEIPTS = 100 -- TUNABLE
LaunchStore.MAX_RECENT_CRATE = 20 -- TUNABLE

local function fail(reason: Reason): Result
	return { ok = false, reason = reason }
end

-- ---- receipts --------------------------------------------------------------------------------

function LaunchStore.requestKey(requestId: string): string
	return "req:" .. requestId
end

function LaunchStore.validRequestId(requestId: any): boolean
	return typeof(requestId) == "string"
		and #requestId > 0
		and #requestId <= 64
		and string.match(requestId, "^[%w_%-:]+$") ~= nil
end

-- A prior application of this request: ok+replay when it is the same purchase, REQUEST_REUSED
-- when the id was used for another one, nil when the id is new.
function LaunchStore.replayOf(
	profile: Profile,
	requestId: string,
	kind: string,
	ref: string
): Result?
	local receipt = profile.Store.Receipts[LaunchStore.requestKey(requestId)]
	if not receipt then
		return nil
	end
	if receipt.Kind ~= kind or receipt.Ref ~= ref then
		return fail("REQUEST_REUSED")
	end
	return { ok = true, replay = true, kind = kind, ref = ref, balance = profile.Wallet.Coins }
end

-- Drops the oldest request-id receipts beyond the cap. Robux receipts are permanent.
function LaunchStore.compactReceipts(profile: Profile): number
	local requests = {}
	for key, receipt in profile.Store.Receipts do
		if string.sub(key, 1, 4) == "req:" then
			table.insert(requests, { key = key, at = receipt.At })
		end
	end
	local excess = #requests - LaunchStore.MAX_REQUEST_RECEIPTS
	if excess <= 0 then
		return 0
	end
	table.sort(requests, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return a.key < b.key
	end)
	for index = 1, excess do
		profile.Store.Receipts[requests[index].key] = nil
	end
	return excess
end

function LaunchStore.recordReceipt(
	profile: Profile,
	key: string,
	kind: string,
	ref: string?,
	now: number
)
	profile.Store.Receipts[key] = { Result = "granted", At = now, Kind = kind, Ref = ref }
	LaunchStore.compactReceipts(profile)
end

-- ---- ownership --------------------------------------------------------------------------------

-- The ownership facts the scope rules read (LaunchCatalog.usableBy / canEquip).
function LaunchStore.ownedFacts(profile: Profile): LaunchCatalog.Ownership
	return { ownedMonsters = profile.Inventory.Monsters }
end

function LaunchStore.ownsMonster(profile: Profile, monsterId: string): boolean
	return profile.Inventory.Monsters[monsterId] == true
end

function LaunchStore.ownsItem(profile: Profile, itemId: string): boolean
	return profile.Inventory.Cosmetics[itemId] == true
end

-- All ten launch monsters and whether each is owned.
function LaunchStore.ownership(
	profile: Profile,
	catalog: LaunchCatalog.Catalog
): { [string]: boolean }
	local out = {}
	for _, monster in catalog.monsters do
		out[monster.id] = LaunchStore.ownsMonster(profile, monster.id)
	end
	return out
end

-- Candles lit for a monster (0-10) from its cumulative Mastery XP.
function LaunchStore.candlesLit(profile: Profile, monsterId: string): number
	local track = profile.MonsterMastery[monsterId]
	return if track then MonsterMastery.candlesFor(track.XP) else 0
end

function LaunchStore.masteryClaimed(profile: Profile, monsterId: string, candle: number): boolean
	local claims = profile.Store.MasteryClaims[monsterId]
	return claims ~= nil and claims[tostring(candle)] == true
end

-- ---- monster purchase -------------------------------------------------------------------------

local REASON_OF_STORE: { [string]: Reason } = {
	NOT_FOR_SALE = "NOT_FOR_SALE",
	LOCKED_UNTIL_GRADUATION = "LEVEL_LOCKED",
	OWNED = "OWNED",
	INSUFFICIENT_COINS = "INSUFFICIENT_COINS",
}

function LaunchStore.buyMonster(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	requestId: string,
	monsterId: string,
	now: number
): Result
	if not LaunchStore.validRequestId(requestId) or typeof(monsterId) ~= "string" then
		return fail("INVALID")
	end
	local replay = LaunchStore.replayOf(profile, requestId, "monster", monsterId)
	if replay then
		return replay
	end
	local entry = catalog.monsterById[monsterId]
	if not entry or entry.acquisition ~= "COINS" or entry.coins == nil then
		return fail("NOT_FOR_SALE")
	end
	local allowed, why = MonsterStore.canBuyMonster({
		level = profile.Progression.Level,
		coins = profile.Wallet.Coins,
		owned = profile.Inventory.Monsters,
	}, monsterId)
	if not allowed then
		return fail(REASON_OF_STORE[why :: string] or "INVALID")
	end
	local price = entry.coins :: number
	local rejection =
		CoinSpend.spend(profile, "store:monster:" .. monsterId, "shop", price, {}, now)
	if rejection then
		return fail(if rejection == "insufficientCoins" then "INSUFFICIENT_COINS" else "OWNED")
	end
	profile.Inventory.Monsters[monsterId] = true
	LaunchStore.recordReceipt(profile, LaunchStore.requestKey(requestId), "monster", monsterId, now)
	-- Mastery XP earned before it was owned (Beginner, trials) lights candles that are claimed now.
	LaunchStore.claimLitMastery(profile, catalog, now)
	return {
		ok = true,
		replay = false,
		kind = "monster",
		ref = monsterId,
		spent = price,
		balance = profile.Wallet.Coins,
	}
end

-- ---- cosmetic purchase ------------------------------------------------------------------------

-- Whether a cosmetic is buyable with Coins at all: a Coin price, no Mastery source, and FINISHED
-- (Catalog/CosmeticReadiness): a sold item can never silently wear the default because its art
-- is missing.
function LaunchStore.coinPrice(item: LaunchCatalog.Item): number?
	if LaunchCatalog.has(item, "MASTERY") or not LaunchCatalog.has(item, "COINS") then
		return nil
	end
	if not CosmeticReadiness.isFinished(item) then
		return nil
	end
	return item.coins
end

function LaunchStore.buyCosmetic(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	requestId: string,
	itemId: string,
	now: number
): Result
	if not LaunchStore.validRequestId(requestId) or typeof(itemId) ~= "string" then
		return fail("INVALID")
	end
	local replay = LaunchStore.replayOf(profile, requestId, "cosmetic", itemId)
	if replay then
		return replay
	end
	local item = catalog.byId[itemId]
	local price = if item then LaunchStore.coinPrice(item) else nil
	if not item or price == nil then
		return fail("NOT_FOR_SALE")
	end
	if not LaunchCatalog.usableBy(item, LaunchStore.ownedFacts(profile)) then
		return fail("MONSTER_NOT_OWNED")
	end
	if LaunchStore.ownsItem(profile, itemId) then
		return fail("OWNED")
	end
	local rejection = CoinSpend.spend(
		profile,
		"store:cosmetic:" .. itemId,
		"shop",
		price,
		{ cosmetics = { itemId } },
		now
	)
	if rejection then
		return fail(if rejection == "insufficientCoins" then "INSUFFICIENT_COINS" else "OWNED")
	end
	LaunchStore.recordReceipt(profile, LaunchStore.requestKey(requestId), "cosmetic", itemId, now)
	return {
		ok = true,
		replay = false,
		kind = "cosmetic",
		ref = itemId,
		spent = price,
		balance = profile.Wallet.Coins,
	}
end

-- ---- Mastery claims ---------------------------------------------------------------------------

-- Claims candle `candle` of `monsterId`: grants every Mastery reward on that rung, once. Earned by
-- play (the candle must be lit); there is no price and no other way to obtain these items.
function LaunchStore.claimMastery(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	monsterId: string,
	candle: number,
	now: number
): Result
	if
		typeof(monsterId) ~= "string"
		or typeof(candle) ~= "number"
		or math.floor(candle) ~= candle
		or candle < 1
		or candle > MonsterMastery.CANDLES
		or not catalog.monsterById[monsterId]
	then
		return fail("INVALID")
	end
	if not LaunchStore.ownsMonster(profile, monsterId) then
		return fail("MONSTER_NOT_OWNED")
	end
	if LaunchStore.candlesLit(profile, monsterId) < candle then
		return fail("MASTERY_NOT_EARNED")
	end
	if LaunchStore.masteryClaimed(profile, monsterId, candle) then
		return fail("ALREADY_CLAIMED")
	end
	local ids = {}
	for _, item in catalog.items do
		if
			item.monsterId == monsterId
			and item.candle == candle
			and LaunchCatalog.has(item, "MASTERY")
		then
			table.insert(ids, item.id)
		end
	end
	local key = string.format("store:mastery:%s:%d", monsterId, candle)
	RewardLedger.grant(profile, key, "mastery", { cosmetics = ids }, now)
	local claims = profile.Store.MasteryClaims[monsterId]
	if not claims then
		claims = {}
		profile.Store.MasteryClaims[monsterId] = claims
	end
	claims[tostring(candle)] = true
	return { ok = true, replay = false, kind = "mastery", ref = key, granted = ids }
end

-- The lit candles of owned monsters whose rewards are not claimed yet ({ monster, candle }, in
-- catalog then candle order).
local function unclaimedCandles(
	profile: Profile,
	catalog: LaunchCatalog.Catalog
): { { monster: string, candle: number } }
	local out = {}
	for _, monster in catalog.monsters do
		if LaunchStore.ownsMonster(profile, monster.id) then
			for candle = 1, LaunchStore.candlesLit(profile, monster.id) do
				if not LaunchStore.masteryClaimed(profile, monster.id, candle) then
					table.insert(out, { monster = monster.id, candle = candle })
				end
			end
		end
	end
	return out
end

-- True when a lit candle's rewards are still unclaimed (a cheap check before a write).
function LaunchStore.masteryPending(profile: Profile, catalog: LaunchCatalog.Catalog): boolean
	return #unclaimedCandles(profile, catalog) > 0
end

-- Claims every lit, unclaimed candle of every owned monster. The SERVER calls this where Mastery
-- XP lands (Profile/MatchSettlement) and before it answers the store catalog, so an earned reward
-- is never left waiting on a request no screen sends. Idempotent: each candle is claimed once
-- (claimMastery's ledger key). Returns the cosmetic ids granted, in candle order.
function LaunchStore.claimLitMastery(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	now: number
): { string }
	local granted: { string } = {}
	for _, pending in unclaimedCandles(profile, catalog) do
		local result =
			LaunchStore.claimMastery(profile, catalog, pending.monster, pending.candle, now)
		local ids: { string } = if result.ok and result.granted then result.granted else {}
		for _, id in ids do
			table.insert(granted, id)
		end
	end
	return granted
end

-- ---- equip ------------------------------------------------------------------------------------

-- Equips `itemId` in `slot` (clears the slot when nil). Monster slots need `monsterId` (an owned
-- monster the item belongs to); profile slots (nameplate, title, badge, banner) ignore it. Only
-- owned items equip; a Mastery reward must be earned (lit candle) AND claimed.
-- `emoteSlots` is how many emote slots the player may fill (GamePassEntitlements.limits: 4, or 6
-- with Emote Wheel+; default 4). Filling emote5 / emote6 beyond it is SLOT_LOCKED; clearing any
-- slot is always allowed.
function LaunchStore.equip(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	slot: string,
	itemId: string?,
	monsterId: string?,
	emoteSlots: number?
): Result
	local kind, isProfile = LaunchCatalog.slotKind(slot)
	if not kind then
		return fail("UNKNOWN_SLOT")
	end
	if
		itemId ~= nil
		and not GamePassEntitlements.emoteSlotAllowed(slot, {
			presets = GamePassEntitlements.BASE.presets,
			emoteSlots = emoteSlots or GamePassEntitlements.BASE.emoteSlots,
			showcase = GamePassEntitlements.BASE.showcase,
		})
	then
		return fail("SLOT_LOCKED")
	end
	if not isProfile then
		if typeof(monsterId) ~= "string" or not catalog.monsterById[monsterId] then
			return fail("INVALID")
		end
		if not LaunchStore.ownsMonster(profile, monsterId) then
			return fail("MONSTER_NOT_OWNED")
		end
	end
	local store = profile.Store
	local function setSlot(value: string?)
		if isProfile then
			(store.ProfileEquipped :: { [string]: string? })[slot] = value
		else
			local owner = monsterId :: string
			local equipped = store.Equipped[owner]
			if not equipped then
				equipped = {}
				store.Equipped[owner] = equipped
			end
			(equipped :: { [string]: string? })[slot] = value
		end
	end
	if itemId == nil then
		setSlot(nil)
		return { ok = true, kind = "equip", ref = slot }
	end
	local item = catalog.byId[itemId]
	if not item then
		return fail("UNKNOWN_ITEM")
	end
	if item.kind ~= kind then
		return fail("WRONG_SLOT")
	end
	-- Scope: a universal item on any compatible owned monster, a specific one only on its own.
	local target = if isProfile then nil else monsterId
	local fits, why = LaunchCatalog.canEquip(item, target, LaunchStore.ownedFacts(profile))
	if not fits then
		return fail(if why == "MONSTER_NOT_OWNED" then why else "WRONG_SLOT")
	end
	if LaunchCatalog.has(item, "MASTERY") then
		local owner = item.monsterId :: string
		local candle = item.candle :: number
		if LaunchStore.candlesLit(profile, owner) < candle then
			return fail("MASTERY_NOT_EARNED")
		end
		if not LaunchStore.masteryClaimed(profile, owner, candle) then
			return fail("NOT_OWNED") -- earned but not claimed yet
		end
	end
	if not LaunchStore.ownsItem(profile, itemId) then
		return fail("NOT_OWNED")
	end
	setSlot(itemId)
	return { ok = true, kind = "equip", ref = itemId }
end

-- ---- crate ------------------------------------------------------------------------------------

-- Opens one crate of the lineup (Meta/Crate): `selection` names the crate type and, for the Monster
-- Trunk, the owned monster it is aimed at (nil: the Curio Trunk). The CALLER has already checked the
-- paid-random policy (a restricted player never reaches this). Order of refusals, all BEFORE
-- anything is charged: malformed id or an unknown crate type (INVALID), replay, a crate not for sale
-- (retired Wardrobe Trunk, Seasonal Parcel: NOT_FOR_SALE), a Monster Trunk with no monster (INVALID)
-- or an unowned one (MONSTER_NOT_OWNED), nothing left to roll (NOTHING_TO_ROLL), a Monster Trunk
-- below its minimum pool (CRATE_UNAVAILABLE), the odds the player saw are stale (`expectedSnapshot`,
-- the Crate.odds snapshot the odds slip showed; it names the crate type and monster, so a slip of
-- another crate is caught too, and so is an equal-size pool with different items; nil skips the
-- check here, and the server handler refuses a missing one before calling), not enough Coins. Then,
-- in one mutation: roll, debit, grant, receipt and history. The same request id replays the
-- original result; the receipt remembers the crate type, so one id can never be replayed or reused
-- for a different crate.
function LaunchStore.openCrate(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	requestId: string,
	rng: Crate.Rng,
	now: number,
	expectedSnapshot: string?,
	selection: Crate.Selection?
): Result
	if not LaunchStore.validRequestId(requestId) then
		return fail("INVALID")
	end
	local pick: Crate.Selection = selection or { crateType = "curio" }
	local def = Crate.get(pick.crateType)
	if def == nil then
		return fail("INVALID")
	end
	local receipt = profile.Store.Receipts[LaunchStore.requestKey(requestId)]
	if receipt then
		-- "crate:<type>" receipts name their crate; a bare "crate" is the pre-lineup single trunk.
		local kind = receipt.Kind
		if kind ~= "crate" and kind ~= "crate:" .. pick.crateType then
			return fail("REQUEST_REUSED")
		end
		return {
			ok = true,
			replay = true,
			kind = "crate",
			ref = receipt.Ref,
			crateType = if kind == "crate" then nil else pick.crateType,
			balance = profile.Wallet.Coins,
		}
	end
	local facts = Crate.factsFrom(profile)
	local avail = Crate.availability(facts, catalog, pick)
	if not avail.available then
		local reason = avail.reason
		if reason == "RETIRED" or reason == "COMING_SOON" then
			return fail("NOT_FOR_SALE")
		elseif reason == "NEEDS_MONSTER" then
			return fail("INVALID")
		elseif reason == "MONSTER_NOT_OWNED" then
			return fail("MONSTER_NOT_OWNED")
		elseif reason == "POOL_TOO_SMALL" then
			return fail("CRATE_UNAVAILABLE")
		end
		return { ok = false, reason = "NOTHING_TO_ROLL" }
	end
	-- The roll must use exactly the odds the player was shown: the same crate, items and basis
	-- points under the same manifest. Anything else is refused uncharged.
	if
		expectedSnapshot ~= nil
		and Crate.odds(facts, catalog, pick).snapshot ~= expectedSnapshot
	then
		return fail("ODDS_CHANGED")
	end
	local price = def.priceCoins
	if profile.Wallet.Coins < price then
		return fail("INSUFFICIENT_COINS")
	end
	local itemId = Crate.roll(facts, catalog, rng, pick)
	if not itemId then
		return { ok = false, reason = "NOTHING_TO_ROLL" }
	end
	local rejection = CoinSpend.spend(
		profile,
		"crate:" .. requestId,
		"shop",
		price,
		{ cosmetics = { itemId } },
		now
	)
	if rejection then
		-- The ledger key exists but the receipt was compacted away: an old request id, never re-run.
		return fail(
			if rejection == "insufficientCoins" then "INSUFFICIENT_COINS" else "REQUEST_REUSED"
		)
	end
	local history = profile.Store.Crate
	history.Opened += 1
	history.LastAt = now
	table.insert(history.Recent, itemId)
	while #history.Recent > LaunchStore.MAX_RECENT_CRATE do
		table.remove(history.Recent, 1)
	end
	LaunchStore.recordReceipt(
		profile,
		LaunchStore.requestKey(requestId),
		"crate:" .. pick.crateType,
		itemId,
		now
	)
	return {
		ok = true,
		replay = false,
		kind = "crate",
		ref = itemId,
		crateType = pick.crateType,
		spent = price,
		balance = profile.Wallet.Coins,
	}
end

-- ---- the client's read-only view --------------------------------------------------------------

-- Everything the store screen needs, computed from the profile: never sent back by the client.
-- Robux offers show the concept price only (no product id); nothing here can be purchased by
-- itself.
function LaunchStore.view(profile: Profile, catalog: LaunchCatalog.Catalog): { [string]: any }
	local level = profile.Progression.Level
	local monsters = {}
	for _, entry in catalog.monsters do
		local owned = LaunchStore.ownsMonster(profile, entry.id)
		local canBuy, why = false, nil
		if entry.acquisition == "COINS" then
			local allowed, reason = MonsterStore.canBuyMonster({
				level = level,
				coins = profile.Wallet.Coins,
				owned = profile.Inventory.Monsters,
			}, entry.id)
			canBuy = allowed
			why = if reason then REASON_OF_STORE[reason] else nil
		end
		table.insert(monsters, {
			id = entry.id,
			order = entry.order,
			acquisition = entry.acquisition,
			coins = entry.coins,
			minLevel = entry.minLevel,
			owned = owned,
			canBuy = canBuy,
			reason = why,
		})
	end
	local items = {}
	for _, item in catalog.items do
		local isMastery = LaunchCatalog.has(item, "MASTERY")
		local price = LaunchStore.coinPrice(item)
		local owned = LaunchStore.ownsItem(profile, item.id)
		local reason: string? = nil
		local canBuy = false
		if price ~= nil then
			if owned then
				reason = "OWNED"
			elseif not LaunchCatalog.usableBy(item, LaunchStore.ownedFacts(profile)) then
				reason = "MONSTER_NOT_OWNED"
			elseif profile.Wallet.Coins < price then
				reason = "INSUFFICIENT_COINS"
			else
				canBuy = true
			end
		end
		table.insert(items, {
			id = item.id,
			kind = item.kind,
			monsterId = item.monsterId,
			scope = item.scope,
			scopeLabel = LaunchCatalog.scopeLabel(item),
			themeId = item.themeId,
			compatibility = item.compatibility,
			displayName = item.displayName,
			acquisition = item.acquisition,
			coins = price,
			robuxPrice = if item.robux then item.robux.price else nil,
			candle = item.candle,
			crateEligible = item.crateEligible,
			art = item.art,
			previewRef = item.previewRef,
			-- Catalog/CosmeticReadiness: only a finished item is sold, shelved or rolled.
			finished = CosmeticReadiness.isFinished(item),
			owned = owned,
			earned = if isMastery and item.monsterId
				then LaunchStore.candlesLit(profile, item.monsterId) >= (item.candle :: number)
				else nil,
			canBuy = canBuy,
			reason = reason,
		})
	end
	return {
		coins = profile.Wallet.Coins,
		level = level,
		monsters = monsters,
		items = items,
		equipped = profile.Store.Equipped,
		profileEquipped = profile.Store.ProfileEquipped,
	}
end

return table.freeze(LaunchStore)
