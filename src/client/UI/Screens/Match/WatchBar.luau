--!strict
-- The compact "Watching" bar of a public-match spectator (Shared/Match/Spectating; the camera
-- follow is Camera/SpectateTarget). A night plaque at the bottom centre: WATCHING, the followed
-- player's name, Prev / Next (touch and mouse press them; a keyboard shows Q E and a gamepad
-- LB RB, which SpectateTarget binds), and Leave, which asks the server to send the spectator home
-- (hub.return; the server checks it like any other request).
--
-- Event-driven: SpectateTarget's change signal and the input mode; nothing runs per frame. The
-- bar sits low and small so the match stays the picture.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local InputGlyphs = require(UX:WaitForChild("InputGlyphs"))
local SpectatorView = require(UX:WaitForChild("SpectatorView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local SpectateTarget = require(UI.Parent:WaitForChild("Camera"):WaitForChild("SpectateTarget"))

local WatchBar = {}

export type Mounted = { frame: Frame, destroy: () -> () }

local function device(): SpectatorView.Device
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	local name = if ok and typeof(preferred) == "EnumItem" then preferred.Name else nil
	return InputGlyphs.mode(name, UserInputService:GetLastInputType().Name)
end

-- `onLeave(result)` runs after the server answered the Leave request.
function WatchBar.mount(root: Frame, onLeave: (boolean) -> ()): Mounted
	local frame = Instance.new("Frame")
	frame.Name = "Watching"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root

	local plaque = Pieces.plaque(
		frame,
		UDim2.fromOffset(560, 104),
		UDim2.new(0.5, 0, 1, -24),
		Vector2.new(0.5, 1),
		"WatchingPlaque"
	)
	local title = Type.label({
		parent = plaque.content,
		text = "Watching",
		role = Theme.type.hudLabel,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 20),
		position = UDim2.fromOffset(0, 10),
		shadow = true,
	})
	local name = Type.label({
		parent = plaque.content,
		text = "",
		role = Theme.type.screen,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -240, 0, 40),
		position = UDim2.new(0.5, 0, 0, 30),
		anchor = Vector2.new(0.5, 0),
		shadow = true,
		scaled = true,
	})
	local hint = Type.label({
		parent = plaque.content,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 22),
		position = UDim2.fromOffset(0, 74),
		shadow = true,
	})
	local previous = Controls.button({
		parent = plaque.content,
		text = "Prev",
		style = "quiet",
		small = true,
		size = UDim2.fromOffset(104, 44),
		position = UDim2.fromOffset(12, 34),
		name = "Previous",
		onClick = function()
			SpectateTarget.cycle(-1)
		end,
	})
	local next = Controls.button({
		parent = plaque.content,
		text = "Next",
		style = "quiet",
		small = true,
		size = UDim2.fromOffset(104, 44),
		position = UDim2.new(1, -116, 0, 34),
		name = "Next",
		onClick = function()
			SpectateTarget.cycle(1)
		end,
	})
	local leaving = false
	local leave = Controls.button({
		parent = frame,
		text = "Leave",
		style = "paper",
		glyph = "back",
		small = true,
		size = UDim2.fromOffset(150, 52),
		position = UDim2.new(0, 24, 1, -24),
		anchor = Vector2.new(0, 1),
		name = "Leave",
		onClick = function()
			if leaving then
				return
			end
			leaving = true
			local result = Session.request("hub.return", {})
			if not result.ok then
				leaving = false
			end
			onLeave(result.ok)
		end,
	})

	local function render()
		local view = SpectatorView.build(SpectateTarget.name(), #SpectateTarget.targets(), device())
		title.Text = string.upper(view.title)
		name.Text = view.subtitle
		hint.Text = view.hint or ""
		previous.holder.Visible = view.showButtons
		next.holder.Visible = view.showButtons
	end
	local stopWatching = SpectateTarget.onChange(render)
	local inputChanged = UserInputService.LastInputTypeChanged:Connect(render)
	render()

	return {
		frame = frame,
		destroy = function()
			stopWatching()
			inputChanged:Disconnect()
			leave.holder:Destroy()
			frame:Destroy()
		end,
	}
end

return table.freeze(WatchBar)
