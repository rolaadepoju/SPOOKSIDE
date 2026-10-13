--!strict
-- Runs one match on a Match server (NEXT_IMPLEMENTATION_PLAN.md §2): drives the pure
-- MatchLifecycle on server time, keeps the roster, locks loadouts, resets the round when play goes
-- Live, freezes the Keep the Pumpkin result, settles every profile and hands it to the platform's
-- post-match step, and publishes the phase. Clients only read the published state; they never
-- send results or phases.
--
-- Platform seams (PLATFORM_AND_META_SERVICES.md §16). On a platform Match place
-- (PlatformSystem.role() == "Match") the match identity (id, type, mode, map, season) comes from
-- the server's own directory entry, players are rostered only once MatchAdmission admits them,
-- the Ranked roster decides start/abort/no-shows, and every phase change is written to
-- `server.match`. On unconfigured places (Studio, production-test) the platform is inert and the
-- service runs a local Casual match on its own.
--
--   gameplay tracker → KeepThePumpkinResult (+ Match/Attendance) → MatchSettlement (Eligibility,
--   ledger keys) → PostMatch.apply (challenges, Mastery sync, milestones, leaderboards) → save
--
-- Published state (ReplicatedStorage.MatchState attributes): MatchId, MatchType, Mode, Map, Phase,
-- PhaseEndsAt (server time; workspace:GetServerTimeNow on clients), Cue, Completion.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Server = ServerScriptService.Server
local Loadout = require(Shared.Catalog.Loadout)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ControlSettings = require(Shared.Input.ControlSettings)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local EventCatalog = require(Shared.LiveOps.EventCatalog)
local RewardModifiers = require(Shared.LiveOps.RewardModifiers)
local KeepThePumpkinRules = require(Shared.Gameplay.KeepThePumpkinRules)
local Simulation = require(Shared.Gameplay.Simulation)
local Attendance = require(Shared.Match.Attendance)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local LoadoutRequest = require(Shared.Match.LoadoutRequest)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchTypes = require(Shared.Match.MatchTypes)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local SpawnMarkers = require(Shared.Spawning.SpawnMarkers)
local SpawnResolver = require(Shared.Spawning.SpawnResolver)
local AnalyticsService = require(Server.Analytics.AnalyticsService)
local MatchAdmission = require(Server.Platform.MatchAdmission)
local PostMatch = require(Server.Platform.PostMatch)
local RateLimiter = require(Server.Platform.RateLimiter)
local ProfileService = require(Server.Profile.ProfileService)
local Remotes = require(Server.Remotes)
local PlatformSystem = require(Server.Systems.PlatformSystem)

local MatchService = {}

-- The only gameplay runtime built so far (Capture and Hoard are contracts only).
local RUNTIME_MODES: { [string]: boolean } = { keep_the_pumpkin = true }
local IDENTITY_WAIT_SECONDS = 30
local EXCUSE_POLL_SECONDS = 2
local MAX_SETTINGS_KEYS = 32

-- `canChoose`: a join-in-progress player may pick a loadout once before playing.
type Member = KeepThePumpkinResult.RosterEntry & { loadout: Loadout.Loadout, canChoose: boolean }

local state: MatchLifecycle.State? = nil
local matchId = ""
local matchType: MatchTypes.MatchType = "Casual"
local modeId = "keep_the_pumpkin"
local mapId = "unknown"
local seasonId: string? = nil
local platformMatch: MatchAdmission.State? = nil -- set on platform Match places
local roster: { [number]: Member } = {}
local published: Folder? = nil
local spawnPoints: { SpawnResolver.Point } = {}
local mapCenter = Vector3.zero
local limiter = RateLimiter.new()
local lastExcusePoll = -math.huge
local DEFAULT_LIVE = LiveConfig.default()

local function log(message: string)
	print("[Match] " .. message)
end

local function live(): LiveConfig.Config
	local server = PlatformSystem.server()
	return if server then server.live else DEFAULT_LIVE
end

local function disabled(): { [string]: boolean }
	return FeatureFlags.disabledSet(live().flags)
end

-- Wall-clock time for ledgers and the platform (the lifecycle runs on `time()`).
local function platformNow(): number
	local server = PlatformSystem.server()
	return if server then server.ctx.clock.now() else os.time()
