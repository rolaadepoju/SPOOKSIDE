--!strict
-- Docks the Roblox chat window at the bottom-left on keyboard-and-mouse devices.
--
-- The chat window fades in over the top-left on hover and takes the click. That corner holds the
-- Hub's own corner (profile, Settings and Custom seals), so on PC the first click on a seal opened
-- chat instead (2026-10-18 live check; ShopV2 hides chat for the same reason). Bottom-left is empty
-- on every PC screen (Hub, Yard, Keep HUD, First Knock). Touch devices keep Roblox's default: there
-- the window only shows after the chat button, and bottom-left is the thumbstick.

local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local ChatLayoutController = {}

local function dock(config: Instance)
	if not config:IsA("ChatWindowConfiguration") then
		return
	end
	config.VerticalAlignment = Enum.VerticalAlignment.Bottom
	config.HorizontalAlignment = Enum.HorizontalAlignment.Left
end

function ChatLayoutController.start()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return
	end
	local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		or TextChatService:WaitForChild("ChatWindowConfiguration", 10)
	if config then
		dock(config)
	end
end

return ChatLayoutController
