--!strict
-- The Rewards book's retention list (UX/RetentionView): the account Level + XP tube with the next
-- level milestone, then TODAY (first Keep / first top finish of the day, the daily reward,
-- playtime), DAILY and WEEKLY challenges as paper slips with progress and CLAIM. Built once per
-- open from query.hub (no per-frame work); a CLAIM is an intent the server re-checks, then the
-- book redraws from the refreshed state. Progression art is not uploaded yet: every icon is the
-- Ink fallback named in RetentionView.ART until its imageId is filled in.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local NativePrompts = require(UX:WaitForChild("NativePrompts"))
local PassBookView = require(UX:WaitForChild("PassBookView"))
local RetentionView = require(UX:WaitForChild("RetentionView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local NativePromptController =
	require(UI.Parent:WaitForChild("Controllers"):WaitForChild("NativePromptController"))
local CodesPanel = require(UI.Screens:WaitForChild("CodesPanel")) -- redeem a promo code

local RetentionPanel = {}

export type Hooks = {
	root: GuiObject, -- where toasts land
	refresh: () -> (), -- re-query the Hub state
	reopen: () -> (), -- redraw the book (only if it is still the open one)
	openPass: (() -> ())?, -- the Battle Pass book (the door below shows only with a running pass)
}

local ROW_HEIGHT = 66
local ACTION_WIDTH = 150

local function iconFor(key: string): Icons.Name
	local entry = RetentionView.ART[key]
	return (if entry then entry.fallback else "rewards") :: Icons.Name
end

local function accountCard(parent: Instance, account: RetentionView.Account, order: number)
	local shape = Shapes.new({
		kind = "panel",
		material = "paperRaised",
		parent = parent,
		size = UDim2.new(1, -8, 0, if account.next then 104 else 84),
		name = "Account",
		plate = "s",
		padding = 12,
		order = order,
	})
	local hex = Pieces.levelHex(shape.content, account.level, 56)
	hex.Position = UDim2.fromOffset(0, 0)
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromOffset(72, 0)
	column.Size = UDim2.new(1, -72, 1, 0)
	column.Parent = shape.content
	Pieces.list(column, 4, false).VerticalAlignment = Enum.VerticalAlignment.Top
	Type.label({
		parent = column,
		text = account.levelText,
		role = Theme.type.section,
		color = Theme.text.onPaper,
		order = 1,
	})
	local _, setTube = Pieces.tube(column, UDim2.new(1, -8, 0, 12), Theme.accent.xp, 2)
	setTube(account.fraction)
	Type.label({
		parent = column,
		text = account.xpText,
		role = Theme.type.caption,
		color = Theme.text.onPaperSecondary,
		order = 3,
	})
	if account.next then
		Type.label({
			parent = column,
			text = "Next: " .. account.next,
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			order = 4,
			wrap = true,
		})
	end
end

-- The door to the Battle Pass book: one quiet paper slip, shown only while the server reports a
-- running pass. No timer, no pressure; "N rewards ready" is a fact, not a nudge. Returns the button.
local function passDoor(
	parent: Instance,
	entry: PassBookView.Entry,
	order: number,
	open: () -> ()
): GuiObject
	local shape = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = parent,
		size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		name = "PassDoor",
		plate = "s",
		padding = 10,
		order = order,
	})
	local icon = Icons.new("rewards", 30, shape.content, Theme.text.onPaper)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0, 0.5)
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(42, 0)
	text.Size = UDim2.new(1, -(42 + ACTION_WIDTH + 8), 1, 0)
	text.Parent = shape.content
	Pieces.list(text, 2, false)
	Type.label({
		parent = text,
		text = entry.title,
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		scaled = true,
		order = 1,
	})
	Type.label({
		parent = text,
		text = if entry.countdown then entry.line .. " · " .. entry.countdown else entry.line,
		role = Theme.type.caption,
		color = Theme.text.onPaperSecondary,
		scaled = true,
		order = 2,
	})
	local button = Controls.button({
		parent = shape.content,
		text = entry.button,
		style = if entry.ready > 0 then "candle" else "paper",
		small = true,
		size = UDim2.fromOffset(120, 42),
		position = UDim2.fromScale(1, 0.5),
		anchor = Vector2.new(1, 0.5),
		name = "OpenPass",
		onClick = open,
	})
	return button.button
end

