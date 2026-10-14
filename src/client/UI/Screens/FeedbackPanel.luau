--!strict
-- Settings → Feedback (docs/platform/PLAYER_FEEDBACK_SYSTEM.md). TEMP/WIP UI: built from the slice
-- Kit (Frame, UICorner, UIStroke) until the Midnight Paper and Ink pass replaces it; the flow and
-- the feedback.submit contract stay.
--
-- The player picks a category and writes up to 750 characters. The client sends only the category,
-- the message and two untrusted hints (last input type, coarse platform); the server attaches
-- everything else. The panel says "sent" only when the server confirms delivery.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local SliceViews = require(ReplicatedStorage.Shared.UX.SliceViews)

local C = Theme.color

local FeedbackPanel = {}

local open: ScreenGui? = nil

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
	if gui then
		gui:Destroy()
	end
end

function FeedbackPanel.isOpen(): boolean
	return open ~= nil
end

function FeedbackPanel.open(onClosed: (() -> ())?)
	FeedbackPanel.close()
	local gui = Kit.screen("SpooksideFeedback", 61)
	open = gui
	local function finish()
		FeedbackPanel.close()
		if onClosed then
			onClosed()
		end
	end
	local root = Kit.root(gui)
	Kit.openModal("feedback", finish, root)
	local scrim = Instance.new("Frame")
	scrim.BackgroundColor3 = C.ink950
	scrim.BackgroundTransparency = 0.3
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = root
	local holder, face = Kit.card({
		parent = root,
		size = UDim2.new(0, 720, 1, -48),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		fill = C.plum800,
		name = "Feedback",
	})
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(720, 700)
	cap.Parent = holder
	Kit.padding(face, 32)
	Kit.list(face, 10)
	Kit.text({
		parent = face,
		text = "Feedback",
		size = Theme.size.displayL,
		font = Theme.font.display,
		color = C.bone100,
		order = 0,
	})
	-- The form scrolls on short screens (a phone in landscape); the actions stay put.
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Size = UDim2.new(1, 0, 1, -150)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = C.moon200
	body.LayoutOrder = 1
	body.Parent = face
	Kit.list(body, 8).VerticalAlignment = Enum.VerticalAlignment.Top

	local category: string? = nil
	local sending = false
	local send: Kit.Button? = nil

	Kit.text({ parent = body, text = "What's it about?", size = Theme.size.bodyM, order = 1 })
	local grid = Instance.new("Frame")
	grid.Name = "Categories"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, -12, 0, 100)
	grid.LayoutOrder = 2
	grid.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / 3, -8, 0, 44)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local choices: { [string]: Kit.Button } = {}

	Kit.text({ parent = body, text = "Tell us more", size = Theme.size.bodyM, order = 3 })
	local box = Instance.new("TextBox")
	box.Name = "Message"
	box.BackgroundColor3 = C.ink900
	box.BorderSizePixel = 0
	box.Size = UDim2.new(1, -12, 0, 150)
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextWrapped = true
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.FontFace = Theme.font.ui
	box.TextSize = Theme.size.bodyM
	box.TextColor3 = C.bone100
	box.PlaceholderColor3 = C.bone500
	box.PlaceholderText = "What happened, or what would make SPOOKSIDE better?"
	box.Text = ""
	box.LayoutOrder = 4
	box.Parent = body
	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 4)
	boxCorner.Parent = box
	local boxStroke = Instance.new("UIStroke")
	boxStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	boxStroke.Color = C.bone100
	boxStroke.Transparency = 0.5
	boxStroke.Thickness = Theme.border
	boxStroke.Parent = box
	Kit.padding(box, 10)

	local counter = Kit.text({
		parent = body,
		text = "",
		size = Theme.size.caption,
		color = C.bone300,
		align = Enum.TextXAlignment.Right,
		box = UDim2.new(1, -12, 0, 20),
		order = 5,
	})
	Kit.text({
		parent = body,
		text = SliceViews.FEEDBACK_PRIVACY,
		size = Theme.size.caption,
		color = C.bone300,
		wrap = true,
		box = UDim2.new(1, -12, 0, 0),
		order = 6,
	})
	local status = Kit.text({
		parent = body,
		text = "",
		size = Theme.size.bodyM,
		font = Theme.font.uiBold,
		color = C.candle400,
		wrap = true,
		box = UDim2.new(1, -12, 0, 0),
		order = 7,
	})

	local function refresh()
		local count = length(box.Text)
		counter.Text = string.format("%d / %d", count, SliceViews.FEEDBACK_MAX_CHARACTERS)
		for id, choice in choices do
			local chosen = id == category
			choice.button.BackgroundColor3 = if chosen then C.teal600 else C.plum700
			local stroke = choice.button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if chosen then C.candle400 else C.bone100
				stroke.Transparency = if chosen then 0 else 0.3
			end
		end
		local trimmed = string.match(box.Text, "^%s*(.-)%s*$") or ""
		if send then
			send.setEnabled(not sending and category ~= nil and length(trimmed) >= 3)
		end
	end

	for index, entry in SliceViews.FEEDBACK_CATEGORIES do
		choices[entry.id] = Kit.button({
			parent = grid,
			text = entry.label,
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
	actions.LayoutOrder = 2
	actions.Parent = face
	Kit.list(actions, 16, true, Enum.HorizontalAlignment.Center)
	send = Kit.button({
		parent = actions,
		text = "Send",
		kind = "primary",
		size = UDim2.fromOffset(220, 56),
		order = 1,
		onClick = function()
			if sending or category == nil then
				return
			end
			sending = true
			status.TextColor3 = C.bone300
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
			local text, sent = SliceViews.feedbackResult(result)
			status.TextColor3 = if sent then C.moss400 else C.rose400
			status.Text = text
			if sent then
				box.Text = ""
				category = nil
			end
			refresh()
		end,
	})
	local done = Kit.button({
		parent = actions,
		text = "Close",
		size = UDim2.fromOffset(180, 56),
		order = 2,
		onClick = finish,
	})
	refresh()
	Kit.focus(done.button)
end

return FeedbackPanel
