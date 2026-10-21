--!strict
-- The Custom Match session on its reserved Match server (docs/modes/CUSTOM_MATCHES.md). Pure: the
-- Match server (Platform/CustomLobbyHost) owns one, built from its own directory entry, and feeds
-- it arrivals, departures, the match phase and the host's requests; it never trusts a client for
-- who the host is, how many players are here or what a setting may be.
--
-- One session plays many rounds with the same code, host and friends (each round is a fresh match
-- with its own round id, Match/MatchService):
--
--   lobby    players gather; the host may change the mode, the map, the player limit and the
--            match length, and START once enough players are here
--   started  the host pressed START: the normal staging → round → results flow runs; if the room
--            empties below the minimum before the lock, the lobby reopens (reopen)
--   results  the round closed: everyone sees the results. The host's PLAY AGAIN / CHANGE MODE /
--            CHANGE MAP (rematch) reopens the lobby for the next round, or it reopens by itself
--            after RESULTS_SECONDS; a guest's PLAY AGAIN only says they are staying. RETURN TO HUB
--            is each player's own trip and never ends the session for anyone else.
--   closed   everyone left, or the lobby sat unstarted for IDLE_SECONDS: the code is retired,
--            nobody else is admitted and anyone still here goes back to the Hub
--
-- Host: the creator holds the host seat. If the host leaves, the next player by arrival order is
-- promoted. A creator who never arrives (failed teleport) keeps the seat for HOST_GRACE_SECONDS,
-- then the first player here is promoted.
--
-- Mode and map: only pairs the Match place runs for a Custom (CustomGameConfig.maps, the one
-- MatchMapRules rule), so Capture only ever offers Last Train. A change is planned here
-- (planSettings: pure, nothing applied), carried out by the host module (it may build the new map
-- and must write the Hub-side record first), then committed (commitSettings). While a change is
-- in flight the lobby is `pending`: START and other changes wait, so nothing applies by halves.

local CustomGameConfig = require(script.Parent.CustomGameConfig)
local CustomGameCode = require(script.Parent.CustomGameCode)
local LiveConfig = require(script.Parent.Parent.Flags.LiveConfig)
local ModeCatalog = require(script.Parent.Parent.Modes.ModeCatalog)

export type State = "lobby" | "started" | "results" | "closed"

export type Settings = {
	modeId: string,
	maxPlayers: number,
	roundTime: number, -- Live seconds (a CustomGameConfig preset of the mode)
	mapId: string,
}

export type Lobby = {
	code: string,
	modeId: string, -- mirrors settings.modeId
	creatorUserId: number,
	hostUserId: number,
	members: { number }, -- players present, in arrival order (spectators are never members)
	seen: { [number]: boolean }, -- everyone who was ever a member
	settings: Settings,
	state: State,
	minPlayers: number, -- to START (the mode minimum; the private-dev override may lower it)
	hostGraceUntil: number,
	round: number, -- rounds started this session (0 before the first START)
	activeAt: number, -- last lobby activity (idle closeout counts from here)
	resultsUntil: number?, -- while in results: when the lobby reopens by itself
	staying: { [number]: boolean }, -- guests who pressed PLAY AGAIN on these results
	pending: boolean, -- a mode/map/settings change is being carried out
	revision: number, -- bumps with every committed settings change
	closedReason: ("empty" | "idle")?,
}

export type Params = {
	code: string,
	modeId: string,
	mapId: string,
	hostUserId: number,
	maxPlayers: number,
	roundTime: number,
	minPlayers: number,
	now: number,
}

export type Rejection =
	"notHost"
	| "notLobby"
	| "notResults"
	| "invalidSettings"
	| "belowPresent"
	| "needPlayers"
	| "busy"

-- A request to change settings (already shape-checked by Platform/Intents).
export type SettingsRequest = {
	maxPlayers: number?,
	duration: string?,
	modeId: string?,
	mapId: string?,
}

-- What a settings request would change (nothing applied yet).
export type Plan = {
	settings: Settings,
	minPlayers: number,
	modeChanged: boolean,
	mapChanged: boolean,
}

export type MemberView = { userId: number, host: boolean, staying: boolean }

export type View = {
	code: string,
	display: string,
	modeId: string,
	state: State,
	hostUserId: number,
	isHost: boolean,
	members: { MemberView },
	players: number,
	minPlayers: number,
	maxPlayers: number,
	limitMin: number,
	limitMax: number,
	roundTime: number,
	duration: string?, -- the preset id when the length is a preset
	mapId: string,
	canStart: boolean,
	round: number,
	pending: boolean,
	resultsUntil: number?, -- results: when the lobby reopens by itself
	closesAt: number?, -- lobby: when an unstarted lobby closes (idle closeout)
	staying: number, -- results: guests who said PLAY AGAIN
	closedReason: string?,
}

