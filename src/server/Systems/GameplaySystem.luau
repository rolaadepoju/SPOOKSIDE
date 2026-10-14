--!strict
-- Starts a match place: the frozen gameplay body, the pumpkin, the authoritative simulation,
-- player input contexts and the MatchService. Only where the place role allows a match runtime
-- (Platform/PlaceDirectory.runsMatchRuntime: Beginner, Match, or a place outside PlaceConfig);
-- Router and Hub places never start it, even with map geometry. A Match place builds the map its
-- reservation names (Maps/MapLoader) and never plays any other; other places use the map a place
-- script provides (`workspace.Map`, see Gameplay/MapWorld) and stay dormant without one.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gameplay = ReplicatedStorage.Shared.Gameplay
local MapContent = require(ReplicatedStorage.Shared.Maps.MapContent)
local MapWorld = require(Gameplay.MapWorld)
local Simulation = require(Gameplay.Simulation)
local Server = script.Parent.Parent
local CharacterService = require(Server.Characters.CharacterService)
local InputContexts = require(Server.Input.InputContexts)
local MapEnvironment = require(Server.Maps.MapEnvironment)
local MapLoader = require(Server.Maps.MapLoader)
local MapMarkers = require(Server.Maps.MapMarkers)
local MapVisuals = require(Server.Maps.MapVisuals)
local MatchService = require(Server.Match.MatchService)
local PumpkinSpawner = require(Server.Objective.PumpkinSpawner)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PlatformSystem = require(script.Parent.PlatformSystem)

local GameplaySystem = {}

local MAP_NAME = "Map"
local MAP_WAIT = 5 -- seconds; a dev or map-loading script may still be placing the map
local IDENTITY_WAIT = 40 -- seconds a Match server waits for its directory entry

local function registerCollisionGroups()
	local ragdoll = Simulation.RAGDOLL_GROUP
	PhysicsService:RegisterCollisionGroup(ragdoll)
	PhysicsService:CollisionGroupSetCollidable(ragdoll, ragdoll, false)
	if Simulation.CHARACTER_GROUP ~= "Default" then
		local character = Simulation.CHARACTER_GROUP
		PhysicsService:RegisterCollisionGroup(character)
		PhysicsService:CollisionGroupSetCollidable(character, character, false)
		PhysicsService:CollisionGroupSetCollidable(character, ragdoll, false)
	end
	-- Last: map art occluders ignore every group above (characters walk on layout colliders).
	MapVisuals.registerGroups()
end

local function onPlayerAdded(player: Player)
	InputContexts.build(player, RunService:IsStudio())
	local function onCharacter(character: Model)
		local loadout = MatchService.loadoutFor(player.UserId)
		CharacterService.prepare(
			character,
			player.UserId,
			loadout.monster,
			loadout.attack,
			loadout.skin
		)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

-- The map's lighting profile and a marker check against the layout rules (Shared/Maps).
local function prepareMap(map: Instance)
	local mapId = map:GetAttribute("MapId")
	local content = if typeof(mapId) == "string" then MapContent.get(mapId) else nil
	if not content then
		return
	end
	if content.environment then
		MapEnvironment.apply(content.environment)
	end
	local cameras = {}
	for _, sequence in if content.presentation then content.presentation.sequences else {} do
		for _, beat in sequence.beats do
			if beat.kind == "camera" and beat.marker and not table.find(cameras, beat.marker) then
				table.insert(cameras, beat.marker)
			end
		end
	end
	local problems = MapMarkers.check(map, cameras)
	print(string.format("[Map] %s markers checked: %d problem(s)", mapId :: string, #problems))
end

-- A Match server's map: the one its directory entry names, built by the production loader. Nil
-- when this server is not a registered match (Studio, a stray public server) or the map cannot be
-- built here; no match runs then and admission sends arrivals back to the Hub.
local function reservedMap(): Instance?
	local waited = 0
	while waited < IDENTITY_WAIT do
		local server = PlatformSystem.server()
		local match = server and server.match
		if match then
			local mapId = match.entry.mapId
			local map = MapLoader.build(mapId)
			print(
				string.format(
					"[Gameplay] Match place: reserved map %s %s",
					mapId,
					if map then "built" else "could not be built"
				)
			)
			if not map then
				PlatformSystem.declineMatch("reserved map " .. mapId .. " could not be built here")
			end
			return map
		end
		waited += task.wait(0.5)
	end
	print("[Gameplay] Match place without a registered match: no map, no match")
	PlatformSystem.declineMatch("no registered match")
	return nil
end

function GameplaySystem.start()
	-- The place role decides (Platform/PlaceDirectory.runsMatchRuntime), never the map: a Router or
	-- Hub with map-like geometry must not become a match place.
	local role = PlatformSystem.role()
	if not PlaceDirectory.runsMatchRuntime(role) then
		print(string.format("[Gameplay] %s place: no match runtime", tostring(role)))
		return
	end
	local map = if role == "Match"
		then reservedMap()
		else workspace:WaitForChild(MAP_NAME, MAP_WAIT)
	if not map then
		print("[Gameplay] no workspace.Map in this place; gameplay stays idle")
		return
	end
	prepareMap(map)
	registerCollisionGroups()
	CharacterService.installTemplate()
	PumpkinSpawner.spawn(map)
	Simulation.init(MapWorld.fromMap(map, "keep_the_pumpkin"))
	MatchService.start(map)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			onPlayerAdded(player)
			-- Spawned before the template existed: respawn as the gameplay body.
			player:LoadCharacter()
		end)
	end
end

return GameplaySystem
