--!strict
-- Greybox server entry (Server Authority). Throwaway code built on the physics spike.
-- Builds the test arena, per-player InputContexts, dummies and the objective, then starts the
-- shared simulation. Setup happens outside the simulation; gameplay happens in Sim.step().

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Greybox = ReplicatedStorage:WaitForChild("Greybox")
local Sim = require(Greybox:WaitForChild("Sim"))
local SimConfig = require(Greybox:WaitForChild("SimConfig"))

local ORIGIN = SimConfig.ARENA_ORIGIN
local nextDummyId = 1005 -- spawn slots 5 and 6, away from early player slots

-- Arena ---------------------------------------------------------------------------------------

local arena = Instance.new("Folder")
arena.Name = "SpikeArena"

local function block(name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = arena
	return part
end

local function buildArena()
	local grey = Color3.fromRGB(120, 120, 130)
	local floorTop = ORIGIN.Y
	block("Floor", SimConfig.ARENA_SIZE, CFrame.new(ORIGIN - Vector3.new(0, 1, 0)), grey)

	-- Slope
	local wedge = Instance.new("WedgePart")
	wedge.Name = "Slope"
	wedge.Anchored = true
	wedge.Size = Vector3.new(16, 8, 24)
	wedge.CFrame = CFrame.new(ORIGIN + Vector3.new(-40, 4, -30))
	wedge.Color = Color3.fromRGB(150, 130, 100)
	wedge.Parent = arena

	-- Stairs
	for i = 1, 6 do
		block(
			"Stair" .. i,
			Vector3.new(12, i * 1.2, 3),
			CFrame.new(ORIGIN + Vector3.new(30, i * 0.6, -45 + i * 3)),
			Color3.fromRGB(100, 120, 150)
		)
	end

	-- Wall corner
	block("WallA", Vector3.new(30, 12, 2), CFrame.new(ORIGIN + Vector3.new(35, 6, 40)), grey)
	block("WallB", Vector3.new(2, 12, 30), CFrame.new(ORIGIN + Vector3.new(49, 6, 26)), grey)

	-- Prop pile (anchored for now: performance props come later)
	for i = 1, 5 do
		block(
			"Crate" .. i,
			Vector3.new(4, 4, 4),
			CFrame.new(ORIGIN + Vector3.new(-30 + (i % 3) * 4.2, 2 + math.floor(i / 3) * 4, 35)),
			Color3.fromRGB(140, 100, 60)
		)
	end

	-- Narrow bridge over the void, for out-of-bounds tests
	block(
		"VoidBridge",
		Vector3.new(6, 2, 40),
		CFrame.new(ORIGIN + Vector3.new(0, -1, -SimConfig.ARENA_SIZE.Z / 2 - 20)),
		Color3.fromRGB(170, 60, 60)
	)

	arena.Parent = workspace
	return floorTop
end

-- Ragdoll collision group: ragdolled limbs don't collide with each other.
PhysicsService:RegisterCollisionGroup(Sim.RAGDOLL_GROUP)
PhysicsService:CollisionGroupSetCollidable(Sim.RAGDOLL_GROUP, Sim.RAGDOLL_GROUP, false)
if Sim.CHARACTER_GROUP ~= "Default" then
	PhysicsService:RegisterCollisionGroup(Sim.CHARACTER_GROUP)
	PhysicsService:CollisionGroupSetCollidable(Sim.CHARACTER_GROUP, Sim.CHARACTER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(Sim.CHARACTER_GROUP, Sim.RAGDOLL_GROUP, false)
end

buildArena()

-- Objective -----------------------------------------------------------------------------------

local function buildObjective()
	local pumpkin = Instance.new("Part")
	pumpkin.Name = "SpikePumpkin"
	pumpkin.Shape = Enum.PartType.Ball
	pumpkin.Size = Vector3.new(2.5, 2.5, 2.5)
	pumpkin.Color = Color3.fromRGB(255, 140, 0)
	pumpkin.Material = Enum.Material.SmoothPlastic
	pumpkin.Massless = true
	pumpkin.CFrame = CFrame.new(ORIGIN + Vector3.new(0, 2, 0))

	local hold = Instance.new("Attachment")
	hold.Name = "Hold"
	hold.Parent = pumpkin

	local carry = Instance.new("RigidConstraint")
	carry.Name = "Carry"
	carry.Attachment0 = hold
	carry.Parent = pumpkin

	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(255, 160, 0)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = pumpkin

	pumpkin:SetAttribute("holder", 0)
	pumpkin:AddTag(Sim.OBJECTIVE_TAG)
	pumpkin.Parent = workspace
end

buildObjective()

-- Actors --------------------------------------------------------------------------------------

local function prepareActor(model: Model, id: number, monster: string)
	local root = model:WaitForChild("HumanoidRootPart") :: BasePart
	model:SetAttribute("mon", monster)
	local carry = Instance.new("Attachment")
	carry.Name = "SpikeCarry"
	carry.Position = SimConfig.CARRY_OFFSET
	carry.Parent = root
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = Sim.CHARACTER_GROUP
		end
	end
	model:SetAttribute("aid", id)
	model:AddTag(Sim.ACTOR_TAG)
end

local joinCount = 0

local function makeAction(context: InputContext, name: string, keys: { Enum.KeyCode })
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
end

local function onPlayerAdded(player: Player)
	player.DevEnableMouseLock = false -- LeftShift is the dash key

	-- InputContexts must be descendants of the Player under Server Authority.
	local context = Instance.new("InputContext")
	context.Name = "SpikeInput"
	makeAction(context, "Dash", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonB })
	-- Left mouse is no longer bound to Grab: in the spike it caught stray focus clicks.
	makeAction(context, "Grab", { Enum.KeyCode.E, Enum.KeyCode.ButtonX })
	makeAction(context, "Ability", { Enum.KeyCode.Q, Enum.KeyCode.ButtonY })
	-- Test-only inputs: heavy dash, monster switching (1-4) and a manual round reset.
	-- The heavy dash is an instant heavy hit for Studio harnesses only. In a live playtest it
	-- would skew balance, so the action exists but has no key outside Studio.
	makeAction(context, "HeavyDash", if RunService:IsStudio() then { Enum.KeyCode.R } else {})
	-- Number keys can be claimed by CoreGui (backpack hotkeys), so letters are bound as well.
	local monsterKeys = {
		{ Enum.KeyCode.One, Enum.KeyCode.Z },
		{ Enum.KeyCode.Two, Enum.KeyCode.X },
		{ Enum.KeyCode.Three, Enum.KeyCode.C },
		{ Enum.KeyCode.Four, Enum.KeyCode.V },
	}
	for index in SimConfig.MONSTERS do
		makeAction(context, "Monster" .. index, monsterKeys[index])
	end
	makeAction(context, "DebugReset", { Enum.KeyCode.T })
	context.Parent = player

	joinCount += 1
	local monster = SimConfig.MONSTERS[(joinCount - 1) % #SimConfig.MONSTERS + 1]
	-- Sequential ids: deriving them from UserId could collide between two real players. Ids
	-- stay below the dummies' 1005+ range, and the first four players get spawn slots 1-4.
	local id = joinCount
	player.CharacterAdded:Connect(function(character)
		prepareActor(character, id, monster)
	end)
	if player.Character then
		prepareActor(player.Character, id, monster)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

local function spawnDummy(moving: boolean, monster: string)
	local id = nextDummyId
	nextDummyId += 1
	local dummy = Players:CreateHumanoidModelFromDescription(
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15
	)
	dummy.Name = if moving then "MovingDummy" else "Dummy"
	dummy:SetAttribute("moving", moving)
	dummy:PivotTo(Sim.spawnFor(id))
	prepareActor(dummy, id, monster)
	dummy.Parent = workspace
end

spawnDummy(false, "ghost")
spawnDummy(true, "skel")

Sim.init()

-- Debug and mode state for the client overlay and heat visuals. This folder isn't predicted, so
-- it's written outside the simulation with plain replication. Attribute names stay under 50
-- characters (a Server Authority replication limit).
local debugFolder = Instance.new("Folder")
debugFolder.Name = "SpikeDebug"
debugFolder.Parent = ReplicatedStorage

local accumulator = 0
RunService.Heartbeat:Connect(function(deltaTime)
	accumulator += deltaTime
	if accumulator < 0.1 then
		return
	end
	accumulator = 0
	for key, value in Sim.stats do
		debugFolder:SetAttribute(key, value)
	end
	for monster, counters in Sim.monsterStats do
		for key, value in counters do
			debugFolder:SetAttribute(
				"m_" .. monster .. "_" .. key,
				if key == "held" then math.floor(value * 10) / 10 else value
			)
		end
	end
	local mode = Sim.mode
	debugFolder:SetAttribute("heat", math.floor(mode.fuse.heat / SimConfig.FUSE_TIME * 100) / 100)
	for name in debugFolder:GetAttributes() do
		if string.sub(name, 1, 6) == "score_" then
			local id = tonumber(string.sub(name, 7))
			if id and mode.scores[id] == nil then
				debugFolder:SetAttribute(name, nil) -- cleared by a round reset
			end
		end
	end
	for id, score in mode.scores do
		debugFolder:SetAttribute("score_" .. id, math.floor(score))
	end
	local obj = Sim.getObjective()
	if obj then
		debugFolder:SetAttribute("holder", obj.part:GetAttribute("holder"))
		debugFolder:SetAttribute("objectivePos", obj.part.Position)
	end
	debugFolder:SetAttribute("serverFps", math.floor(1 / deltaTime + 0.5))
end)

print("[Greybox] server ready")
