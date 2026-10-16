--!strict
-- The Locker's emote row (docs/design/CRATE_AND_COSMETICS_RULES.md): one small paper button per emote
-- the player has OWNED and EQUIPPED for the monster they wear (the server's Hub view
-- `locker.emotes`, from Meta/CosmeticLook.emoteList). A press sends `emote.play` with the item id and
-- nothing else; the server re-validates everything (owned, equipped, this monster's, the player is
-- social, rate limit) and then stamps the plaza body, which every client plays
-- (Controllers/EmoteController). Hidden entirely when the player has no emote equipped.
--
-- Disabled with the server's reason while the player's own round holds them
-- (`actions["emote.play"]`: emotes are plaza-and-results only), and while the launch store flag is
-- off. On success the book closes so the player sees their monster perform.
--
-- Mounted by Screens/Hub/Books (one hook call in the Locker) into the book's scrolling body.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SliceViews = require(Shared:WaitForChild("UX"):WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)

local EmotePanel = {}

-- Builds the row inside `parent` at `order`; returns it, or nil when there is nothing to show.
-- `onPlayed` runs after the server accepted (the caller closes the book).
function EmotePanel.mount(
	parent: Instance,
	state: { [string]: any }?,
	order: number,
	root: Instance,
	onPlayed: () -> ()
): Frame?
	local locker = state and state.locker
	local emotes = if typeof(locker) == "table" then locker.emotes else nil
	if typeof(emotes) ~= "table" or #emotes == 0 then
		return nil
	end
	local action = state and state.actions and state.actions["emote.play"]
	local enabled = typeof(action) == "table" and action.enabled == true
	local why = if typeof(action) == "table" then action.code else nil

	local row = Instance.new("Frame")
	row.Name = "EmoteRow"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -8, 0, 92)
	row.LayoutOrder = order
	row.Parent = parent
	Type.label({
		parent = row,
		text = if enabled then "Emotes" else "Emotes · " .. SliceViews.errorText(why),
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, 0, 0, 18),
		name = "EmoteKicker",
	})
	local buttons = Instance.new("Frame")
	buttons.Name = "EmoteButtons"
	buttons.BackgroundTransparency = 1
	buttons.Position = UDim2.fromOffset(0, 26)
	buttons.Size = UDim2.new(1, 0, 0, 56)
	buttons.Parent = row
	Pieces.list(buttons, 12, true, Enum.HorizontalAlignment.Left)

	local sending = false
	for index, entry in emotes do
		Controls.button({
			parent = buttons,
			text = entry.name,
			style = "paper",
			small = true,
			size = UDim2.fromOffset(220, 52),
			order = index,
			name = "Emote_" .. entry.itemId,
			onClick = function()
				if sending or not enabled then
					return
				end
				sending = true
				local result = Session.request("emote.play", { itemId = entry.itemId })
				sending = false
				if result.ok then
					onPlayed()
				else
					Pieces.toast(root, "error", SliceViews.errorText(result.code))
				end
			end,
		}).setEnabled(enabled)
	end
	return row
end

return EmotePanel