end

local function ownershipOf(userId: number): Loadout.Ownership
	local profile = ProfileService.load(userId)
	return { attacks = profile.Inventory.Attacks, skins = profile.Inventory.Skins }
end

-- The loadout a player plays with: their saved one if still valid, else the safe default.
local function resolveLoadout(userId: number): Loadout.Loadout
	local profile = ProfileService.load(userId)
	local saved = profile.Loadout
	local last: Loadout.Loadout? = if saved.Monster
			and saved.Attack
			and saved.Skin
		then { monster = saved.Monster, attack = saved.Attack, skin = saved.Skin }
		else nil
	local resolved = Loadout.resolve(nil, last, ownershipOf(userId), disabled())
	assert(resolved, "no playable monster is enabled")
	return resolved
end

function MatchService.loadoutFor(userId: number): Loadout.Loadout
	local member = roster[userId]
	return if member then member.loadout else resolveLoadout(userId)
end

local function presentCount(): number
	local count = 0
	for _, member in roster do
		if member.leftAt == nil then
			count += 1
		end
	end
	return count
end

local function joinInProgressOpen(): boolean
	if matchType == "Ranked" then
		return false
	end
	local mode = ModeCatalog.get(modeId)
	return mode ~= nil
		and mode.allowsJoinInProgress
		and FeatureFlags.enabled(live().flags, "joinInProgress")
end

-- Writes the authoritative phase where the platform reads it (heartbeats, join checks). The
-- platform never sets it back; clients cannot reach it.
local function syncPlatform()
	local match = platformMatch
	local current = state
	if not match or not current then
		return
	end
	match.phase = current.phase
	if matchType == "Casual" then
		match.joinInProgress = joinInProgressOpen()
	elseif matchType == "Ranked" then
		match.joinInProgress = false
	end -- Custom: the host's option, set by the platform
	match.liveEndsAt = if current.phase == "Live" and current.phaseEndsAt ~= math.huge
		then platformNow() + (current.phaseEndsAt - time())
		else nil
end

local function publish(transitionCue: string?)
	local folder = published
	local current = state
	if not folder or not current then
		return
	end
	folder:SetAttribute("Phase", current.phase)
	folder:SetAttribute(
		"PhaseEndsAt",
		-- The lifecycle runs on time(); clients compare against workspace:GetServerTimeNow().
		if current.phaseEndsAt == math.huge
			then -1
			else workspace:GetServerTimeNow() + (current.phaseEndsAt - time())
	)
	if transitionCue then
		folder:SetAttribute("Cue", transitionCue)
	end
	folder:SetAttribute("Completion", current.completion or "")
	syncPlatform()
end

local function applyToBody(userId: number, loadout: Loadout.Loadout)
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	if character then
		character:SetAttribute("mon", loadout.monster)
		character:SetAttribute("atk", loadout.attack)
		character:SetAttribute("skn", loadout.skin)
	end
end

-- A player becomes part of this match (on platform places only after admission).
local function admit(userId: number)
	local now = time()
	local existing = roster[userId]
	local _, reconnect = Attendance.arrive(existing, now)
	if existing then
		-- Their slot, their loadout: a reconnect never reopens loadout choice.
		if reconnect then
			log(string.format("%d reconnected", userId))
			applyToBody(userId, existing.loadout)
		end
		return
	end
	ProfileService.load(userId)
	local loadout = resolveLoadout(userId)
	local current = state
	local phase = if current then current.phase else "Waiting"
	local locked = phase ~= "Waiting" and phase ~= "Loadout"
	local over = MatchTypes.phaseIndex(phase) > MatchTypes.phaseIndex("Live")
	roster[userId] = {
		userId = userId,
		actorId = userId,
		-- After the lock, joiners play right away with their resolved loadout (and are in the
		-- result); they may still change it once. After Live nobody new enters the result.
		monster = if locked and not over then loadout.monster else "",
		attack = if locked and not over then loadout.attack else "",
		joinedAt = now,
		priorSeconds = 0,
		loadout = loadout,
		canChoose = locked and not over,
	}
	if current then
		local cues = MatchLifecycle.joinCues(current)
		if #cues > 0 then
			log(string.format("%d joined during %s: %s", userId, phase, table.concat(cues, ", ")))
		end
	end
