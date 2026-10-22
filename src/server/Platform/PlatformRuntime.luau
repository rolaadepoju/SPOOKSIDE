--!strict
-- The platform's periodic work and player lifecycle on one server, engine-free (the Roblox
-- bootstrap calls these from Heartbeat/PlayerAdded/PlayerRemoving).
--
--   tick: teleport timeouts, Ranked matchmaking (Hubs, under the per-mode lease), assignment
--         polling for players queued from this server, ticket refresh, party cleanup.
--   playerAdded / route: adopt a travelling party, then ArrivalRouter after the profile loads.
--   playerRemoving: release everything the player held on this server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local BattlePass = require(Shared.Seasons.BattlePass)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local RankedSeasonRollover = require(Shared.Seasons.RankedSeasonRollover)
local ArrivalRouter = require(script.Parent.ArrivalRouter)
local BadgeAwarder = require(script.Parent.BadgeAwarder)
local BeginnerRuntime = require(script.Parent.BeginnerRuntime)
local CasualStore = require(script.Parent.CasualStore)
local CustomLobbyHost = require(script.Parent.CustomLobbyHost)
local CustomStore = require(script.Parent.CustomStore)
local MatchAdmission = require(script.Parent.MatchAdmission)
local MatchDirectory = require(script.Parent.MatchDirectory)
local PartyTravel = require(script.Parent.PartyTravel)
local PlatformServer = require(script.Parent.PlatformServer)
local RankedStore = require(script.Parent.RankedStore)
local StagingPublisher = require(script.Parent.StagingPublisher)
local RateLimiter = require(script.Parent.RateLimiter)
local MembershipService = require(script.Parent.MembershipService)
local TeleportCoordinator = require(script.Parent.TeleportCoordinator)
local HubPresence = require(script.Parent.HubPresence)

type Server = PlatformServer.Server

local PlatformRuntime = {}

PlatformRuntime.LISTING_BEAT_SECONDS = 5 -- well inside the 30 s listing TTL
PlatformRuntime.DIRECTORY_TOUCH_SECONDS = 60 -- the directory TTL is hours
PlatformRuntime.TICKET_REFRESH_SECONDS = 10 -- well inside RankedStore.STALE_SECONDS (35 s)

-- Ranked modes that can be matched right now.
function PlatformRuntime.rankedModes(server: Server): { string }
	local modes = {}
	if
		not FeatureFlags.enabled(server.live.flags, "ranked")
		or server.live.flags.maintenance == true
	then
		return modes
	end
	local disabled = FeatureFlags.disabledSet(server.live.flags)
	for _, mode in ModeCatalog.all() do
		local rankedOpen = mode.rankedFlag == nil
			or FeatureFlags.enabled(server.live.flags, mode.rankedFlag)
		if mode.rankedEligible and rankedOpen and ModeCatalog.isPlayable(mode.id, disabled) then
			table.insert(modes, mode.id)
		end
	end
	return modes
end

-- Sends players queued from this server to their assigned Ranked match.
function PlatformRuntime.pollAssignments(server: Server)
	local ctx = server.ctx
	for leader, queued in table.clone(server.queued) do
		local entry = RankedStore.assignment(ctx, leader)
		if not entry then
			local now = ctx.clock.now()
			if now - queued.refreshedAt >= PlatformRuntime.TICKET_REFRESH_SECONDS then
				queued.refreshedAt = now
				if
					not RankedStore.refresh(ctx, leader) and not RankedStore.assignment(ctx, leader)
				then
					-- The ticket expired or was cancelled elsewhere: stop treating them as queued.
					server.queued[leader] = nil
					RankedStore.releasePlayer(ctx, leader) -- free the dedupe key so they can requeue
					ctx.push.send(leader, "queue", { state = "idle" })
				end
			end
			continue
		end
		local party = PartyRegistry.partyOf(server.parties, leader)
		local travellers = {}
		local candidates: { number } = if party then party.members else { leader }
		local expected: { number } = entry.expectedPlayers or {}
		for _, userId in candidates do
			if ctx.players.isHere(userId) and table.find(expected, userId) then
				table.insert(travellers, userId)
			end
		end
		server.queued[leader] = nil
		if party then
			PartyRegistry.setQueue(server.parties, party.leaderUserId, "teleporting", "ranked")
			PartyTravel.depart(ctx, party)
		end
		local matchId = entry.matchId
		local waited = math.max(0, math.floor(ctx.clock.now() - queued.since))
		StagingPublisher.travel(
			server,
			travellers,
			"ranked",
			"matchFound",
			{ modeId = entry.modeId, mapId = entry.mapId }
		)
		for _, userId in travellers do
			ctx.push.send(
				userId,
				"queue",
				{ state = "matchFound", modeId = entry.modeId, mapId = entry.mapId }
			)
			ctx.analytics.emit(
				"queue_matched",
				{ userId = userId, queue = "ranked:" .. entry.modeId, waitSeconds = waited }
			)
		end
		TeleportCoordinator.send(server.coordinator, {
			purpose = "ranked",
			userIds = travellers,
			target = MatchDirectory.target(entry),
			matchId = matchId,
			partyId = if party then party.partyId else nil,
			stillValid = function()
				local current = MatchDirectory.byMatchId(ctx, matchId)
				return current ~= nil and not current.closed
			end,
		})
	end