-- One quiet paper slip that offers a Roblox-native prompt (notifications). Same shape as the pass
-- door; the prompt is Roblox's own UI. Returns the button.
local function promptDoor(
	parent: Instance,
	title: string,
	line: string,
	buttonText: string,
	order: number,
	onClick: () -> (),
	iconName: Icons.Name?
): GuiObject
	local shape = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = parent,
		size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		name = "NotifyDoor",
		plate = "s",
		padding = 10,
		order = order,
	})
	local icon = Icons.new(iconName or "bell", 30, shape.content, Theme.text.onPaper)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0, 0.5)
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(42, 0)
	text.Size = UDim2.new(1, -(42 + ACTION_WIDTH + 8), 1, 0)
	text.Parent = shape.content
	Pieces.list(text, 2, false)
	Type.label({
		parent = text,
		text = title,
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		scaled = true,
		order = 1,
	})
	Type.label({
		parent = text,
		text = line,
		role = Theme.type.caption,
		color = Theme.text.onPaperSecondary,
		order = 2,
	})
	local button = Controls.button({
		parent = shape.content,
		text = buttonText,
		style = "paper",
		small = true,
		size = UDim2.fromOffset(120, 42),
		position = UDim2.fromScale(1, 0.5),
		anchor = Vector2.new(1, 0.5),
		name = "NotifyOptIn",
		onClick = onClick,
	})
	return button.button
end

-- The Membership tiles' Roblox-native action, when it replaces CLAIM: a non-member joins the group
-- (GroupService prompt), a player without Premium sees Roblox's Premium prompt. Nil = keep CLAIM.
type NativeAction = { text: string, name: string, run: () -> () }

local function memberAction(row: RetentionView.Row): NativeAction?
	if row.state ~= "claim" then
		return nil
	end
	if row.id == RetentionView.GROUP_ROW then
		local action = NativePrompts.groupAction({
			enabled = true, -- the row exists only while the Hub reports group rewards live
			groupId = NativePromptController.groupId(),
			member = NativePromptController.groupMember(),
			claimed = false,
		})
		if action == "join" then
			return {
				text = "Join group",
				name = "JoinGroup",
				run = NativePromptController.promptJoinGroup,
			}
		end
	elseif row.id == RetentionView.PREMIUM_ROW then
		local action = NativePrompts.premiumAction({
			enabled = true,
			premium = NativePromptController.isPremium(),
			claimed = false,
		})
		if action == "subscribe" then
			return {
				text = "Get Premium",
				name = "GetPremium",
				run = NativePromptController.promptPremium,
			}
		end
	end
	return nil
end

local function header(parent: Instance, section: RetentionView.Section, order: number)
	local row = Instance.new("Frame")
	row.Name = "Header_" .. section.id
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -8, 0, 28)
	row.LayoutOrder = order
	row.Parent = parent
	Type.label({
		parent = row,
		text = section.title,
		role = Theme.type.section,
		color = Theme.text.onNight,
		box = UDim2.fromScale(0.6, 1),
	})
	if section.note then
		Type.label({
			parent = row,
			text = section.note,
			role = Theme.type.caption,
			color = Theme.text.onNightSecondary,
			align = Enum.TextXAlignment.Right,
			box = UDim2.fromScale(0.4, 1),
			position = UDim2.fromScale(1, 0),
			anchor = Vector2.new(1, 0),
		})
	end
end