end

local function onLeave(player: Player)
	local userId = player.UserId
	RateLimiter.forget(limiter, userId)
	local member = roster[userId]
	local current = state
	if member and current and (current.phase == "Waiting" or current.phase == "Loadout") then
		roster[userId] = nil -- left before the lock: never part of this match's result
		return
	end
	if member and current and current.phase ~= "Closed" then
		Attendance.leave(member, time())
		if
			member.monster ~= ""
			and MatchTypes.phaseIndex(current.phase) <= MatchTypes.phaseIndex("Live")
		then
			AnalyticsService.emit("match_abandoned", {
				matchId = matchId,
				userId = userId,
				matchType = matchType,
				phase = current.phase,
			})
		end
	end
end

-- Locks every loadout and applies it to the gameplay body.
local function lockLoadouts()
	for userId, member in roster do
		member.loadout = resolveLoadout(userId)
		member.monster = member.loadout.monster
		member.attack = member.loadout.attack
		applyToBody(userId, member.loadout)
		AnalyticsService.emit("loadout_locked", {
			matchId = matchId,
			userId = userId,
			monster = member.monster,
			attack = member.attack,
		})
	end
end

-- Places every rostered player on their own start point (SpawnResolver.assign: unique, spread,
-- deterministic) while the loading cover is up.
local function placeAtStart()
	local participants = {}
	for userId, member in roster do
		if member.leftAt == nil then
			table.insert(participants, { id = userId, group = "ffa" })
		end
	end
	local assignments = SpawnResolver.assign(spawnPoints, participants, {
		mode = modeId,
		fallbackCenter = mapCenter,
	})
	for userId, assignment in assignments do
		local player = Players:GetPlayerByUserId(userId)
		local character = player and player.Character
		if character then
			local position = assignment.position + Vector3.new(0, 3, 0)
			local look = Vector3.new(mapCenter.X, position.Y, mapCenter.Z)
			character:PivotTo(
				if (look - position).Magnitude > 1e-3
					then CFrame.lookAt(position, look)
					else CFrame.new(position)
			)
		end
	end
end

-- Remote: a player asks for a loadout. Applied to the body right away during warm-up.
local function onRequestLoadout(player: Player, payload: unknown): (boolean, string?)
	if not RateLimiter.take(limiter, player.UserId, "loadout", time()) then
		return false, "rateLimited"
	end
	local current = state
	local member = roster[player.UserId]
	if not current or not member or member.leftAt ~= nil then
		return false, "notInMatch"
	end
	local joining = member.canChoose
	local loadout, rejection = LoadoutRequest.validate(
		payload,
		current.phase,
		joining,
		ownershipOf(player.UserId),
		disabled()
	)
	if not loadout then
		return false, rejection
	end
	-- Saved as the player's preference (refused silently for read-only profiles).
	ProfileService.port().update(player.UserId, function(profile)
		profile.Loadout.Monster = loadout.monster
		profile.Loadout.Attack = loadout.attack
		profile.Loadout.Skin = loadout.skin
		return nil
	end)
	member.loadout = loadout
	if joining then
		member.canChoose = false
		member.monster = loadout.monster
		member.attack = loadout.attack
	end
	applyToBody(player.UserId, loadout)
	return true, nil
end

-- Remote: comfort and accessibility settings. Sanitized; never affects gameplay.
local function onUpdateSettings(player: Player, payload: unknown): (boolean, string?)
	if not RateLimiter.take(limiter, player.UserId, "settings", time()) then
		return false, "rateLimited"
	end
	if typeof(payload) ~= "table" then
		return false, "malformed"
	end
	local count = 0
	for _ in payload :: { [any]: any } do
		count += 1
		if count > MAX_SETTINGS_KEYS then
			return false, "tooLarge"
		end
	end
	local clean = ControlSettings.sanitize(payload)
	local ok = ProfileService.port().update(player.UserId, function(profile)
		profile.Settings = clean :: any
		return nil
	end)
	return ok, if ok then nil else "profileNotReady"
end

