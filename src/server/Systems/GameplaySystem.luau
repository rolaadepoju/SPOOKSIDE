--!strict
-- Starts a match place: the frozen gameplay body, the pumpkin, the authoritative simulation,
-- player input contexts and the MatchService. Dormant without a production map (`workspace.Map`,
-- see Gameplay/MapWorld): Hub and Router places never start it.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gameplay = ReplicatedStorage.Shared.Gameplay
local MapWorld = require(Gameplay.MapWorld)
local Simulation = require(Gameplay.Simulation)
local Server = script.Parent.Parent
local CharacterService = require(Server.Characters.CharacterService)
local InputContexts = require(Server.Input.InputContexts)
local MatchService = require(Server.Match.MatchService)
local PumpkinSpawner = require(Server.Objective.PumpkinSpawner)

local GameplaySystem = {}

local MAP_NAME = "Map"
local MAP_WAIT = 5 -- seconds; a dev or map-loading script may still be placing the map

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

function GameplaySystem.start()
	local map = workspace:WaitForChild(MAP_NAME, MAP_WAIT)
	if not map then
		print("[Gameplay] no workspace.Map in this place; gameplay stays idle")
		return
	end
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
