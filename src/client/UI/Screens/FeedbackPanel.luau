--!strict
-- Settings → Feedback (docs/platform/PLAYER_FEEDBACK_SYSTEM.md), in Midnight Paper & Ink: a night
-- sheet, the six categories as paper tickets (the chosen one candle), the message written on a
-- paper slip, the privacy line, and SEND / CLOSE.
--
-- The player picks a category and writes up to 750 characters. The client sends only the category,
-- the message and two untrusted hints (last input type, coarse platform); the server attaches
-- everything else. The panel says "sent" only when the server confirms delivery.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local ChatShade = require(script.Parent.Parent.ChatShade)
local Session = require(script.Parent.Parent.Session)
local SliceViews = require(ReplicatedStorage.Shared.UX.SliceViews)
local Ink = script.Parent.Parent:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Motion = require(Ink.Motion)

local FeedbackPanel = {}

local open: ScreenGui? = nil
local openSheet: GuiObject? = nil
local openScrim: Frame? = nil
-- The docked chat window sits over the left of this centred sheet on smaller PC windows and takes
-- its clicks (as it did in Settings, live check 2026-10-22), so the sheet holds UI/ChatShade.
local releaseChat: (() -> ())? = nil

-- The player's last input, as the coarse hint feedback.submit accepts.
local function inputHint(): string
	local name = UserInputService:GetLastInputType().Name
	if string.find(name, "Gamepad", 1, true) then
		return "gamepad"
	elseif name == "Touch" then
		return "touch"
	end
	return "keyboard"
end

local function platformHint(): string
	if GuiService:IsTenFootInterface() then
		return "console"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "mobile"
	end
	return "desktop"
end

-- Characters, not bytes (the server counts the same way).
local function length(text: string): number
	return utf8.len(text) or #text
end

-- The first `limit` characters of `text`.
local function clip(text: string, limit: number): string
	if length(text) <= limit then
		return text
	end
	local cut = utf8.offset(text, limit + 1)
	return if cut then string.sub(text, 1, cut - 1) else text
end

function FeedbackPanel.close()
	local gui = open
	open = nil
	Kit.closeModal("feedback")
	local release = releaseChat
	releaseChat = nil
	if release then
		release()
	end
	if gui then
		-- The note slides away and the scrim lifts, then the layer is gone.
		Motion.dismiss(gui, openSheet, "feedback", openScrim)
	end
end

function FeedbackPanel.isOpen(): boolean
	return open ~= nil
end

