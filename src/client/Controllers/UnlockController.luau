--!strict
-- Starts the physical monster unlock reveal (Presentation/Unlock/MonsterUnlockReveal) from the
-- server's `store.monsterUnlocked { monsterId, replay }` push, which Platform/Handlers/
-- StoreHandlers sends after a monster purchase is SAVED. The Shop may call
-- `MonsterUnlockReveal.play` itself straight from its own answer; whichever asks first plays it and
-- the reveal's first-view rule skips the other, so a monster is never revealed twice.
--
-- Studio only: setting the local player's attribute `SS_ReplayUnlock` to a monster id replays
-- that monster's reveal (forced), to review it without buying again.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local PlatformClient = require(Client:WaitForChild("Platform"):WaitForChild("PlatformClient"))
local MonsterUnlockReveal = require(
	Client:WaitForChild("Presentation"):WaitForChild("Unlock"):WaitForChild("MonsterUnlockReveal")
)

local UnlockController = {}

UnlockController.PUSH = "store.monsterUnlocked"
UnlockController.REPLAY_ATTRIBUTE = "SS_ReplayUnlock"
UnlockController.SHOP_GRACE = 0.2 -- seconds a Shop that handles the unlock itself gets first

function UnlockController.start()
	PlatformClient.on(UnlockController.PUSH, function(data: any)
		if typeof(data) ~= "table" or typeof(data.monsterId) ~= "string" then
			return
		end
		local monsterId: string = data.monsterId
		task.wait(UnlockController.SHOP_GRACE)
		MonsterUnlockReveal.play(monsterId, nil)
	end)
	if RunService:IsStudio() then
		local player = Players.LocalPlayer
		player:GetAttributeChangedSignal(UnlockController.REPLAY_ATTRIBUTE):Connect(function()
			local id = player:GetAttribute(UnlockController.REPLAY_ATTRIBUTE)
			if typeof(id) == "string" and id ~= "" then
				player:SetAttribute(UnlockController.REPLAY_ATTRIBUTE, nil)
				MonsterUnlockReveal.play(id, { force = true })
			end
		end)
	end
end

return UnlockController
