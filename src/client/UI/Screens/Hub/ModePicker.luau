--!strict
-- PLAY's mode card: pressing PLAY on the Hub opens a small paper card that opens where the Gate
-- Ticket is, with the ways to play from UX/HubViews.modes:
--
--   CASUAL  this Hub's round (exactly what PLAY did before: casual.join)
--   RANKED  the Ranked book; locked (with the reason) until the server opens it, never a dead click
--   CUSTOM  the Custom book (join with a code, or create); absent while Custom Matches are off
--
-- The Yard has Casual only and never opens this card. The card is a Kit modal: it blocks everything
-- under it (the Gate Ticket's PLAY included, UX/InputOwnership), B closes it, and controller focus
-- starts on CASUAL. Choosing a mode closes the card first, then runs the choice.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local HubViews = require(UX:WaitForChild("HubViews"))
local CaptureRoles = require(UX:WaitForChild("CaptureRoles"))

local UI = script.Parent.Parent.Parent
local Session = require(UI.Session)
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Motion = require(Ink.Motion)

local ModePicker = {}

ModePicker.MODAL = "hubMode"

export type Options = {
	root: Frame,
	modes: { HubViews.Mode },
	rect: { x: number, y: number, w: number, h: number },
	onPick: (HubViews.ModeId) -> (),
}

local CAPTIONS: { [string]: string } = {
	casual = "This round, right here",
	ranked = "Solo queue, ranked",
	custom = "With a code, with friends",
}

local current: { holder: Frame }? = nil

-- The line under CASUAL: when this Hub's current game is Capture the Pumpkin it says so, so the mode
-- is explained before PLAY (UX/CaptureRoles).
local function casualCaption(): string
	local view = Session.data("CurrentGame")
	if typeof(view) == "table" and view.modeId == CaptureRoles.MODE_ID then
		return CaptureRoles.MODE_BLURB
	end
	return CAPTIONS.casual
end

function ModePicker.isOpen(): boolean
	return current ~= nil
end

-- Closes the card (it leaves with the book motion; its controls are inert from the first frame).
function ModePicker.close()
	local card = current
	current = nil
	if not card then
		return
	end
	Kit.closeModal(ModePicker.MODAL)
	local holder = card.holder
	Motion.panelOut(holder, "book", function()
		holder:Destroy()
	end)
end

function ModePicker.open(o: Options)
	ModePicker.close()
	local shape = Shapes.new({
		kind = "panel",
		material = "paperRaised",
		parent = o.root,
		size = UDim2.fromOffset(o.rect.w, o.rect.h),
		name = "ModeCard",
		plate = "m",
		padding = 16,
		zIndex = 24,
	})
	local holder = shape.holder
	Kit.place(holder, o.rect)
	current = { holder = holder }

	Type.label({
		parent = shape.content,
		text = "How do you want to play?",
		role = Theme.type.section,
		color = Theme.text.onPaper,
		box = UDim2.new(1, -56, 0, 36),
		name = "Title",
	})
	Controls.seal({
		parent = shape.content,
		icon = "close",
		size = 40,
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		name = "Close",
		material = "paperRaised",
		onClick = ModePicker.close,
	})
	local list = Instance.new("Frame")
	list.Name = "Modes"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(0, 44)
	list.Size = UDim2.new(1, 0, 1, -44)
	list.Parent = shape.content
	Pieces.list(list, 8, false).VerticalAlignment = Enum.VerticalAlignment.Top

	local compact = Kit.compact(o.root)
	local rowH = if compact then 56 else 64
	local controls: { [string]: GuiObject? } = {}
	local buttons: { Controls.Button } = {}
	for index, mode in o.modes do
		local row = Instance.new("Frame")
		row.Name = mode.id
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, rowH)
		row.LayoutOrder = index
		row.Parent = list
		local button = Controls.button({
			parent = row,
			text = mode.label,
			style = if mode.id == "casual" then "candle" else "paper",
			size = UDim2.new(0, 144, 1, 0),
			icon = if mode.locked then "lock" else nil,
			name = "Mode",
			onClick = function()
				ModePicker.close()
				o.onPick(mode.id)
			end,
		})
		local caption = Type.label({
			parent = row,
			text = mode.reason or (if mode.id == "casual"
				then casualCaption()
				else CAPTIONS[mode.id]) or "",
			role = Theme.type.caption,
			size = 16,
			color = if mode.locked then Theme.text.onPaperSecondary else Theme.text.onPaperMuted,
			wrap = true,
			box = UDim2.new(1, -156, 1, 0),
			position = UDim2.fromOffset(156, 0),
			name = "Caption",
		})
		caption.TextYAlignment = Enum.TextYAlignment.Center
		controls[mode.id] = button.button
		table.insert(buttons, button)
	end

	-- A blocking modal: everything under the card (PLAY, the tabs, the seals) is inert until it is
	-- gone, and B closes it.
	Kit.openModal(ModePicker.MODAL, ModePicker.close, holder)
	Motion.panelIn(holder, "book")
	local start = Focus.apply("HUB-MODE", controls)
	local first = buttons[1]
	Focus.start(start or (first and first.button) or holder)
end

return ModePicker
