--!strict
-- A Hub server's own public Casual rotation (docs/architecture/HUB_HOSTED_CASUAL.md). The Hub is
-- both the social space and the host of its Casual game: PLAY joins THIS server's round, the round
-- plays in a gameplay region far from the plaza, and everyone comes back to the plaza afterwards.
-- Nobody travels: no TeleportService, no reserved server, no external Casual discovery, and the
-- Hub keeps every profile the whole time (no release, no reacquire), so settlement stays the
-- ordinary local one, exactly once per player per match.
--
-- THE YARD (the Beginner place; "Beginner" is internal terminology only) is the same social runtime
-- with its own options (docs/architecture/THE_YARD.md §2): its arena is built beside the Yard
-- instead of far away, and its Policy (Maps/Yard/YardFlow) holds a progression moment in the Yard
-- after the round that earned it. Same states, same PLAY, same isolation, same publishing.
--
--   Platform/HubCasualSession  decides: who is in, what PLAY / Play Next / Return to Hub do
--   Match/MatchRuntime + MatchService  plays: one shared runtime, this module as its Hub host
--   this module                carries it out: roster, bodies, publishing
--
-- Bodies: a SOCIAL player is a social body in the plaza (CharacterService.prepareSocial: their
-- monster on show, never a simulation actor). Entering the round respawns them as an actor; the
-- simulation places a new actor on a safe spawn of the gameplay map (Gameplay/ActorRules). Leaving
-- respawns them as a social body at the plaza's spawns. The respawn is what resets everything a
-- round can leave on a body (ragdoll, carry, cooldowns); the client covers it with its same-server
-- transition card, never with travel copy.
--
-- Published per player: attributes CasualState, CasualJoiner (the matchId they joined in progress,
-- for the quick loadout) and CasualDecideBy (server time of the automatic return), and the Current
-- Game view in SpkData.CurrentGame (Shared/Platform/CurrentGame).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local AnalyticsService = require(Server.Analytics.AnalyticsService)
local MapLoader = require(Server.Maps.MapLoader)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CasualRotation = require(ReplicatedStorage.Shared.Matchmaking.CasualRotation)
local MapCatalog = require(ReplicatedStorage.Shared.Catalog.MapCatalog)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local HubSpectating = require(ReplicatedStorage.Shared.Match.HubSpectating)
local Spectating = require(ReplicatedStorage.Shared.Match.Spectating)
local MatchRuntime = require(Server.Match.MatchRuntime)
local MatchService = require(Server.Match.MatchService)
local HubCasualSession = require(Server.Platform.HubCasualSession)
local PlatformServer = require(Server.Platform.PlatformServer)
local PlayerData = require(Server.PlayerData)
local PlatformSystem = require(Server.Systems.PlatformSystem)

local HubCasualHost = {}

-- The rotation (Matchmaking/CasualRotation decides each round): only pairs whose mode is playable,
-- whose map is playable for it (MapCatalog, flags) and whose map this server can build are ever
-- chosen, so a pair listed here before its content is ready is simply skipped. Capture needs four
-- real players; below that the round plays Keep and the HUD says why.
HubCasualHost.ROTATION = table.freeze({
	table.freeze({ modeId = "keep_the_pumpkin", mapId = "crooked_suburb" }),
	table.freeze({ modeId = "keep_the_pumpkin", mapId = "last_train" }),
	table.freeze({ modeId = "capture_the_pumpkin", mapId = "last_train" }),
})
-- A second region for building the next map while the current one still exists (they never
-- overlap; the old one is destroyed at the swap).
HubCasualHost.ALT_REGION_OFFSET = Vector3.new(4096, 0, 4096)
-- The gameplay region's place in the world: far enough from the plaza (±110 studs) that the two
-- never stream to the same client (StreamingTargetRadius 1024 by default) and nothing reaches
-- across. The map's widest piece is a 2,048-stud far-ground plane, so its nearest edge is still
-- about 2,960 studs from the plaza.
HubCasualHost.REGION_OFFSET = Vector3.new(4096, 0, 0)
HubCasualHost.TICK_SECONDS = 0.25
HubCasualHost.PLATFORM_WAIT = 30 -- seconds the host waits for the platform (live config, match rules)

-- What a same-server social space hosts. The Hub passes nothing (its plaza, its rotation's map
-- far away at REGION_OFFSET). THE YARD (Beginner/YardService) passes its own arena, already built
-- beside the Yard, and its Policy (Maps/Yard/YardFlow). Everything else is the same code.
export type Options = {
	label: string?, -- the log tag ("HubCasual" by default)
	map: Instance?, -- a gameplay map the place already built (else ROTATION[1] at `offset`)
	offset: Vector3?, -- where ROTATION[1]'s map is built (REGION_OFFSET by default)
	policy: HubCasualSession.Policy?, -- the host's own rules (HubCasualSession.Policy)
}