end

-- A Match server keeps its records alive: the directory entry (so reconnects resolve), its
-- Casual listing (so Hubs can find it) or its Custom code. If this stops (crash), every record
-- expires on its own TTL.
function PlatformRuntime.matchHeartbeat(server: Server)
	local match = server.match
	if not match then
		return
	end
	local ctx = server.ctx
	local now = ctx.clock.now()
	local entry = match.entry
	-- A Custom session outlives its rounds (the same code plays again): it closes only when the
	-- session does (everyone left, idle closeout) or the server is declined or shutting down.
	local lobby = match.custom
	local closed = if lobby
		then lobby.state == "closed" or match.declined ~= nil or match.closing == true
		else match.phase == "Closed"
	local players = MatchAdmission.count(match)
	-- Throttle: write when something visible changed, or when the record is due a refresh.
	local signature = table.concat({
		match.phase,
		tostring(players),
		tostring(match.joinInProgress),
		if lobby then lobby.state else "",
		entry.modeId,
		entry.mapId,
	}, "|")
	local beats = server.beats
	local changed = signature ~= beats.signature
	if closed or changed or now - beats.directoryAt >= PlatformRuntime.DIRECTORY_TOUCH_SECONDS then
		MatchDirectory.touch(ctx, entry, closed)
		beats.directoryAt = now
	end
	if not (closed or changed or now - beats.listingAt >= PlatformRuntime.LISTING_BEAT_SECONDS) then
		return
	end
	beats.signature = signature
	beats.listingAt = now
	if entry.matchType == "Casual" then
		if closed then
			CasualStore.remove(ctx, entry.matchId)
		else
			CasualStore.heartbeat(ctx, {
				record = {
					matchId = entry.matchId,
					matchType = "Casual",
					mode = entry.modeId,
					map = entry.mapId,
					phase = match.phase,
					players = players,
					capacity = entry.capacity or 16,
					joinPolicy = if match.joinInProgress then "open" else "freshOnly",
					heartbeatAt = ctx.clock.now(),
				},
				liveEndsAt = match.liveEndsAt,
			}, server.live)
		end
	elseif entry.matchType == "Custom" and entry.customCode then
		-- Between rounds (lobby, results) a joiner plays the next round; during a round the code
		-- answers "in progress" unless the host allows joining it.
		local live = match.phase == "Live"
		local gathering = match.phase == "Waiting" or match.phase == "Loadout"
		local inRound = if lobby then lobby.state == "started" and not gathering else live
		local state: "closed" | "live" | "lobby" = if closed
			then "closed"
			elseif inRound then "live"
			else "lobby"
		CustomStore.heartbeat(ctx, entry.customCode, state, players, nil, server.live)
	end
end

-- Sends `userId` back to the Hub (purpose "results"). False when there is no Hub or a teleport
-- for them is already in flight.
local function sendHome(server: Server, userId: number, refusal: string?): boolean
	local hub = server.ctx.places.placeFor("Hub")
	if not hub or TeleportCoordinator.isPending(server.coordinator, userId) then
		return false
	end
	local sent = TeleportCoordinator.send(server.coordinator, {
		purpose = "results",
		userIds = { userId },
		target = { placeId = hub },
		refusal = refusal,
	})
	return sent.ok
