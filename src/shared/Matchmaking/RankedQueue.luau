--!strict
-- Ranked queue and match formation (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §6,
-- RANKED_SYSTEM.md §1). Matchmaking POLICY only: who may queue, how tickets group into a lobby,
-- and the reserved-server config a new Ranked match is created with. Roblox adapters (MemoryStore
-- queue, ReserveServer, TeleportAsync) wrap this module and never decide anything themselves.
--
--   Hub Ranked Portal → enqueue → formMatches → MatchFound → reserved Match server
--     → RankedRoster (expected players, load timeout, countdown) → match → results
--     → PLAY AGAIN (playAgainRequest → enqueue) | RETURN TO HUB
--
-- Rating math is not here (Ranked/RankedMath). `mmr` on a ticket is the hidden Ranked rating.

local Shared = script.Parent.Parent
local LiveConfig = require(Shared.Flags.LiveConfig)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local RankedEligibility = require(Shared.Routing.RankedEligibility)

-- Built by the Hub server from the server-loaded profile and party registry.
export type RankedQueueRequest = {
	userId: number, -- the requester (party leader when queueing as a party)
	members: { number }, -- everyone queueing on this ticket, requester included
	modeId: string,
	mmr: number, -- hidden MMR from the profile
	region: string?,
	eligibility: { [number]: RankedEligibility.EligibilityResult }, -- per member
	directRequeue: boolean?, -- PLAY AGAIN from a Match server
}

export type QueueState = "queued" | "matched" | "cancelled"

export type RankedQueueEntry = {
	ticketId: string,
	userId: number,
	members: { number },
	modeId: string,
	mmr: number,
	region: string?,
	enqueuedAt: number,
	state: QueueState,
	directRequeue: boolean,
}

export type QueueRejection =
	"modeNotRanked"
	| "ineligible"
	| "partyNotAllowed" -- FFA Ranked is solo queue
	| "partyTooLarge"
	| "alreadyQueued"
	| "badRequest"

export type RankedMatchCandidate = {
	modeId: string,
	tickets: { RankedQueueEntry },
	players: { number },
	averageMmr: number,
}

export type ReservedMatchConfig = {
	matchId: string,
	matchType: "Ranked",
	modeId: string,
	mapId: string,
	seasonId: string?,
	expectedPlayers: { number },
	capacity: number,
	joinPolicy: "closed", -- no random join-in-progress, ever
	loadTimeoutSeconds: number,
	countdownSeconds: number,
	reconnectWindowSeconds: number,
	minPlayersToStart: number,
}

-- What each queued player is told; the access code stays on the server.
export type MatchFound = {
	matchId: string,
	modeId: string,
	mapId: string,
	players: number,
}

export type Queue = {
	entries: { [number]: RankedQueueEntry }, -- by every member's userId
	tickets: { [string]: RankedQueueEntry },
	nextTicket: number,
}

local RankedQueue = {}

function RankedQueue.new(): Queue
	return { entries = {}, tickets = {}, nextTicket = 1 }
end

-- Why `request` may not queue, or nil.
function RankedQueue.validate(queue: Queue, request: RankedQueueRequest): QueueRejection?
	local members = request.members
	if #members == 0 or table.find(members, request.userId) == nil then
		return "badRequest"
	end
	local mode = ModeCatalog.get(request.modeId)
	if not mode or not mode.rankedEligible then
		return "modeNotRanked"
	end
	if #members > 1 then
		if not mode.rankedParties then
			return "partyNotAllowed"
		end
		if #members > math.max(1, mode.teamSize) then
			return "partyTooLarge"
		end
	end
	for _, userId in members do
		local eligibility = request.eligibility[userId]
		if not eligibility or not eligibility.eligible then
			return "ineligible"
		end
		local existing = queue.entries[userId]
		if existing and existing.state == "queued" then
			return "alreadyQueued"
		end
	end
	return nil
end

function RankedQueue.enqueue(
	queue: Queue,
	request: RankedQueueRequest,
	now: number
): (RankedQueueEntry?, QueueRejection?)
	local rejection = RankedQueue.validate(queue, request)
	if rejection then
		return nil, rejection :: QueueRejection
	end
	local ticketId = "rq" .. queue.nextTicket
	queue.nextTicket += 1
	local entry: RankedQueueEntry = {
		ticketId = ticketId,
		userId = request.userId,
		members = table.clone(request.members),
		modeId = request.modeId,
		mmr = request.mmr,
		region = request.region,
		enqueuedAt = now,
		state = "queued",
		directRequeue = request.directRequeue == true,
	}
	queue.tickets[ticketId] = entry
	for _, userId in entry.members do
		queue.entries[userId] = entry
	end
	return entry, nil
