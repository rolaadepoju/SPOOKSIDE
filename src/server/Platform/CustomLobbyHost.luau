--!strict
-- The Custom Match lobby's server side on its reserved Match server (docs/modes/CUSTOM_MATCHES.md).
-- Engine-free. The lobby (Shared/CustomGames/CustomLobby) is built from this server's OWN
-- directory entry (MatchAdmission.identify: match type, code, creating host, map, limit and
-- length were written by the Hub that reserved the server), never from teleport data. Admission
-- feeds it arrivals and departures; the host's requests arrive as intents (Handlers/CustomHandlers)
-- that the gateway has already shape-checked and rate-limited.
--
-- Every change is pushed to every player in the lobby on topic "customLobby" (each gets their own
-- view: `isHost` differs). Pushes are hints: the lobby screen reads the snapshot (`custom.lobby`)
-- when it opens. Host changes and settings are mirrored into the Hub-side record (CustomStore), so
-- joins on any Hub see the new limit and the new host.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomLobby = require(Shared.CustomGames.CustomLobby)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchMapRules = require(Shared.Matchmaking.MatchMapRules)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local CustomStore = require(script.Parent.CustomStore)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)

local CustomLobbyHost = {}

CustomLobbyHost.TOPIC = "customLobby"

-- The lobby for a Custom entry (nil for any other match, or an entry without a code).
function CustomLobbyHost.build(
	entry: MatchDirectory.Entry,
	live: LiveConfig.Config,
	now: number
): CustomLobby.Lobby?
	local code = entry.customCode
	if entry.matchType ~= "Custom" or not code then
		return nil
	end
	local mode = ModeCatalog.get(entry.modeId)
	local minPlayers = if mode then MatchMapRules.minPlayers(mode, "Custom", live) else 2
	local roundTime = entry.customRoundTime
		or CustomGameConfig.durationSeconds("standard", entry.modeId)
		or 240
	local lobby = CustomLobby.new({
		code = code,
		modeId = entry.modeId,
		mapId = entry.mapId,
		hostUserId = entry.customHostUserId or 0,
		maxPlayers = math.clamp(
			entry.capacity or CustomGameConfig.MAX_PLAYERS,
			CustomGameConfig.MIN_PLAYERS,
			CustomGameConfig.MAX_PLAYERS
		),
		roundTime = roundTime,
		minPlayers = minPlayers,
		now = now,
	})
	if entry.customHostUserId == nil then
		lobby.hostGraceUntil = now -- no recorded creator: the first player here hosts
	end
	return lobby
end

-- Sends every player in the lobby their own view.
function CustomLobbyHost.broadcast(ctx: Ports.Context, lobby: CustomLobby.Lobby)
	for _, userId in lobby.members do
		ctx.push.send(userId, CustomLobbyHost.TOPIC, CustomLobby.view(lobby, userId) :: any)
	end
end

local function hostMoved(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	live: LiveConfig.Config,
	moved: boolean
)
	if moved then
		CustomStore.updateLobby(ctx, lobby.code, { hostUserId = lobby.hostUserId }, live)
	end
end

-- A player (not a spectator) was admitted.
function CustomLobbyHost.arrived(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	userId: number,
	live: LiveConfig.Config
)
	hostMoved(ctx, lobby, live, CustomLobby.join(lobby, userId, ctx.clock.now()))
	CustomLobbyHost.broadcast(ctx, lobby)
end

-- A player left. `phase` is the match phase now: a started match that fell back below its minimum
-- before the lock reopens the lobby, so the host starts it again.
function CustomLobbyHost.left(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	userId: number,
	phase: string,
	live: LiveConfig.Config
)
	if not CustomLobby.isMember(lobby, userId) then
		return
	end
	hostMoved(ctx, lobby, live, CustomLobby.leave(lobby, userId, ctx.clock.now()))
	if
		lobby.state == "started"
		and (phase == "Waiting" or phase == "Loadout")
		and CustomLobby.count(lobby) < lobby.minPlayers
	then
		CustomLobby.reopen(lobby)
	end
	CustomLobbyHost.broadcast(ctx, lobby)
end

-- The platform tick: the creator's arrival grace and an abandoned lobby.
function CustomLobbyHost.tick(ctx: Ports.Context, lobby: CustomLobby.Lobby, live: LiveConfig.Config)
	local host = lobby.hostUserId
	if CustomLobby.tick(lobby, ctx.clock.now()) then
		hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
		CustomLobbyHost.broadcast(ctx, lobby)
	end
end

-- The host's settings. `entry` is this server's directory entry: its capacity follows the limit.
function CustomLobbyHost.settings(
	ctx: Ports.Context,
	entry: MatchDirectory.Entry,
	lobby: CustomLobby.Lobby,
	userId: number,
	request: CustomLobby.SettingsRequest,
	live: LiveConfig.Config
): (boolean, string?)
	local host = lobby.hostUserId
	local ok, why = CustomLobby.applySettings(lobby, userId, request, ctx.clock.now())
	hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
	if not ok then
		return false, why
	end
	entry.capacity = lobby.settings.maxPlayers
	entry.customRoundTime = lobby.settings.roundTime
	CustomStore.updateLobby(ctx, lobby.code, {
		maxPlayers = lobby.settings.maxPlayers,
		roundTime = lobby.settings.roundTime,
	}, live)
	CustomLobbyHost.broadcast(ctx, lobby)
	return true, nil
end

-- The host pressed START.
function CustomLobbyHost.start(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	userId: number,
	live: LiveConfig.Config
): (boolean, string?)
	local host = lobby.hostUserId
	local ok, why = CustomLobby.start(lobby, userId, ctx.clock.now())
	hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
	if ok then
		CustomLobbyHost.broadcast(ctx, lobby)
	end
	return ok, why
end

return table.freeze(CustomLobbyHost)