end

-- Admission and decline reasons → the stable codes the Hub shows (ErrorCodes, SliceViews copy).
PlatformRuntime.REFUSAL_CODES = table.freeze({
	declined = "MATCH_DECLINED",
	noIdentity = "MATCH_DECLINED",
	joinCutoff = "MATCH_ENDING",
	notJoinable = "MATCH_NOT_JOINABLE",
	notExpected = "NOT_AVAILABLE_HERE",
	customClosed = "CUSTOM_CLOSED", -- the Custom session closed (idle closeout)
} :: { [string]: string })

-- A Match server refused an arrival (not admitted, or no match here): sent home now, and again on
-- every tick until they leave, so a failed teleport never strands anyone (review P1-3). The reason
-- travels as a stable code, so the Hub can say why (never a silent bounce).
function PlatformRuntime.refuse(server: Server, userId: number, reason: string?)
	local code = (reason and PlatformRuntime.REFUSAL_CODES[reason]) or "MATCH_NOT_JOINABLE"
	server.refused[userId] = code
	sendHome(server, userId, code)
end

-- Review P0-2: this Match server cannot run its reserved match (map not buildable, refused map or
-- mode, no runtime, no registered entry). It closes itself at once: the directory entry is marked
-- closed and the Casual listing removed (so no Hub sends anyone here again), every arrival is
-- refused, and everyone present goes back to the Hub. Nothing is settled: no match ever started.
-- Idempotent. Before the server knows its entry, the reason is kept and applied when it does.
-- Returns true when this call declined it.
function PlatformRuntime.declineMatch(server: Server, reason: string): boolean
	local match = server.match
	if not match then
		if server.declined then
			return false
		end
		server.declined = reason
		return true
	end
	if match.declined then
		return false
	end
	match.declined = reason
	server.declined = reason
	match.phase = "Closed"
	match.joinInProgress = false
	PlatformRuntime.matchHeartbeat(server)
	for userId in table.clone(match.present) do
		match.present[userId] = nil
		PlatformRuntime.refuse(server, userId, "declined")
	end
	return true
end

-- The server is shutting down: close its directory entry and listing so no Hub sends anyone here
-- and a server restarted under the same reserved id never runs this match again (identify refuses
-- a closed entry, so the same matchId cannot be played twice; review P2-3). Settlement is
-- MatchService's own BindToClose and is not touched.
function PlatformRuntime.closeForShutdown(server: Server)
	local match = server.match
	if not match or match.closing then
		return
	end
	match.closing = true
	match.phase = "Closed"
	match.joinInProgress = false
	PlatformRuntime.matchHeartbeat(server)
end

function PlatformRuntime.tick(server: Server)
	local ctx = server.ctx
	PlatformServer.refreshPass(server)
	for _, userId in ctx.players.list() do
		PlatformRuntime.normalizePass(server, userId)
	end
	TeleportCoordinator.tick(server.coordinator)
	-- A Custom session first follows its match (results, reopening, closing), so this tick's
	-- heartbeat already reports what a joiner would find.
	local match = server.match
	local lobby = match and match.custom
	if server.role == "Match" and match and lobby then
		-- A session that closed (idle closeout, or emptied) sends anyone still here home.
		for _, userId in CustomLobbyHost.tick(ctx, lobby, server.live, match.phase) do
			PlatformRuntime.refuse(server, userId, "customClosed")
		end
	end
	PlatformRuntime.matchHeartbeat(server)
	-- Join Friend: this Hub's present players in the presence registry (throttled per player).
	HubPresence.publish(ctx, server.role)
	for userId, code in table.clone(server.refused) do
		if ctx.players.isHere(userId) then
			sendHome(server, userId, code)
		else
			server.refused[userId] = nil
		end
	end
	-- Only servers holding a locally queued ticket (Hubs, and Match servers after Play Again)
	-- compete for the matchmaking lease. Every live ticket's home server is one of them (tickets
	-- expire once their home stops refreshing), so matchmaking runs whenever anyone waits, and
	-- idle servers make no lease requests at all (docs/architecture/PLATFORM_WRITE_BUDGET.md).
	if (server.role == "Hub" or server.role == "Match") and next(server.queued) ~= nil then
		for _, modeId in PlatformRuntime.rankedModes(server) do
			RankedStore.runMatchmaking(ctx, modeId, server.live, server.env.seasonId)
		end
	end
	-- A Hub hosts its own public Casual rotation (Casual/HubCasualHost): it no longer reads the
	-- external Casual listings (HubPortal is retired from public Casual).
	if server.role == "Beginner" then
		BeginnerRuntime.tick(server)
	elseif server.role == "Match" then
		StagingPublisher.tickMatch(server)
	end
	PlatformRuntime.pollAssignments(server)
	for _, userId in ctx.players.list() do
		PartyRegistry.touch(server.parties, userId, ctx.clock.now())
	end
	PartyRegistry.cleanup(server.parties, server.live, ctx.clock.now())
