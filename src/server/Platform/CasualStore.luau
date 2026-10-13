--!strict
-- Distributed Casual "Current Game" state over MemoryStore `casual` (key = MatchId). Match
-- servers heartbeat their listing; Hubs select with the pure CasualMatchRegistry policy and take
-- a seat hold in the SAME atomic update that re-checks capacity, so two Hubs cannot overfill a
-- match. A listing expires on its own when heartbeats stop (crash), via the store TTL.
--
-- Record: { listing = CasualMatchRegistry.Listing, holds = SeatHolds.Holds }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CasualMatchRegistry = require(ReplicatedStorage.Shared.Matchmaking.CasualMatchRegistry)
local LiveConfig = require(ReplicatedStorage.Shared.Flags.LiveConfig)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)
local SeatHolds = require(script.Parent.SeatHolds)

export type JoinPlan = {
	kind: "join" | "create" | "unavailable",
	matchId: string?,
	inProgress: boolean,
	holdToken: string?,
	target: Ports.TeleportTarget?,
	modeId: string?,
	mapId: string?,
	reason: string?,
}

local CasualStore = {}

CasualStore.LIST_LIMIT = 100 -- listings read per selection (TUNABLE)
CasualStore.MAX_ATTEMPTS = 3 -- re-select when a race fills the chosen match

local function ttl(config: LiveConfig.Config): number
	return config.settings.casual.heartbeatTtlSeconds
end

-- The Match server's heartbeat. Keeps existing seat holds, drops expired ones.
function CasualStore.heartbeat(
	ctx: Ports.Context,
	listing: CasualMatchRegistry.Listing,
	config: LiveConfig.Config
): boolean
	local now = ctx.clock.now()
	local ok = ctx.stores.casual.update(listing.record.matchId, function(old)
		local record = table.clone(listing.record)
		record.heartbeatAt = now
		return {
			listing = { record = record, region = listing.region, liveEndsAt = listing.liveEndsAt },
			holds = SeatHolds.prune(old and old.holds, now),
		}
	end, ttl(config))
	return ok
end

function CasualStore.remove(ctx: Ports.Context, matchId: string): boolean
	return ctx.stores.casual.remove(matchId)
end

-- A player arrived on the Match server: release their hold.
function CasualStore.arrived(
	ctx: Ports.Context,
	matchId: string,
	userId: number,
	config: LiveConfig.Config
)
	local now = ctx.clock.now()
	ctx.stores.casual.update(matchId, function(old)
		if not old then
			return nil
		end
		return { listing = old.listing, holds = SeatHolds.release(old.holds, userId, now) }
	end, ttl(config))
end

-- Listings with held seats counted as players, so the pure policy sees real availability.
function CasualStore.snapshot(ctx: Ports.Context): (boolean, { CasualMatchRegistry.Listing })
	local now = ctx.clock.now()
	local ok, entries = ctx.stores.casual.list(CasualStore.LIST_LIMIT)
	if not ok then
		return false, {}
	end
	local listings = {}
	for _, item in entries do
		local value = item.value
		local listing = if typeof(value) == "table"
			then CasualMatchRegistry.parseListing(value.listing)
			else nil
		if listing then
			listing.record.players += SeatHolds.count(value.holds, now)
			table.insert(listings, listing)
		end
	end
	return true, listings
end