-- One player's settlement and post-match step. Errors are contained per player.
local function settlePlayer(result, entry, rankedContext, pass, modifiers, now: number)
	local userId = entry.userId
	local profile = ProfileService.load(userId)
	local summary = MatchSettlement.settle(
		profile,
		result,
		userId,
		{ level = profile.Progression.Level, graduated = profile.Beginner.Graduated },
		rankedContext,
		now,
		{ pass = pass, modifiers = modifiers }
	)
	local server = PlatformSystem.server()
	if server then
		PostMatch.apply(server, result, userId, summary.grants, summary)
	end
	ProfileService.save(userId)
	if not Players:GetPlayerByUserId(userId) then
		ProfileService.release(userId) -- settled after leaving (see PLAYER_DATA §3.1 item 4)
	end
	local line = summary.ranked
	AnalyticsService.emit("player_match_result", {
		matchId = result.matchId,
		userId = userId,
		monster = entry.monster,
		attack = entry.attack,
		placement = entry.placement,
		score = entry.score,
		possession = entry.possession,
		participation = entry.participation,
		rpDelta = if line then line.total else nil,
	})
	if line and result.seasonId then
		AnalyticsService.emit("ranked_rp_change", {
			userId = userId,
			seasonId = result.seasonId,
			rpDelta = line.total,
			rank = line.newRank,
		})
		if line.oldRank ~= line.newRank then
			AnalyticsService.emit("rank_changed", {
				userId = userId,
				seasonId = result.seasonId,
				oldRank = line.oldRank,
				newRank = line.newRank,
			})
		end
	end
	log(
		string.format(
			"settled %d: place %d score %.1f %s %s xp=%d coins=%d stats=%s",
			userId,
			entry.placement,
			entry.score,
			entry.participation,
			if entry.finished then "finished" else "abandoned",
			profile.Progression.LifetimeXP,
			profile.Wallet.Coins,
			table.concat(summary.statsWritten, "+")
		)
	)
end

local function settle(now: number)
	local current = state :: MatchLifecycle.State
	local wallNow = platformNow()
	local ranked = platformMatch and platformMatch.roster
	local endedAt = current.endedAt or now
	local entries: { KeepThePumpkinResult.RosterEntry } = {}
	local present: { [number]: boolean } = {}
	for userId, member in roster do
		present[userId] = true
		if member.monster ~= "" then
			local status = Attendance.status(userId, member, ranked, wallNow)
			if status and status ~= "excused" then
				member.status = status
				table.insert(entries, member)
			end
		end
	end
	-- Ranked no-shows get the abandon result even though they never reached this server.
	for _, userId in Attendance.missingRanked(ranked, present, wallNow) do
		local loadout = resolveLoadout(userId)
		table.insert(entries, {
			userId = userId,
			actorId = userId,
			monster = loadout.monster,
			attack = loadout.attack,
			joinedAt = endedAt,
			leftAt = endedAt,
			priorSeconds = 0,
			status = "noShow",
		})
	end
	local result = KeepThePumpkinResult.build({
		matchId = matchId,
		matchType = matchType,
		beginner = PlatformSystem.role() == "Beginner",
		map = mapId,
		seasonId = seasonId,
		startedAt = current.startedAt or now,
		endedAt = endedAt,
		completion = current.completion or "timer",
		roster = entries,
		tracker = KeepThePumpkinRules.state.tracker,
	})
	AnalyticsService.emit("match_completed", {
		matchId = result.matchId,
		matchType = result.matchType,
		mode = result.mode,
		map = result.map,
		players = #result.entries,
		seconds = result.endedAt - result.startedAt,
		completion = result.completion,
	})
	local rankedContext: MatchSettlement.RankedContext? = nil
	if result.matchType == "Ranked" then
		local mmrByUser = {}
		for _, entry in result.entries do
			mmrByUser[entry.userId] = ProfileService.load(entry.userId).Ranked.MMR
		end
		rankedContext = { mmrByUser = mmrByUser }
	end
	local server = PlatformSystem.server()
	local pass = if server and FeatureFlags.enabled(live().flags, "battlePass")
		then server.env.currentPass
		else nil
	-- Live economy scales and event bonuses for this match (never RP, never Customs).
	local modifiers =
		RewardModifiers.forMatch(live(), EventCatalog.EVENTS, result.matchType, wallNow)
	for _, entry in result.entries do
		local ok, err = pcall(settlePlayer, result, entry, rankedContext, pass, modifiers, wallNow)
		if not ok then
			warn(string.format("[Match] settlement for %d failed: %s", entry.userId, tostring(err)))
		end
	end