end

-- Leaves the queue (any member cancels the whole ticket). Returns false if not queued.
function RankedQueue.cancel(queue: Queue, userId: number): boolean
	local entry = queue.entries[userId]
	if not entry or entry.state ~= "queued" then
		return false
	end
	entry.state = "cancelled"
	queue.tickets[entry.ticketId] = nil
	for _, member in entry.members do
		queue.entries[member] = nil
	end
	return true
end

-- The MMR distance a ticket accepts after waiting: widens from the start window to the cap.
function RankedQueue.window(entry: RankedQueueEntry, config: LiveConfig.Config, now: number): number
	local rules = config.settings.ranked
	local waited = math.max(0, now - entry.enqueuedAt)
	return math.min(rules.mmrWindowMax, rules.mmrWindowStart + rules.mmrWindowGrowth * waited)
end

local function queuedTickets(queue: Queue, modeId: string): { RankedQueueEntry }
	local list = {}
	for _, entry in queue.tickets do
		if entry.state == "queued" and entry.modeId == modeId then
			table.insert(list, entry)
		end
	end
	-- Oldest first; ticket id breaks ties so formation is deterministic.
	table.sort(list, function(a, b)
		if a.enqueuedAt ~= b.enqueuedAt then
			return a.enqueuedAt < b.enqueuedAt
		end
		return a.ticketId < b.ticketId
	end)
	return list
end

-- Groups queued tickets into lobbies. The oldest waiting ticket anchors each lobby; others join
-- when both tickets' windows accept the rating gap, closest rating first. A full lobby forms at
-- once; one of at least `lobbyTarget` once the anchor waited `targetAfterSeconds`; any of at
-- least `lobbyMin` once it waited `fillAfterSeconds` (the launch population is small: a lobby
-- never waits for 8). Formed tickets are marked matched and leave the queue.
function RankedQueue.formMatches(
	queue: Queue,
	modeId: string,
	config: LiveConfig.Config,
	now: number
): { RankedMatchCandidate }
	local rules = config.settings.ranked
	local mode = ModeCatalog.get(modeId)
	local lobbyMax = math.min(rules.lobbyMax, if mode then mode.maxPlayers else rules.lobbyMax)
	local formed = {}
	local tickets = queuedTickets(queue, modeId)
	local taken: { [string]: boolean } = {}
	for _, anchor in tickets do
		if taken[anchor.ticketId] then
			continue
		end
		local anchorWindow = RankedQueue.window(anchor, config, now)
		local compatible = {}
		for _, other in tickets do
			if other ~= anchor and not taken[other.ticketId] then
				local gap = math.abs(other.mmr - anchor.mmr)
				if gap <= anchorWindow and gap <= RankedQueue.window(other, config, now) then
					table.insert(compatible, other)
				end
			end
		end
		table.sort(compatible, function(a, b)
			local ga, gb = math.abs(a.mmr - anchor.mmr), math.abs(b.mmr - anchor.mmr)
			if ga ~= gb then
				return ga < gb
			end
			if a.enqueuedAt ~= b.enqueuedAt then
				return a.enqueuedAt < b.enqueuedAt
			end
			return a.ticketId < b.ticketId
		end)
		local chosen = { anchor }
		local seats = #anchor.members
		for _, other in compatible do
			if seats + #other.members <= lobbyMax then
				table.insert(chosen, other)
				seats += #other.members
			end
			if seats == lobbyMax then
				break
			end
		end
		local waited = now - anchor.enqueuedAt
		if RankedQueue.ready(seats, waited, lobbyMax, config) then
			local players = {}
			local mmrTotal = 0
			for _, ticket in chosen do
				taken[ticket.ticketId] = true
				ticket.state = "matched"
				queue.tickets[ticket.ticketId] = nil
				for _, userId in ticket.members do
					table.insert(players, userId)
					queue.entries[userId] = nil
				end
				mmrTotal += ticket.mmr * #ticket.members
			end
			table.sort(players)
			table.insert(formed, {
				modeId = modeId,
				tickets = chosen,
				players = players,
				averageMmr = mmrTotal / #players,
			})
		end
	end
	return formed