local CustomLobby = {}

CustomLobby.HOST_GRACE_SECONDS = 60 -- TUNABLE: how long a creator's slow teleport keeps the seat
CustomLobby.RESULTS_SECONDS = 45 -- TUNABLE: results before the lobby reopens by itself
CustomLobby.IDLE_SECONDS = 900 -- TUNABLE: an unstarted lobby with players closes after this

function CustomLobby.new(params: Params): Lobby
	return {
		code = params.code,
		modeId = params.modeId,
		creatorUserId = params.hostUserId,
		hostUserId = params.hostUserId,
		members = {},
		seen = {},
		settings = {
			modeId = params.modeId,
			maxPlayers = params.maxPlayers,
			roundTime = params.roundTime,
			mapId = params.mapId,
		},
		state = "lobby",
		minPlayers = math.max(1, params.minPlayers),
		hostGraceUntil = params.now + CustomLobby.HOST_GRACE_SECONDS,
		round = 0,
		activeAt = params.now,
		resultsUntil = nil,
		staying = {},
		pending = false,
		revision = 0,
		closedReason = nil,
	}
end

function CustomLobby.isMember(lobby: Lobby, userId: number): boolean
	return table.find(lobby.members, userId) ~= nil
end

function CustomLobby.count(lobby: Lobby): number
	return #lobby.members
end

-- Whether the session is between rounds or gathering (a joiner becomes a player of the next round).
function CustomLobby.betweenRounds(lobby: Lobby): boolean
	return lobby.state == "lobby" or lobby.state == "results"
end

-- Keeps a present host. Returns true when the host changed.
function CustomLobby.ensureHost(lobby: Lobby, now: number): boolean
	local host = lobby.hostUserId
	if CustomLobby.isMember(lobby, host) then
		return false
	end
	-- The creator's teleport may still be landing: their seat waits a little (never after they
	-- were here and left).
	if host == lobby.creatorUserId and not lobby.seen[host] and now < lobby.hostGraceUntil then
		return false
	end
	local nextHost = lobby.members[1]
	if nextHost == nil or nextHost == host then
		return false
	end
	lobby.hostUserId = nextHost
	return true
end

local function close(lobby: Lobby, reason: "empty" | "idle")
	lobby.state = "closed"
	lobby.closedReason = reason
	lobby.resultsUntil = nil
	table.clear(lobby.staying)
end

-- A player was admitted to the match (not a spectator). Returns true when the host changed.
function CustomLobby.join(lobby: Lobby, userId: number, now: number): boolean
	if not CustomLobby.isMember(lobby, userId) then
		table.insert(lobby.members, userId)
	end
	lobby.seen[userId] = true
	if lobby.state == "lobby" then
		lobby.activeAt = now -- an arrival counts as lobby activity
	end
	return CustomLobby.ensureHost(lobby, now)
end

