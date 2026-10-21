--!strict
-- Who may enter a reserved Match server. The server identifies itself from the match directory
-- by its own PrivateServerId (server data), so its match type cannot be relabeled by teleport
-- data, and every arrival is checked against server records:
--
--   Ranked  only expected players (RankedRoster); after the start only the original player may
--           reclaim their slot. Arrival clears the player's assignment and reconnect pointer.
--   Casual  capacity and join policy; the seat hold the Hub took is released.
--   Custom  capacity and join-in-progress; the seat hold is released.
--   unknown a reserved server with no directory entry admits nobody (send them to the Hub).
--
-- This is the adapter the Match server's match service calls; it does not run gameplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchTypes = require(Shared.Match.MatchTypes)
local Participation = require(Shared.Match.Participation)
local RankedQueue = require(Shared.Matchmaking.RankedQueue)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local ReconnectSessions = require(Shared.Sessions.ReconnectSessions)
local Spectating = require(Shared.Match.Spectating)
local CustomLobby = require(Shared.CustomGames.CustomLobby)
local CasualStore = require(script.Parent.CasualStore)
local CustomLobbyHost = require(script.Parent.CustomLobbyHost)
local CustomStore = require(script.Parent.CustomStore)
local MatchDirectory = require(script.Parent.MatchDirectory)

local Ports = require(script.Parent.Ports)
local RankedStore = require(script.Parent.RankedStore)
local ReconnectStore = require(script.Parent.ReconnectStore)

