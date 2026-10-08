--!strict
-- Character-framework spike: carry-offset throw probe. Throwaway.
-- Sets the player's carry attachment, hands them the pumpkin, then (after the harness drives a
-- real charged throw through key input) measures where the pumpkin comes to rest.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ThrowProbe = {}

local ORIGIN = Vector3.new(1400, 60, 0)

function ThrowProbe.prepare(offset: Vector3): string
	local player = Players:GetPlayers()[1]
	local character = player and player.Character
	if not character then
		return "no character"
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local carry = root:FindFirstChild("SpikeCarry") :: Attachment
	carry.Position = offset
	root.CFrame = CFrame.lookAt(ORIGIN + Vector3.new(-55, 3.2, 0), ORIGIN + Vector3.new(0, 3.2, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.6)
	local pumpkin = CollectionService:GetTagged("SpikeObjective")[1] :: BasePart
	pumpkin.CFrame = CFrame.new(root.Position + root.CFrame.LookVector * 2 - Vector3.new(0, 1.5, 0))
	pumpkin.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.3)
	character:SetAttribute("tGrab", 1)
	task.wait(0.6)
	return string.format("holder=%s", tostring(pumpkin:GetAttribute("holder")))
end

-- Waits for the thrown pumpkin to land and returns (horizontal distance from the thrower,
-- peak height above the floor, whether it was thrown).
function ThrowProbe.measure(): (number, number, boolean)
	local player = Players:GetPlayers()[1]
	local root = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	local pumpkin = CollectionService:GetTagged("SpikeObjective")[1] :: BasePart
	local start = root.Position
	local peak = -math.huge
	local t0 = os.clock()
	local thrown = false
	local releasedAt = 0
	-- The greybox respawns a pumpkin that stays loose for 10 s, so measure soon after release:
	-- stop once it has slowed below 1.5 studs/s, or 4 s after release.
	while os.clock() - t0 < 12 do
		RunService.Heartbeat:Wait()
		if not thrown and pumpkin:GetAttribute("holder") == 0 then
			thrown = true
			releasedAt = os.clock()
		end
		peak = math.max(peak, pumpkin.Position.Y)
		if thrown and os.clock() - releasedAt > 0.8 then
			if pumpkin.AssemblyLinearVelocity.Magnitude < 1.5 or os.clock() - releasedAt > 4 then
				break
			end
		end
	end
	local flat = Vector3.new(pumpkin.Position.X - start.X, 0, pumpkin.Position.Z - start.Z)
	return flat.Magnitude, peak - ORIGIN.Y, thrown
end

return ThrowProbe
