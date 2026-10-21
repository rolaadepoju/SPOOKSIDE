--!strict
-- The launch store intents (store.catalog, store.buyMonster, store.buyCosmetic, store.equip,
-- store.claimMastery, store.openCrate): a THIN wrapper over
-- Meta/LaunchStore. The core is pure and tested headless; this file loads the profile, runs the
-- core inside one profile mutation, saves, and answers with a stable code.
--
-- Every route is behind the `launchStore` feature flag (ON for launch; a live kill switch), so while it is off the
-- gateway answers FEATURE_DISABLED and nothing here runs. Spends are acknowledged only after the
-- save succeeded; if the save fails the in-memory change stays and a retry with the SAME request
-- id is a replay, so it can neither double-charge nor lose the grant.
-- docs/architecture/LAUNCH_STORE.md

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local Crate = require(Shared.Meta.Crate)
local DevTestGate = require(Shared.Flags.DevTestGate)
local BadgeAwarder = require(script.Parent.Parent.BadgeAwarder)
local GamePassService = require(script.Parent.Parent.GamePassService)
local IdentityFlair = require(script.Parent.Parent.IdentityFlair)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local ProductIds = require(Shared.Economy.ProductIds)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local Ports = require(script.Parent.Parent.Ports)
local ReceiptRouter = require(script.Parent.Parent.ReceiptRouter)
local RoundGate = require(script.Parent.Parent.RoundGate)

type Server = PlatformServer.Server

local StoreHandlers = {}

