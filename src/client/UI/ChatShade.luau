--!strict
-- The one owner of hiding the Roblox chat under full-screen Hub surfaces (the books, the Curiosity
-- Shop and the centred Settings, Feedback and Codes sheets; never the Custom lobby or the results,
-- where players talk). The window and its input bar fade in on hover at the bottom left and take
-- clicks meant for the surface under them, so each surface holds the shade while it is open and
-- releases it once when it goes. Both are hidden: with only the window off, the input bar still
-- faded in over the shop's crate tabs and took the Monster Trunk click (live production check
-- 2026-10-22).
--
-- Holds are counted: chat comes back only when the last hold is released, and only the parts this
-- module turned off. Two owners toggling `Enabled` on their own put chat back over the Locker:
-- the shop's close animation restored it after the Locker had already opened (live private-dev
-- check 2026-10-18).

local TextChatService = game:GetService("TextChatService")

local ChatShade = {}

local PARTS = { "ChatWindowConfiguration", "ChatInputBarConfiguration" }

local holds = 0
-- What this module turned off (a ChatWindowConfiguration or ChatInputBarConfiguration; both have
-- `Enabled`, which the old type solver cannot write through their union).
local hidden: { any } = {}

-- Hides the chat window and input bar until the returned release runs (each release counts once).
function ChatShade.hold(): () -> ()
	holds += 1
	if holds == 1 then
		for _, className in PARTS do
			local config = TextChatService:FindFirstChildOfClass(className) :: any
			if config and config.Enabled then
				config.Enabled = false
				table.insert(hidden, config)
			end
		end
	end
	local released = false
	return function()
		if released then
			return
		end
		released = true
		holds -= 1
		if holds == 0 then
			for _, config in hidden do
				config.Enabled = true
			end
			table.clear(hidden)
		end
	end
end

return ChatShade
