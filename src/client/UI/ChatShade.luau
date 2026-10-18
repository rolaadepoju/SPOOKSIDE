--!strict
-- The one owner of hiding the Roblox chat window under full-screen Hub surfaces (the books and the
-- Curiosity Shop). The window fades in on hover and takes clicks meant for the surface under it, so
-- each surface holds the shade while it is open and releases it once when it goes.
--
-- Holds are counted: the window comes back only when the last hold is released, and only if this
-- module turned it off. Two owners toggling `Enabled` on their own put chat back over the Locker:
-- the shop's close animation restored it after the Locker had already opened (live private-dev check
-- 2026-10-18).

local TextChatService = game:GetService("TextChatService")

local ChatShade = {}

local holds = 0
local hidden: ChatWindowConfiguration? = nil -- the window this module turned off

-- Hides the chat window until the returned release runs (each release counts once).
function ChatShade.hold(): () -> ()
	holds += 1
	if holds == 1 then
		local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if config and config.Enabled then
			config.Enabled = false
			hidden = config
		end
	end
	local released = false
	return function()
		if released then
			return
		end
		released = true
		holds -= 1
		local config = hidden
		if holds == 0 and config then
			hidden = nil
			config.Enabled = true
		end
	end
end

return ChatShade