-- A player left. The next player by arrival order becomes host; a session everyone left between
-- rounds closes (its code is retired). Returns true when the host changed.
function CustomLobby.leave(lobby: Lobby, userId: number, now: number): boolean
	local index = table.find(lobby.members, userId)
	if index then
		table.remove(lobby.members, index)
	end
	lobby.staying[userId] = nil
	-- (Not while the creator's own teleport may still be landing.)
	local creatorPending = not lobby.seen[lobby.creatorUserId] and now < lobby.hostGraceUntil
	if #lobby.members == 0 and CustomLobby.betweenRounds(lobby) and not creatorPending then
		close(lobby, "empty")
		return false
	end
	return CustomLobby.ensureHost(lobby, now)
end

-- The results window ended: the lobby reopens for the next round with everyone still here.
local function reopenForNextRound(lobby: Lobby, now: number)
	lobby.state = "lobby"
	lobby.resultsUntil = nil
	lobby.activeAt = now
	table.clear(lobby.staying)
end

-- Periodic check (the Match server's platform tick) with the match's phase: a closed round turns
-- the session to its results; the results window, the creator's grace and the idle closeout run
-- out; a session everyone left closes. Returns whether anything visible changed.
function CustomLobby.tick(lobby: Lobby, now: number, phase: string?): boolean
	local state = lobby.state
	if state == "closed" then
		return false
	end
	if state == "started" and phase == "Closed" then
		lobby.state = "results"
		lobby.resultsUntil = now + CustomLobby.RESULTS_SECONDS
		table.clear(lobby.staying)
		return true
	end
	if #lobby.members == 0 then
		if
			CustomLobby.betweenRounds(lobby)
			and next(lobby.seen) ~= nil
			and now >= lobby.hostGraceUntil
		then
			close(lobby, "empty")
			return true
		end
		return false
	end
	if state == "results" and now >= (lobby.resultsUntil or now) then
		reopenForNextRound(lobby, now)
		CustomLobby.ensureHost(lobby, now)
		return true
	end
	if
		state == "lobby"
		and not lobby.pending
		and now >= lobby.activeAt + CustomLobby.IDLE_SECONDS
	then
		close(lobby, "idle")
		return true
	end
	return CustomLobby.ensureHost(lobby, now)
end

local function modeMax(modeId: string): number
	local mode = ModeCatalog.get(modeId)
	return math.min(
		CustomGameConfig.MAX_PLAYERS,
		if mode then mode.maxPlayers else CustomGameConfig.MAX_PLAYERS
	)
end

-- The smallest and largest player limit the host may pick right now: never below the players here
-- or the mode's minimum, never above the mode's maximum.
function CustomLobby.limits(lobby: Lobby): (number, number)
	local high = modeMax(lobby.settings.modeId)
	local low = math.max(CustomGameConfig.limitMin(lobby.settings.modeId), #lobby.members)
	return math.min(low, high), high
end

local function isLimit(value: unknown): boolean
	return typeof(value) == "number"
		and value == value
		and math.floor(value) == value
		and value >= CustomGameConfig.MIN_PLAYERS
		and value <= CustomGameConfig.MAX_PLAYERS
end

-- What the host's request would make the settings (pure; nothing changes). Only the host, only in
-- the lobby, never while another change is in flight. A mode change keeps the map if the new mode
-- plays it there (else the first map that does), keeps the length preset (Short stays Short in the
-- new mode's own lengths), and raises the limit to the new mode's minimum. A map or mode the
-- Match place does not run for a Custom is refused, whatever the client sent.
function CustomLobby.planSettings(
	lobby: Lobby,
	userId: number,
	request: SettingsRequest,
	now: number,
	live: LiveConfig.Config?
): (Plan?, Rejection?)
	CustomLobby.ensureHost(lobby, now)
	if userId ~= lobby.hostUserId or not CustomLobby.isMember(lobby, userId) then
		return nil, "notHost"
	end
	if lobby.state ~= "lobby" then
		return nil, "notLobby"
	end
	if lobby.pending then
		return nil, "busy"
	end
	if
		request.maxPlayers == nil
		and request.duration == nil
		and request.modeId == nil
		and request.mapId == nil
	then
		return nil, "invalidSettings"
	end
	local config = live or LiveConfig.default()
	local current = lobby.settings
	local modeId = request.modeId or current.modeId
	local mapId = request.mapId or current.mapId
	local minPlayers = lobby.minPlayers
	local modeChanged = modeId ~= current.modeId
	if modeChanged or mapId ~= current.mapId then
		if not table.find(CustomGameConfig.modes(config), modeId) then
			return nil, "invalidSettings"
		end
		local maps = CustomGameConfig.maps(modeId, config)
		if not table.find(maps, mapId) then
			if request.mapId ~= nil then
				return nil, "invalidSettings" -- an explicit map this mode does not play here
			end
			mapId = maps[1]
		end
		minPlayers = CustomGameConfig.minPlayers(modeId, config)
	end
	local roundTime = current.roundTime
	if request.duration ~= nil then
		local seconds = CustomGameConfig.durationSeconds(request.duration, modeId)
		if seconds == nil then
			return nil, "invalidSettings"
		end
		roundTime = seconds
	elseif modeChanged then
		local old = CustomGameConfig.durationFor(current.roundTime, current.modeId)
		roundTime = CustomGameConfig.durationSeconds(if old then old.id else "standard", modeId)
			or CustomGameConfig.durationSeconds("standard", modeId)
			or roundTime
	end
	local high = modeMax(modeId)
	local low = CustomGameConfig.limitMin(modeId)
	local maxPlayers = current.maxPlayers
	if request.maxPlayers ~= nil then
		if not isLimit(request.maxPlayers) then
			return nil, "invalidSettings"
		end
		maxPlayers = request.maxPlayers :: number
		if maxPlayers < #lobby.members then
			return nil, "belowPresent"
		end
		if maxPlayers < low or maxPlayers > high then
			return nil, "invalidSettings"
		end
	else
		maxPlayers = math.clamp(math.max(maxPlayers, #lobby.members), math.min(low, high), high)
	end
	return {
		settings = {
			modeId = modeId,
			mapId = mapId,
			maxPlayers = maxPlayers,
			roundTime = roundTime,
		},
		minPlayers = minPlayers,
		modeChanged = modeChanged,
		mapChanged = mapId ~= current.mapId,
	},
		nil
end

-- Applies a plan the host module carried out (the new map is ready and the Hub-side record says
-- the same). Never refuses: the plan was validated, and the in-flight `pending` kept others out.
function CustomLobby.commitSettings(lobby: Lobby, plan: Plan, now: number)
	local settings = plan.settings
	lobby.settings = {
		modeId = settings.modeId,
		mapId = settings.mapId,
		roundTime = settings.roundTime,
		-- A player who landed while the change was in flight still has a seat.
		maxPlayers = math.min(
			math.max(settings.maxPlayers, #lobby.members),
			CustomGameConfig.MAX_PLAYERS
		),
	}
	lobby.modeId = settings.modeId
	lobby.minPlayers = math.max(1, plan.minPlayers)
	lobby.activeAt = now
	lobby.revision += 1
end

-- The host changes settings in one step (no map to build, no record to write first): plan and
-- commit together. Platform/CustomLobbyHost uses planSettings/commitSettings around its writes.
function CustomLobby.applySettings(
	lobby: Lobby,
	userId: number,
	request: SettingsRequest,
	now: number,
	live: LiveConfig.Config?
): (boolean, Rejection?)
	local plan, why = CustomLobby.planSettings(lobby, userId, request, now, live)
	if not plan then
		return false, why :: Rejection?
	end
	CustomLobby.commitSettings(lobby, plan, now)
	return true, nil
end

-- Whether the lobby could start now (enough players, still a lobby, no change in flight).
function CustomLobby.canStart(lobby: Lobby): boolean
	local players = #lobby.members
	return lobby.state == "lobby"
		and not lobby.pending
		and players >= lobby.minPlayers
		and players <= lobby.settings.maxPlayers
end

-- The host pressed START.
function CustomLobby.start(lobby: Lobby, userId: number, now: number): (boolean, Rejection?)
	CustomLobby.ensureHost(lobby, now)
	if userId ~= lobby.hostUserId or not CustomLobby.isMember(lobby, userId) then
		return false, "notHost"
	end
	if lobby.state ~= "lobby" then
		return false, "notLobby"
	end
	if lobby.pending then
		return false, "busy"
	end
	if not CustomLobby.canStart(lobby) then
		return false, "needPlayers"
	end
	lobby.state = "started"
	lobby.round += 1
	return true, nil
end

-- The started match fell back to waiting (players left before the lock): the host starts again.
function CustomLobby.reopen(lobby: Lobby): boolean
	if lobby.state ~= "started" then
		return false
	end
	lobby.state = "lobby"
	lobby.round = math.max(0, lobby.round - 1) -- that round never played
	return true
end

-- PLAY AGAIN / CHANGE MODE / CHANGE MAP on the results. The host reopens the lobby now for
-- everyone still here (the change itself is then a normal settings request); a guest only marks
-- themselves as staying. Repeats are harmless: a second press finds the lobby already open.
function CustomLobby.rematch(lobby: Lobby, userId: number, now: number): (boolean, Rejection?)
	CustomLobby.ensureHost(lobby, now)
	if not CustomLobby.isMember(lobby, userId) then
		return false, "notHost"
	end
	if lobby.state == "lobby" then
		return true, nil -- already open (a double press, or the window ran out first)
	end
	if lobby.state ~= "results" then
		return false, "notResults"
	end
	if userId ~= lobby.hostUserId then
		lobby.staying[userId] = true
		return true, nil
	end
	reopenForNextRound(lobby, now)
	return true, nil
end

-- What `viewer` sees. No secrets: the human code, user ids of players already on this server and
-- the settings.
function CustomLobby.view(lobby: Lobby, viewer: number): View
	local members: { MemberView } = {}
	local staying = 0
	for _, userId in lobby.members do
		local stays = lobby.staying[userId] == true
		staying += if stays then 1 else 0
		table.insert(
			members,
			{ userId = userId, host = userId == lobby.hostUserId, staying = stays }
		)
	end
	local low, high = CustomLobby.limits(lobby)
	local settings = lobby.settings
	local preset = CustomGameConfig.durationFor(settings.roundTime, settings.modeId)
	return {
		code = lobby.code,
		display = CustomGameCode.display(lobby.code),
		modeId = settings.modeId,
		state = lobby.state,
		hostUserId = lobby.hostUserId,
		isHost = viewer == lobby.hostUserId,
		members = members,
		players = #lobby.members,
		minPlayers = lobby.minPlayers,
		maxPlayers = settings.maxPlayers,
		limitMin = low,
		limitMax = high,
		roundTime = settings.roundTime,
		duration = if preset then preset.id else nil,
		mapId = settings.mapId,
		canStart = CustomLobby.canStart(lobby),
		round = lobby.round,
		pending = lobby.pending,
		resultsUntil = if lobby.state == "results" then lobby.resultsUntil else nil,
		closesAt = if lobby.state == "lobby"
			then lobby.activeAt + CustomLobby.IDLE_SECONDS
			else nil,
		staying = staying,
		closedReason = lobby.closedReason,
	}
end

return table.freeze(CustomLobby)