end

-- A player arrived. `partyHint` is the partyId from teleport data: only a hint, the party itself
-- is read from the store and rebuilt from members physically present.
function PlatformRuntime.playerAdded(server: Server, userId: number, partyHint: string?)
	if typeof(partyHint) == "string" and #partyHint <= 96 and server.role ~= "Match" then
		PartyTravel.adopt(server.ctx, server.parties, partyHint, userId)
	end
end

-- Season boundaries applied once per profile when it is ready (idempotent): the Ranked season
-- rollover and the Battle Pass season switch.
function PlatformRuntime.normalizePass(server: Server, userId: number)
	local ctx = server.ctx
	local active = server.env.currentPass
	if active and active.endsAt and not BattlePass.active(active, ctx.clock.now()) then
		PlatformServer.refreshPass(server)
	end
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile or readOnly then
		return
	end
	local def, window = server.env.passDef, server.env.passWindow
	local now = ctx.clock.now()
	local pending = server.passPendingSaves or {}
	server.passPendingSaves = pending
	if def and window and PassCatalog.needsNormalization(profile, def, window, now) then
		local ok = ctx.profiles.update(userId, function(p)
			PassCatalog.normalize(p, def, window, now)
			return nil
		end)
		if ok then
			pending[userId] = true
		end
	end
	if pending[userId] and ctx.profiles.commit(userId) then
		pending[userId] = nil
	end
end

function PlatformRuntime.applySeasons(server: Server, userId: number)
	PlatformRuntime.normalizePass(server, userId)
	local seasonId = server.env.seasonId
	-- Unscheduled passes can be injected by pure runtime harnesses; shipped passes always
	-- carry their window and are normalized above through the configured manifest.
	local pass = server.env.currentPass
	local unscheduled = pass ~= nil and pass.endsAt == nil
	if not seasonId and not unscheduled then
		return
	end
	server.ctx.profiles.update(userId, function(profile)
		if seasonId then
			RankedSeasonRollover.rollover(profile, seasonId)
		end
		if pass and unscheduled then
			BattlePass.ensureSeason(profile, pass)
		end
		return nil
	end)
end

-- After the persistence layer loaded the profile: decide and act on the player's place.
function PlatformRuntime.route(server: Server, userId: number): ArrivalRouter.Decision
	if server.role == "Match" then
		return { action = "stay", runGraduation = false, reason = "match", degraded = false }
	end
	local decision = ArrivalRouter.decide(server.ctx, userId, server.role)
	if decision.action ~= "wait" then
		PlatformRuntime.applySeasons(server, userId)
	end
	if decision.action == "teleport" and decision.target and decision.purpose then
		local deadlineMatch = decision.matchId
		local sent = TeleportCoordinator.send(server.coordinator, {
			purpose = decision.purpose,
			userIds = { userId },
			target = decision.target,
			matchId = decision.matchId,
			stillValid = if decision.purpose == "reconnect"
				then function()
					local entry = deadlineMatch
						and MatchDirectory.byMatchId(server.ctx, deadlineMatch)
					return entry ~= nil and not entry.closed
				end
				else nil,
		})
		if not sent.ok then
			decision.action = "stay"
			decision.reason = "teleportFailed"
		end
	end
	if decision.action == "stay" and decision.runGraduation then
		server.ctx.push.send(userId, "graduation", { pending = true })
	end
	if decision.action == "stay" and server.role == "Hub" then
		server.ctx.analytics.emit(
			"hub_entered",
			{ userId = userId, graduation = decision.runGraduation }
		)
	end
	return decision
