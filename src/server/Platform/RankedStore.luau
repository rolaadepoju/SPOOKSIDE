--!strict
-- Distributed Ranked queue over MemoryStore. The pure RankedQueue decides WHO may queue and HOW
-- tickets group into lobbies; this module makes it safe across servers:
--
--   rankedQueue  t:<LeaderUserId> → ticket          u:<UserId> → { leader, ticketId }
--   rankedLeases mode:<ModeId>    → { holder = JobId, expiresAt }
--   rankedAssignments a:<UserId>  → { matchId }      f:<MatchId>:<UserId> → teleport failed
--
-- * Dedupe: every member's `u:` key is claimed atomically before a ticket exists, so a player
--   can never hold two tickets (two tabs, two servers, Play Again racing a Hub).
-- * One matchmaker per mode at a time holds a short lease, but correctness does NOT depend on
--   it: a lobby commits only if every ticket flips queued → matched atomically; if any flip
--   fails (another matchmaker got there first), the flips already made are rolled back. No
--   player can be matched twice even when two leases overlap.
-- * The server holding the player polls `a:<UserId>` and teleports them; the Match server
--   clears the assignment and index on arrival.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local LiveConfig = require(Shared.Flags.LiveConfig)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local RankedQueue = require(Shared.Matchmaking.RankedQueue)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)

export type Ticket = {
	ticketId: string,
	userId: number,
	members: { number },
	modeId: string,
	mmr: number,
	region: string?,
	enqueuedAt: number,
	refreshedAt: number?, -- last time the home server confirmed the player still waits
	state: "queued" | "matched" | "cancelled",
	matchId: string?,
	homeJobId: string,
	directRequeue: boolean,
}

local RankedStore = {}

RankedStore.TICKET_TTL = 300 -- refreshed by the home server while the player waits
-- A queued ticket whose home server has not refreshed it for this long is stale (the server
-- crashed or lost the player without cancelling): it is never matched, and the matchmaker removes
-- it. Must stay well above the home server's refresh interval (PlatformRuntime).
RankedStore.STALE_SECONDS = 35
RankedStore.LEASE_SECONDS = 15
RankedStore.ASSIGNMENT_TTL = 180
RankedStore.LIST_LIMIT = 400

local function ticketKey(leader: number): string
	return "t:" .. leader
end

local function indexKey(userId: number): string
	return "u:" .. userId
end

local function release(ctx: Ports.Context, userIds: { number })
	for _, userId in userIds do
		ctx.stores.rankedQueue.remove(indexKey(userId))
	end
end

-- Queues a validated request. `reason` uses RankedQueue rejection names plus
-- "storeUnavailable".
function RankedStore.enqueue(
	ctx: Ports.Context,
	request: RankedQueue.RankedQueueRequest
): (Ticket?, string?)
	local rejection = RankedQueue.validate(RankedQueue.new(), request)
	if rejection then
		return nil, rejection
	end
	local now = ctx.clock.now()
	local ticketId = ctx.ids.newId()
	local claimed: { number } = {}
	for _, userId in request.members do
		local conflict = false
		local ok = ctx.stores.rankedQueue.update(indexKey(userId), function(old)
			conflict = false -- UpdateAsync may run this more than once
			if old ~= nil then
				conflict = true
				return nil
			end
			return { leader = request.userId, ticketId = ticketId }
		end, RankedStore.TICKET_TTL)
		if not ok or conflict then
			release(ctx, claimed)
			return nil, if ok then "alreadyQueued" else "storeUnavailable"
		end
		table.insert(claimed, userId)
	end
	local ticket: Ticket = {
		ticketId = ticketId,
		userId = request.userId,
		members = table.clone(request.members),
		modeId = request.modeId,
		mmr = request.mmr,
		region = request.region,
		enqueuedAt = now,
		refreshedAt = now,
		state = "queued",
		matchId = nil,
		homeJobId = ctx.jobId,
		directRequeue = request.directRequeue == true,
	}
	if
		not ctx.stores.rankedQueue.set(ticketKey(request.userId), ticket, RankedStore.TICKET_TTL)
	then
		release(ctx, claimed)
		return nil, "storeUnavailable"
	end
	return ticket, nil