end

-- Ranked on a platform Match server: the roster (expected players, excused teleports, load
-- timeout) decides when the match may leave Waiting, or that it must abort (nobody charged).
local function rankedFacts(facts: MatchLifecycle.Facts): ("start" | "wait" | "abort")?
	local match = platformMatch
	local rankedRoster = match and match.roster
	if not match or not rankedRoster or rankedRoster.started then
		return nil
	end
	local server = PlatformSystem.server()
	local now = platformNow()
	if server and now - lastExcusePoll >= EXCUSE_POLL_SECONDS then
		lastExcusePoll = now
		for _, userId in MatchAdmission.excuseFailedTeleports(server.ctx, match) do
			log(string.format("%d excused: teleport failed before arriving", userId))
		end
	end
	local decision = RankedRoster.startDecision(rankedRoster, now)
	facts.players = RankedRoster.arrivedCount(rankedRoster)
	facts.minPlayers = rankedRoster.config.minPlayersToStart
	facts.allLoaded = decision == "start"
	return decision
end

local function onTransition(transition: MatchLifecycle.Transition, now: number)
	log(string.format("%s -> %s", transition.from, transition.to))
	local rankedRoster = platformMatch and platformMatch.roster
	if transition.from == "Waiting" and rankedRoster and not rankedRoster.started then
		if transition.to ~= "Closed" then
			for _, userId in RankedRoster.lock(rankedRoster, platformNow()) do
				log(
					string.format(
						"%d still loading at lock: slot held for the reconnect window",
						userId
					)
				)
			end
		end
	end
	if transition.to == "Locked" then
		lockLoadouts()
	elseif transition.to == "Loading" then
		placeAtStart()
	elseif transition.to == "Live" then
		-- Warm-up scores never count: the round starts clean, and scoring opens.
		KeepThePumpkinRules.reset()
		KeepThePumpkinRules.setActive(true)
		for _, member in roster do
			Attendance.goLive(member, now)
		end
		AnalyticsService.emit("match_started", {
			matchId = matchId,
			matchType = matchType,
			mode = modeId,
			map = mapId,
			players = presentCount(),
		})
	end
	if transition.to == "Ending" or transition.to == "Closed" then
		KeepThePumpkinRules.setActive(false)
	end
	if transition.settle then
		settle(now)
	end
	publish(transition.cue)
end

local function step()
	local current = state
	if not current then
		return
	end
	local mode = ModeCatalog.get(modeId) :: ModeCatalog.ModeDef
	local map = workspace:FindFirstChild("Map")
	local minPlayers = map and map:GetAttribute("DevMinPlayers")
	local now = time()
	local facts: MatchLifecycle.Facts = {
		players = presentCount(),
		minPlayers = if typeof(minPlayers) == "number" and not platformMatch
			then minPlayers
			else mode.minPlayers,
		allLoaded = true,
		scoreTargetReached = KeepThePumpkinRules.state.winner ~= 0,
	}
	local transitions
	if current.phase == "Waiting" and rankedFacts(facts) == "abort" then
		log("Ranked load timeout with too few players: aborted, nobody is charged")
		transitions = MatchLifecycle.abort(current, now)
	else
		transitions = MatchLifecycle.advance(current, now, facts)
	end
	for _, transition in transitions do
		onTransition(transition, now)
	end
end

-- On a platform Match place: this server's directory entry (waits for the platform to identify
-- the server). Nil when the place is unconfigured, or the server is not a registered match.
local function platformIdentity(): (boolean, MatchAdmission.State?)
	if PlatformSystem.role() ~= "Match" then
		return false, nil
	end
	local waited = 0
	while waited < IDENTITY_WAIT_SECONDS do
		local server = PlatformSystem.server()
		if server and server.match then
			return true, server.match
		end
		waited += task.wait(0.5)
	end
	return true, nil
end