local session = HubCasualSession.new()
local running = false
-- Rotation state: the pair playing, whether the next one is being prepared, and whether this host
-- rotates at all (THE YARD keeps its own fixed arena).
local playing: CasualRotation.Entry? = nil
local rotating = false
local preparing = false
local prepared = true
local regionFlip = false
-- What plays after this round (set below, once the rotation's helpers exist).
local upcoming: (current: HubCasualSession.Round?) -> CasualRotation.Entry?
local published: { [number]: string } = {}
local tag = "[HubCasual]"

local function round(): HubCasualSession.Round?
	return MatchService.roundFacts() :: any
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function respawn(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		task.spawn(function()
			player:LoadCharacter()
		end)
	end
end

-- Carries out a session decision's moves. An enrollment the runtime refuses (the round filled,
-- the profile cannot play) puts the player back to SOCIAL and skips their other moves.
local function apply(moves: { HubCasualSession.Move })
	local refused: { [number]: boolean } = {}
	for _, move in moves do
		local userId = move.userId
		if refused[userId] then
			continue
		end
		if move.kind == "enroll" then
			if MatchService.enroll(userId) then
				local joined = HubCasualSession.joinedEvent(session, move)
				if joined then
					AnalyticsService.emit("match_joined", joined)
				end
				local player = Players:GetPlayerByUserId(userId)
				if player then
					task.spawn(PlayerData.set, player, "Rewards", nil) -- this round's results only
				end
			else
				refused[userId] = true
				if HubCasualSession.forceSocial(session, userId) then
					respawn(userId)
				end
				print(string.format("%s %d could not join this round", tag, userId))
			end
		elseif move.kind == "withdraw" then
			MatchService.withdraw(userId)
		elseif move.kind == "enterGameplay" or move.kind == "toSocial" then
			respawn(userId)
		end
	end
end

-- Watching (Shared/Match/HubSpectating): the Hub only. A watcher is a plain SOCIAL player with the
-- replicated attribute `Spectating` (the client's Watching bar and spectate camera key off it, as
-- on a Match server); they are never in the session, the roster or any result.
local spectators = HubSpectating.new()
local watchEnabled = false
local focusPart: Part? = nil

local function watchFacts(userId: number, current: HubCasualSession.Round?): HubSpectating.Facts
	local entry = HubCasualSession.entry(session, userId)
	return {
		hasRound = current ~= nil,
		phase = if current then current.phase else nil,
		matchId = if current then current.matchId else nil,
		participants = if current then current.participants else 0,
		state = HubCasualSession.state(session, userId),
		queuedNext = entry ~= nil and entry.next,
	}
end

-- The view plus what the Gate Ticket needs to offer WATCH.
local function viewFor(userId: number, current: HubCasualSession.Round?): { [string]: any }
	local view: { [string]: any } =
		HubCasualSession.view(session, userId, current, upcoming(current)) :: any
	if watchEnabled then
		view.watching = HubSpectating.isWatching(spectators, userId)
		view.watch = HubSpectating.offered(spectators, userId, watchFacts(userId, current))
	end
	return view
end

-- Streaming follows the player's body, which stays in the plaza, so a watcher's replication focus
-- moves to the middle of the round's map while they watch (and back to their body afterwards).
local function focusOn(player: Player)
	local map = workspace:FindFirstChild("Map")
	if not (map and map:IsA("Model")) then
		return
	end
	local part = focusPart
	if not part or part.Parent == nil then
		part = Instance.new("Part")
		part.Name = "HubWatchFocus"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one
		part.Parent = workspace
		focusPart = part
	end
	local focus = part :: Part
	focus.Position = map:GetPivot().Position
	player.ReplicationFocus = focus
end

local function stopWatching(userId: number)
	if not HubSpectating.stop(spectators, userId) then
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:SetAttribute(Spectating.ATTRIBUTE, nil)
		player.ReplicationFocus = nil
	end
end

local function expireWatchers(current: HubCasualSession.Round?)
	for _, userId in HubSpectating.expired(spectators, current) do
		stopWatching(userId)
	end
end

local function publishPlayer(player: Player, current: HubCasualSession.Round?)
	local userId = player.UserId
	local view = viewFor(userId, current)
	local entry = HubCasualSession.entry(session, userId)
	player:SetAttribute("CasualState", view.state)
	player:SetAttribute(
		"CasualJoiner",
		if entry and entry.joiner and entry.state == "playing" then entry.matchId else nil
	)
	player:SetAttribute("CasualDecideBy", view.decideBy)
	local signature = HttpService:JSONEncode(view)
	if published[userId] ~= signature then
		published[userId] = signature
		task.spawn(PlayerData.set, player, "CurrentGame", view)
	end
end

local function publishAll()
	local current = round()
	for _, player in Players:GetPlayers() do
		publishPlayer(player, current)
	end
end

local function tick()
	local current = round()
	if current then
		apply(HubCasualSession.update(session, current, serverNow()))
	end
	expireWatchers(current) -- the round ended: everyone looking goes back to the plain Hub
	publishAll()
end

-- A platform answer (Handlers/MatchHandlers) after carrying the decision out.
local function answer(
	decision: HubCasualSession.Decision
): { ok: boolean, code: string?, data: any? }
	apply(decision.moves)
	publishAll()
	if decision.ok then
		print(
			string.format(
				"%s now %s%s",
				tag,
				decision.state,
				if decision.reason then " (" .. decision.reason .. ")" else ""
			)
		)
	end
	return HubCasualSession.result(decision)
end

local port: PlatformServer.CasualHost = {
	play = function(userId: number)
		stopWatching(userId) -- pressing PLAY ends looking; the round decides the rest
		return answer(HubCasualSession.play(session, userId, round()))
	end,
	playNext = function(userId: number)
		stopWatching(userId)
		return answer(HubCasualSession.playNext(session, userId, round()))
	end,
	returnToSocial = function(userId: number)
		-- Also the WATCH bar's Leave: the same Return to Hub, so a watcher leaves with one request.
		stopWatching(userId)
		return answer(HubCasualSession.returnToSocial(session, userId, round()))
	end,
	view = function(userId: number)
		return viewFor(userId, round()) :: any
	end,
	watch = function(userId: number)
		if not watchEnabled then
			return { ok = false, code = "NOT_AVAILABLE_HERE" }
		end
		local current = round()
		local decision = HubSpectating.watch(spectators, userId, watchFacts(userId, current))
		local player = Players:GetPlayerByUserId(userId)
		if not decision.ok or not player then
			HubSpectating.stop(spectators, userId)
			return { ok = false, code = decision.code or "WATCH_UNAVAILABLE" }
		end
		-- The body stays in the plaza; only the camera and the screen change (client).
		focusOn(player)
		player:SetAttribute(Spectating.ATTRIBUTE, true)
		publishAll()
		print(string.format("%s %d is watching the round", tag, userId))
		return { ok = true, data = { watching = true } }
	end,
}

-- The shared runtime's Hub host hooks (Match/MatchService.Host). They never yield.
local hooks: MatchService.Host = {
	onTransition = function(transition)
		task.spawn(tick) -- the lock takes everyone in at once, not a tick later
		if rotating and transition.to == "Closed" then
			task.spawn(HubCasualHost.prepareNext)
		end
	end,
	canStartNextRound = function()
		local facts = round()
		return prepared and facts ~= nil and HubCasualSession.canStartNextRound(session, facts)
	end,
	onNewRound = function(_matchId: string)
		task.spawn(function()
			local current = round()
			if current then
				apply(HubCasualSession.startRound(session, current))
			end
			publishAll()
		end)
	end,
}

local function disabledFlags(): { [string]: boolean }
	local server = PlatformSystem.server()
	local out: { [string]: boolean } = {}
	if server then
		for name, on in server.live.flags do
			if on == false then
				out[name] = true
			end
		end
	end
	return out
end

-- Whether a rotation pair can be offered now: the mode is playable, the map plays it (catalog and
-- flags) and this server can build the map.
local function ready(entry: CasualRotation.Entry): boolean
	local disabled = disabledFlags()
	return ModeCatalog.isPlayable(entry.modeId, disabled)
		and MapCatalog.isPlayable(entry.mapId, entry.modeId, disabled, false)
		and MapLoader.canBuild(entry.mapId)
end

local function minPlayers(modeId: string): number
	local def = ModeCatalog.get(modeId)
	return if def then def.minPlayers else 1
end

-- What the rotation plays after this round, for the Gate Ticket's "Next:" line (nil on a server
-- that does not rotate). A pure read; the rotation itself still decides in prepareNext.
upcoming = function(current: HubCasualSession.Round?): CasualRotation.Entry?
	if not rotating then
		return nil
	end
	local inRound: CasualRotation.Entry? = if current
		then { modeId = current.modeId, mapId = current.mapId }
		else nil
	return CasualRotation.preview(
		HubCasualHost.ROTATION,
		playing,
		inRound,
		#Players:GetPlayers(),
		minPlayers,
		ready
	)