end

-- Any member cancels the whole ticket, unless a match already claimed it.
function RankedStore.cancel(ctx: Ports.Context, userId: number): (boolean, string?)
	local ok, index = ctx.stores.rankedQueue.get(indexKey(userId))
	if not ok then
		return false, "storeUnavailable"
	end
	if typeof(index) ~= "table" then
		return false, "notQueued"
	end
	local okAssigned, assigned = ctx.stores.rankedAssignments.get("a:" .. userId)
	if okAssigned and assigned ~= nil then
		return false, "matched"
	end
	local state: string? = nil
	local members: { number } = {}
	ctx.stores.rankedQueue.update(ticketKey(index.leader), function(old)
		state = nil
		members = {}
		if typeof(old) ~= "table" or old.ticketId ~= index.ticketId then
			return nil
		end
		state = old.state
		members = old.members
		if old.state ~= "queued" then
			return nil
		end
		old.state = "cancelled"
		return old
	end, 30)
	if state == "matched" then
		return false, "matched"
	end
	ctx.stores.rankedQueue.remove(ticketKey(index.leader))
	release(ctx, if #members > 0 then members else { userId })
	return true, nil
end

-- Keeps a waiting ticket alive (and every member's dedupe key with it, so the index never expires
-- under a live ticket). Returns false once it is gone or matched.
function RankedStore.refresh(ctx: Ports.Context, leader: number): boolean
	local alive = false
	local members: { number } = {}
	local now = ctx.clock.now()
	ctx.stores.rankedQueue.update(ticketKey(leader), function(old)
		alive = false
		if typeof(old) == "table" and old.state == "queued" then
			alive = true
			members = old.members
			old.refreshedAt = now
			return old
		end
		return nil
	end, RankedStore.TICKET_TTL)
	if alive then
		for _, userId in members do
			ctx.stores.rankedQueue.update(indexKey(userId), function(old)
				return if typeof(old) == "table" then old else nil
			end, RankedStore.TICKET_TTL)
		end
	end
	return alive
end

function RankedStore.isStale(ticket: { [string]: any }, now: number): boolean
	local seen = ticket.refreshedAt or ticket.enqueuedAt
	return typeof(seen) ~= "number" or now - seen > RankedStore.STALE_SECONDS
end

-- Removes a stale queued ticket and its members' dedupe keys (only if it is still that queued
-- ticket: a ticket matched or refreshed meanwhile is left alone).
local function sweep(ctx: Ports.Context, ticket: { [string]: any })
	local removed = false
	local now = ctx.clock.now()
	ctx.stores.rankedQueue.update(ticketKey(ticket.userId), function(old)
		removed = false
		if
			typeof(old) ~= "table"
			or old.ticketId ~= ticket.ticketId
			or old.state ~= "queued"
			or not RankedStore.isStale(old, now)
		then
			return nil
		end
		removed = true
		old.state = "cancelled"
		return old
	end, 30)
	if removed then
		ctx.stores.rankedQueue.remove(ticketKey(ticket.userId))
		for _, userId in ticket.members do
			-- Only this ticket's key: the player may already hold a newer ticket.
			local ok, index = ctx.stores.rankedQueue.get(indexKey(userId))
			if ok and typeof(index) == "table" and index.ticketId == ticket.ticketId then
				ctx.stores.rankedQueue.remove(indexKey(userId))
			end
		end
	end
end

