--!strict
-- casual.join, casual.playAgain, ranked.*, custom.*, hub.return. The client names an intent; the
-- server decides. Eligibility, MMR and level always come from loaded profiles.
--
-- THE YARD (Beginner role, docs/architecture/THE_YARD.md) is the same social runtime: on a Beginner
-- server with its round host, casual.join, casual.playAgain and hub.return mean exactly what they
-- mean on a Hub (PLAY, Play Next, back to the social space). Nobody is ever enrolled otherwise.
--
-- Public Casual runs on the Hub server itself (docs/architecture/HUB_HOSTED_CASUAL.md): on a Hub,
-- casual.join (PLAY), casual.playAgain (Play Next) and hub.return (Return to Hub) go to this
-- server's Casual host (`server.casualHost`) and never reach CasualStore, a reservation or the
-- TeleportCoordinator. Ranked and Customs still travel to a reserved Match server.
-- `MatchHandlers.dedicatedCasual` keeps the reserved-Casual-server path for dedicated sessions
-- (events, tests); no client intent reaches it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CustomGameCode = require(Shared.CustomGames.CustomGameCode)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local YardFlow = require(Shared.Maps.Yard.YardFlow)
local CasualStore = require(script.Parent.Parent.CasualStore)
local CustomHandlers = require(script.Parent.CustomHandlers)
local CustomStore = require(script.Parent.Parent.CustomStore)
local PartyTravel = require(script.Parent.Parent.PartyTravel)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local Ports = require(script.Parent.Parent.Ports)
local RankedStore = require(script.Parent.Parent.RankedStore)
local ReconnectStore = require(script.Parent.Parent.ReconnectStore)
local StagingPublisher = require(script.Parent.Parent.StagingPublisher)
local TeleportCoordinator = require(script.Parent.Parent.TeleportCoordinator)

type Server = PlatformServer.Server

local SERVICE_REASONS: { [string]: boolean } = {
	storeUnavailable = true,
	placeNotConfigured = true,
	reserveFailed = true,
	contended = true,
	verifyUnavailable = true,
}

local function fail(domain: string, reason: string?): ErrorCodes.Result
	if reason and SERVICE_REASONS[reason] then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE")
	end
	return ErrorCodes.failReason(domain, reason)
end

local MatchHandlers = {}

-- Who travels: the caller alone, or their whole party if they lead one. Only the leader of a
-- party may start a party action, and only while the party is idle.
function MatchHandlers.group(
	server: Server,
	userId: number,
	kind: PartyRegistry.QueueKind,
	modeId: string
): ({ number }?, PartyRegistry.Party?, ErrorCodes.Result?)
	local party = PartyRegistry.partyOf(server.parties, userId)
	if not party then
		return { userId }, nil, nil
	end
	if party.leaderUserId ~= userId then
		return nil, nil, ErrorCodes.fail("PARTY_NOT_LEADER")
	end
	if party.queueState ~= "idle" then
		return nil, nil, ErrorCodes.fail("PARTY_BUSY")
	end
	local why = PartyRegistry.queueEligibility(party, kind, modeId)
	if why then
		return nil, nil, ErrorCodes.failReason("party", why)
	end
	return PartyRegistry.teleportGroup(party), party, nil
end

local function anyBusy(server: Server, userIds: { number }): ErrorCodes.Result?
	for _, id in userIds do
		if TeleportCoordinator.isPending(server.coordinator, id) then
			return ErrorCodes.fail("TELEPORT_IN_PROGRESS")
		end
		if server.queued[id] then
			return ErrorCodes.fail("QUEUE_ALREADY_JOINED")
		end
	end
	return nil
end

