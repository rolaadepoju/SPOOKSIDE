--!strict
-- The Custom Match lobby on its reserved Match server (docs/modes/CUSTOM_MATCHES.md). Pure: the
-- Match server (Platform/CustomLobbyHost) owns one, built from its own directory entry, and feeds
-- it arrivals, departures and the host's requests; it never trusts a client for who the host is,
-- how many players are here or what a setting may be.
--
--   lobby    players gather; the host may change the player limit and the match length, and
--            START once enough players are here
--   started  the host pressed START: the normal staging → Keep → results flow runs; if the room
--            empties below the minimum before the lock, the lobby reopens (reopen)
--   closed   everyone left before the start: the code is retired and nobody else is admitted
--
-- Host: the creator holds the host seat. If the host leaves, the next player by arrival order is
-- promoted. A creator who never arrives (failed teleport) keeps the seat for HOST_GRACE_SECONDS,
-- then the first player here is promoted. The map is fixed when the Custom is created: the
-- reserved server builds exactly that map on boot (Systems/GameplaySystem), so it is shown here
-- but never changed in the lobby.

local CustomGameConfig = require(script.Parent.CustomGameConfig)
local CustomGameCode = require(script.Parent.CustomGameCode)

export type State = "lobby" | "started" | "closed"

export type Settings = {
	maxPlayers: number,
	roundTime: number, -- Live seconds (a CustomGameConfig.DURATIONS preset)
	mapId: string,
}

export type Lobby = {
	code: string,
	modeId: string,
	creatorUserId: number,
	hostUserId: number,
	members: { number }, -- players present, in arrival order (spectators are never members)
	seen: { [number]: boolean }, -- everyone who was ever a member
	settings: Settings,
	state: State,
	minPlayers: number, -- to START (the mode minimum; the private-dev override may lower it)
	hostGraceUntil: number,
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

export type Rejection = "notHost" | "notLobby" | "invalidSettings" | "belowPresent" | "needPlayers"

-- A request to change settings (already shape-checked by Platform/Intents).
export type SettingsRequest = { maxPlayers: number?, duration: string? }

export type MemberView = { userId: number, host: boolean }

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
}

local CustomLobby = {}

CustomLobby.HOST_GRACE_SECONDS = 60 -- TUNABLE: how long a creator's slow teleport keeps the seat

function CustomLobby.new(params: Params): Lobby
	return {
		code = params.code,
		modeId = params.modeId,
		creatorUserId = params.hostUserId,
		hostUserId = params.hostUserId,
		members = {},
		seen = {},
		settings = {
			maxPlayers = params.maxPlayers,
			roundTime = params.roundTime,
			mapId = params.mapId,
		},
		state = "lobby",
		minPlayers = math.max(1, params.minPlayers),
		hostGraceUntil = params.now + CustomLobby.HOST_GRACE_SECONDS,
	}
end

function CustomLobby.isMember(lobby: Lobby, userId: number): boolean
	return table.find(lobby.members, userId) ~= nil
end

function CustomLobby.count(lobby: Lobby): number
	return #lobby.members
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

-- A player was admitted to the match (not a spectator). Returns true when the host changed.
function CustomLobby.join(lobby: Lobby, userId: number, now: number): boolean
	if not CustomLobby.isMember(lobby, userId) then
		table.insert(lobby.members, userId)
	end
	lobby.seen[userId] = true
	return CustomLobby.ensureHost(lobby, now)
end