export type State = {
	entry: MatchDirectory.Entry,
	roster: RankedRoster.Roster?, -- Ranked only
	sessions: ReconnectSessions.Book, -- Casual/Custom reconnect book (Ranked uses the roster's)
	phase: MatchTypes.Phase,
	present: { [number]: boolean },
	spectating: { [number]: boolean },
	joinInProgress: boolean, -- Custom option / Casual policy
	liveEndsAt: number?, -- server time the Live phase ends (set by the match service)
	-- Why this server declined to run its match (PlatformRuntime.declineMatch); it admits nobody.
	declined: string?,
	-- The server is shutting down (PlatformRuntime.closeForShutdown): the phase stays Closed.
	closing: boolean?,
	-- Custom only: the lobby (host, roster, settings, START), built from the directory entry
	-- (Platform/CustomLobbyHost). Its state gates the match leaving Waiting (Match/MatchService).
	custom: CustomLobby.Lobby?,
}

-- `spectator`: admitted to watch only (public late joiners, Custom spectators); no slot, no
-- result entry (shared/Match/Spectating).
export type Admission = { admit: boolean, reason: string?, reconnect: boolean, spectator: boolean? }

local MatchAdmission = {}

-- Builds the server's state from its own directory entry. Nil = not a registered match.
function MatchAdmission.identify(
	ctx: Ports.Context,
	privateServerId: string,
	config: LiveConfig.Config
): State?
	local entry = MatchDirectory.byPrivateServer(ctx, privateServerId)
	if not entry or entry.closed then
		return nil
	end
	local roster: RankedRoster.Roster? = nil
	if entry.matchType == "Ranked" and entry.expectedPlayers then
		local rules = config.settings.ranked
		roster = RankedRoster.new({
			matchId = entry.matchId,
			matchType = "Ranked",
			modeId = entry.modeId,
			mapId = entry.mapId,
			seasonId = entry.seasonId,
			expectedPlayers = entry.expectedPlayers,
			capacity = #entry.expectedPlayers,
			joinPolicy = "closed",
			loadTimeoutSeconds = rules.loadTimeoutSeconds,
			countdownSeconds = rules.countdownSeconds,
			reconnectWindowSeconds = rules.reconnectWindowSeconds,
			-- RankedQueue.lobbyMin: the live minimum, or the private dev universe's override.
			minPlayersToStart = math.min((RankedQueue.lobbyMin(config)), #entry.expectedPlayers),
		}, ctx.clock.now())
	end
	return {
		entry = entry,
		roster = roster,
		sessions = ReconnectSessions.new(entry.matchId, entry.matchType, true),
		phase = "Waiting",
		present = {},
		spectating = {},
		joinInProgress = true,
		liveEndsAt = nil,
		custom = CustomLobbyHost.build(entry, config, ctx.clock.now()),
	}
end

-- Players only (spectators excluded).
local function count(state: State): number
	local n = 0
	for userId in state.present do
		if not state.spectating[userId] then
			n += 1
		end
	end
	return n
end

local function total(state: State): number
	local n = 0
	for _ in state.present do
		n += 1
	end
	return n
end

-- Seats an arrival who cannot be a player as a spectator when Spectating allows it (Casual
-- always, Custom with the host option, never Ranked); otherwise refuses with `reason`.
local function watchOrRefuse(state: State, userId: number, reason: string): Admission
	local ok = Spectating.mayWatch({
		matchType = state.entry.matchType,
		phase = state.phase,
		spectatorsEnabled = state.entry.spectators,
		present = total(state),
	})
	if not ok then
		return { admit = false, reason = reason, reconnect = false }
	end
	state.present[userId] = true
	state.spectating[userId] = true
	return { admit = true, reconnect = false, spectator = true }
end

function MatchAdmission.arrive(
	ctx: Ports.Context,
	state: State,
	userId: number,
	config: LiveConfig.Config
): Admission
	local entry = state.entry
	if state.declined then
		return { admit = false, reason = "declined", reconnect = false }
	end
	if entry.matchType == "Ranked" then
		local roster = state.roster
		if not roster then
			return { admit = false, reason = "notExpected", reconnect = false }
		end
		-- A retried teleport that lands after the sender gave up is still welcome before the start
		-- (RankedRoster.arrive clears the excuse).
		local reconnect = roster.started
		local ok, why = RankedRoster.arrive(roster, userId, ctx.clock.now())
		if not ok then
			return { admit = false, reason = why, reconnect = reconnect }
		end
		state.present[userId] = true
		RankedStore.arrived(ctx, userId)
		ReconnectStore.clear(ctx, userId)
		return { admit = true, reconnect = reconnect }
	end

	-- A Custom lobby everyone left before its start is closed: its code is retired.
	local lobby = state.custom
	if lobby and lobby.state == "closed" then
		return { admit = false, reason = "notJoinable", reconnect = false }
	end
	-- Casual and Custom: a returning player reclaims their own slot first.
	local session = state.sessions.sessions[userId]
	if session then
		local claim = ReconnectSessions.claim(state.sessions, userId, ctx.clock.now())
		if not claim.ok then
			return { admit = false, reason = claim.reason, reconnect = true }
		end
		state.present[userId] = true
		ReconnectStore.clear(ctx, userId)
		if lobby then
			CustomLobbyHost.arrived(ctx, lobby, userId, config)
		end
		return { admit = true, reconnect = true }
	end
	-- The Hub stops offering a Live Casual match once a joiner could no longer earn; the match
	-- enforces the same participation floor itself (a slow teleport can land after it).
	if
		entry.matchType == "Casual"
		and state.phase == "Live"
		and state.liveEndsAt ~= nil
		and state.liveEndsAt - ctx.clock.now()
			< Participation.thresholdSeconds(MatchLifecycle.DEFAULT_DURATIONS.Live)
	then
		return { admit = false, reason = "joinCutoff", reconnect = false }
	end
	local policy: MatchTypes.JoinPolicy = if state.joinInProgress then "open" else "freshOnly"
	local capacity = math.clamp(entry.capacity or 16, 1, 16)
	-- A Custom between rounds (its lobby, or the results before the next round) seats a joiner as a
	-- player of the next round, as the lobby before its first START did.
	local phase: MatchTypes.Phase = if lobby and CustomLobby.betweenRounds(lobby)
		then "Waiting"
		else state.phase
	if not MatchTypes.acceptsJoiner(entry.matchType, phase, policy, count(state), capacity) then
		-- A late joiner (roster locked) or a full server: watch, up to the universal 16 present.
		return watchOrRefuse(state, userId, "notJoinable")
	end
	state.present[userId] = true
	ReconnectSessions.register(state.sessions, userId, 0, nil)
	if entry.matchType == "Casual" then
		CasualStore.arrived(ctx, entry.matchId, userId, config)
	elseif entry.customCode then
		CustomStore.heartbeat(ctx, entry.customCode, "lobby", count(state), userId, config)
	end
	if lobby then
		CustomLobbyHost.arrived(ctx, lobby, userId, config)
	end
	return { admit = true, reconnect = false }
end

-- Players currently in the match server.
function MatchAdmission.count(state: State): number
	return count(state)
end

-- Before the Ranked roster locks, the Match server excuses players whose sender reported a
-- failed teleport (no abandon penalty for a Roblox failure).
function MatchAdmission.excuseFailedTeleports(ctx: Ports.Context, state: State): { number }
	local excused = {}
	local roster = state.roster
	if not roster or roster.started then
		return excused
	end
	for _, userId in roster.config.expectedPlayers do
		if
			not roster.arrived[userId]
			and RankedStore.teleportFailed(ctx, state.entry.matchId, userId)
		then
			if RankedRoster.excuse(roster, userId) then
				table.insert(excused, userId)
			end
		end
	end
	return excused
end

-- A player left. Holds their slot (and publishes a reconnect pointer) while the match runs.
function MatchAdmission.leave(
	ctx: Ports.Context,
	state: State,
	userId: number,
	config: LiveConfig.Config
)
	state.present[userId] = nil
	if state.spectating[userId] then
		state.spectating[userId] = nil
		return -- spectators hold no slot
	end
	if state.custom then
		-- Host migration, an emptied lobby closing, a started match reopening (CustomLobbyHost).
		CustomLobbyHost.left(ctx, state.custom, userId, state.phase, config)
	end
	local now = ctx.clock.now()
	local entry = state.entry
	local window = if entry.matchType == "Ranked"
		then config.settings.ranked.reconnectWindowSeconds
		else config.settings.casual.reconnectWindowSeconds
	if state.phase == "Closed" then
		return
	end
	if entry.matchType == "Ranked" and state.roster then
		RankedRoster.leave(state.roster, userId, now)
		if not state.roster.started then
			return
		end
	else
		-- Casual and Custom keep the slot in this server's book (the player can come back through
		-- the Current Game or the code) but never pull a rejoining player back automatically.
		ReconnectSessions.disconnect(state.sessions, userId, now, window)
		if entry.matchType == "Casual" then
			ReconnectStore.holdCasual(ctx, userId, entry.matchId, now + window)
		end
		return
	end
	ReconnectStore.hold(ctx, userId, {
		matchId = entry.matchId,
		matchType = entry.matchType,
		slot = 0,
		deadline = now + window,
	})
end

return table.freeze(MatchAdmission)