StoreHandlers.FLAG = "launchStore"
-- Server push after a monster purchase is SAVED (the physical unlock reveal's trigger, on top of the
-- request's own answer): { monsterId, replay }.
StoreHandlers.PUSH_MONSTER_UNLOCKED = "store.monsterUnlocked"

-- A dev-only monster (the Vampire) whose test gate is closed here: invisible to the store and
-- never for sale, whatever the catalog says (Flags/DevTestGate).
-- The launch catalog this server sells from: the environment's (specs inject a fixture) or the
-- shipped one.
local function catalogOf(server: Server): LaunchCatalog.Catalog
	return (server.env :: any).launchCatalog or LaunchCatalog.DEFAULT
end

local function gated(monsterId: string?): boolean
	local def = if monsterId then MonsterCatalog.get(monsterId) else nil
	return def ~= nil and def.devOnly == true and not DevTestGate.open(def.featureFlag)
end

local function visible(list: { any }): { any }
	local out = {}
	for _, entry in list do
		local id = entry.monsterId or entry.id
		if not gated(id) then
			table.insert(out, entry)
		end
	end
	return out
end

local function refuse(result: LaunchStore.Result): ErrorCodes.Result
	return {
		ok = false,
		code = ErrorCodes.fromReason("store", result.reason),
		data = { reason = result.reason },
	}
end

-- Runs `core` on the live profile; answers with its result after the profile was saved.
local function mutate(
	server: Server,
	userId: number,
	core: (profile: any, now: number) -> LaunchStore.Result
): (ErrorCodes.Result, LaunchStore.Result?)
	local ctx = server.ctx
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile or readOnly then
		return ErrorCodes.fail("PROFILE_NOT_READY"), nil
	end
	local outcome: LaunchStore.Result? = nil
	local ok = ctx.profiles.update(userId, function(live)
		outcome = core(live, ctx.clock.now())
		return nil
	end)
	local result = outcome :: LaunchStore.Result?
	if not ok or not result then
		return ErrorCodes.fail("PROFILE_NOT_READY"), nil
	end
	if not result.ok then
		return refuse(result), result
	end
	-- Acknowledge only what is saved. The change stays in memory when the save fails, and the
	-- same request id replays on retry.
	if not ctx.profiles.commit(userId) then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE"), result
	end
	return ErrorCodes.ok({
		kind = result.kind,
		ref = result.ref,
		replay = result.replay == true,
		spent = result.spent,
		balance = result.balance,
		granted = result.granted,
		crateType = result.crateType,
	}),
		result
end

local function announce(analytics: Ports.AnalyticsSink, userId: number, result: LaunchStore.Result)
	if result.replay or result.spent == nil then
		return
	end
	analytics.emit("store_purchase", {
		userId = userId,
		kind = result.kind or "",
		id = result.ref or "",
		coins = result.spent,
		-- The wallet after the purchase (the economy chart's ending balance).
		balance = result.balance,
	})
end

function StoreHandlers.catalog(server: Server, userId: number): ErrorCodes.Result
	local profile, readOnly = server.ctx.profiles.get(userId)
	if not profile then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	-- Earned Mastery rewards are claimed by the server: a candle lit on another server, by a DEV
	-- command or before claims were automatic is claimed here, once, before the view is built.
	if not readOnly and LaunchStore.masteryPending(profile, catalogOf(server)) then
		server.ctx.profiles.update(userId, function(live)
			LaunchStore.claimLitMastery(live, catalogOf(server), server.ctx.clock.now())
			return nil
		end)
		profile = server.ctx.profiles.get(userId) or profile
	end
	local view = LaunchStore.view(profile, catalogOf(server))
	view.monsters = visible(view.monsters)
	view.items = visible(view.items)
	-- Premium (Robux) cosmetics: the product id for THIS universe, only where one is configured and
	-- the item may sell (ReceiptRouter.cosmeticProducts: FINAL art, ROBUX, receipts on). 0 = not
	-- for sale here; the shop then shows no price and no BUY ("Coming soon"). An item the player
	-- already OWNS is offered no product at all: it cannot be sold to them twice. `env` may inject
	-- the id lookup (specs).
	local productOf: { [string]: number } = {}
	local idOf = (server.env :: any).cosmeticProductIdOf
	for productId, product in
		ReceiptRouter.cosmeticProducts(server.live.flags, catalogOf(server), idOf)
	do
		local ids: { string } = product.cosmetics or {}
		for _, id in ids do
			productOf[id] = productId
		end
	end
	for _, item in view.items do
		item.robuxProductId = if item.owned == true then 0 else productOf[item.id] or 0
	end
	-- The crate section: the lineup (Meta/Crate.lineupView), each crate with its own price, pool
	-- description, eligibility and odds. A restricted player gets no odds and no crate, only direct
	-- purchase.
	local restricted = server.ctx.policy.paidRandomRestricted(userId)
	local facts = Crate.factsFrom(profile)
	view.crates = {
		restricted = restricted,
		lineup = Crate.lineupView(facts, catalogOf(server), restricted),
	}
	-- Bundles (Catalog/BundleCatalog): every live manifest with its pieces' ownership. A product id
	-- only when it may be bought (finished, configured here, nothing owned yet: launch rule); a
	-- saving only when every piece is sold alone for Robux.
	local universe = ProductIds.currentUniverse()
	local bundles = {}
	if server.live.flags[ReceiptRouter.FLAG] == true then
		for _, bundle in BundleCatalog.BUNDLES do
			if bundle.retired then
				continue
			end
			local offer = BundleCatalog.offer(bundle, function(id: string): boolean
				return LaunchStore.ownsItem(profile, id)
			end, ProductIds.bundle(universe, bundle.productKey), catalogOf(server))
			if not offer.canBuy then
				offer.productId = 0
			end
			table.insert(bundles, offer)
		end
	end
	view.bundles = bundles
	-- The running pass (Seasons/PassCatalog): premium is offered only while sales are open, every
	-- premium row is finished and a product exists here; otherwise a calm preview.
	local def = server.env.passDef
	if def and server.env.currentPass then
		local productId = ProductIds.pass(universe, def.productKey)
		local sellable = server.env.passSalesOpen == true
			and PassCatalog.premiumSellable(def, productId, catalogOf(server))
		view.pass = {
			id = def.id,
			name = def.displayName,
			premiumRobux = def.premiumRobux,
			premiumOwned = profile.BattlePass.SeasonId == def.seasonKey
				and profile.BattlePass.Premium,
			productId = if sellable then productId else 0,
			unfinished = #PassCatalog.unfinishedPremium(def, catalogOf(server)),
		}
	end
	return ErrorCodes.ok(view)
end

-- Opens a crate. The paid-random policy is checked FIRST and fails closed: a restricted player
-- (or one whose policy could not be read) is refused before anything is read or charged and is
-- pointed to direct purchase, which exists for every crate item.
-- `oddsSnapshot`: the Crate.odds snapshot the player's odds slip showed; a missing or different
-- snapshot is refused (CRATE_ODDS_CHANGED, nothing charged) so a roll never uses odds the player
-- did not see, including an equal-size pool whose items changed. `crateType` (and, for the Monster
-- Trunk, `monsterId`) are validated by LaunchStore.openCrate against the lineup and the profile: a
-- retired or unknown crate, a Monster Trunk with no or an unowned monster, a crate that is not for
-- sale and a pool below the minimum are all refused before anything is charged. A request without
-- a crate type (a client from before the lineup) is refused like a stale slip.
function StoreHandlers.openCrate(
	server: Server,
	userId: number,
	requestId: string,
	oddsSnapshot: string?,
	crateType: string?,
	monsterId: string?
): ErrorCodes.Result
	if server.ctx.policy.paidRandomRestricted(userId) then
		return {
			ok = false,
			code = "RANDOM_ITEMS_RESTRICTED",
			data = { reason = "RANDOM_ITEMS_RESTRICTED", useDirectPurchase = true },
		}
	end
	-- No snapshot means the client never showed odds: refuse before anything is read or charged.
	if oddsSnapshot == nil or crateType == nil then
		return { ok = false, code = "CRATE_ODDS_CHANGED", data = { reason = "ODDS_CHANGED" } }
	end
	local selection: Crate.Selection = { crateType = crateType, monsterId = monsterId }
	local answer, result = mutate(server, userId, function(profile, now)
		return LaunchStore.openCrate(
			profile,
			catalogOf(server),
			requestId,
			server.random,
			now,
			oddsSnapshot,
			selection
		)
	end)
	if result and answer.ok then
		announce(server.ctx.analytics, userId, result)
	end
	return answer
end

function StoreHandlers.buyMonster(
	server: Server,
	userId: number,
	requestId: string,
	monsterId: string
): ErrorCodes.Result
	if gated(monsterId) then
		return refuse({ ok = false, replay = false, reason = "NOT_FOR_SALE" } :: any)
	end
	local answer, result = mutate(server, userId, function(profile, now)
		return LaunchStore.buyMonster(profile, catalogOf(server), requestId, monsterId, now)
	end)
	if result and answer.ok then
		announce(server.ctx.analytics, userId, result)
		-- After the commit (mutate answers ok only once the profile was saved). A replay (a retry
		-- after a failed save, or a duplicate request) pushes again, flagged, so a reveal whose
		-- first push was lost still happens; the client plays each monster's reveal once.
		server.ctx.push.send(userId, StoreHandlers.PUSH_MONSTER_UNLOCKED, {
			monsterId = monsterId,
			replay = result.replay == true,
		})
		BadgeAwarder.notify(server.badges, userId, nil) -- Whole Crooked Crew (ownership of all ten)
	end
	return answer
end

function StoreHandlers.buyCosmetic(
	server: Server,
	userId: number,
	requestId: string,
	itemId: string
): ErrorCodes.Result
	local answer, result = mutate(server, userId, function(profile, now)
		return LaunchStore.buyCosmetic(profile, catalogOf(server), requestId, itemId, now)
	end)
	if result and answer.ok then
		announce(server.ctx.analytics, userId, result)
	end
	return answer
end

function StoreHandlers.equip(
	server: Server,
	userId: number,
	slot: string,
	itemId: string?,
	monsterId: string?
): ErrorCodes.Result
	-- The Emote Wheel limit is the server's own ownership check (Platform/GamePassService), read
	-- before the synchronous profile mutation because the first lookup may yield.
	local emoteSlots = if itemId ~= nil and string.sub(slot, 1, 5) == "emote"
		then GamePassService.limits(server.passes, userId).emoteSlots
		else nil
	local answer = mutate(server, userId, function(profile)
		return LaunchStore.equip(profile, catalogOf(server), slot, itemId, monsterId, emoteSlots)
	end)
	-- A skin equipped (or cleared) for the monster the player is wearing shows at once on their
	-- social body; the server re-derives the look from the saved profile (a gameplay actor keeps
	-- its round's look: wearSocial refuses it).
	if answer.ok and slot == "skin" and monsterId ~= nil then
		local profile = server.ctx.profiles.get(userId)
		local default = MonsterCatalog.get(monsterId)
		local base = if profile and profile.Loadout.Monster == monsterId
			then profile.Loadout.Skin or (default and default.defaultSkin)
			else nil
		if profile and base then
			server.ctx.bodies.wearSocial(
				userId,
				monsterId,
				CosmeticLook.skinAttribute(profile, monsterId, base)
			)
		end
	end
	-- A social idle, READY animation or result pose changed (or cleared): the Player attributes the clients play from follow
	-- the saved, re-verified choice for the monster the player wears.
	if answer.ok and CosmeticLook.CLIP_ATTRIBUTES[slot] then
		local profile = server.ctx.profiles.get(userId)
		local setClips = server.ctx.bodies.setClips
		if profile and setClips then
			setClips(userId, CosmeticLook.clipsOf(profile, catalogOf(server)))
		end
	end
	-- A title, nameplate or pumpkin skin changed: the overhead plate other players see and the
	-- pumpkin coat the player's own client wears follow the saved choice.
	if answer.ok and IdentityFlair.SLOTS[slot] then
		local profile = server.ctx.profiles.get(userId)
		local setFlair = server.ctx.bodies.setFlair
		if profile and setFlair then
			local flair = IdentityFlair.values(profile, catalogOf(server))
			setFlair(userId, flair.title, flair.titleStyle, flair.nameplate, flair.pumpkinSkin)
		end
	end
	return answer
end

-- Per server, per player: the clock time of their last emote (weak by server, pruned on write).
local lastEmoteAt: { [Server]: { [number]: number } } =
	setmetatable({} :: any, { __mode = "k" }) :: any

-- A Hub emote (emote.play). The server decides everything: the item must be a real emote, owned,
-- usable by the monster the player WEARS (their saved loadout, never a client claim) and equipped in
-- one of that monster's emote slots; the player must be social (never enrolled in a round: an emote
-- is plaza-and-results only, MONETIZATION_GROUNDWORK §3); at most one per EMOTE_COOLDOWN seconds
-- (the gateway's `emote` bucket paces bursts on top). Success stamps the social body (BodyPort),
-- which replicates to every client; nothing is saved, spent or granted.
function StoreHandlers.emote(server: Server, userId: number, itemId: string): ErrorCodes.Result
	local profile = server.ctx.profiles.get(userId)
	if not profile then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local ok, reason, monsterId = CosmeticLook.checkEmote(
		profile,
		itemId,
		catalogOf(server),
		GamePassService.limits(server.passes, userId).emoteSlots
	)
	if not ok or not monsterId then
		return {
			ok = false,
			code = ErrorCodes.fromReason("emote", reason),
			data = { reason = reason },
		}
	end
	local blocked = RoundGate.lockerBlock(server, userId)
	if blocked then
		return ErrorCodes.fail(blocked)
	end
	local now = server.ctx.clock.now()
	local book = lastEmoteAt[server]
	if not book then
		book = {}
		lastEmoteAt[server] = book
	end
	local last = book[userId]
	if last ~= nil and now - last < CosmeticLook.EMOTE_COOLDOWN then
		return ErrorCodes.fail("RATE_LIMITED")
	end
	if not server.ctx.bodies.playEmote(userId, monsterId, itemId) then
		return ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	for other, at in book do
		if now - at >= CosmeticLook.EMOTE_COOLDOWN then
			book[other] = nil
		end
	end
	book[userId] = now
	return ErrorCodes.ok({ itemId = itemId, monsterId = monsterId })
end

function StoreHandlers.claimMastery(
	server: Server,
	userId: number,
	monsterId: string,
	candle: number
): ErrorCodes.Result
	local answer, result = mutate(server, userId, function(profile, now)
		return LaunchStore.claimMastery(profile, catalogOf(server), monsterId, candle, now)
	end)
	if result and answer.ok then
		server.ctx.analytics.emit("store_mastery_claimed", {
			userId = userId,
			monster = monsterId,
			candle = candle,
			items = #(result.granted or {}),
		})
	end
	return answer
end

function StoreHandlers.routes(): { [string]: any }
	local function route(handler: (Server, number, { [string]: any }) -> ErrorCodes.Result)
		return {
			bucket = "store",
			roles = { "Hub" },
			flag = StoreHandlers.FLAG,
			blockedInMaintenance = true,
			handler = handler,
		}
	end
	return {
		["store.catalog"] = {
			bucket = "query",
			roles = { "Hub" },
			flag = StoreHandlers.FLAG,
			handler = function(server: Server, userId: number)
				return StoreHandlers.catalog(server, userId)
			end,
		},
		["store.buyMonster"] = route(function(server, userId, payload)
			return StoreHandlers.buyMonster(server, userId, payload.requestId, payload.monsterId)
		end),
		["store.buyCosmetic"] = route(function(server, userId, payload)
			return StoreHandlers.buyCosmetic(server, userId, payload.requestId, payload.itemId)
		end),
		["store.equip"] = route(function(server, userId, payload)
			return StoreHandlers.equip(
				server,
				userId,
				payload.slot,
				payload.itemId,
				payload.monsterId
			)
		end),
		["store.openCrate"] = route(function(server, userId, payload)
			return StoreHandlers.openCrate(
				server,
				userId,
				payload.requestId,
				if typeof(payload.oddsSnapshot) == "string" and #payload.oddsSnapshot <= 64
					then payload.oddsSnapshot
					else nil,
				if typeof(payload.crateType) == "string" then payload.crateType else nil,
				if typeof(payload.monsterId) == "string" then payload.monsterId else nil
			)
		end),
		["emote.play"] = {
			bucket = "emote",
			roles = { "Hub" },
			flag = StoreHandlers.FLAG,
			handler = function(server: Server, userId: number, payload)
				return StoreHandlers.emote(server, userId, payload.itemId)
			end,
		},
		["store.claimMastery"] = route(function(server, userId, payload)
			return StoreHandlers.claimMastery(server, userId, payload.monsterId, payload.candle)
		end),
	}
end

return table.freeze(StoreHandlers)