local function takeHold(
	ctx: Ports.Context,
	matchId: string,
	userIds: { number },
	request: CasualMatchRegistry.Request,
	config: LiveConfig.Config
): string?
	local now = ctx.clock.now()
	local token = ctx.ids.newId()
	local taken = false
	ctx.stores.casual.update(matchId, function(old)
		taken = false -- UpdateAsync may run this more than once: reset per run
		if not old then
			return nil
		end
		local listing = CasualMatchRegistry.parseListing(old.listing)
		if not listing then
			return nil
		end
		local holds = SeatHolds.prune(old.holds, now)
		listing.record.players += SeatHolds.count(holds, now)
		if CasualMatchRegistry.evaluate(listing, request, config, now) ~= nil then
			return nil -- raced: no longer fits
		end
		holds[token] =
			{ seats = #userIds, userIds = table.clone(userIds), expiresAt = now + SeatHolds.TTL }
		taken = true
		return { listing = old.listing, holds = holds }
	end, ttl(config))
	return if taken then token else nil
end

-- Picks a Casual match for `userIds` (a solo player or a whole party) and holds their seats.
-- Returns a teleport plan; "create" means the caller should reserve a new Match server.
-- `snapshot` lets a caller reuse one read for several plans (and lets specs model two Hubs that
-- read before either commits); the hold itself always re-checks the live record.
function CasualStore.plan(
	ctx: Ports.Context,
	userIds: { number },
	modeId: string?,
	config: LiveConfig.Config,
	snapshot: { CasualMatchRegistry.Listing }?,
	preferMatchId: string?
): JoinPlan
	local request: CasualMatchRegistry.Request = { partySize = #userIds, modeId = modeId }
	local now = ctx.clock.now()
	local ok = true
	local listings: { CasualMatchRegistry.Listing } = {}
	if snapshot then
		listings = table.clone(snapshot)
	else
		ok, listings = CasualStore.snapshot(ctx)
	end
	if not ok then
		return { kind = "unavailable", inProgress = false, reason = "storeUnavailable" }
	end
	-- A returning player's own match first, if it still takes them.
	if preferMatchId then
		for _, listing in listings do
			if
				listing.record.matchId == preferMatchId
				and CasualMatchRegistry.evaluate(listing, request, config, now) == nil
			then
				local entry = MatchDirectory.byMatchId(ctx, preferMatchId)
				local token = if entry and not entry.closed
					then takeHold(ctx, preferMatchId, userIds, request, config)
					else nil
				if entry and token then
					return {
						kind = "join",
						matchId = preferMatchId,
						inProgress = listing.record.phase == "Live",
						holdToken = token,
						target = MatchDirectory.target(entry),
						modeId = listing.record.mode,
						mapId = listing.record.map,
					}
				end
			end
		end
	end
	for _ = 1, CasualStore.MAX_ATTEMPTS do
		local decision = CasualMatchRegistry.select(listings, request, config, now)
		if decision.kind ~= "join" then
			return {
				kind = decision.kind,
				inProgress = false,
				modeId = decision.modeId,
				mapId = decision.mapId,
				reason = decision.reason,
			}
		end
		local matchId = decision.matchId :: string
		local entry = MatchDirectory.byMatchId(ctx, matchId)
		local token: string? = nil
		if entry and not entry.closed then
			token = takeHold(ctx, matchId, userIds, request, config)
		end
		if entry and token then
			return {
				kind = "join",
				matchId = matchId,
				inProgress = decision.inProgress,
				holdToken = token,
				target = MatchDirectory.target(entry),
				modeId = decision.modeId,
				mapId = decision.mapId,
			}
		end
		-- Lost the race (or no directory entry): drop it and choose again.
		for index, listing in listings do
			if listing.record.matchId == matchId then
				table.remove(listings, index)
				break
			end
		end
	end
	return { kind = "unavailable", inProgress = false, reason = "contended" }
end

-- A teleport failed: give the seats back at once instead of waiting for the hold to expire.
function CasualStore.releaseHold(
	ctx: Ports.Context,
	matchId: string,
	token: string,
	config: LiveConfig.Config
)
	local now = ctx.clock.now()
	ctx.stores.casual.update(matchId, function(old)
		if not old then
			return nil
		end
		local holds = SeatHolds.prune(old.holds, now)
		holds[token] = nil
		return { listing = old.listing, holds = holds }
	end, ttl(config))
end

-- Reserves and lists a brand-new Casual match, holding the requesters' seats.
function CasualStore.create(
	ctx: Ports.Context,
	userIds: { number },
	modeId: string,
	mapId: string,
	config: LiveConfig.Config
): JoinPlan
	local placeId = ctx.places.placeFor("Match")
	if not placeId then
		return { kind = "unavailable", inProgress = false, reason = "placeNotConfigured" }
	end
	local ok, accessCode, privateServerId = ctx.reservations.reserve(placeId)
	if not ok or not accessCode or not privateServerId then
		return { kind = "unavailable", inProgress = false, reason = "reserveFailed" }
	end
	local now = ctx.clock.now()
	local matchId = ctx.ids.newId()
	local entry: MatchDirectory.Entry = {
		matchId = matchId,
		matchType = "Casual",
		modeId = modeId,
		mapId = mapId,
		placeId = placeId,
		accessCode = accessCode,
		privateServerId = privateServerId,
		capacity = 16,
		createdAt = now,
		closed = false,
	}
	if not MatchDirectory.register(ctx, entry) then
		return { kind = "unavailable", inProgress = false, reason = "storeUnavailable" }
	end
	local listing: CasualMatchRegistry.Listing = {
		record = {
			matchId = matchId,
			matchType = "Casual",
			mode = modeId,
			map = mapId,
			phase = "Waiting",
			players = 0,
			capacity = 16,
			joinPolicy = "open",
			heartbeatAt = now,
		},
	}
	CasualStore.heartbeat(ctx, listing, config)
	local token = takeHold(ctx, matchId, userIds, { partySize = #userIds, modeId = modeId }, config)
	return {
		kind = "join",
		matchId = matchId,
		inProgress = false,
		holdToken = token,
		target = MatchDirectory.target(entry),
		modeId = modeId,
		mapId = mapId,
	}
end

return table.freeze(CasualStore)