-- Takes or renews the matchmaking lease for `modeId`.
function RankedStore.acquireLease(ctx: Ports.Context, modeId: string): boolean
	local now = ctx.clock.now()
	local mine = false
	ctx.stores.rankedLeases.update("mode:" .. modeId, function(old)
		mine = false
		if typeof(old) == "table" and old.holder ~= ctx.jobId and old.expiresAt > now then
			return nil
		end
		mine = true
		return { holder = ctx.jobId, expiresAt = now + RankedStore.LEASE_SECONDS }
	end, RankedStore.LEASE_SECONDS * 2)
	return mine
end

-- Reads the queued tickets for a mode into a pure RankedQueue and forms lobbies.
function RankedStore.plan(
	ctx: Ports.Context,
	modeId: string,
	config: LiveConfig.Config
): { RankedQueue.RankedMatchCandidate }
	local ok, items = ctx.stores.rankedQueue.list(RankedStore.LIST_LIMIT)
	if not ok then
		return {}
	end
	local queue = RankedQueue.new()
	local now = ctx.clock.now()
	for _, item in items do
		local ticket = item.value
		if
			string.sub(item.key, 1, 2) == "t:"
			and typeof(ticket) == "table"
			and ticket.state == "queued"
			and ticket.modeId == modeId
		then
			if RankedStore.isStale(ticket, now) then
				-- Nobody is refreshing it: never put it in a lobby (that player would be a
				-- no-show), and clear it so its members can queue again.
				sweep(ctx, ticket)
				continue
			end
			local entry: RankedQueue.RankedQueueEntry = {
				ticketId = ticket.ticketId,
				userId = ticket.userId,
				members = ticket.members,
				modeId = ticket.modeId,
				mmr = ticket.mmr,
				region = ticket.region,
				enqueuedAt = ticket.enqueuedAt,
				state = "queued",
				directRequeue = ticket.directRequeue,
			}
			queue.tickets[entry.ticketId] = entry
			for _, member in entry.members do
				queue.entries[member] = entry
			end
		end
	end
	return RankedQueue.formMatches(queue, modeId, config, ctx.clock.now())
end

local function flip(
	ctx: Ports.Context,
	ticket: RankedQueue.RankedQueueEntry,
	from: string,
	to: string,
	matchId: string
): boolean
	local done = false
	ctx.stores.rankedQueue.update(ticketKey(ticket.userId), function(old)
		done = false
		if typeof(old) ~= "table" or old.ticketId ~= ticket.ticketId or old.state ~= from then
			return nil
		end
		if from == "matched" and old.matchId ~= matchId then
			return nil
		end
		old.state = to
		old.matchId = if to == "matched" then matchId else nil
		done = true
		return old
	end, RankedStore.TICKET_TTL)
	return done
end

local function rollback(
	ctx: Ports.Context,
	tickets: { RankedQueue.RankedQueueEntry },
	matchId: string
)
	for _, ticket in tickets do
		flip(ctx, ticket, "matched", "queued", matchId)
	end
end

