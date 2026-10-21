--!strict
-- The Custom Match session's server side on its reserved Match server
-- (docs/modes/CUSTOM_MATCHES.md). Engine-free. The session (Shared/CustomGames/CustomLobby) is built
-- from this server's OWN directory entry (MatchAdmission.identify: match type, code, creating
-- host, mode, map, limit and length were written by the Hub that reserved the server), never from
-- teleport data. Admission feeds it arrivals and departures; the platform tick feeds it the match
-- phase; the host's requests arrive as intents (Handlers/CustomHandlers) that the gateway has
-- already shape-checked and rate-limited.
--
-- Every change is pushed to every player in the session on topic "customLobby" (each gets their
-- own view: `isHost` differs). Pushes are hints: the lobby screen reads the snapshot
-- (`custom.lobby`) when it opens. Host changes and settings are mirrored into the Hub-side record
-- (CustomStore), so joins on any Hub see the new mode, map, limit and host.
--
-- A mode or map change is all or nothing: plan it (pure), build the new map if it differs
-- (Ports.CustomRounds.prepare, yields), write the Hub-side record (yields), and only then commit the
-- lobby, this server's entry and the runtime's next round. A failure at any step leaves all three
-- as they were (a built map is discarded). While it runs the lobby is `pending`: START and other
-- changes wait.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomLobby = require(Shared.CustomGames.CustomLobby)
local LiveConfig = require(Shared.Flags.LiveConfig)
local CustomStore = require(script.Parent.CustomStore)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)

local CustomLobbyHost = {}

CustomLobbyHost.TOPIC = "customLobby"

-- The session for a Custom entry (nil for any other match, or an entry without a code).
function CustomLobbyHost.build(
	entry: MatchDirectory.Entry,
	live: LiveConfig.Config,
	now: number
): CustomLobby.Lobby?
	local code = entry.customCode
	if entry.matchType ~= "Custom" or not code then
		return nil
	end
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
		minPlayers = CustomGameConfig.minPlayers(entry.modeId, live),
		now = now,
	})
	if entry.customHostUserId == nil then
		lobby.hostGraceUntil = now -- no recorded creator: the first player here hosts
	end
	return lobby
end

-- Sends every player in the session their own view.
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

-- The platform tick with the match's phase: a closed round turns to its results, the results
-- window, the creator's arrival grace and the idle closeout run out, an abandoned session closes.
-- Returns the players still here when the session closed this tick (the caller sends them home).
function CustomLobbyHost.tick(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	live: LiveConfig.Config,
	phase: string?
): { number }
	local host = lobby.hostUserId
	local wasOpen = lobby.state ~= "closed"
	if CustomLobby.tick(lobby, ctx.clock.now(), phase) then
		hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
		CustomLobbyHost.broadcast(ctx, lobby)
	end
	if wasOpen and lobby.state == "closed" then
		return table.clone(lobby.members)
	end
	return {}
end

-- Mirrors committed settings into this server's directory entry (heartbeats, staging, reconnects
-- read it).
local function mirror(entry: MatchDirectory.Entry, lobby: CustomLobby.Lobby)
	local settings = lobby.settings
	entry.capacity = settings.maxPlayers
	entry.customRoundTime = settings.roundTime
	entry.modeId = settings.modeId
	entry.mapId = settings.mapId
end

-- The host's settings. `entry` is this server's directory entry; `rounds` carries a mode or map
-- change out on the match runtime (nil: such a change is unavailable here).
function CustomLobbyHost.settings(
	ctx: Ports.Context,
	entry: MatchDirectory.Entry,
	lobby: CustomLobby.Lobby,
	userId: number,
	request: CustomLobby.SettingsRequest,
	live: LiveConfig.Config,
	rounds: Ports.CustomRounds?
): (boolean, string?)
	local host = lobby.hostUserId
	local plan, why = CustomLobby.planSettings(lobby, userId, request, ctx.clock.now(), live)
	hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
	if not plan then
		return false, why
	end
	local newRound = plan.modeChanged or plan.mapChanged
	if newRound and not rounds then
		return false, "roundsUnavailable"
	end
	local settings = plan.settings
	lobby.pending = true
	CustomLobbyHost.broadcast(ctx, lobby) -- START greys out while the change runs
	local function fail(reason: string): (boolean, string?)
		if newRound and rounds then
			rounds.discard()
		end
		lobby.pending = false
		CustomLobbyHost.broadcast(ctx, lobby)
		return false, reason
	end
	if newRound and rounds then
		local built, reason = rounds.prepare(settings.modeId, settings.mapId)
		if not built then
			return fail(reason or "mapUnavailable")
		end
	end
	if lobby.state ~= "lobby" then
		return fail("notLobby") -- closed while the map was built
	end
	-- The Hub-side record first: if it cannot be written, nothing here changes either.
	local stored = CustomStore.updateLobby(ctx, lobby.code, {
		modeId = settings.modeId,
		mapId = settings.mapId,
		maxPlayers = settings.maxPlayers,
		roundTime = settings.roundTime,
	}, live)
	if not stored then
		return fail("storeUnavailable")
	end
	if lobby.state ~= "lobby" then
		return fail("notLobby")
	end
	CustomLobby.commitSettings(lobby, plan, ctx.clock.now())
	mirror(entry, lobby)
	if newRound and rounds and not rounds.commit(settings.modeId) then
		-- Only if the runtime left its lobby during the writes (it cannot while `pending`); the
		-- next round still stages the recorded mode and map (MatchService reads the entry).
		warn(
			string.format("[Custom] %s: the runtime will stage %s next", lobby.code, settings.mapId)
		)
	end
	lobby.pending = false
	CustomLobbyHost.broadcast(ctx, lobby)
	return true, nil
end

-- The host pressed START. `phase` is the match phase: a lobby that just reopened from its results
-- starts only once the runtime has begun its fresh round (Waiting), a moment later.
function CustomLobbyHost.start(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	userId: number,
	live: LiveConfig.Config,
	phase: string?
): (boolean, string?)
	if phase ~= nil and phase ~= "Waiting" and lobby.state == "lobby" then
		return false, "busy"
	end
	local host = lobby.hostUserId
	local ok, why = CustomLobby.start(lobby, userId, ctx.clock.now())
	hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
	if ok then
		CustomLobbyHost.broadcast(ctx, lobby)
	end
	return ok, why
end

-- PLAY AGAIN / CHANGE MODE / CHANGE MAP on the results (CustomLobby.rematch): the host reopens the
-- lobby for the next round; a guest says they are staying.
function CustomLobbyHost.rematch(
	ctx: Ports.Context,
	lobby: CustomLobby.Lobby,
	userId: number,
	live: LiveConfig.Config
): (boolean, string?)
	local host = lobby.hostUserId
	local ok, why = CustomLobby.rematch(lobby, userId, ctx.clock.now())
	hostMoved(ctx, lobby, live, lobby.hostUserId ~= host)
	if ok then
		CustomLobbyHost.broadcast(ctx, lobby)
	end
	return ok, why
end

return table.freeze(CustomLobbyHost)
