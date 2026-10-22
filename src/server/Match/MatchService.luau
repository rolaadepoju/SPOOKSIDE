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
--   gameplay tracker → KeepThePumpkinResult (+ Match/ResultRoster) → Match/PlayerSettlement per
--   player: this server owns the profile → MatchSettlement (Eligibility, ledger keys) → PostMatch
--   (challenges, playtime, Mastery sync, milestones, leaderboards) → durable commit; another
--   server owns it (a Ranked abandoner already in the Hub) → SettlementRelay to its inbox.
--
-- The result is frozen at Ending, before any yield, so nothing that happens later changes it.
-- Settlement then runs on its own thread while the results presentation plays; the Rewards phase
-- holds (at most SETTLEMENT_HOLD_SECONDS) until it finished, so the post-match choice window
-- (Platform/StagingPublisher, after Closed) only ever opens on settled, saved results.
--
-- Published state (ReplicatedStorage.MatchState attributes): MatchId, MatchType, Mode, Map, Phase,
-- PhaseEndsAt (server time; workspace:GetServerTimeNow on clients), Cue, Completion, Ready and
-- Present (loadout phase), Carrier; children: Scores (JSON, live possession scores)
-- and Results (JSON: Top 3 and scoreboard from the frozen result). Each player's own reward
-- breakdown is Player.SpkData.Rewards (JSON, after their settlement). All read-only.
--
-- Ready (F-06): when every present player pressed Ready, the loadout timer shrinks to a short
-- grace (Platform/Staging.loadoutDeadline); it never extends, so an idle player cannot hold it.
-- Consecutive rounds (C-20): a server that runs its own match (Beginner, local test places)
-- starts the next round NEXT_ROUND_SECONDS after Closed; a platform Match server never does (it
-- returns everyone to the Hub, Platform/StagingPublisher).
--
-- Hosts (docs/architecture/HUB_HOSTED_CASUAL.md). This is the one shared match runtime for every
-- kind of server; what differs is who takes part and what happens between rounds:
--   dedicated  a platform Match place (Ranked, Custom): admitted players only, one match.
--   local      unconfigured test places: everyone on the server, rounds repeat.
--   hub        a same-server social space (a `Host` passed to start): the Hub's public Casual and
--              THE YARD (the Beginner place, docs/architecture/THE_YARD.md): only players the host
--              enrolls (they pressed PLAY), the environment's minimum (private dev: 1), the host
--              moves bodies in and out of the gameplay region and says when the next round starts.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Server = ServerScriptService.Server
local Loadout = require(Shared.Catalog.Loadout)
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ControlSettings = require(Shared.Input.ControlSettings)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local MembershipBonus = require(Shared.Entitlements.MembershipBonus)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local LiveConfig = require(Shared.Flags.LiveConfig)
local EventCatalog = require(Shared.LiveOps.EventCatalog)
local RewardModifiers = require(Shared.LiveOps.RewardModifiers)
local KeepThePumpkinRules = require(Shared.Gameplay.KeepThePumpkinRules)
local CaptureRules = require(Shared.Gameplay.CaptureRules)
local CaptureThePumpkin = require(Shared.Modes.CaptureThePumpkin)
local Context = require(Shared.Gameplay.Context)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local CaptureResult = require(Shared.Match.CaptureResult)
local CaptureObjective = require(Shared.Modes.CaptureObjective)
local Objective = require(Shared.Gameplay.Objective)
local MapWorld = require(Shared.Gameplay.MapWorld)
local Simulation = require(Shared.Gameplay.Simulation)
local Attendance = require(Shared.Match.Attendance)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local LoadoutRequest = require(Shared.Match.LoadoutRequest)
local MatchCycle = require(Shared.Match.MatchCycle)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchTypes = require(Shared.Match.MatchTypes)
local ResultRoster = require(Shared.Match.ResultRoster)
local RoundParticipants = require(Shared.Match.RoundParticipants)
local SettlementGuard = require(Shared.Match.SettlementGuard)
local Spectating = require(Shared.Match.Spectating)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local SeasonCatalog = require(Shared.Seasons.SeasonCatalog)
local MatchMapRules = require(Shared.Matchmaking.MatchMapRules)
local CasualMatchRegistry = require(Shared.Matchmaking.CasualMatchRegistry)
local Staging = require(Shared.Platform.Staging)
local ResultsViews = require(Shared.UX.ResultsViews)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local SpawnMarkers = require(Shared.Spawning.SpawnMarkers)
local SpawnResolver = require(Shared.Spawning.SpawnResolver)
local AnalyticsService = require(Server.Analytics.AnalyticsService)
local PlayerSettlement = require(Server.Match.PlayerSettlement)
local CaptureStage = require(Server.Match.CaptureStage)
local PumpkinSpawner = require(Server.Objective.PumpkinSpawner)
local PlayerData = require(Server.PlayerData)
local MatchAdmission = require(Server.Platform.MatchAdmission)
local MembershipService = require(Server.Platform.MembershipService)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PostMatch = require(Server.Platform.PostMatch)
local RoundGate = require(Server.Platform.RoundGate)
local RateLimiter = require(Server.Platform.RateLimiter)
local ProfileService = require(Server.Profile.ProfileService)
local Remotes = require(Server.Remotes)
local PlatformSystem = require(Server.Systems.PlatformSystem)

local MatchService = {}

local IDENTITY_WAIT_SECONDS = 30
local EXCUSE_POLL_SECONDS = 2
local MAX_SETTINGS_KEYS = 32
-- Longest the Rewards phase waits past its deadline for settlement to finish (TUNABLE). Routing
-- never waits on presentation, and never forever on settlement either.
local SETTLEMENT_HOLD_SECONDS = 30
local RELAY_RETRY_TICK_SECONDS = 5
local SHUTDOWN_SETTLEMENT_WAIT_SECONDS = 15
local READY_GRACE_SECONDS = 3 -- TUNABLE: loadout time left once everyone is ready
local SCORE_PUBLISH_SECONDS = 0.5
MatchService.NEXT_ROUND_SECONDS = MatchCycle.NEXT_ROUND_SECONDS

