--!strict
-- Creates the Keep the Pumpkin objective at the map's home marker (a BasePart or Attachment
-- tagged "PumpkinHome" under workspace.Map; the map centre if none). The part is a functional
-- placeholder: final pumpkin art comes from Blender and replaces the visual, never the physics.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Simulation = require(ReplicatedStorage.Shared.Gameplay.Simulation)

local PumpkinSpawner = {}

PumpkinSpawner.HOME_TAG = "PumpkinHome"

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
	pumpkin.Parent = workspace
	return pumpkin
end

return PumpkinSpawner
