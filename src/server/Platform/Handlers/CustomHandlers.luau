--!strict
-- Custom Matches (docs/modes/CUSTOM_MATCHES.md). Hub: `custom.options` (what CREATE may pick) and
-- the CREATE itself (MatchHandlers' `custom.create` route calls `CustomHandlers.create`): the Hub
-- validates the config, reserves a Match server, claims a code and sends the host there. JOIN
-- (`custom.join`) and Leave (`custom.leave`) stay in MatchHandlers.
--
-- On the Custom's reserved Match server: `custom.lobby` (the lobby snapshot), and the host's
-- `custom.settings` and `custom.start`. Who the host is, how many players are here and what each
-- setting may be are the server's own facts (Platform/CustomLobbyHost, Shared/CustomGames/
-- CustomLobby); a request only names the change. Every request already passed the gateway: shape
-- (Platform/Intents), rate limit, place role and the `customs` flag.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CustomGameCode = require(Shared.CustomGames.CustomGameCode)
local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomLobby = require(Shared.CustomGames.CustomLobby)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local CustomLobbyHost = require(script.Parent.Parent.CustomLobbyHost)
local CustomStore = require(script.Parent.Parent.CustomStore)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local StagingPublisher = require(script.Parent.Parent.StagingPublisher)
local TeleportCoordinator = require(script.Parent.Parent.TeleportCoordinator)

type Server = PlatformServer.Server

local CustomHandlers = {}

-- The one mode with a gameplay runtime (Matchmaking/MatchMapRules.RUNTIME_MODES).
CustomHandlers.MODE = "keep_the_pumpkin"

local SERVICE_REASONS: { [string]: boolean } = {
	storeUnavailable = true,
	placeNotConfigured = true,
	reserveFailed = true,
	contended = true,
	verifyUnavailable = true,
}

local function fail(reason: string?): ErrorCodes.Result
	if reason and SERVICE_REASONS[reason] then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE")
	end
	return ErrorCodes.failReason("custom", reason)
end

local function busy(server: Server, userId: number): ErrorCodes.Result?
	if TeleportCoordinator.isPending(server.coordinator, userId) then
		return ErrorCodes.fail("TELEPORT_IN_PROGRESS")
	end
	if server.queued[userId] then
		return ErrorCodes.fail("QUEUE_ALREADY_JOINED")
	end
	return nil
end

-- What the CREATE panel may offer on this Hub right now.
function CustomHandlers.options(server: Server): { [string]: any }
	local modeId = CustomHandlers.MODE
	local mode = ModeCatalog.get(modeId)
	local maps = {}
	for _, mapId in CustomGameConfig.maps(modeId, server.live) do
		local def = MapCatalog.get(mapId)
		table.insert(maps, { id = mapId, name = if def then def.displayName else mapId })
	end
	local durations = {}
	for _, preset in CustomGameConfig.DURATIONS do
		local seconds = CustomGameConfig.durationSeconds(preset.id, modeId)
		table.insert(durations, { id = preset.id, label = preset.label, seconds = seconds })
	end
	return {
		modeId = modeId,
		modeName = if mode then mode.displayName else modeId,
		maps = maps,
		durations = durations,
		minPlayers = CustomGameConfig.MIN_PLAYERS,
		maxPlayers = math.min(
			CustomGameConfig.MAX_PLAYERS,
			if mode then mode.maxPlayers else CustomGameConfig.MAX_PLAYERS
		),
		defaultDuration = "standard",
	}
end

-- CREATE: validate, reserve, claim a code, then send the host to their own lobby. The answer
-- carries only the human code and the public view, never the access code. If the host's trip
-- cannot start, the Custom still exists: the code is returned so they can JOIN it.
function CustomHandlers.create(server: Server, userId: number, payload: { [string]: any })
	local refusal = busy(server, userId)
	if refusal then
		return refusal
	end
	local config = CustomGameConfig.parse(payload.config, userId)
	if not config then
		return ErrorCodes.fail("CUSTOM_CONFIG_INVALID")
	end
	local created = CustomStore.create(server.ctx, config, server.live, server.random)
	if not created.ok or not created.code then
		return fail(created.reason)
	end
	local code = created.code :: string
	server.ctx.analytics.emit("custom_created", {
		userId = userId,
		mode = config.modeId,
		map = config.mapId,
		maxPlayers = config.maxPlayers,
	})
	local travelling = false
	local joined = CustomStore.join(server.ctx, userId, code, server.live)
	if joined.ok and joined.target then
		local sent = TeleportCoordinator.send(server.coordinator, {
			purpose = "custom",
			userIds = { userId },
			target = joined.target,
			matchId = joined.matchId,
			holdToken = joined.holdToken,
		})
		travelling = sent.ok
		if sent.ok then
			StagingPublisher.travel(server, { userId }, "custom", "teleporting")
		end
	end
	return ErrorCodes.ok({
		code = code,
		display = CustomGameCode.display(code),
		custom = created.view,
		travelling = travelling,
	})
end

-- The lobby on this Match server, or a refusal for anything else.
local function lobbyHere(server: Server): (CustomLobby.Lobby?, ErrorCodes.Result?)
	local match = server.match
	local lobby = match and match.custom
	if not match or not lobby or match.entry.matchType ~= "Custom" then
		return nil, ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	return lobby, nil
end

function CustomHandlers.routes(): { [string]: any }
	return {
		["custom.options"] = {
			bucket = "query",
			roles = { "Hub" },
			flag = "customs",
			handler = function(server: Server)
				return ErrorCodes.ok(CustomHandlers.options(server))
			end,
		},
		["custom.lobby"] = {
			bucket = "query",
			roles = { "Match" },
			handler = function(server: Server, userId: number)
				local lobby, refusal = lobbyHere(server)
				if not lobby then
					return refusal :: ErrorCodes.Result
				end
				return ErrorCodes.ok(CustomLobby.view(lobby, userId))
			end,
		},
		["custom.settings"] = {
			bucket = "customLobby",
			roles = { "Match" },
			flag = "customs",
			handler = function(server: Server, userId: number, payload)
				local lobby, refusal = lobbyHere(server)
				if not lobby then
					return refusal :: ErrorCodes.Result
				end
				local match = server.match :: any
				local ok, why = CustomLobbyHost.settings(server.ctx, match.entry, lobby, userId, {
					maxPlayers = payload.maxPlayers,
					duration = payload.duration,
				}, server.live)
				if not ok then
					return fail(why)
				end
				return ErrorCodes.ok(CustomLobby.view(lobby, userId))
			end,
		},
		["custom.start"] = {
			bucket = "customLobby",
			roles = { "Match" },
			flag = "customs",
			handler = function(server: Server, userId: number)
				local lobby, refusal = lobbyHere(server)
				if not lobby then
					return refusal :: ErrorCodes.Result
				end
				local ok, why = CustomLobbyHost.start(server.ctx, lobby, userId, server.live)
				if not ok then
					return fail(why)
				end
				return ErrorCodes.ok(CustomLobby.view(lobby, userId))
			end,
		},
	}
end

return table.freeze(CustomHandlers)
