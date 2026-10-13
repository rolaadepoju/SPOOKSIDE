--!strict
-- Starts the authoritative gameplay simulation for a match place. Dormant until the place has a
-- production map (`workspace.Map`, see Gameplay/MapWorld): the Hub and Router places never start
-- it. Players get their gameplay InputContext here; production character bodies (the frozen
-- gameplay template) are not built yet, so actors still come from the character-spike harness.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gameplay = ReplicatedStorage.Shared.Gameplay
local MapWorld = require(Gameplay.MapWorld)
local Simulation = require(Gameplay.Simulation)
local InputContexts = require(script.Parent.Parent.Input.InputContexts)

local GameplaySystem = {}

local MAP_NAME = "Map"

local function registerCollisionGroups()
	PhysicsService:RegisterCollisionGroup(Simulation.RAGDOLL_GROUP)
	PhysicsService:CollisionGroupSetCollidable(
		Simulation.RAGDOLL_GROUP,
		Simulation.RAGDOLL_GROUP,
		false
	)
	if Simulation.CHARACTER_GROUP ~= "Default" then
		local character = Simulation.CHARACTER_GROUP
		PhysicsService:RegisterCollisionGroup(character)
		PhysicsService:CollisionGroupSetCollidable(character, character, false)
		PhysicsService:CollisionGroupSetCollidable(character, Simulation.RAGDOLL_GROUP, false)
	end
end

function GameplaySystem.start()
	local map = workspace:FindFirstChild(MAP_NAME)
	if not map then
		print("[Gameplay] no workspace.Map in this place; gameplay simulation stays idle")
		return
	end
	registerCollisionGroups()
	local function onPlayerAdded(player: Player)
		InputContexts.build(player, RunService:IsStudio())
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	local mapId = map:GetAttribute("MapId")
	Simulation.init(MapWorld.fromMap(map, "keep_the_pumpkin"))
	print(string.format("[Gameplay] simulation started on map %s", tostring(mapId)))
end

return GameplaySystem
