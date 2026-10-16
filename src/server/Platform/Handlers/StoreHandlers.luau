--!strict
-- The launch store intents (store.catalog, store.buyMonster, store.buyCosmetic, store.equip,
-- store.claimMastery, store.openCrate): a THIN wrapper over
-- Meta/LaunchStore. The core is pure and tested headless; this file loads the profile, runs the
-- core inside one profile mutation, saves, and answers with a stable code.
--
-- Every route is behind the `launchStore` feature flag (OFF by default), so while it is off the
-- gateway answers FEATURE_DISABLED and nothing here runs. Spends are acknowledged only after the
-- save succeeded; if the save fails the in-memory change stays and a retry with the SAME request
-- id is a replay, so it can neither double-charge nor lose the grant.
-- docs/architecture/LAUNCH_STORE.md

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Crate = require(Shared.Meta.Crate)
local DevTestGate = require(Shared.Flags.DevTestGate)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local Ports = require(script.Parent.Parent.Ports)

type Server = PlatformServer.Server

local StoreHandlers = {}

StoreHandlers.FLAG = "launchStore"
-- Server push after a monster purchase is SAVED (the physical unlock reveal's trigger, on top of the
-- request's own answer): { monsterId, replay }.
StoreHandlers.PUSH_MONSTER_UNLOCKED = "store.monsterUnlocked"

-- A dev-only monster (the Vampire) whose test gate is closed here: invisible to the store and
-- never for sale, whatever the catalog says (Flags/DevTestGate).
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
	})
end

function StoreHandlers.catalog(server: Server, userId: number): ErrorCodes.Result
	local profile = server.ctx.profiles.get(userId)
	if not profile then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local view = LaunchStore.view(profile, LaunchCatalog.DEFAULT)
	view.monsters = visible(view.monsters)
	view.items = visible(view.items)
	-- The crate section: a restricted player gets no odds and no crate, only direct purchase.
	local restricted = server.ctx.policy.paidRandomRestricted(userId)
	local facts = Crate.factsFrom(profile)
	view.crate = {
		priceCoins = Crate.PRICE_COINS,
		restricted = restricted,
		canOpen = not restricted and Crate.canOpen(facts, LaunchCatalog.DEFAULT),
		odds = if restricted then nil else Crate.odds(facts, LaunchCatalog.DEFAULT),
	}
	return ErrorCodes.ok(view)
end

-- Opens a crate. The paid-random policy is checked FIRST and fails closed: a restricted player
-- (or one whose policy could not be read) is refused before anything is read or charged and is
-- pointed to direct purchase, which exists for every crate item.
function StoreHandlers.openCrate(
	server: Server,
	userId: number,
	requestId: string
): ErrorCodes.Result
	if server.ctx.policy.paidRandomRestricted(userId) then
		return {
			ok = false,
			code = "RANDOM_ITEMS_RESTRICTED",
			data = { reason = "RANDOM_ITEMS_RESTRICTED", useDirectPurchase = true },
		}
	end
	local answer, result = mutate(server, userId, function(profile, now)
		return LaunchStore.openCrate(profile, LaunchCatalog.DEFAULT, requestId, server.random, now)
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
		return LaunchStore.buyMonster(profile, LaunchCatalog.DEFAULT, requestId, monsterId, now)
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
		return LaunchStore.buyCosmetic(profile, LaunchCatalog.DEFAULT, requestId, itemId, now)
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
	local answer = mutate(server, userId, function(profile)
		return LaunchStore.equip(profile, LaunchCatalog.DEFAULT, slot, itemId, monsterId)
	end)
	return answer
end

function StoreHandlers.claimMastery(
	server: Server,
	userId: number,
	monsterId: string,
	candle: number
): ErrorCodes.Result
	local answer, result = mutate(server, userId, function(profile, now)
		return LaunchStore.claimMastery(profile, LaunchCatalog.DEFAULT, monsterId, candle, now)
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
			return StoreHandlers.openCrate(server, userId, payload.requestId)
		end),
		["store.claimMastery"] = route(function(server, userId, payload)
			return StoreHandlers.claimMastery(server, userId, payload.monsterId, payload.candle)
		end),
	}
end

return table.freeze(StoreHandlers)