-- Map and mode checks against the catalogs. Returns a reason when this server must not run.
local function refusal(managed: boolean): string?
	local def = MapCatalog.get(mapId)
	if not def then
		return "map " .. mapId .. " is not registered in MapCatalog"
	end
	if not MapCatalog.supports(def, modeId) then
		return "map " .. mapId .. " does not support " .. modeId
	end
	if not RUNTIME_MODES[modeId] or not ModeCatalog.get(modeId) then
		return "mode " .. modeId .. " has no gameplay runtime yet"
	end
	if managed then
		local allowDev = matchType == "Custom" and live().settings.custom.allowDevMaps
		if not MapCatalog.isPlayable(mapId, modeId, disabled(), allowDev) then
			return "map " .. mapId .. " is not playable for " .. modeId .. " here"
		end
	end
	return nil
end

function MatchService.start(map: Instance, kind: MatchTypes.MatchType?)
	assert(state == nil, "MatchService.start called twice")
	local id = map:GetAttribute("MapId")
	mapId = if typeof(id) == "string" then id else map.Name

	local managed, identity = platformIdentity()
	if managed and not identity then
		warn("[Match] platform Match place without a registered match: no match runs here")
		return
	end
	if identity then
		local entry = identity.entry
		platformMatch = identity
		matchId = entry.matchId
		matchType = entry.matchType
		modeId = entry.modeId
		seasonId = entry.seasonId
		if entry.mapId ~= mapId then
			warn(
				string.format("[Match] reserved map %s, but this place has %s", entry.mapId, mapId)
			)
			return
		end
	else
		matchId = HttpService:GenerateGUID(false)
		matchType = kind or "Casual"
	end
	local reason = refusal(managed)
	if reason then
		warn("[Match] not started: " .. reason)
		return
	end

	local durations: MatchLifecycle.Durations = {}
	local liveSeconds = map:GetAttribute("DevLiveSeconds")
	if typeof(liveSeconds) == "number" and not managed then
		durations.Live = liveSeconds
	end
	if matchType == "Ranked" and platformMatch and platformMatch.roster then
		-- The roster's load timeout decides; the lifecycle's own timer is only a backstop.
		durations.RankedLoadTimeout = platformMatch.roster.config.loadTimeoutSeconds
			+ EXCUSE_POLL_SECONDS * 2
	end
	spawnPoints = SpawnMarkers.collect(map)
	mapCenter = if map:IsA("Model") then map:GetPivot().Position else Vector3.zero
	state = MatchLifecycle.new(matchType, time(), durations)
	KeepThePumpkinRules.setActive(false) -- opens when the match goes Live

	local folder = Instance.new("Folder")
	folder.Name = "MatchState"
	folder:SetAttribute("MatchId", matchId)
	folder:SetAttribute("MatchType", matchType)
	folder:SetAttribute("Mode", modeId)
	folder:SetAttribute("Map", mapId)
	folder.Parent = ReplicatedStorage
	published = folder
	publish(nil)

	Remotes.handle("RequestLoadout", onRequestLoadout)
	Remotes.handle("UpdateSettings", onUpdateSettings)
	Players.PlayerRemoving:Connect(onLeave)
	if platformMatch then
		-- Only admitted players (MatchAdmission: expected Ranked players, original reconnect
		-- owners, capacity and phase checks) become part of the match; spectators never do.
		PlatformSystem.onAdmitted(function(userId, admission)
			if not admission.spectator then
				admit(userId)
			end
		end)
		local match = platformMatch :: MatchAdmission.State
		for userId in match.present do
			if not match.spectating[userId] then
				admit(userId)
			end
		end
	else
		Players.PlayerAdded:Connect(function(player: Player)
			admit(player.UserId)
		end)
		for _, player in Players:GetPlayers() do
			admit(player.UserId)
		end
	end
	local accumulator = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		accumulator += deltaTime
		if accumulator >= 0.25 then
			accumulator = 0
			step()
		end
	end)
	log(
		string.format(
			"match %s (%s, %s) on %s, %d actors%s",
			matchId,
			matchType,
			modeId,
			mapId,
			#Simulation.getActors(),
			if managed then ", platform-managed" else ", local (platform inert)"
		)
	)
end

return MatchService