-- Commits one planned lobby: atomically claims every ticket, reserves a Match server, registers
-- it with the expected roster and writes each player's assignment. Returns the reserved config
-- or a reason ("contended", "noPlayableMap", "placeNotConfigured", "reserveFailed",
-- "storeUnavailable"); on any failure every claimed ticket is back in the queue.
function RankedStore.commit(
	ctx: Ports.Context,
	candidate: RankedQueue.RankedMatchCandidate,
	config: LiveConfig.Config,
	seasonId: string?
): (RankedQueue.ReservedMatchConfig?, string?)
	local matchId = ctx.ids.newId()
	local claimed = {}
	for _, ticket in candidate.tickets do
		if not flip(ctx, ticket, "queued", "matched", matchId) then
			rollback(ctx, claimed, matchId)
			return nil, "contended"
		end
		table.insert(claimed, ticket)
	end
	local disabled = FeatureFlags.disabledSet(config.flags)
	local mapId =
		MapCatalog.playableFor(candidate.modeId, disabled, config.settings.custom.allowDevMaps)[1]
	local placeId = ctx.places.placeFor("Match")
	if not mapId or not placeId then
		rollback(ctx, claimed, matchId)
		return nil, if mapId then "placeNotConfigured" else "noPlayableMap"
	end
	local ok, accessCode, privateServerId = ctx.reservations.reserve(placeId)
	if not ok or not accessCode or not privateServerId then
		rollback(ctx, claimed, matchId)
		return nil, "reserveFailed"
	end
	local reserved = RankedQueue.reserve(candidate, matchId, mapId, seasonId, config)
	local registered = MatchDirectory.register(ctx, {
		matchId = matchId,
		matchType = "Ranked",
		modeId = candidate.modeId,
		mapId = mapId,
		seasonId = seasonId,
		placeId = placeId,
		accessCode = accessCode,
		privateServerId = privateServerId,
		expectedPlayers = table.clone(candidate.players),
		capacity = #candidate.players,
		createdAt = ctx.clock.now(),
		closed = false,
	})
	if not registered then
		rollback(ctx, claimed, matchId)
		return nil, "storeUnavailable"
	end
	for _, userId in candidate.players do
		ctx.stores.rankedAssignments.set(
			"a:" .. userId,
			{ matchId = matchId },
			RankedStore.ASSIGNMENT_TTL
		)
	end
	-- Tickets stay as "matched" until they expire, so a late cancel sees the claim (and is
	-- refused) instead of finding nothing and "cancelling" a player already in a lobby.
	return reserved, nil
end

-- One matchmaking pass for a mode on this server (call every few seconds from a Hub).
function RankedStore.runMatchmaking(
	ctx: Ports.Context,
	modeId: string,
	config: LiveConfig.Config,
	seasonId: string?
): { RankedQueue.ReservedMatchConfig }
	local made = {}
	if not RankedStore.acquireLease(ctx, modeId) then
		return made
	end
	for _, candidate in RankedStore.plan(ctx, modeId, config) do
		local reserved = RankedStore.commit(ctx, candidate, config, seasonId)
		if reserved then
			table.insert(made, reserved)
		end
	end
	return made
end

-- The match a player has been assigned to, with its server-side destination.
function RankedStore.assignment(ctx: Ports.Context, userId: number): MatchDirectory.Entry?
	local ok, value = ctx.stores.rankedAssignments.get("a:" .. userId)
	if not ok or typeof(value) ~= "table" then
		return nil
	end
	local entry = MatchDirectory.byMatchId(ctx, value.matchId)
	if
		not entry
		or entry.closed
		or not entry.expectedPlayers
		or not table.find(entry.expectedPlayers, userId)
	then
		return nil
	end
	return entry
end

-- The Match server saw the player arrive: the assignment and queue index are spent.
function RankedStore.arrived(ctx: Ports.Context, userId: number)
	ctx.stores.rankedAssignments.remove("a:" .. userId)
	release(ctx, { userId })
end

-- The player is no longer heading to `matchId` (teleport failed, or they left): free them to
-- queue again right away instead of waiting for the TTLs.
function RankedStore.releasePlayer(ctx: Ports.Context, userId: number)
	RankedStore.arrived(ctx, userId)
end

-- The sending server reports a failed teleport, so the Match server excuses the player.
function RankedStore.markTeleportFailed(
	ctx: Ports.Context,
	matchId: string,
	userId: number
): boolean
	return ctx.stores.rankedAssignments.set(
		string.format("f:%s:%d", matchId, userId),
		{ at = ctx.clock.now() },
		RankedStore.ASSIGNMENT_TTL
	)
end

function RankedStore.teleportFailed(ctx: Ports.Context, matchId: string, userId: number): boolean
	local ok, value = ctx.stores.rankedAssignments.get(string.format("f:%s:%d", matchId, userId))
	return ok and value ~= nil
end

return table.freeze(RankedStore)
