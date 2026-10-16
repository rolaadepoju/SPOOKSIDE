--!strict
-- Publishes the Blender pieces the monster unlock reveal's room is built from
-- (Presentation/Unlock/UnlockStage) to the clients: the YardKit's monster doors, candle, lock bar
-- and door interior are copied from ServerStorage.YardKit (server-only) into
-- ReplicatedStorage.UnlockKit. Only a Hub (the place that shows the reveal) or an unconfigured test
-- place does it; every other place keeps its clients free of the extra download. Missing pieces
-- are not an error: the stage builds TEMP greybox stand-ins for what the kit lacks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MonsterUnlockView = require(ReplicatedStorage.Shared.UX.MonsterUnlockView)
local PlatformSystem = require(script.Parent.PlatformSystem)

local UnlockKitSystem = {}

UnlockKitSystem.SOURCE = "YardKit" -- ServerStorage
-- Monster doors authored after the Yard kit was assembled (assets/yard/UnlockDoors.rbxmx), e.g.
-- YARD_Door_Vampire; a door here wins over one of the same name in the YardKit.
UnlockKitSystem.EXTRA_SOURCE = "UnlockDoors" -- ServerStorage
UnlockKitSystem.TARGET = "UnlockKit" -- ReplicatedStorage

function UnlockKitSystem.start()
	if not MonsterUnlockView.kitWanted(PlatformSystem.role()) then
		return
	end
	if ReplicatedStorage:FindFirstChild(UnlockKitSystem.TARGET) then
		return
	end
	local source = ServerStorage:FindFirstChild(UnlockKitSystem.SOURCE)
	local extra = ServerStorage:FindFirstChild(UnlockKitSystem.EXTRA_SOURCE)
	if not source and not extra then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = UnlockKitSystem.TARGET
	local count = 0
	for _, from in { extra, source } do
		if not from then
			continue
		end
		for _, child in from:GetChildren() do
			if
				child:IsA("Model")
				and MonsterUnlockView.kitIncludes(child.Name)
				and not folder:FindFirstChild(child.Name)
			then
				child:Clone().Parent = folder
				count += 1
			end
		end
	end
	if count > 0 then
		folder.Parent = ReplicatedStorage
		print(string.format("[UnlockKit] published %d pieces for the reveal room", count))
	else
		folder:Destroy()
	end
end

return UnlockKitSystem
