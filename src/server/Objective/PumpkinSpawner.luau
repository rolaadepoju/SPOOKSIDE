--!strict
-- Creates the Keep the Pumpkin objective at the map's home marker (a BasePart or Attachment
-- tagged "PumpkinHome" under workspace.Map; the map centre if none). The part is the gameplay
-- body. Its look is the Blender hero pumpkin (tools/blender/objective/build_hero_pumpkin.py) once
-- that mesh is imported as ServerStorage.ObjectiveArt.HeroPumpkin: it is welded on as a visual with
-- no collision and the ball turns invisible. Until then the orange ball is a placeholder.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Simulation = require(ReplicatedStorage.Shared.Gameplay.Simulation)

local PumpkinSpawner = {}

PumpkinSpawner.HOME_TAG = "PumpkinHome"
PumpkinSpawner.ART_FOLDER = "ObjectiveArt"
PumpkinSpawner.ART_NAME = "HeroPumpkin"

local function homePosition(map: Instance): Vector3
	for _, marker in CollectionService:GetTagged(PumpkinSpawner.HOME_TAG) do
		if marker:IsDescendantOf(map) then
			if marker:IsA("BasePart") then
				return marker.Position + Vector3.new(0, 2, 0)
			elseif marker:IsA("Attachment") then
				return marker.WorldPosition + Vector3.new(0, 2, 0)
			end
		end
	end
	return (if map:IsA("Model") then map:GetPivot().Position else Vector3.zero)
		+ Vector3.new(0, 2, 0)
end

-- Welds the hero pumpkin mesh onto the ball. The template's `BodyCentreOffset` attribute (the body
-- centre from the mesh's bounding-box centre, assets/objective/hero_pumpkin.json) puts the body on
-- the ball's centre. Returns nil (and leaves the placeholder) when the template is not imported.
local function attachHeroVisual(ball: BasePart): MeshPart?
	local folder = ServerStorage:FindFirstChild(PumpkinSpawner.ART_FOLDER)
	local template = folder and folder:FindFirstChild(PumpkinSpawner.ART_NAME)
	if not template or not template:IsA("MeshPart") then
		return nil
	end
	local visual = template:Clone()
	visual.Name = "Visual"
	visual.Anchored = false
	visual.CanCollide = false
	visual.CanQuery = false
	visual.CanTouch = false
	visual.Massless = true
	visual.CastShadow = true
	local offset = template:GetAttribute("BodyCentreOffset")
	local shift = if typeof(offset) == "Vector3" then offset else Vector3.zero
	visual.CFrame = ball.CFrame * CFrame.new(-shift)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = ball
	weld.Part1 = visual
	weld.Parent = visual
	-- The carved face glows from inside.
	local glow = Instance.new("PointLight")
	glow.Name = "CarvedGlow"
	glow.Color = Color3.fromRGB(255, 176, 90)
	glow.Brightness = 1.2
	glow.Range = 8
	glow.Shadows = false
	glow.Parent = visual
	visual.Parent = ball
	ball.Transparency = 1
	return visual
end

function PumpkinSpawner.spawn(map: Instance): BasePart
	local pumpkin = Instance.new("Part")
	pumpkin.Name = "Pumpkin"
	pumpkin.Shape = Enum.PartType.Ball
	pumpkin.Size = Vector3.new(2.5, 2.5, 2.5)
	pumpkin.Color = Color3.fromRGB(255, 140, 0)
	pumpkin.Material = Enum.Material.SmoothPlastic
	pumpkin.Massless = true
	pumpkin.CFrame = CFrame.new(homePosition(map))
	local hold = Instance.new("Attachment")
	hold.Name = "Hold"
	hold.Parent = pumpkin
	local carry = Instance.new("RigidConstraint")
	carry.Name = "Carry"
	carry.Attachment0 = hold
	carry.Parent = pumpkin
	pumpkin:SetAttribute("holder", 0)
	pumpkin:AddTag(Simulation.OBJECTIVE_TAG)
	attachHeroVisual(pumpkin)
	pumpkin.Parent = workspace
	return pumpkin
end

return PumpkinSpawner