end

-- Seconds a Router waits before routing a player again after a teleport did not take them away
-- (it failed, or gave up after its own retries). The last value repeats. TUNABLE.
PlatformRuntime.ROUTER_RETRY_SECONDS = { 2, 5, 10, 20, 30 }

-- A player's arrival on a Router, Beginner or Hub server, from join until it is decided. Routes
-- once the profile is ready, waiting as long as the player is here (a profile hand-off from the
-- previous server can take a minute or more, and a profile that cannot load is sent away by the
-- persistence layer, never routed as a default). Beginner and Hub stop at the first decision. A
-- Router keeps no one: a teleport that failed, or a started one that gave up later, is routed
-- again with backoff while the player is still here. `wait` yields (task.wait in Roblox).
-- Returns the last decision, nil when the player left before one.
function PlatformRuntime.arrive(
	server: Server,
	userId: number,
	wait: (seconds: number) -> (),
	observe: ((decision: ArrivalRouter.Decision) -> ())?
): ArrivalRouter.Decision?
	local ctx = server.ctx
	local steps = PlatformRuntime.ROUTER_RETRY_SECONDS
	local attempts = 0
	local last: ArrivalRouter.Decision? = nil
	while ctx.players.isHere(userId) do
		if TeleportCoordinator.isPending(server.coordinator, userId) then
			wait(1) -- a teleport is in flight: it takes them away, or gives up and we route again
			continue
		end
		if attempts > 0 then
			wait(steps[math.clamp(attempts, 1, #steps)])
			if not ctx.players.isHere(userId) then
				break
			end
		end
		local decision = PlatformRuntime.route(server, userId)
		last = decision
		if decision.action == "wait" then
			wait(1)
			continue
		end
		if observe then
			observe(decision)
		end
		-- A Router keeps no one, and a Tutorial server keeps only players who still need the
		-- tutorial: a completed player whose transfer failed is routed again with the same backoff
		-- (they also get a Try again button). Beginner and Hub stop at the first decision.
		local keepsRouting = server.role == "Router"
			or (server.role == "Tutorial" and decision.reason ~= "tutorialIncomplete")
		if not keepsRouting then
			if server.role == "Hub" and decision.action == "stay" then
				-- Welcome to Spookside: the town after The First Knock / THE YARD. Server-side
				-- arrival only; the rule checks the profile (Meta/BadgeRules).
				BadgeAwarder.notify(server.badges, userId, { hubArrival = true })
			end
			return decision
		end
		attempts += 1
	end
	return last
end

function PlatformRuntime.playerRemoving(server: Server, userId: number)
	if server.passPendingSaves then
		server.passPendingSaves[userId] = nil -- ProfileService releases/saves the dirty record
	end
	server.refused[userId] = nil
	local teleporting = TeleportCoordinator.isPending(server.coordinator, userId)
	TeleportCoordinator.left(server.coordinator, userId)
	RateLimiter.forget(server.limiter, userId)
	StagingPublisher.forget(server, userId)
	MembershipService.forget(server.membership, userId)
	BadgeAwarder.forget(server.badges, userId)
	if server.queued[userId] and not teleporting then
		RankedStore.cancel(server.ctx, userId)
		server.queued[userId] = nil
	end
	if not teleporting then
		local party = PartyRegistry.partyOf(server.parties, userId)
		if party and party.queueState == "queued" then
			RankedStore.cancel(server.ctx, party.leaderUserId)
			for _, member in party.members do
				server.queued[member] = nil
			end
		end
		PartyRegistry.leave(server.parties, userId)
	else
		-- Travelled with the party: drop the local copy without dissolving the snapshot.
		local party = PartyRegistry.partyOf(server.parties, userId)
		if party then
			local index = table.find(party.members, userId)
			if index then
				table.remove(party.members, index)
			end
			server.parties.byUser[userId] = nil
			if #party.members == 0 then
				server.parties.parties[party.partyId] = nil
			end
		end
	end
end

return table.freeze(PlatformRuntime)