function FeedbackPanel.open(onClosed: (() -> ())?)
	FeedbackPanel.close()
	local gui = Kit.screen("SpooksideFeedback", Theme.layer.feedback)
	open = gui
	local function finish()
		FeedbackPanel.close()
		if onClosed then
			onClosed()
		end
	end
	local root = Kit.root(gui)
	openScrim = Kit.backdrop(root, Theme.alpha.scrimMenu)
	local canvas = Kit.canvas(root)
	local sheet = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = root,
		size = UDim2.fromOffset(math.min(760, canvas.w - 32), math.min(720, canvas.h - 32)),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Feedback",
		plate = "night",
		padding = 28,
	})
	sheet.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	openSheet = sheet.holder
	Kit.openModal("feedback", finish, sheet.holder)
	releaseChat = ChatShade.hold()
	Type.label({
		parent = sheet.content,
		text = "Settings",
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, 0, 0, 18),
	})
	Type.label({
		parent = sheet.content,
		text = "Feedback",
		role = Theme.type.screen,
		color = Theme.text.onNight,
		box = UDim2.new(1, 0, 0, 36),
		position = UDim2.fromOffset(0, 18),
	})
	-- The form scrolls on short screens (a phone in landscape); the actions stay put.
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 64)
	body.Size = UDim2.new(1, 0, 1, -64 - 76)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Theme.text.onNightSecondary
	body.Selectable = false
	body.Parent = sheet.content
	Pieces.list(body, 10, false).VerticalAlignment = Enum.VerticalAlignment.Top

	local category: string? = nil
	local sending = false
	local send: Controls.Button? = nil

	Type.label({
		parent = body,
		text = "What's it about?",
		role = Theme.type.section,
		color = Theme.text.onNightSecondary,
		order = 1,
	})
	local grid = Instance.new("Frame")
	grid.Name = "Categories"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, -12, 0, 112)
	grid.LayoutOrder = 2
	grid.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / 3, -12, 0, 48)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local choices: { [string]: Controls.Button } = {}

	Type.label({
		parent = body,
		text = "Tell us more",
		role = Theme.type.section,
		color = Theme.text.onNightSecondary,
		order = 3,
	})
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = body,
		size = UDim2.new(1, -16, 0, 160),
		name = "Slip",
		plate = "s",
		order = 4,
	})
	local box = Instance.new("TextBox")
	box.Name = "Message"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Size = UDim2.fromScale(1, 1)
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextWrapped = true
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.FontFace = Theme.font.ui
	box.TextSize = Theme.type.body.size
	box.TextColor3 = Theme.text.onPaper
	box.PlaceholderColor3 = Theme.text.onPaperMuted
	box.PlaceholderText = "What happened, or what would make SPOOKSIDE better?"
	box.Text = ""
	box.ZIndex = 4
	box.Parent = slip.content
	Kit.padding(box, 12)

	local counter = Type.label({
		parent = body,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Right,
		box = UDim2.new(1, -16, 0, 20),
		order = 5,
	})
	Type.label({
		parent = body,
		text = SliceViews.FEEDBACK_PRIVACY,
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -16, 0, 0),
		order = 6,
	})
	local status = Type.label({
		parent = body,
		text = "",
		role = Theme.type.body,
		color = Theme.text.onNight,
		wrap = true,
		box = UDim2.new(1, -16, 0, 0),
		order = 7,
		name = "Status",
	})
	status.FontFace = Theme.font.uiBold

	local function refresh()
		local count = length(box.Text)
		counter.Text = string.format("%d / %d", count, SliceViews.FEEDBACK_MAX_CHARACTERS)
		for id, choice in choices do
			choice.setStyle(if id == category then "candle" else "paper")
		end
		local trimmed = string.match(box.Text, "^%s*(.-)%s*$") or ""
		if send then
			send.setEnabled(not sending and category ~= nil and length(trimmed) >= 3)
		end
	end

	for index, entry in SliceViews.FEEDBACK_CATEGORIES do
		choices[entry.id] = Controls.button({
			parent = grid,
			text = entry.label,
			style = "paper",
			small = true,
			size = UDim2.fromScale(1, 1),
			order = index,
			name = entry.id,
			onClick = function()
				category = entry.id
				status.Text = ""
				refresh()
			end,
		})
	end

	box:GetPropertyChangedSignal("Text"):Connect(function()
		local clipped = clip(box.Text, SliceViews.FEEDBACK_MAX_CHARACTERS)
		if clipped ~= box.Text then
			box.Text = clipped
			return
		end
		refresh()
	end)

	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 60)
	actions.AnchorPoint = Vector2.new(0, 1)
	actions.Position = UDim2.fromScale(0, 1)
	actions.Parent = sheet.content
	Pieces.list(actions, 16, true, Enum.HorizontalAlignment.Right)
	local done = Controls.button({
		parent = actions,
		text = "Close",
		style = "paper",
		size = UDim2.fromOffset(180, 56),
		order = 1,
		onClick = finish,
	})
	send = Controls.button({
		parent = actions,
		text = "Send",
		style = "candle",
		size = UDim2.fromOffset(220, 56),
		order = 2,
		onClick = function()
			if sending or category == nil then
				return
			end
			sending = true
			status.TextColor3 = Theme.text.onNightSecondary
			status.Text = "Sending…"
			refresh()
			local result = Session.request("feedback.submit", {
				category = category,
				message = box.Text,
				input = inputHint(),
				platform = platformHint(),
			})
			if open ~= gui then
				return -- closed while sending
			end
			sending = false
			-- Only a server-confirmed delivery reads as sent (SliceViews.feedbackResult).
			local text, sent = SliceViews.feedbackResult(result)
			status.TextColor3 = if sent then Theme.state.success else Theme.state.danger
			status.Text = (if sent then "Sent · " else "Not sent · ") .. text
			if sent then
				box.Text = ""
				category = nil
			end
			refresh()
		end,
	})
	refresh()
	Motion.panelIn(sheet.holder, "feedback")
	Kit.focus(done.button)
end

return FeedbackPanel