end

-- Chooses and prepares the next round's pair during the results (a thread of its own: building a
-- map may take a moment). A failed build keeps the current map and plays Keep; no round, reward
-- or player is affected. The match service applies it when the next round starts.
function HubCasualHost.prepareNext()
	if preparing then
		return
	end
	preparing = true
	prepared = false
	local ok, err = pcall(function()
		local choice = CasualRotation.next(
			HubCasualHost.ROTATION,
			playing,
			#Players:GetPlayers(),
			minPlayers,
			ready
		)
		if not choice then
			return
		end
		local entry = choice.entry
		local map: Instance? = nil
		if not playing or entry.mapId ~= playing.mapId then
			local old = workspace:FindFirstChild("Map")
			if old then
				old.Name = "MapRetiring"
			end
			regionFlip = not regionFlip
			local offset = if regionFlip
				then HubCasualHost.ALT_REGION_OFFSET
				else HubCasualHost.REGION_OFFSET
			map = MapLoader.build(entry.mapId, { offset = offset })
			if not map then
				if old then
					old.Name = "Map"
				end
				warn(
					string.format(
						"%s %s could not be built: Keep stays on this map",
						tag,
						entry.mapId
					)
				)
				MatchService.prepareNext(CasualRotation.KEEP, nil)
				return
			end
			MatchRuntime.prepare(map)
		end
		MatchService.prepareNext(entry.modeId, map)
		playing = entry
		print(
			string.format(
				"%s next round: %s on %s (%s)",
				tag,
				entry.modeId,
				entry.mapId,
				choice.reason
			)
		)
	end)
	if not ok then
		warn(tag .. " preparing the next round failed: " .. tostring(err))
	end
	preparing = false
	prepared = true