-- A player left. The next player by arrival order becomes host; an empty lobby closes (its code
-- is retired). Returns true when the host changed.
function CustomLobby.leave(lobby: Lobby, userId: number, now: number): boolean
	local index = table.find(lobby.members, userId)
	if index then
		table.remove(lobby.members, index)
	end
	-- (Not while the creator's own teleport may still be landing.)
	local creatorPending = not lobby.seen[lobby.creatorUserId] and now < lobby.hostGraceUntil
	if #lobby.members == 0 and lobby.state == "lobby" and not creatorPending then
		lobby.state = "closed"
		return false
	end
	return CustomLobby.ensureHost(lobby, now)
end

-- Periodic check (the Match server's platform tick): a creator whose grace ran out hands the seat
-- on, and a lobby everyone left while the creator was still due closes. Returns whether anything
-- visible changed.
function CustomLobby.tick(lobby: Lobby, now: number): boolean
	if lobby.state ~= "lobby" then
		return false
	end
	if #lobby.members == 0 then
		if next(lobby.seen) ~= nil and now >= lobby.hostGraceUntil then
			lobby.state = "closed"
			return true
		end
		return false
	end
	return CustomLobby.ensureHost(lobby, now)
end

-- The smallest and largest player limit the host may pick right now.
function CustomLobby.limits(lobby: Lobby): (number, number)
	local low = math.max(CustomGameConfig.MIN_PLAYERS, #lobby.members)
	return math.min(low, CustomGameConfig.MAX_PLAYERS), CustomGameConfig.MAX_PLAYERS
end

-- The host changes the player limit and/or the match length. Only the host, only in the lobby.
function CustomLobby.applySettings(
	lobby: Lobby,
	userId: number,
	request: SettingsRequest,
	now: number
): (boolean, Rejection?)
	CustomLobby.ensureHost(lobby, now)
	if userId ~= lobby.hostUserId or not CustomLobby.isMember(lobby, userId) then
		return false, "notHost"
	end
	if lobby.state ~= "lobby" then
		return false, "notLobby"
	end
	local maxPlayers = request.maxPlayers
	local roundTime: number? = nil
	if request.duration ~= nil then
		roundTime = CustomGameConfig.durationSeconds(request.duration, lobby.modeId)
		if roundTime == nil then
			return false, "invalidSettings"
		end
	end
	if maxPlayers ~= nil then
		if
			typeof(maxPlayers) ~= "number"
			or maxPlayers ~= maxPlayers
			or math.floor(maxPlayers) ~= maxPlayers
			or maxPlayers < CustomGameConfig.MIN_PLAYERS
			or maxPlayers > CustomGameConfig.MAX_PLAYERS
		then
			return false, "invalidSettings"
		end
		if maxPlayers < #lobby.members then
			return false, "belowPresent"
		end
	end
	if maxPlayers == nil and roundTime == nil then
		return false, "invalidSettings"
	end
	if maxPlayers ~= nil then
		lobby.settings.maxPlayers = maxPlayers
	end
	if roundTime ~= nil then
		lobby.settings.roundTime = roundTime
	end
	return true, nil
end

-- Whether the lobby could start now (enough players, still a lobby).
function CustomLobby.canStart(lobby: Lobby): boolean
	local players = #lobby.members
	return lobby.state == "lobby"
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
	if not CustomLobby.canStart(lobby) then
		return false, "needPlayers"
	end
	lobby.state = "started"
	return true, nil
end

-- The started match fell back to waiting (players left before the lock): the host starts again.
function CustomLobby.reopen(lobby: Lobby): boolean
	if lobby.state ~= "started" then
		return false
	end
	lobby.state = "lobby"
	return true
end

-- What `viewer` sees. No secrets: the human code, user ids of players already on this server and
-- the settings.
function CustomLobby.view(lobby: Lobby, viewer: number): View
	local members: { MemberView } = {}
	for _, userId in lobby.members do
		table.insert(members, { userId = userId, host = userId == lobby.hostUserId })
	end
	local low, high = CustomLobby.limits(lobby)
	local preset = CustomGameConfig.durationFor(lobby.settings.roundTime)
	return {
		code = lobby.code,
		display = CustomGameCode.display(lobby.code),
		modeId = lobby.modeId,
		state = lobby.state,
		hostUserId = lobby.hostUserId,
		isHost = viewer == lobby.hostUserId,
		members = members,
		players = #lobby.members,
		minPlayers = lobby.minPlayers,
		maxPlayers = lobby.settings.maxPlayers,
		limitMin = low,
		limitMax = high,
		roundTime = lobby.settings.roundTime,
		duration = if preset then preset.id else nil,
		mapId = lobby.settings.mapId,
		canStart = CustomLobby.canStart(lobby),
	}
end

return table.freeze(CustomLobby)
