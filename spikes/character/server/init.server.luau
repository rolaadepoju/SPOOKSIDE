--!strict
-- Character-framework spike: server entry (Server Authority). Throwaway.
-- Reuses the greybox simulation for movement, dash, carry, throw, knockback and ragdoll, but
-- every character (players and dummies) is a clone of ONE frozen gameplay template instead of
-- the player's avatar. Skins are attached by the SkinBuilder variants under test.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Greybox = ReplicatedStorage:WaitForChild("Greybox")
local Sim = require(Greybox:WaitForChild("Sim"))
local SimConfig = require(Greybox:WaitForChild("SimConfig"))

local CharSpike = ReplicatedStorage:WaitForChild("CharSpike")
local SpikeConfig = require(CharSpike:WaitForChild("SpikeConfig"))
local SkinBuilder = require(CharSpike:WaitForChild("SkinBuilder"))

local ORIGIN = SimConfig.ARENA_ORIGIN
local nextDummyId = 1005

-- The Sim's debug output folder (the greybox server normally creates it).
local debugFolder = Instance.new("Folder")
debugFolder.Name = "SpikeDebug"
debugFolder.Parent = ReplicatedStorage

workspace:SetAttribute("SkinMode", SpikeConfig.DEFAULT_SKIN_MODE)

-- Arena: a reduced copy of the greybox arena (floor, wall corner, stairs, crates, void edge).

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

local grey = Color3.fromRGB(120, 120, 130)
block("Floor", SimConfig.ARENA_SIZE, CFrame.new(ORIGIN - Vector3.new(0, 1, 0)), grey)
for i = 1, 6 do
	block(
		"Stair" .. i,
		Vector3.new(12, i * 1.2, 3),
		CFrame.new(ORIGIN + Vector3.new(30, i * 0.6, -45 + i * 3)),
		Color3.fromRGB(100, 120, 150)
	)
end
block("WallA", Vector3.new(30, 12, 2), CFrame.new(ORIGIN + Vector3.new(35, 6, 40)), grey)
block("WallB", Vector3.new(2, 12, 30), CFrame.new(ORIGIN + Vector3.new(49, 6, 26)), grey)
for i = 1, 5 do
	block(
		"Crate" .. i,
		Vector3.new(4, 4, 4),
		CFrame.new(ORIGIN + Vector3.new(-30 + (i % 3) * 4.2, 2 + math.floor(i / 3) * 4, 35)),
		Color3.fromRGB(140, 100, 60)
	)
end
arena.Parent = workspace

-- Collision groups (same rules as the greybox), plus a cosmetic group that collides with nothing.

