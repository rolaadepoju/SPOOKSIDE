--!strict
-- Runs one match on a Match server (NEXT_IMPLEMENTATION_PLAN.md §2): drives the pure
-- MatchLifecycle on server time, keeps the roster, locks loadouts, resets the round when play goes
-- Live, freezes the Keep the Pumpkin result and settles every profile, and publishes the phase to
-- clients. Clients only read the published state; they never send results.
--
-- Published state (ReplicatedStorage.MatchState attributes): MatchId, MatchType, Mode, Map, Phase,
-- PhaseEndsAt (server time; workspace:GetServerTimeNow on clients), Cue, Completion.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Catalog.Loadout)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local KeepThePumpkinRules = require(Shared.Gameplay.KeepThePumpkinRules)
local Simulation = require(Shared.Gameplay.Simulation)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchTypes = require(Shared.Match.MatchTypes)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local AnalyticsService = require(script.Parent.Parent.Analytics.AnalyticsService)
local ProfileService = require(script.Parent.Parent.Profile.ProfileService)

local MatchService = {}

type Member = KeepThePumpkinResult.RosterEntry & { loadout: Loadout.Loadout }

local state: MatchLifecycle.State? = nil
local matchId = ""
local matchType: MatchTypes.MatchType = "Casual"
local mapId = "unknown"
local roster: { [number]: Member } = {}
local published: Folder? = nil
local flags = FeatureFlags.resolve(nil)

local function log(message: string)
	print("[Match] " .. message)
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
	local resolved =
		Loadout.resolve(nil, last, ownershipOf(userId), FeatureFlags.disabledSet(flags))
	assert(resolved, "no playable monster is enabled")
	return resolved
end

function MatchService.loadoutFor(userId: number): Loadout.Loadout
	local member = roster[userId]
	return if member then member.loadout else resolveLoadout(userId)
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
		if current.phaseEndsAt == math.huge then -1 else current.phaseEndsAt
	)
	if transitionCue then
		folder:SetAttribute("Cue", transitionCue)
	end
	folder:SetAttribute("Completion", current.completion or "")
end

local function onJoin(player: Player)
	local userId = player.UserId
	ProfileService.load(userId)
	roster[userId] = {
		userId = userId,
		actorId = userId,
		monster = "",
		attack = "",
		joinedAt = time(),
		loadout = resolveLoadout(userId),
	}
	local current = state
	if current then
		local cues = MatchLifecycle.joinCues(current)
		if #cues > 0 then
			log(
				string.format(
					"%d joined during %s: %s",
					userId,
					current.phase,
					table.concat(cues, ", ")
				)
			)
		end
	end
end

local function onLeave(player: Player)
	local member = roster[player.UserId]
	local current = state
	if member and current and current.phase ~= "Closed" then
		member.leftAt = time()
	end
	ProfileService.release(player.UserId)
end

-- Locks every loadout and applies it to the gameplay body.
local function lockLoadouts()
	for userId, member in roster do
		member.loadout = resolveLoadout(userId)
		member.monster = member.loadout.monster
		member.attack = member.loadout.attack
		local player = Players:GetPlayerByUserId(userId)
		local character = player and player.Character
		if character then
			character:SetAttribute("mon", member.monster)
			character:SetAttribute("atk", member.attack)
		end
	end
end

local function settle(now: number)
	local current = state :: MatchLifecycle.State
	local entries = {}
	for _, member in roster do
		if member.monster ~= "" then
			table.insert(entries, member :: KeepThePumpkinResult.RosterEntry)
		end
	end
	local result = KeepThePumpkinResult.build({
		matchId = matchId,
		matchType = matchType,
		beginner = false,
		map = mapId,
		seasonId = nil,
		startedAt = current.startedAt or now,
		endedAt = current.endedAt or now,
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
	for _, entry in result.entries do
		AnalyticsService.emit("player_match_result", {
			matchId = result.matchId,
			userId = entry.userId,
			monster = entry.monster,
			attack = entry.attack,
			placement = entry.placement,
			score = entry.score,
			possession = entry.possession,
			participation = entry.participation,
		})
		local profile = ProfileService.load(entry.userId)
		local summary = MatchSettlement.settle(
			profile,
			result,
			entry.userId,
			{ level = profile.Progression.Level, graduated = profile.Beginner.Graduated },
			nil,
			now
		)
		ProfileService.save(entry.userId)
		log(
			string.format(
				"settled %d: place %d score %.1f %s xp=%d coins=%d stats=%s",
				entry.userId,
				entry.placement,
				entry.score,
				entry.participation,
				profile.Progression.LifetimeXP,
				profile.Wallet.Coins,
				table.concat(summary.statsWritten, "+")
			)
		)
	end
end

local function step()
	local current = state
	if not current then
		return
	end
	local mode = ModeCatalog.get("keep_the_pumpkin") :: ModeCatalog.ModeDef
	local map = workspace:FindFirstChild("Map")
	local minPlayers = map and map:GetAttribute("DevMinPlayers")
	local now = time()
	local transitions = MatchLifecycle.advance(current, now, {
		players = #Players:GetPlayers(),
		minPlayers = if typeof(minPlayers) == "number" then minPlayers else mode.minPlayers,
		allLoaded = true,
		scoreTargetReached = KeepThePumpkinRules.state.winner ~= 0,
	})
	for _, transition in transitions do
		log(string.format("%s -> %s", transition.from, transition.to))
		if transition.to == "Locked" then
			lockLoadouts()
		elseif transition.to == "Live" then
			-- Warm-up scores never count: the round starts clean, and scoring opens.
			KeepThePumpkinRules.reset()
			KeepThePumpkinRules.setActive(true)
			for _, member in roster do
				member.joinedAt = math.max(member.joinedAt, now)
			end
		end
		if transition.to == "Ending" or transition.to == "Closed" then
			KeepThePumpkinRules.setActive(false)
		end
		if transition.settle then
			settle(now)
		end
		publish(transition.cue)
	end
end

function MatchService.start(map: Instance, kind: MatchTypes.MatchType?)
	assert(state == nil, "MatchService.start called twice")
	matchId = HttpService:GenerateGUID(false)
	matchType = kind or "Casual"
	local id = map:GetAttribute("MapId")
	mapId = if typeof(id) == "string" then id else map.Name
	local durations: MatchLifecycle.Durations = {}
	local liveSeconds = map:GetAttribute("DevLiveSeconds")
	if typeof(liveSeconds) == "number" then
		durations.Live = liveSeconds
	end
	state = MatchLifecycle.new(matchType, time(), durations)
	KeepThePumpkinRules.setActive(false) -- opens when the match goes Live

	local folder = Instance.new("Folder")
	folder.Name = "MatchState"
	folder:SetAttribute("MatchId", matchId)
	folder:SetAttribute("MatchType", matchType)
	folder:SetAttribute("Mode", "keep_the_pumpkin")
	folder:SetAttribute("Map", mapId)
	folder.Parent = ReplicatedStorage
	published = folder
	publish(nil)

	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(onLeave)
	for _, player in Players:GetPlayers() do
		onJoin(player)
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
			"match %s (%s) on %s, %d actors",
			matchId,
			matchType,
			mapId,
			#Simulation.getActors()
		)
	)
end

return MatchService