end

-- DEV ONLY: the private dev universe may declare `devRankedMinPlayers` (Roblox/PlaceConfig →
-- PlaceDirectory.matchEnvironment) so ONE developer can live-test Ranked end to end. Honoured only
-- when the environment is "private-dev"; production and every other universe use LiveConfig.
RankedQueue.PRIVATE_DEV = "private-dev"
RankedQueue.DEV_FILL_SECONDS = 10 -- a dev lobby below lobbyMin forms after this wait

-- The smallest lobby and its wait for `config`: the live settings, or the private dev override.
function RankedQueue.lobbyMin(config: LiveConfig.Config): (number, number)
	local rules = config.settings.ranked
	local environment = config.environment
	local dev = environment and environment.devRankedMinPlayers
	if
		environment
		and environment.name == RankedQueue.PRIVATE_DEV
		and typeof(dev) == "number"
		and dev >= 1
		and dev < rules.lobbyMin
	then
		return math.floor(dev), math.min(rules.fillAfterSeconds, RankedQueue.DEV_FILL_SECONDS)
	end
	return rules.lobbyMin, rules.fillAfterSeconds
end

-- Whether a lobby of `seats` whose anchor waited `waited` seconds may form now.
function RankedQueue.ready(
	seats: number,
	waited: number,
	lobbyMax: number,
	config: LiveConfig.Config
): boolean
	local rules = config.settings.ranked
	if seats >= lobbyMax then
		return true
	end
	if seats >= math.min(rules.lobbyTarget, lobbyMax) and waited >= rules.targetAfterSeconds then
		return true
	end
	local minimum, fillAfter = RankedQueue.lobbyMin(config)
	return seats >= minimum and waited >= fillAfter
end

-- The reserved Match server's config. `matchId` comes from the server (HttpService GUID), never
-- from a client.
function RankedQueue.reserve(
	candidate: RankedMatchCandidate,
	matchId: string,
	mapId: string,
	seasonId: string?,
	config: LiveConfig.Config
): ReservedMatchConfig
	local rules = config.settings.ranked
	return table.freeze({
		matchId = matchId,
		matchType = "Ranked" :: "Ranked",
		modeId = candidate.modeId,
		mapId = mapId,
		seasonId = seasonId,
		expectedPlayers = table.freeze(table.clone(candidate.players)),
		capacity = #candidate.players,
		joinPolicy = "closed" :: "closed",
		loadTimeoutSeconds = rules.loadTimeoutSeconds,
		countdownSeconds = rules.countdownSeconds,
		reconnectWindowSeconds = rules.reconnectWindowSeconds,
		minPlayersToStart = math.min((RankedQueue.lobbyMin(config)), #candidate.players),
	})
end

function RankedQueue.matchFound(reserved: ReservedMatchConfig): MatchFound
	return {
		matchId = reserved.matchId,
		modeId = reserved.modeId,
		mapId = reserved.mapId,
		players = #reserved.expectedPlayers,
	}
end

-- PLAY AGAIN from a closed Ranked match: eligibility is re-checked from the fresh profile (the
-- result may have changed it) and the player goes straight back into the queue without a Hub.
-- Solo only for FFA modes; a team mode re-queues the whole party through the party leader.
export type DirectRequeueState = "requeued" | "ineligible" | "rejected"

function RankedQueue.playAgain(
	queue: Queue,
	userId: number,
	modeId: string,
	mmr: number,
	region: string?,
	eligibility: RankedEligibility.EligibilityResult,
	now: number
): (DirectRequeueState, RankedQueueEntry?, QueueRejection?)
	if not eligibility.eligible then
		return "ineligible", nil, "ineligible"
	end
	local entry, rejection = RankedQueue.enqueue(queue, {
		userId = userId,
		members = { userId },
		modeId = modeId,
		mmr = mmr,
		region = region,
		eligibility = { [userId] = eligibility },
		directRequeue = true,
	}, now)
	if not entry then
		return "rejected", nil, rejection :: QueueRejection?
	end
	return "requeued", entry, nil
end

return table.freeze(RankedQueue)
