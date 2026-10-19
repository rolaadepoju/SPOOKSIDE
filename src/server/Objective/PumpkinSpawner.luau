--!strict
-- Creates the Keep the Pumpkin objective at the map's home marker (a BasePart or Attachment
-- tagged "PumpkinHome" under workspace.Map; the map centre if none). Every place that runs Keep
-- (Hub Casual, Match, The First Knock) spawns it here, so the body is the same everywhere.
--
-- The part is the GAMEPLAY BODY only: a standardized 2.5-stud ball that owns position, collision,
-- queries, pickup, throw physics, scoring and the Lit Fuse state. Nothing is welded to it. Its look
-- is the hero pumpkin, drawn on each client by Presentation/Objective/PumpkinPresenter (contract:
-- Shared/Pumpkin/PumpkinVisual), which hides this ball locally once the model stands in for it.
-- The orange ball you see without the imported art is a TEMP placeholder (`TempArt`), never final.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Simulation = require(ReplicatedStorage.Shared.Gameplay.Simulation)

local PumpkinSpawner = {}

PumpkinSpawner.HOME_TAG = "PumpkinHome"
-- The standardized body. The visual never changes these.
PumpkinSpawner.BODY_SIZE = 2.5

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
	return PumpkinSpawner.spawnAt(homePosition(map), 0)
end

-- The same body at `position`. `owner` 0 is the shared Keep pumpkin; 1, 2 a Capture team's own
-- pumpkin (replicated attribute `owner`, read by Gameplay/Objective and the presentation).
function PumpkinSpawner.spawnAt(position: Vector3, owner: number): BasePart
	local size = PumpkinSpawner.BODY_SIZE
	local pumpkin = Instance.new("Part")
	pumpkin.Name = if owner == 0 then "Pumpkin" else "Pumpkin_Team" .. owner
	pumpkin.Shape = Enum.PartType.Ball
	pumpkin.Size = Vector3.new(size, size, size)
	-- TEMP placeholder look, shown only where the hero art is not imported.
	pumpkin.Color = Color3.fromRGB(255, 140, 0)
	pumpkin.Material = Enum.Material.SmoothPlastic
	pumpkin:SetAttribute("TempArt", true)
	pumpkin.Massless = true
	pumpkin.CFrame = CFrame.new(position)
	pumpkin:SetAttribute("owner", owner)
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