local function enqueueRanked(
	server: Server,
	userId: number,
	group: { number },
	modeId: string,
	directRequeue: boolean
): ErrorCodes.Result
	local eligibility = {}
	local mmrTotal = 0
	for _, member in group do
		local profile, readOnly = server.ctx.profiles.get(member)
		if not profile then
			return ErrorCodes.fail("PROFILE_NOT_READY")
		end
		local result = RankedEligibility.check(profile, readOnly, server.live)
		eligibility[member] = result
		mmrTotal += profile.Ranked.MMR
	end
	local ticket, why = RankedStore.enqueue(server.ctx, {
		userId = userId,
		members = group,
		modeId = modeId,
		mmr = mmrTotal / #group,
		eligibility = eligibility,
		directRequeue = directRequeue,
	})
	if not ticket then
		if why == "ineligible" then
			local mine = eligibility[userId]
			return {
				ok = false,
				code = "QUEUE_NOT_ELIGIBLE",
				data = { failed = mine and mine.failed },
			}
		end
		return fail("ranked", why)
	end
	server.queued[userId] =
		{ modeId = modeId, since = ticket.enqueuedAt, refreshedAt = ticket.enqueuedAt }
	StagingPublisher.travel(
		server,
		group,
		"ranked",
		"searching",
		{ modeId = modeId, since = ticket.enqueuedAt }
	)
	for _, member in group do
		server.ctx.push.send(
			member,
			"queue",
			{ state = "searching", modeId = modeId, since = ticket.enqueuedAt }
		)
		server.ctx.analytics.emit("queue_joined", { userId = member, queue = "ranked:" .. modeId })
	end
	return ErrorCodes.ok({ state = "searching", since = ticket.enqueuedAt })
end

local function toHub(server: Server, userId: number, autoJoin: boolean?): ErrorCodes.Result
	local purpose = "toHub"
	if server.role == "Beginner" then
		local profile, readOnly = server.ctx.profiles.get(userId)
		if not profile then
			return ErrorCodes.fail("PROFILE_NOT_READY")
		end
		local status =
			PlayerRouting.graduationStatus(PlayerRouting.factsFromProfile(profile, readOnly))
		if status == "beginner" then
			return ErrorCodes.fail("NOT_AVAILABLE_HERE") -- levels 1-4 stay in the Beginner place
		end
		purpose = if status == "pending" then "graduation" else "toHub"
	elseif server.role == "Match" then
		purpose = "results"
	end
	local placeId = server.ctx.places.placeFor("Hub")
	if not placeId then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE")
	end
	local sent = TeleportCoordinator.send(server.coordinator, {
		purpose = purpose :: any,
		userIds = { userId },
		target = { placeId = placeId },
		autoJoin = autoJoin,
	})
	return if sent.ok then ErrorCodes.ok() else ErrorCodes.fail(sent.code or "TELEPORT_FAILED")
end

-- A reserved Casual Match server for `userId` (and their party): CasualStore picks or creates the
-- match and the coordinator moves them. Dedicated sessions only (events, tests): public PLAY never
-- calls this; it runs on the Hub server itself (casual.join below).
function MatchHandlers.dedicatedCasual(
	server: Server,
	userId: number,
	payload: { [string]: any }
): ErrorCodes.Result
	local modeId = payload.modeId or "keep_the_pumpkin"
	local group, party, refusal = MatchHandlers.group(server, userId, "casual", modeId)
	if refusal then
		return refusal
	end
	local members = group :: { number }
	local busy = anyBusy(server, members)
	if busy then
		return busy
	end
	local prefer = if #members == 1
		then ReconnectStore.casualPreference(server.ctx, userId)
		else nil
	local plan = CasualStore.plan(server.ctx, members, payload.modeId, server.live, nil, prefer)
	if plan.kind == "create" then
		plan = CasualStore.create(
			server.ctx,
			members,
			plan.modeId :: string,
			plan.mapId :: string,
			server.live
		)
	end
	if plan.kind ~= "join" or not plan.target then
		return fail("casual", plan.reason)
	end
	if party then
		PartyTravel.depart(server.ctx, party)
	end
	local sent = TeleportCoordinator.send(server.coordinator, {
		purpose = "casual",
		userIds = members,
		target = plan.target,
		matchId = plan.matchId,
		holdToken = plan.holdToken,
		partyId = if party then party.partyId else nil,
	})
	if not sent.ok then
		return ErrorCodes.fail(sent.code or "TELEPORT_FAILED")
	end
	StagingPublisher.travel(
		server,
		members,
		if plan.inProgress then "casualJoinInProgress" else "casualFresh",
		"teleporting",
		{ modeId = plan.modeId, mapId = plan.mapId }
	)
	for _, member in members do
		server.ctx.analytics.emit("match_joined", {
			matchId = plan.matchId,
			userId = member,
			matchType = "Casual",
			mode = plan.modeId,
			joinInProgress = plan.inProgress,
			partySize = #members,
		})
	end
	return ErrorCodes.ok({ inProgress = plan.inProgress })