PhysicsService:RegisterCollisionGroup(Sim.RAGDOLL_GROUP)
PhysicsService:CollisionGroupSetCollidable(Sim.RAGDOLL_GROUP, Sim.RAGDOLL_GROUP, false)
if Sim.CHARACTER_GROUP ~= "Default" then
	PhysicsService:RegisterCollisionGroup(Sim.CHARACTER_GROUP)
	PhysicsService:CollisionGroupSetCollidable(Sim.CHARACTER_GROUP, Sim.CHARACTER_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(Sim.CHARACTER_GROUP, Sim.RAGDOLL_GROUP, false)
end
PhysicsService:RegisterCollisionGroup(SpikeConfig.COSMETIC_GROUP)
for _, group in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable(SpikeConfig.COSMETIC_GROUP, group.name, false)
end

-- Objective (same as the greybox).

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
local carryConstraint = Instance.new("RigidConstraint")
carryConstraint.Name = "Carry"
carryConstraint.Attachment0 = hold
carryConstraint.Parent = pumpkin
pumpkin:SetAttribute("holder", 0)
pumpkin:AddTag(Sim.OBJECTIVE_TAG)
pumpkin.Parent = workspace

-- Frozen gameplay template -----------------------------------------------------------------

local function buildTemplate(): Model
	local description = Instance.new("HumanoidDescription")
	for property, value in SpikeConfig.TEMPLATE_SCALES do
		(description :: any)[property] = value
	end
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	model.Name = "StarterCharacter"
	-- Spike finding: every R15 part holds a layered-clothing WrapTarget with the SAME name as
	-- the part, which collides with skin Bones named after the contract bones. The gameplay
	-- body never wears layered clothing, so the template drops them.
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("WrapTarget") then
			descendant:Destroy()
		end
	end
	-- The gameplay body is invisible when a skin is shown. The client toggles this per skin
	-- mode, so the template itself stays visible for the "none" baseline.
	return model
end

local template = buildTemplate()
template.Parent = StarterPlayer
local templateReference = template:Clone()
templateReference.Name = "SS_GameplayRig"
templateReference.Parent = game:GetService("ServerStorage")

-- Actors ------------------------------------------------------------------------------------

local function prepareActor(model: Model, id: number, monster: string)
	local root = model:WaitForChild("HumanoidRootPart") :: BasePart
	model:SetAttribute("mon", monster)
	local carry = Instance.new("Attachment")
	carry.Name = "SpikeCarry"
	local offset = workspace:GetAttribute("CarryOffset")
	carry.Position = if typeof(offset) == "Vector3" then offset else SimConfig.CARRY_OFFSET
	carry.Parent = root
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = Sim.CHARACTER_GROUP
		end
	end
	model:SetAttribute("aid", id)
	model:AddTag(Sim.ACTOR_TAG)
	SkinBuilder.applyServer(model)
end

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

local joinCount = 0

local function onPlayerAdded(player: Player)
	player.DevEnableMouseLock = false
	local context = Instance.new("InputContext")
	context.Name = "SpikeInput"
	makeAction(context, "Dash", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonB })
	makeAction(context, "Grab", { Enum.KeyCode.E, Enum.KeyCode.ButtonX })
	makeAction(context, "Ability", { Enum.KeyCode.Q, Enum.KeyCode.ButtonY })
	makeAction(context, "HeavyDash", if RunService:IsStudio() then { Enum.KeyCode.R } else {})
	local monsterKeys = {
		{ Enum.KeyCode.Z },
		{ Enum.KeyCode.X },
		{ Enum.KeyCode.C },
		{ Enum.KeyCode.V },
	}
	for index in SimConfig.MONSTERS do
		makeAction(context, "Monster" .. index, monsterKeys[index])
	end
	makeAction(context, "DebugReset", { Enum.KeyCode.T })
	context.Parent = player

	joinCount += 1
	local id = joinCount
	local monster = SimConfig.MONSTERS[(joinCount - 1) % #SimConfig.MONSTERS + 1]
	player.CharacterAdded:Connect(function(character)
		prepareActor(character, id, monster)
	end)
	player:LoadCharacter()
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

local function spawnDummy(moving: boolean, monster: string): Model
	local id = nextDummyId
	nextDummyId += 1
	local dummy = templateReference:Clone()
	dummy.Name = if moving then "MovingDummy" else "Dummy"
	dummy:SetAttribute("moving", moving)
	dummy:PivotTo(Sim.spawnFor(id))
	prepareActor(dummy, id, monster)
	dummy.Parent = workspace
	return dummy
end

spawnDummy(false, "ghost")
spawnDummy(true, "skel")

-- Re-skin every actor when the experiment variant changes.
workspace:GetAttributeChangedSignal("SkinMode"):Connect(function()
	for _, actor in Sim.getActors() do
		SkinBuilder.applyServer(actor.model)
	end
end)

-- Harness hook: measurements that must outlive a single Studio execute_luau call.
local ThrowProbe = require(script:WaitForChild("ThrowProbe"))
workspace:GetAttributeChangedSignal("ProbeThrowStart"):Connect(function()
	workspace:SetAttribute("ThrowResult", "pending")
	task.spawn(function()
		local distance, peak, thrown = ThrowProbe.measure()
		workspace:SetAttribute("ThrowDistance", distance)
		workspace:SetAttribute("ThrowPeak", peak)
		workspace:SetAttribute("ThrowResult", if thrown then "done" else "not thrown")
	end)
end)

Sim.init()