-- One slip. Returns its CLAIM button (for focus) when it has one.
local function slip(
	parent: Instance,
	row: RetentionView.Row,
	order: number,
	hooks: Hooks
): GuiObject?
	local shape = Shapes.new({
		kind = "slip",
		material = if row.state == "claimed" or row.state == "done" then "paper" else "paperRaised",
		parent = parent,
		size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		name = "Row_" .. row.id,
		plate = "s",
		padding = 10,
		order = order,
	})
	local content = shape.content
	local image = RetentionView.iconImage(row.art)
	if image then
		-- The uploaded progression art (RetentionView.ART); until then the Ink icon below.
		local art = Instance.new("ImageLabel")
		art.Name = "RowArt"
		art.BackgroundTransparency = 1
		art.AnchorPoint = Vector2.new(0, 0.5)
		art.Position = UDim2.fromScale(0, 0.5)
		art.Size = UDim2.fromOffset(32, 32)
		art.Image = image
		art.ScaleType = Enum.ScaleType.Fit
		art.Parent = content
	else
		local icon = Icons.new(iconFor(row.art), 30, content, Theme.text.onPaper)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.fromScale(0, 0.5)
	end
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(42, 0)
	text.Size = UDim2.new(1, -(42 + ACTION_WIDTH + 8), 1, 0)
	text.Parent = content
	Pieces.list(text, 2, false)
	Type.label({
		parent = text,
		text = row.title,
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		scaled = true,
		order = 1,
	})
	if row.detail then
		Type.label({
			parent = text,
			text = row.detail,
			role = Theme.type.caption,
			color = Theme.text.onPaperSecondary,
			order = 2,
		})
	end
	local action = Instance.new("Frame")
	action.Name = "Action"
	action.BackgroundTransparency = 1
	action.AnchorPoint = Vector2.new(1, 0.5)
	action.Position = UDim2.fromScale(1, 0.5)
	action.Size = UDim2.new(0, ACTION_WIDTH, 1, 0)
	action.Parent = content
	Pieces.list(action, 4, false, Enum.HorizontalAlignment.Right)
	local native = memberAction(row)
	if native then
		local button = Controls.button({
			parent = action,
			text = native.text,
			style = "candle",
			small = true,
			size = UDim2.fromOffset(120, 42),
			name = native.name,
			onClick = native.run,
		})
		return button.button
	elseif row.state == "claim" and row.intent then
		local intent = row.intent :: string
		local payload = row.payload or {}
		local button = Controls.button({
			parent = action,
			text = "Claim",
			style = "candle",
			small = true,
			size = UDim2.fromOffset(120, 42),
			name = "Claim",
			onClick = function()
				local result = Session.request(intent, payload)
				if result.ok then
					Pieces.toast(hooks.root, "success", RetentionView.claimedText(row.id))
				else
					Pieces.toast(hooks.root, "error", RetentionView.claimError(row.id, result.code))
				end
				hooks.refresh()
				task.delay(0.3, hooks.reopen)
			end,
		})
		return button.button
	elseif row.state == "claimed" or row.state == "done" then
		Pieces.stamp({
			parent = action,
			text = if row.state == "claimed" then "Claimed" else "Done",
			tone = "success",
			size = 14,
			icon = "check",
		})
	elseif row.state == "progress" then
		if row.progressText then
			Type.label({
				parent = action,
				text = row.progressText,
				role = Theme.type.hudLabel,
				color = Theme.text.onPaper,
				align = Enum.TextXAlignment.Right,
				box = UDim2.fromOffset(ACTION_WIDTH, 18),
				order = 1,
			})
		end
		local _, setTube =
			Pieces.tube(action, UDim2.fromOffset(ACTION_WIDTH - 20, 10), Theme.accent.xp, 2)
		setTube(row.fraction or 0)
		if row.note then
			Type.label({
				parent = action,
				text = row.note,
				role = Theme.type.caption,
				color = Theme.text.onPaperMuted,
				align = Enum.TextXAlignment.Right,
				box = UDim2.fromOffset(ACTION_WIDTH, 16),
				order = 3,
			})
		end
	elseif row.note then
		Type.label({
			parent = action,
			text = row.note,
			role = Theme.type.caption,
			color = Theme.text.onPaperMuted,
			align = Enum.TextXAlignment.Right,
			box = UDim2.fromOffset(ACTION_WIDTH, 18),
		})
	end
	return nil
end

-- Fills `body` (the book's scrolling body). Returns the first CLAIM button, if any, for focus.
function RetentionPanel.render(body: ScrollingFrame, state: any, hooks: Hooks): GuiObject?
	local view = RetentionView.build(state)
	local layout = Pieces.list(body, 10, false)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = body
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if view.account then
		accountCard(body, view.account, nextOrder())
	end
	local first: GuiObject? = nil
	local door: GuiObject? = nil
	local entry = PassBookView.entry(state, nil, Session.serverNow())
	local openPass = hooks.openPass
	if entry and openPass then
		door = passDoor(body, entry, nextOrder(), openPass)
	end
	for _, section in view.sections do
		header(body, section, nextOrder())
		for _, row in section.rows do
			local claim = slip(body, row, nextOrder(), hooks)
			first = first or claim
		end
	end
	-- Roblox's notification opt-in, offered here on the player's own press (the automatic offer
	-- waits for a finished match; see NativePromptController). Hidden unless Roblox allows it.
	if NativePromptController.optInVisible() then
		promptDoor(
			body,
			"Get notified",
			"Roblox can tell you when the next night begins.",
			"Turn on",
			nextOrder(),
			NativePromptController.promptOptIn
		)
	end
	-- Promo codes (Screens/CodesPanel): the server decides which codes exist and what they pay;
	-- a redemption refreshes the Hub so the wallet shows the new Coins at once.
	promptDoor(
		body,
		"Codes",
		"Have a SPOOKSIDE code? Redeem it here.",
		"Enter code",
		nextOrder(),
		function()
			CodesPanel.open(hooks.refresh)
		end,
		"coin"
	)
	-- What Roblox now allows (membership, opt-in) is learned off the UI thread; the book redraws
	-- only when an answer changed something.
	local stop = NativePromptController.onChanged(hooks.reopen)
	body.Destroying:Connect(stop)
	task.spawn(function()
		NativePromptController.refreshGroup()
		NativePromptController.refreshOptIn()
	end)
	if view.empty then
		Type.label({
			parent = body,
			text = view.empty,
			role = Theme.type.body,
			color = Theme.text.onNightSecondary,
			wrap = true,
			order = nextOrder(),
		})
	end
	return first or door
end

return table.freeze(RetentionPanel)