-- `canChoose`: a join-in-progress player may pick a loadout once before playing.
-- Monster Select (docs/ui/runtime-validation/RUNTIME_UI_V1.md §2): `selection` is the pending pick
-- (a click, A or tap; never a hover or focus), held for this round only and never saved;
-- `committed` is what READY confirmed (saved as the player's preferred monster too). The lock
-- plays the commitment, else the pending pick, else the saved preference, each validated again.
type Member = KeepThePumpkinResult.RosterEntry & {
	loadout: Loadout.Loadout,
	canChoose: boolean,
	ready: boolean?,
	selection: Loadout.Loadout?,
	committed: Loadout.Loadout?,
}

-- A Hub's public Casual host (Casual/HubCasualHost). Called on the match thread; must not yield.
export type Host = {
	onTransition: (transition: MatchLifecycle.Transition) -> (),
	canStartNextRound: () -> boolean,
	onNewRound: (matchId: string) -> (),
}

local host: Host? = nil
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
local roundDurations: MatchLifecycle.Durations = {} -- this server's phase overrides, every round
local lastScorePublish = -math.huge
local mapInstance: Instance? = nil
-- The mode the next round plays (a Hub's rotation sets it between rounds; MatchService.setMode).
local nextModeId: string? = nil
-- The map the next round plays, built and prepared by the host (MatchService.prepareNext).
local nextMap: Instance? = nil
-- Starts a fresh round (defined with the round functions below; step() calls it for a Custom).
local beginRound: (cue: string?) -> ()

-- Capture the Pumpkin is this round's mode (and its stage is mounted on this map).
local function isCapture(): boolean
	return modeId == CaptureStage.MODE_ID and CaptureStage.isMounted()
end

-- The simulation's spawn rule (MapWorld.SpawnRule): in Capture, a body that spawns after the teams
-- were drawn (a join in progress, a Hub entry, a respawn, an out-of-bounds reset) starts in its
-- own team's spawn group; everyone else uses the map's shared points.
function MatchService.spawnRule(userId: number): (string?, string?)
	if not isCapture() then
		return nil, nil
	end
	local team = CaptureStage.teamOf(userId)
	return if team > 0 then CaptureStage.SPAWN_GROUPS[team] else nil, modeId
end

-- Swaps the gameplay map between rounds (a Hub's rotation): spawns, centre, the simulation's world
-- and the objectives move to the new map, and the old map is destroyed (one detailed map in memory
-- once the swap is done). Runs only between rounds, before the next round's mode is staged.
local function switchMap(map: Instance)
	local old = mapInstance
	if old == map then
		return
	end
	mapInstance = map
	local id = map:GetAttribute("MapId")
	mapId = if typeof(id) == "string" then id else map.Name
	spawnPoints = SpawnMarkers.collect(map)
	mapCenter = if map:IsA("Model") then map:GetPivot().Position else Vector3.zero
	Simulation.setWorld(MapWorld.fromMap(map, modeId, nil, MatchService.spawnRule))
	-- Objectives leave with the old map: the next stageMode puts the right ones on the new map.
	CaptureStage.reset()
	for _, part in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		part:Destroy()
	end
	PumpkinSpawner.spawn(map)
	if old and old.Parent then
		old:Destroy()
	end
	local folder = published
	if folder then
		folder:SetAttribute("Map", mapId)
	end
	print("[Match] switched map to " .. mapId)
end

-- Mounts the mode's objectives on the map: the two team pumpkins for Capture, else the shared
-- pumpkin. A map that cannot host Capture falls back to Keep the Pumpkin (logged).
local function stageMode(wanted: string)
	local map = mapInstance
	if not map then
		return
	end
	if wanted == CaptureStage.MODE_ID then
		if CaptureStage.isMounted() or CaptureStage.mount(map) then
			modeId = wanted
			Context.mode = CaptureRules.gameplayMode(KeepThePumpkin)
			return
		end
		warn("[Match] this map has no Capture homes: the round plays Keep the Pumpkin")
	end
	if CaptureStage.isMounted() then
		CaptureStage.unmount(map)
	end
	modeId = "keep_the_pumpkin"
	Context.mode = KeepThePumpkin
end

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

-- Settlement progress: started at Ending, done once every entry was settled or relayed.
local settlement = { started = false, done = false }
local relayRetrying = false
local lastRoutes: { [number]: string } = {} -- userId → "route:detail" (diagnostics)

local settler = PlayerSettlement.new({
	now = platformNow,
	isPresent = function(userId: number)
		return Players:GetPlayerByUserId(userId) ~= nil
	end,
	after = function(result, userId, grants, summary)
		local deps = PlatformSystem.postMatchDeps()
		if deps then
			PostMatch.run(deps, result, userId, grants, summary)
		else
			warn(string.format("[Match] post-match step for %d skipped: platform starting", userId))
		end
	end,
	log = function(message: string)
		warn("[Match] " .. message)
	end,
})

-- Owned monsters (Meta/MonsterRoster), attacks and skins: only owned monsters can be played.
local function ownershipOf(userId: number): Loadout.Ownership
	return AttackUnlocks.ownership(ProfileService.load(userId))
end

-- The loadout a player plays with: `requested` if given and still valid, else their saved one if
-- still valid, else the safe default.
local function resolveLoadout(userId: number, requested: Loadout.Loadout?): Loadout.Loadout
	local profile = ProfileService.load(userId)
	local saved = profile.Loadout
	local last: Loadout.Loadout? = if saved.Monster
			and saved.Attack
			and saved.Skin
		then { monster = saved.Monster, attack = saved.Attack, skin = saved.Skin }
		else nil
	local resolved = Loadout.resolve(requested, last, ownershipOf(userId), disabled())
	assert(resolved, "no playable monster is enabled")
	return resolved
end

function MatchService.loadoutFor(userId: number): Loadout.Loadout
	local member = roster[userId]
	return if member then member.loadout else resolveLoadout(userId)
end

-- The `skn` a player's body publishes for `loadout`: their equipped, OWNED cosmetic skin for that
-- monster (Meta/CosmeticLook.skinFor re-verifies ownership and scope against the profile), else
-- the loadout's own default skin. Presentation only: the loadout (and every number) is untouched,
-- and the client falls back to the default skin when the cosmetic's template is not authored yet.
function MatchService.lookFor(userId: number, loadout: Loadout.Loadout): string
	return CosmeticLook.skinAttribute(ProfileService.load(userId), loadout.monster, loadout.skin)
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
	if not match or not current or match.closing then
		return -- shutting down: the platform closed the entry and keeps it closed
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
	local ready, present = 0, 0
	for _, member in roster do
		if member.leftAt == nil then
			present += 1
			if member.ready then
				ready += 1
			end
		end
	end
	folder:SetAttribute("Ready", ready)
	folder:SetAttribute("Present", present)
	syncPlatform()
end

-- A JSON child of MatchState (StringValue: no attribute size limit to worry about).
local function publishJson(name: string, value: any)
	local folder = published
	if not folder then
		return
	end
	local holder = folder:FindFirstChild(name)
	if not holder then
		local created = Instance.new("StringValue")
		created.Name = name
		created.Parent = folder
		holder = created
	end
	(holder :: StringValue).Value = if value == nil then "" else HttpService:JSONEncode(value)
end

-- Live possession scores for the HUD (read-only; scoring happens in KeepThePumpkinRules).
local function publishScores(now: number)
	local folder = published
	if not folder or now - lastScorePublish < SCORE_PUBLISH_SECONDS then
		return
	end
	lastScorePublish = now
	if isCapture() then
		publishJson("Capture", CaptureStage.hudState())
		local events = CaptureRules.drainEvents()
		if #events > 0 then
			publishJson("CaptureEvents", events)
		end
		return
	end
	local rows = {}
	for actorId, score in KeepThePumpkinRules.state.scores do
		table.insert(rows, { u = actorId, s = math.floor(score * 10 + 0.5) / 10 })
	end
	table.sort(rows, function(a, b)
		return a.s > b.s
	end)
	publishJson("Scores", rows)
	folder:SetAttribute("Carrier", KeepThePumpkinRules.state.tracker.holder)
end

-- Intro safety: the pumpkin can only be grabbed while the match is Live. Outside Live it is
-- locked (the objective's replicated "locked" attribute, read by GrabArbiter on the server and by
-- client prediction), and `sendHome` puts it back home with nobody carrying it (match start and
-- each new round; at the end the last carrier keeps it through the results, scoring closed).
local function lockObjective(locked: boolean, sendHome: boolean)
	if sendHome then
		for _, obj in table.clone(Objective.all()) do
			Objective.reset(time(), obj)
		end
	end
	for _, part in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		part:SetAttribute("locked", locked)
	end
end

local function applyToBody(userId: number, loadout: Loadout.Loadout)
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	if character then
		character:SetAttribute("mon", loadout.monster)
		character:SetAttribute("atk", loadout.attack)
		character:SetAttribute("skn", MatchService.lookFor(userId, loadout))
		-- The verified Mastery ability-VFX item (or nil: the standard effect), presentation only.
		character:SetAttribute(
			"mvx",
			CosmeticLook.vfxFor(ProfileService.load(userId), loadout.monster)
		)
	end
	if isCapture() then
		CaptureStage.applyTo(userId)
	end
end

-- A spectator (Match/Spectating) is never in the roster. The server tells their client with a
-- replicated Player attribute and takes the body out of the world: unseen, no collision, nothing
-- to touch or query, so it cannot block, bump or be hit by the players.
local function quietPart(item: Instance)
	if item:IsA("BasePart") then
		item.Transparency = 1
		item.CanCollide = false
		item.CanTouch = false
		item.CanQuery = false
		-- With nothing colliding the body would fall through the map and respawn forever: the root
		-- stays where it spawned (the camera follows the watched player, not this body).
		if item.Name == "HumanoidRootPart" then
			item.Anchored = true
		end
	elseif item:IsA("Decal") then
		item.Transparency = 1
	elseif item:IsA("BillboardGui") then
		item.Enabled = false
	end
end

local function markSpectator(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return
	end
	player:SetAttribute(Spectating.ATTRIBUTE, true)
	local function quiet(body: Model)
		for _, item in body:GetDescendants() do
			quietPart(item)
		end
		body.DescendantAdded:Connect(quietPart)
	end
	player.CharacterAdded:Connect(quiet)
	if player.Character then
		quiet(player.Character)
	end
end

-- A player becomes part of this match (on platform places only after admission).
local function admit(userId: number): boolean
	local now = time()
	local existing = roster[userId]
	if existing and isCapture() and existing.team then
		local team = CaptureStage.join(userId)
		if team == nil then
			return false
		end
		existing.team = team
	end
	local _, reconnect = Attendance.arrive(existing, now)
	if existing then
		-- Their slot, their loadout: a reconnect never reopens loadout choice.
		if reconnect then
			log(string.format("%d reconnected", userId))
			applyToBody(userId, existing.loadout)
		end
		return true
	end
	ProfileService.load(userId)
	local profileState = ProfileService.status(userId)
	if profileState ~= "active" and profileState ~= "readOnly" then
		-- No usable profile (a storage failure: ProfileSystem sends them away) or they left while
		-- it loaded. A storage failure is never participation, so it can never become an abandon.
		log(string.format("%d not rostered: profile %s", userId, tostring(profileState)))
		return false
	end
	local loadout = resolveLoadout(userId)
	now = time()
	-- Profile loading may yield. Recheck the round's occupied seats afterwards, immediately
	-- before inserting anything. Historical leavers remain eligible for their original result.
	local mode = ModeCatalog.get(modeId)
	if not RoundParticipants.canAdmit(roster, userId, if mode then mode.maxPlayers else 16) then
		return false
	end
	if roster[userId] then
		return true
	end
	local current = state
	local phase = if current then current.phase else "Waiting"
	local locked = phase ~= "Waiting" and phase ~= "Loadout"
	local over = MatchTypes.phaseIndex(phase) > MatchTypes.phaseIndex("Live")
	local team: number? = nil
	if isCapture() and locked and not over then
		team = CaptureStage.join(userId)
		if team == nil then
			return false -- no active Capture participant can enter without a team
		end
	end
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
		team = team,
	}
	if current then
		local cues = MatchLifecycle.joinCues(current)
		if #cues > 0 then
			log(string.format("%d joined during %s: %s", userId, phase, table.concat(cues, ", ")))
		end
	end
	return true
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
		if isCapture() then
			CaptureRules.removePlayer(userId, time())
		end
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

-- Capture: assigns the round's teams (Hub parties together when they fit) and records each
-- member's team for the result.
local function assignTeams()
	local groups = {}
	local ids = {}
	for userId, member in roster do
		if member.leftAt == nil then
			table.insert(ids, userId)
		end
	end
	table.sort(ids)
	-- Parties stay together when they fit (Modes/TeamAssignment): members of one Hub party who are
	-- all in this round form one group. Everyone joined by pressing PLAY themselves.
	local server = PlatformSystem.server()
	local placed: { [number]: boolean } = {}
	for _, userId in ids do
		if placed[userId] then
			continue
		end
		local party = if server then PartyRegistry.partyOf(server.parties, userId) else nil
		local partyMembers: { number } = if party then party.members else { userId }
		local members = {}
		for _, member in ipairs(partyMembers) do
			if roster[member] and roster[member].leftAt == nil and not placed[member] then
				table.insert(members, member)
				placed[member] = true
			end
		end
		if not placed[userId] then
			table.insert(members, userId)
			placed[userId] = true
		end
		table.sort(members)
		table.insert(groups, { members = members })
	end
	local byUser = CaptureStage.assign(groups)
	for userId, member in roster do
		member.team = byUser[userId]
	end
end

-- Locks every loadout and applies it to the gameplay body.
local function lockLoadouts()
	if isCapture() then
		assignTeams()
	end
	for userId, member in roster do
		-- What READY committed, else the pending pick (the timer ran out before READY), else the
		-- saved preference; each validated again against what the player owns now. Both live on
		-- the member, so a read-only profile that cannot save still plays its pick (review P2-2).
		member.loadout = resolveLoadout(userId, member.committed or member.selection)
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
			local team = if isCapture() then CaptureStage.teamOf(userId) else 0
			table.insert(participants, {
				id = userId,
				group = if team > 0 then CaptureStage.SPAWN_GROUPS[team] else "ffa",
			})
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

-- The player's preferred (Locker-equipped) monster becomes `loadout` (refused silently for a
-- read-only profile: its pick still plays this round from the member).
local function savePreference(userId: number, loadout: Loadout.Loadout)
	ProfileService.port().update(userId, function(profile)
		profile.Loadout.Monster = loadout.monster
		profile.Loadout.Attack = loadout.attack
		profile.Loadout.Skin = loadout.skin
		return nil
	end)
end

-- Remote: Monster Select's pick (UX/MonsterSelectView: a click, A or tap; hover and focus never
-- reach the server). Before the lock it is only the pending selection: validated (an unowned
-- monster is refused), held for this round, never saved and never put on the body; READY commits
-- it. For a join-in-progress player it is their JUMP IN: committed and played at once.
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
	if not joining then
		member.selection = loadout
		return true, nil
	end
	savePreference(player.UserId, loadout)
	member.committed = loadout
	member.loadout = loadout
	member.canChoose = false
	member.monster = loadout.monster
	member.attack = loadout.attack
	applyToBody(player.UserId, loadout)
	return true, nil
end

-- Remote: READY (F-06). Only during the loadout phase; it can only ever shorten the timer
-- (Staging.loadoutDeadline), never extend it. READY is the confirmation: it commits the monster
-- the player selected (the payload, validated: an unowned monster is refused and nothing changes;
-- without one, the pending selection or the saved preference) for THIS round, makes it their
-- preferred monster (saved; the Locker shows it) and shows it on their body now.
local function onReady(player: Player, payload: unknown): (boolean, string?)
	if not RateLimiter.take(limiter, player.UserId, "loadout", time()) then
		return false, "rateLimited"
	end
	local current = state
	local member = roster[player.UserId]
	if not current or not member or member.leftAt ~= nil then
		return false, "notInMatch"
	end
	if current.phase ~= "Loadout" then
		return false, "locked"
	end
	local chosen: Loadout.Loadout? = member.selection
	if payload ~= nil then
		local loadout, rejection = LoadoutRequest.validate(
			payload,
			current.phase,
			false,
			ownershipOf(player.UserId),
			disabled()
		)
		if not loadout then
			return false, rejection
		end
		chosen = loadout
	end
	local committed = resolveLoadout(player.UserId, chosen)
	member.selection = committed
	member.committed = committed
	member.loadout = committed
	savePreference(player.UserId, committed)
	applyToBody(player.UserId, committed)
	member.ready = true
	publish(nil)
	return true, nil
end

-- Whether `userId` is in this server's round while it is being played (Locked → Live). Their
-- loadout is locked then, and roster unlock choices wait until the round is over.
function MatchService.inPlay(userId: number): boolean
	local current = state
	local member = roster[userId]
	return current ~= nil
		and member ~= nil
		and member.leftAt == nil
		and RoundGate.inPlay(current.phase)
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
	local saved: { [string]: any }? = nil
	local ok = ProfileService.port().update(player.UserId, function(profile)
		-- Known keys clamped; stored keys this server does not know are kept.
		saved = ControlSettings.merge(profile.Settings, payload)
		profile.Settings = saved :: any
		return nil
	end)
	if ok and saved then
		task.spawn(PlayerData.set, player, "Settings", saved) -- the snapshot every screen reads
	end
	return ok, if ok then nil else "profileNotReady"
end

-- A no-show's recorded monster and attack, without yielding while the result is frozen: their
-- saved loadout when this server already holds their profile, otherwise the safe default.
local function noShowLoadout(userId: number): Loadout.Loadout
	if ProfileService.isLoaded(userId) then
		return resolveLoadout(userId)
	end
	local fallback = Loadout.globalDefault(disabled())
	assert(fallback, "no playable monster is enabled")
	return fallback
end

-- Runs `fn` for every item on its own thread and waits for all of them. Errors are contained per
-- item, so one player's failure never blocks another's settlement.
local function eachParallel<T>(items: { T }, fn: (T) -> ())
	local remaining = #items
	for _, item in items do
		task.spawn(function()
			local ok, err = pcall(function(): any
				fn(item)
				return nil
			end)
			if not ok then
				warn("[Match] settlement step failed: " .. tostring(err))
			end
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
end

-- Where one player's settlement went (also for relays resolved later by a retry or at shutdown).
local function routed(matchIdOf: string, outcome: PlayerSettlement.Outcome, prefix: string?)
	lastRoutes[outcome.userId] = (prefix or "") .. outcome.route .. ":" .. outcome.detail
	AnalyticsService.emit("match_settlement_routed", {
		matchId = matchIdOf,
		userId = outcome.userId,
		route = outcome.route,
		detail = (prefix or "") .. outcome.detail,
	})
end

-- Analytics and the log line for one player's settlement outcome (once per player).
local function report(result: MatchResult.Result, outcome: PlayerSettlement.Outcome)
	local entry = MatchResult.entryFor(result, outcome.userId)
	if not entry then
		return
	end
	routed(result.matchId, outcome)
	local summary = outcome.summary
	local player = Players:GetPlayerByUserId(outcome.userId)
	if player then
		-- Only this player's own result, once their settlement is saved, relayed or pending.
		-- Display only: a failure here never touches the settlement or the report below.
		local profile = if outcome.route == "local" then ProfileService.get(outcome.userId) else nil
		local challengesOn = FeatureFlags.enabled(live().flags, "challenges")
		local ok, err = pcall(function(): any
			local view = ResultsViews.forPlayer(
				result,
				outcome.userId,
				outcome.route,
				summary,
				if challengesOn then profile else nil
			)
			PlayerData.set(player, "Rewards", view)
			-- Settled here: refresh their own Mastery candles snapshot (Monster Select, Locker).
			if profile then
				PlayerData.set(player, MonsterMastery.DATA_NAME, MonsterMastery.snapshot(profile))
			end
			return nil
		end)
		if not ok then
			warn(
				"[Match] rewards view for " .. outcome.userId .. " not published: " .. tostring(err)
			)
		end
	end
	local line = summary and summary.ranked
	AnalyticsService.emit("player_match_result", {
		matchId = result.matchId,
		userId = outcome.userId,
		monster = entry.monster,
		attack = entry.attack,
		placement = entry.placement,
		score = entry.score,
		possession = entry.possession,
		participation = entry.participation,
		ratingDelta = if line and line.rated then line.delta else nil,
	})
	if summary then
		for _, event in PlayerSettlement.rankedEvents(result, outcome.userId, summary) do
			AnalyticsService.emit(event.name, event.payload)
		end
	end
	log(
		string.format(
			"settled %d (%s: %s): place %d score %.1f %s %s%s",
			outcome.userId,
			outcome.route,
			outcome.detail,
			entry.placement,
			entry.score,
			entry.participation,
			if entry.finished then "finished" else "abandoned",
			if summary then " stats=" .. table.concat(summary.statsWritten, "+") else ""
		)
	)
end

-- Relays that could not be delivered at settlement are retried in the background until they
-- land or their window runs out (Match/PlayerSettlement).
local function retryRelays(result: MatchResult.Result)
	if relayRetrying then
		return
	end
	relayRetrying = true
	task.spawn(function()
		while PlayerSettlement.pendingCount(settler) > 0 do
			task.wait(RELAY_RETRY_TICK_SECONDS)
			for _, outcome in PlayerSettlement.retry(settler) do
				if outcome.route ~= "pending" then
					routed(result.matchId, outcome, "retry:")
					log(string.format("relay for %d: %s", outcome.userId, outcome.route))
				end
			end
		end
		relayRetrying = false
	end)
end

-- The group/Premium facts for one player, read fresh on the server BEFORE the synchronous
-- settlement mutation (Entitlements/MembershipBonus). A failed lookup counts as "not a member"
-- for this round only: no bonus is ever guessed, and nothing is saved.
local function membershipFor(userId: number): MembershipBonus.Membership?
	local server = PlatformSystem.server()
	if not server or not FeatureFlags.enabled(live().flags, "membershipBonus") then
		return nil
	end
	local premium = false
	local okPremium, premiumFacts = MembershipService.premium(server.membership, userId)
	if okPremium and premiumFacts then
		premium = premiumFacts.premium
	end
	local groupMember = false
	local groupId = live().settings.group.rolaworksGroupId
	if groupId ~= 0 then
		local okGroup, groupFacts = MembershipService.group(server.membership, userId, groupId)
		if okGroup and groupFacts then
			groupMember = groupFacts.member
		end
	end
	return { groupMember = groupMember, premium = premium }
end

-- Every entry, on its own thread: profiles load in parallel (absent players' stores included),
-- then each player is settled locally or relayed to the server that owns them.
local function settleAll(result: MatchResult.Result, wallNow: number)
	local entries = result.entries
	local rankedContext: MatchSettlement.RankedContext? = nil
	if result.matchType == "Ranked" then
		local mmrByUser = {}
		eachParallel(entries, function(entry)
			mmrByUser[entry.userId] = ProfileService.load(entry.userId).Ranked.MMR
		end)
		rankedContext = { mmrByUser = mmrByUser }
	end
	local server = PlatformSystem.server()
	local pass = if server and FeatureFlags.enabled(live().flags, "battlePass")
		then server.env.currentPass
		else nil
	-- Live economy scales and event bonuses for this match (never RP, never Customs). They travel
	-- with a relay, so the owning server pays what this server would have.
	local modifiers =
		RewardModifiers.forMatch(live(), EventCatalog.EVENTS, result.matchType, wallNow)
	local firstOfDay = FeatureFlags.enabled(live().flags, "firstOfDayBonus")
	eachParallel(entries, function(entry)
		-- Resolved here (this thread may yield), never inside the profile mutation.
		local membership = if ProgressionPolicy.isProgressionEligible(result.matchType)
			then membershipFor(entry.userId)
			else nil
		local outcome = PlayerSettlement.settle(settler, {
			result = result,
			userId = entry.userId,
			ranked = rankedContext,
			pass = pass,
			modifiers = modifiers,
			firstOfDay = firstOfDay,
			membership = membership,
		})
		report(result, outcome)
	end)
	if PlayerSettlement.pendingCount(settler) > 0 then
		retryRelays(result)
	end
end

-- Freezes the result now (no yields: a leave during the outro can never change it), then
-- settles it on its own thread so the presentation keeps running on server time.
local function settle(now: number)
	local current = state :: MatchLifecycle.State
	local wallNow = platformNow()
	local endedAt = current.endedAt or now
	local capture = if isCapture() then CaptureRules.result() else nil
	local result = SettlementGuard.build(settlement, function(): MatchResult.Result
		local entries = ResultRoster.collect(
			roster,
			platformMatch and platformMatch.roster,
			wallNow,
			endedAt,
			noShowLoadout
		)
		if capture then
			return CaptureResult.build({
				matchId = matchId,
				matchType = matchType,
				beginner = PlatformSystem.role() == "Beginner",
				map = mapId,
				seasonId = seasonId,
				startedAt = current.startedAt or now,
				endedAt = endedAt,
				completion = current.completion or "timer",
				roster = entries,
				outcome = capture.outcome,
				scores = capture.scores,
				credit = capture.modeStats,
				activity = CaptureRules.activity(),
			})
		else
			return KeepThePumpkinResult.build({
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
		end
	end, function(problem)
		warn(
			string.format(
				"[Match] %s result construction failed after retries: %s",
				matchId,
				problem
			)
		)
	end)
	if not result then
		return
	end
	if capture then
		-- The final Capture state (the HUD publish is throttled): the ended phase and outcome.
		publishJson("Capture", CaptureStage.hudState())
	end
	publishJson("Results", {
		matchId = result.matchId,
		completion = result.completion,
		mode = result.mode,
		-- Team modes: the rules' outcome (a WIN names its team; a DRAW names none).
		teamOutcome = ResultsViews.teamOutcome(result),
		top = ResultsViews.topThree(result),
		board = ResultsViews.scoreboard(result),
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
	task.spawn(function()
		local ok, err = pcall(function(): any
			settleAll(result, wallNow)
			return nil
		end)
		if not ok then
			warn("[Match] settlement failed: " .. tostring(err))
		end
		settlement.done = true
		log("settlement finished")
	end)
end

-- True while the Rewards phase must wait for settlement (bounded by SETTLEMENT_HOLD_SECONDS).
local function holdForSettlement(current: MatchLifecycle.State, now: number): boolean
	return current.phase == "Rewards"
		and settlement.started
		and not settlement.done
		and now >= current.phaseEndsAt
		and now < current.phaseEndsAt + SETTLEMENT_HOLD_SECONDS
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

-- A Custom Capture plays the regulation its host picked (a CustomGameConfig preset), then the
-- mode's own Last Stand and overtime; every other rule stays the official one. Nil elsewhere.
local function customCaptureRules(): { [string]: any }?
	local lobby = platformMatch and platformMatch.custom
	if not lobby then
		return nil
	end
	local rules = table.clone(CaptureThePumpkin) :: { [string]: any }
	rules.MATCH_DURATION = lobby.settings.roundTime
	return rules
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
		if not host then
			placeAtStart() -- a Hub host moves its participants into the gameplay region itself
		end
	elseif transition.to == "Live" then
		-- Warm-up scores never count: the round starts clean, and scoring and grabs open.
		KeepThePumpkinRules.reset()
		if isCapture() then
			-- Capture: the team rules decide (no Lit Fuse, no possession scoring).
			KeepThePumpkinRules.setActive(false)
			CaptureRules.start(customCaptureRules(), CaptureStage.TEAM_COUNT, now)
		else
			KeepThePumpkinRules.setActive(true)
		end
		lockObjective(false, false)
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
		CaptureRules.stop()
		lockObjective(true, false)
	end
	if transition.to == "Live" then
		-- Publish at once (clear the throttle); publishing "at math.huge" would have stored
		-- math.huge as the last publish and silenced every later score update this round.
		lastScorePublish = -math.huge
		publishScores(time())
	end
	if transition.settle then
		settle(now)
	end
	publish(transition.cue)
	if host then
		host.onTransition(transition)
	end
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
		minPlayers = if typeof(minPlayers) == "number"
				and not platformMatch
				and not host
			then minPlayers
			elseif platformMatch or host then MatchMapRules.minPlayers(mode, matchType, live())
			else mode.minPlayers,
		allLoaded = true,
		-- Keep is timer-based; Capture ends when its rules end (target, Last Stand, overtime, draw).
		scoreTargetReached = isCapture() and CaptureRules.isActive() and CaptureObjective.isEnded(
			CaptureRules.state() :: any
		),
		-- A lone Casual player starts after a short wait (practice unless contested; the rule is
		-- Match/Eligibility). Ranked keeps its roster minimum; a Custom waits for its host.
		soloStart = matchType == "Casual",
	}
	-- A Custom waits in its lobby until its host presses START (Platform/CustomLobbyHost), then
	-- plays the round length the host picked (a CustomGameConfig preset); nothing else changes.
	local lobby = platformMatch and platformMatch.custom
	if lobby then
		if lobby.state ~= "started" then
			facts.minPlayers = math.huge
		elseif current.phase == "Waiting" or current.phase == "Loadout" then
			-- Capture: its rules own the clock (regulation, Last Stand, overtime); Live only backs it.
			current.durations.Live = if isCapture()
				then lobby.settings.roundTime
					+ CaptureThePumpkin.LAST_STAND.duration
					+ CaptureThePumpkin.OVERTIME.duration
				else lobby.settings.roundTime
		end
	end
	if isCapture() and (current.phase == "Waiting" or current.phase == "Loadout") and not lobby then
		-- The rules own the clock; the lifecycle's Live timer is only a backstop.
		current.durations.Live = CaptureStage.LIVE_BACKSTOP_SECONDS
	end
	if holdForSettlement(current, now) then
		return
	end
	if current.phase == "Loadout" then
		local ready, present = 0, 0
		for _, member in roster do
			if member.leftAt == nil then
				present += 1
				ready += if member.ready then 1 else 0
			end
		end
		local deadline =
			Staging.loadoutDeadline(current.phaseEndsAt, now, ready, present, READY_GRACE_SECONDS)
		if deadline < current.phaseEndsAt then
			current.phaseEndsAt = deadline
			publish(nil)
		end
	elseif current.phase == "Live" then
		publishScores(now)
	elseif host and current.phase == "Closed" then
		-- A Hub's rotation: the next round once this one is settled and every result choice is made.
		if settlement.done and host.canStartNextRound() then
			MatchService.nextRound()
			return
		end
	elseif lobby and current.phase == "Closed" then
		-- A Custom session plays on: once its results reopen the lobby (Platform/CustomLobbyHost),
		-- the next round starts fresh in that lobby, waiting for START.
		if settlement.done and lobby.state == "lobby" then
			beginRound(nil)
			return
		end
	elseif
		MatchCycle.shouldRestart(
			current.phase,
			current.closedAt,
			now,
			platformMatch ~= nil,
			settlement.done
		)
	then
		MatchService.nextRound()
		return
	end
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
	if not MatchMapRules.RUNTIME_MODES[modeId] or not ModeCatalog.get(modeId) then
		return "mode " .. modeId .. " has no gameplay runtime yet"
	end
	if managed then
		-- The rule the Hub used to reserve this match (Matchmaking/MatchMapRules).
		local refused = MatchMapRules.refusal(mapId, modeId, matchType, live())
		if refused then
			return string.format(
				"map %s refused for %s %s here (%s)",
				mapId,
				matchType,
				modeId,
				refused
			)
		end
	end
	return nil
end

-- Read-only match facts for diagnostics (Systems/DevInspectorSystem). No access codes.
function MatchService.debugState(): { [string]: any }
	local current = state
	local routes: { [string]: string } = {}
	for userId, route in lastRoutes do
		routes[tostring(userId)] = route
	end
	local rostered = 0
	for _ in roster do
		rostered += 1
	end
	return {
		matchId = matchId,
		matchType = matchType,
		mode = modeId,
		map = mapId,
		phase = if current then current.phase else "none",
		managed = platformMatch ~= nil,
		rostered = rostered,
		present = presentCount(),
		settlementStarted = settlement.started,
		settlementDone = settlement.done,
		pendingRelays = PlayerSettlement.pendingCount(settler),
		routes = routes,
	}
end

-- A fresh round: a new round id and lifecycle for everyone still here (a Hub host enrolls its own),
-- a clean score, the prepared mode and map staged. `cue` is the transition cue to publish.
beginRound = function(cue: string?)
	-- Everyone still here plays on, except on a Hub: its host enrolls the next round's players.
	local present = {}
	if not host then
		for userId, member in roster do
			if member.leftAt == nil and Players:GetPlayerByUserId(userId) then
				table.insert(present, userId)
			end
		end
	end
	table.clear(roster)
	table.clear(lastRoutes)
	settlement.started = false
	settlement.done = false
	matchId = HttpService:GenerateGUID(false)
	state = MatchLifecycle.new(matchType, time(), roundDurations)
	KeepThePumpkinRules.reset()
	KeepThePumpkinRules.setActive(false)
	CaptureRules.clear()
	CaptureStage.clearTeams()
	local preparedMap = nextMap
	nextMap = nil
	if preparedMap and preparedMap.Parent then
		switchMap(preparedMap)
	end
	stageMode(nextModeId or modeId)
	nextModeId = nil
	lockObjective(true, true)
	if isCapture() then
		CaptureStage.resetObjectives()
	end
	lastScorePublish = -math.huge
	local folder = published
	if folder then
		folder:SetAttribute("MatchId", matchId)
		folder:SetAttribute("Carrier", 0)
		publishJson("Scores", {})
		publishJson("Results", nil)
		publishJson("Capture", nil)
		publishJson("CaptureEvents", nil)
		folder:SetAttribute("Mode", modeId)
	end
	for _, userId in present do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			PlayerData.set(player, "Rewards", nil)
		end
		admit(userId)
	end
	log(string.format("next round %s with %d player(s)", matchId, #present))
	publish(cue)
	local hub = host
	if hub then
		hub.onNewRound(matchId)
	end
end

-- The next round on a server that runs its own match (Beginner, local test places, a Hub): a
-- fresh match id and lifecycle for everyone still here, a clean score. Never on a platform Match
-- server (a Custom session restarts through its lobby, below), and only once the previous round
-- is settled.
function MatchService.nextRound()
	local previous = state
	if not previous or previous.phase ~= "Closed" or platformMatch or not settlement.done then
		return
	end
	beginRound("LoadoutSelect")
end

-- A Custom session's lobby now plays the prepared mode and map (Match/CustomRounds, after the
-- host's change was recorded): a fresh round in the lobby, still waiting for START. Only on a
-- Custom server and only between rounds (its lobby, or settled results). Each round keeps its own
-- id, so nothing of a finished round (results, rewards, teams, settlement keys) carries over.
function MatchService.restageCustom(): boolean
	local current = state
	local lobby = platformMatch and platformMatch.custom
	if not current or not lobby then
		return false
	end
	local between = (current.phase == "Waiting" and not settlement.started)
		or (current.phase == "Closed" and settlement.done)
	if not between then
		return false
	end
	beginRound(nil)
	return true
end

-- The NEXT round's mode and (optionally) an already built and prepared map (a Hub's rotation:
-- Casual/HubCasualHost builds it during the results so nothing yields on the match thread). A map
-- that cannot host the mode falls back to Keep the Pumpkin when the round is staged.
function MatchService.prepareNext(id: string, map: Instance?): boolean
	if map then
		nextMap = map
	end
	return MatchService.setMode(id)
end

function MatchService.currentMap(): Instance?
	return mapInstance
end

-- The mode the NEXT round plays (a Hub's rotation; applied when the next round is staged).
-- Unknown or unplayable modes are refused. A map that cannot host it falls back to Keep.
function MatchService.setMode(id: string): boolean
	if not ModeCatalog.isPlayable(id, disabled()) then
		return false
	end
	nextModeId = id
	return true
end

function MatchService.mode(): string
	return modeId
end

-- Hub host: a player who pressed PLAY joins this round (as a join-in-progress player after the
-- lock). False when the round is full or their profile cannot play.
function MatchService.enroll(userId: number): boolean
	if not host or not state then
		return false
	end
	local existing = roster[userId]
	if existing and existing.leftAt == nil then
		return true
	end
	local mode = ModeCatalog.get(modeId)
	if not RoundParticipants.canAdmit(roster, userId, if mode then mode.maxPlayers else 16) then
		return false
	end
	if not admit(userId) then
		return false
	end
	local member = roster[userId]
	if member then
		publish(nil)
	end
	return member ~= nil
end

-- Hub host: a player went back to the Hub before the lock; they are not part of this round.
function MatchService.withdraw(userId: number): boolean
	local current = state
	if not host or not current or not roster[userId] then
		return false
	end
	if current.phase ~= "Waiting" and current.phase ~= "Loadout" then
		return false
	end
	roster[userId] = nil
	publish(nil)
	return true
end

function MatchService.isMember(userId: number): boolean
	local member = roster[userId]
	return member ~= nil and member.leftAt == nil
end

-- The round's facts for a Hub host (Platform/HubCasualSession.Round). Server time for clocks.
function MatchService.roundFacts(): { [string]: any }?
	local current = state
	if not current then
		return nil
	end
	local mode = ModeCatalog.get(modeId)
	local ready: { [number]: boolean } = {}
	for userId, member in roster do
		if member.ready and member.leftAt == nil then
			ready[userId] = true
		end
	end
	local now = time()
	local open = current.phaseEndsAt ~= math.huge
	return {
		matchId = matchId,
		modeId = modeId,
		mapId = mapId,
		phase = current.phase,
		endsAt = if open then workspace:GetServerTimeNow() + (current.phaseEndsAt - now) else nil,
		liveLeft = if current.phase == "Live" and open then current.phaseEndsAt - now else nil,
		joinInProgress = joinInProgressOpen(),
		-- The same cut-off public Casual always had: a joiner can still earn (C-59).
		joinCutoff = CasualMatchRegistry.joinCutoffSeconds(live()),
		participants = presentCount(),
		roundParticipants = RoundParticipants.count(roster),
		capacity = if mode then mode.maxPlayers else 16,
		minPlayers = if mode then MatchMapRules.minPlayers(mode, matchType, live()) else 1,
		ready = ready,
		settled = settlement.done,
		soloStart = current.phase == "Waiting" and current.soloSince ~= nil,
	}
end

-- DEV ONLY (Systems/DevInspectorSystem `/spk short`, private dev universe or Studio): ends Live
-- within `seconds` on a Casual or local match so a full loop can be tested quickly. Never Ranked,
-- never outside Live, never lengthens a match.
function MatchService.devShortenLive(seconds: number): boolean
	local current = state
	if not current or current.phase ~= "Live" or matchType == "Ranked" then
		return false
	end
	local endsAt = time() + math.max(5, seconds)
	if isCapture() then
		-- Capture: its rules own the clock, so regulation ends early; Live stays the backstop.
		local objective = CaptureRules.state()
		if not objective or not CaptureObjective.shortenRegulation(objective, endsAt) then
			return false
		end
		local backstop = endsAt
			+ CaptureThePumpkin.LAST_STAND.duration
			+ CaptureThePumpkin.OVERTIME.duration
		current.phaseEndsAt = math.min(current.phaseEndsAt, backstop)
	elseif endsAt >= current.phaseEndsAt then
		return false
	else
		current.phaseEndsAt = endsAt
	end
	log(string.format("DEV: Live shortened to end in %d s", math.floor(endsAt - time())))
	publish(nil)
	return true
end

function MatchService.start(map: Instance, kind: MatchTypes.MatchType?, hubHost: Host?)
	assert(state == nil, "MatchService.start called twice")
	local role = PlatformSystem.role()
	if hubHost then
		-- A same-server social space (the Hub, THE YARD) hosts its rounds deliberately, by role;
		-- social players never take part.
		if not PlaceDirectory.hostsSameServerCasual(role) then
			warn("[Match] not started: a " .. tostring(role) .. " place hosts no same-server round")
			return
		end
		host = hubHost
	elseif not PlaceDirectory.runsMatchRuntime(role) then
		warn("[Match] not started: a " .. tostring(role) .. " place runs no match")
		return
	end
	local id = map:GetAttribute("MapId")
	mapId = if typeof(id) == "string" then id else map.Name

	local managed, identity = platformIdentity()
	if managed and not identity then
		warn("[Match] platform Match place without a registered match: no match runs here")
		PlatformSystem.declineMatch("no registered match")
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
			PlatformSystem.declineMatch(
				"reserved map " .. entry.mapId .. " is not this place's map"
			)
			return
		end
	else
		matchId = HttpService:GenerateGUID(false)
		matchType = kind or "Casual"
		-- DEV ONLY: a Studio test place with no platform role may run its local round as Ranked
		-- (workspace.Map attribute DevMatchType = "Ranked") so rated settlement can be played with
		-- Studio's multi-client test. Never on a configured place: those take the reservation's.
		local dev = map:GetAttribute("DevMatchType")
		if
			dev == "Ranked"
			and kind == nil
			and role == nil
			and not managed
			and RunService:IsStudio()
		then
			matchType = "Ranked"
			seasonId = SeasonCatalog.rankedSeasonAt(SeasonCatalog.SEASONS, os.time())
			warn("[Match] DEV: local round runs as Ranked, season " .. tostring(seasonId))
		end
	end
	-- A Hub offers only what its environment allows (MatchMapRules), like a managed match. THE
	-- YARD's arena is its own fixed map (Beginner/YardService), as it always was.
	local reason = refusal(managed or (host ~= nil and role == "Hub"))
	if reason then
		warn("[Match] not started: " .. reason)
		if managed then
			PlatformSystem.declineMatch(reason)
		end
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
	mapInstance = map
	-- DEV ONLY: an unconfigured Studio test place may pick its mode (workspace.Map DevMode).
	local devMode = map:GetAttribute("DevMode")
	if not managed and role == nil and typeof(devMode) == "string" and RunService:IsStudio() then
		modeId = devMode
	end
	stageMode(modeId)
	roundDurations = durations
	state = MatchLifecycle.new(matchType, time(), durations)
	KeepThePumpkinRules.setActive(false) -- opens when the match goes Live
	lockObjective(true, true)
	published = nil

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
	Remotes.handle("ReadyUp", onReady)
	Remotes.handle("UpdateSettings", onUpdateSettings)
	Players.PlayerRemoving:Connect(onLeave)
	-- Capture: a body born after the teams were drawn (a join in progress, a Hub entry, a respawn)
	-- wears its team, so friendly fire and the stand rule apply to it at once.
	local function watchBodies(player: Player)
		player.CharacterAdded:Connect(function()
			if isCapture() then
				CaptureStage.applyTo(player.UserId)
			end
		end)
	end
	Players.PlayerAdded:Connect(watchBodies)
	for _, player in Players:GetPlayers() do
		watchBodies(player)
	end
	-- A server closing right after the match (everyone left) still finishes settling, and gives
	-- every relay that has not landed yet one last attempt.
	game:BindToClose(function()
		local waited = 0
		while
			settlement.started
			and not settlement.done
			and waited < SHUTDOWN_SETTLEMENT_WAIT_SECONDS
		do
			waited += task.wait(0.25)
		end
		for _, outcome in PlayerSettlement.flush(settler) do
			routed(matchId, outcome, "shutdown:")
		end
	end)
	if platformMatch then
		-- Only admitted players (MatchAdmission: expected Ranked players, original reconnect
		-- owners, capacity and phase checks) become part of the match; spectators never do.
		PlatformSystem.onAdmitted(function(userId, admission)
			if not admission.spectator then
				admit(userId)
			else
				markSpectator(userId)
			end
		end)
		local match = platformMatch :: MatchAdmission.State
		for userId in match.present do
			if not match.spectating[userId] then
				admit(userId)
			end
		end
	elseif not host then
		Players.PlayerAdded:Connect(function(player: Player)
			admit(player.UserId)
		end)
		for _, player in Players:GetPlayers() do
			admit(player.UserId)
		end
	end -- a Hub host enrolls only the players who press PLAY (MatchService.enroll)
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
			if managed
				then ", platform-managed"
				elseif host then ", Hub public Casual (players join with PLAY)"
				else ", local (platform inert)"
		)
	)
end

return MatchService