end

-- Hub and Beginner (THE YARD) servers: this server's same-server rounds, or a clear refusal when
-- they are not running. Both run the same host and the same state machine.
local function casualHost(server: Server): (Ports.CasualHost?, ErrorCodes.Result?)
	if server.role ~= "Hub" and server.role ~= "Beginner" then
		return nil, ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	local host = server.casualHost
	if not host then
		return nil, ErrorCodes.fail("QUEUE_MODE_UNAVAILABLE")
	end
	return host, nil
end

function MatchHandlers.routes(): { [string]: any }
	return {
		["casual.join"] = {
			bucket = "queue",
			roles = { "Hub", "Beginner" },
			blockedInMaintenance = true,
			-- PLAY: join THIS server's round (or queue for its next one). Same server. The Hub's
			-- public Casual and THE YARD answer it identically.
			handler = function(server: Server, userId: number)
				local host, refusal = casualHost(server)
				if not host then
					return refusal :: ErrorCodes.Result
				end
				local busy = anyBusy(server, { userId })
				if busy then
					return busy
				end
				if server.role == "Beginner" then
					-- THE YARD: a graduate is on their way to the town (the gate beat, then the
					-- Hub); PLAY waits. The profile decides, never the client.
					local profile, readOnly = server.ctx.profiles.get(userId)
					if not profile then
						return ErrorCodes.fail("PROFILE_NOT_READY")
					end
					local refused = YardFlow.playBlock(
						PlayerRouting.graduationStatus(
							PlayerRouting.factsFromProfile(profile, readOnly)
						)
					)
					if refused then
						return ErrorCodes.fail(refused)
					end
				end
				local result = host.play(userId)
				local data = if result.ok and typeof(result.data) == "table"
					then result.data
					else nil
				server.ctx.analytics.emit("hub_play_pressed", {
					userId = userId,
					ok = result.ok,
					outcome = if data
						then tostring(data.state)
						else tostring(result.code or "unknown"),
					reason = if data and typeof(data.reason) == "string" then data.reason else nil,
				})
				return result
			end,
		},
		["casual.watch"] = {
			bucket = "queue",
			roles = { "Hub" },
			-- WATCH: look at this Hub's live round from the plaza. No payload; the host re-derives
			-- every fact (live round, the viewer's own state) and never seats the viewer.
			handler = function(server: Server, userId: number)
				local host, refusal = casualHost(server)
				if not host then
					return refusal :: ErrorCodes.Result
				end
				local watch = host.watch
				if not watch then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				local busy = anyBusy(server, { userId })
				if busy then
					return busy
				end
				return watch(userId)
			end,
		},
		["ranked.queue"] = {
			bucket = "queue",
			roles = { "Hub" },
			flag = "ranked",
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number, payload)
				local group, party, refusal =
					MatchHandlers.group(server, userId, "ranked", payload.modeId)
				if refusal then
					return refusal
				end
				local members = group :: { number }
				local busy = anyBusy(server, members)
				if busy then
					return busy
				end
				local result = enqueueRanked(server, userId, members, payload.modeId, false)
				if result.ok and party then
					PartyRegistry.setQueue(server.parties, userId, "queued", "ranked")
				end
				return result
			end,
		},
		["ranked.cancel"] = {
			bucket = "queue",
			handler = function(server: Server, userId: number)
				local ok, why = RankedStore.cancel(server.ctx, userId)
				if not ok then
					return if why == "matched" then ErrorCodes.fail("BUSY") else fail("ranked", why)
				end
				local party = PartyRegistry.partyOf(server.parties, userId)
				local members: { number } = if party then party.members else { userId }
				StagingPublisher.travel(server, members, "ranked", "idle")
				for _, member in members do
					server.queued[member] = nil
					server.ctx.push.send(member, "queue", { state = "idle" })
					server.ctx.analytics.emit("queue_left", {
						userId = member,
						queue = "ranked",
						waitSeconds = 0,
						reason = "cancelled",
					})
				end
				if party then
					PartyRegistry.setQueue(server.parties, party.leaderUserId, "idle", nil)
				end
				return ErrorCodes.ok({ state = "idle" })
			end,
		},
		["ranked.playAgain"] = {
			bucket = "queue",
			roles = { "Match" },
			flag = "ranked",
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number)
				local match = server.match
				if not match or match.entry.matchType ~= "Ranked" or match.phase ~= "Closed" then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				local roster = match.roster
				if not roster or not table.find(roster.config.expectedPlayers, userId) then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				local busy = anyBusy(server, { userId })
				if busy then
					return busy
				end
				return enqueueRanked(server, userId, { userId }, match.entry.modeId, true)
			end,
		},
		["custom.create"] = {
			bucket = "customCreate",
			roles = { "Hub" },
			flag = "customs",
			blockedInMaintenance = true,
			-- Validate, reserve, claim a code and send the host to their lobby
			-- (Handlers/CustomHandlers). Only the human code and the public view come back.
			handler = function(server: Server, userId: number, payload)
				return CustomHandlers.create(server, userId, payload)
			end,
		},
		["custom.join"] = {
			bucket = "customJoin",
			roles = { "Hub" },
			flag = "customs",
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number, payload)
				local busy = anyBusy(server, { userId })
				if busy then
					return busy
				end
				local joined = CustomStore.join(
					server.ctx,
					userId,
					payload.code,
					server.live,
					payload.spectate
				)
				if not joined.ok or not joined.target then
					return fail("custom", joined.reason)
				end
				local sent = TeleportCoordinator.send(server.coordinator, {
					purpose = "custom",
					userIds = { userId },
					target = joined.target,
					matchId = joined.matchId,
					holdToken = joined.holdToken,
				})
				if not sent.ok then
					return ErrorCodes.fail(sent.code or "TELEPORT_FAILED")
				end
				StagingPublisher.travel(server, { userId }, "custom", "teleporting")
				-- A party leader going into a Custom: members get the human code to follow (their
				-- own join is checked like anyone's, including friends-only).
				local party = PartyRegistry.partyOf(server.parties, userId)
				if party and party.leaderUserId == userId then
					local code = CustomGameCode.normalize(payload.code)
					PartyRegistry.setFollow(server.parties, userId, code)
					for _, member in party.members do
						if member ~= userId then
							server.ctx.push.send(member, "partyFollow", { code = code })
						end
					end
				end
				return ErrorCodes.ok()
			end,
		},
		["custom.leave"] = {
			bucket = "queue",
			roles = { "Match" },
			handler = function(server: Server, userId: number)
				local match = server.match
				if not match or match.entry.matchType ~= "Custom" then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				return toHub(server, userId)
			end,
		},
		-- Play Next. On a Hub: queued for this server's next Casual round, back in the Hub while it
		-- forms (same server). On a dedicated Casual Match server: back through the Hub, which runs
		-- the next Current Game on arrival, only once the match has closed (results saved by then).
		["casual.playAgain"] = {
			bucket = "queue",
			roles = { "Match", "Hub", "Beginner" },
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number)
				if server.role == "Hub" or server.role == "Beginner" then
					local host, refusal = casualHost(server)
					if not host then
						return refusal :: ErrorCodes.Result
					end
					return host.playNext(userId)
				end
				local match = server.match
				if not match or match.entry.matchType ~= "Casual" or match.phase ~= "Closed" then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				if TeleportCoordinator.isPending(server.coordinator, userId) then
					return ErrorCodes.fail("TELEPORT_IN_PROGRESS")
				end
				return toHub(server, userId, true)
			end,
		},
		-- Return to Hub. On a Hub: SOCIAL again in this server's Hub (never enrolled, no travel).
		-- Elsewhere: the trip back to a Hub.
		["hub.return"] = {
			bucket = "queue",
			roles = { "Match", "Beginner", "Hub" },
			handler = function(server: Server, userId: number)
				-- The Hub, and THE YARD with its round host: back to the social space, same server.
				-- (A graduate leaves the Yard through the Graduation Gate: BeginnerRuntime.tick.)
				if server.role == "Hub" or (server.role == "Beginner" and server.casualHost) then
					local host, refusal = casualHost(server)
					if not host then
						return refusal :: ErrorCodes.Result
					end
					return host.returnToSocial(userId)
				end
				return toHub(server, userId)
			end,
		},
	}
end

return table.freeze(MatchHandlers)