end

-- A player's participation, for diagnostics (`/spk status`). Safe facts only.
function HubCasualHost.statusFor(userId: number): { [string]: any }?
	if not running then
		return nil
	end
	local current = round()
	local view = HubCasualSession.view(session, userId, current)
	return {
		watching = HubSpectating.isWatching(spectators, userId),
		state = view.state,
		modeId = view.modeId,
		mapId = view.mapId,
		phase = view.phase,
		queuedNext = view.queuedNext,
	}
end

-- A player's participation state (CurrentGame.State; "social" when not taking part).
function HubCasualHost.stateOf(userId: number): string
	return HubCasualSession.state(session, userId)
end

function HubCasualHost.isRunning(): boolean
	return running
end

-- Starts this server's same-server round host: the Hub's public Casual (no options) or THE YARD's
-- rounds (Beginner/YardService passes its arena and policy). Returns whether it runs.
function HubCasualHost.start(options: Options?): boolean
	if running then
		return true
	end
	local opts: Options = options or {}
	tag = "[" .. (opts.label or "HubCasual") .. "]"
	session = HubCasualSession.new({
		postmatchSeconds = HubCasualSession.POSTMATCH_SECONDS,
		policy = opts.policy,
	})
	-- The environment's match rules ride on the platform's live config (private dev offers
	-- crooked_suburb through PlaceConfig; production only live catalog maps), so wait for it.
	local waited = 0
	while not PlatformSystem.server() and waited < HubCasualHost.PLATFORM_WAIT do
		waited += task.wait(0.25)
	end
	if not PlatformSystem.server() then
		warn(tag .. " the platform did not start: no PLAY on this server")
		return false
	end
	local entry = HubCasualHost.ROTATION[1]
	-- The Hub rotates; THE YARD (its own arena) does not.
	rotating = opts.map == nil
	watchEnabled = rotating -- watching from the plaza is a Hub feature; THE YARD has its own flow
	spectators = HubSpectating.new()
	playing = entry
	local offset = opts.offset or HubCasualHost.REGION_OFFSET
	local map = opts.map or MapLoader.build(entry.mapId, { offset = offset })
	if not map then
		warn(tag .. " the gameplay map could not be built here: PLAY answers unavailable")
		return false
	end
	MatchRuntime.mount(map, "Casual", hooks)
	-- Bodies: social in the social space, actors only while in the round's gameplay region.
	MatchRuntime.bindBodies(function(userId: number)
		return HubCasualSession.bodyKind(HubCasualSession.state(session, userId))
	end)
	if not MatchService.roundFacts() then
		warn(tag .. " the match runtime refused this server's rounds; PLAY is unavailable")
		return false
	end
	running = true
	PlatformSystem.setCasualHost(port)
	Players.PlayerRemoving:Connect(function(player: Player)
		HubSpectating.stop(spectators, player.UserId)
		HubCasualSession.leave(session, player.UserId)
		published[player.UserId] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(HubCasualHost.TICK_SECONDS)
			local ok, err = pcall(tick)
			if not ok then
				warn(tag .. " tick failed: " .. tostring(err))
			end
		end
	end)
	local mapId = map:GetAttribute("MapId")
	print(
		string.format(
			"%s hosting %s on %s on this server (players join with PLAY)",
			tag,
			entry.modeId,
			if typeof(mapId) == "string" then mapId else entry.mapId
		)
	)
	return true
end

return HubCasualHost
