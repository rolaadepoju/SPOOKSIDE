--!strict
-- Settings (ST-01): a night sheet of real settings (UX/SettingsView rows over the
-- Input/ControlSettings schema): volumes (Master, Music, Sound effects, Ambience, Menu sounds),
-- comfort (Reduced motion, Reduced camera motion, Camera shake, Reduced flash), Interface size and,
-- on touch devices, the touch button size. − / + steppers and On/Off toggles work the same on
-- keyboard, touch and gamepad. Changes preview at once and are saved when the sheet closes (DONE or
-- B), clamped by the server. FEEDBACK saves, then opens the feedback form. WHAT'S NEW (only when
-- the caller passes it: the Yard and the Hub) saves, then reopens the launch panel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsView = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("SettingsView")
)
local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local ChatShade = require(script.Parent.Parent.ChatShade)
local Session = require(script.Parent.Parent.Session)
local Ink = script.Parent.Parent:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Glyphs = require(Ink.Glyphs)
local Motion = require(Ink.Motion)
local FeedbackPanel = require(script.Parent.FeedbackPanel)

local SettingsPanel = {}

local open: ScreenGui? = nil
local openSheet: GuiObject? = nil
local openScrim: Frame? = nil
-- The docked chat window sits over the left of this centred sheet on smaller PC windows and took
-- its clicks (live check 2026-10-22: the left half of WHAT'S NEW did nothing), so the sheet holds
-- UI/ChatShade while it is open.
local releaseChat: (() -> ())? = nil

function SettingsPanel.close()
	local gui = open
	open = nil
	Kit.closeModal("settings")
	local release = releaseChat
	releaseChat = nil
	if release then
		release()
	end
	if gui then
		-- Ink wipes back over the sheet and the scrim lifts, then the layer is gone.
		Motion.dismiss(gui, openSheet, "settings", openScrim)
	end
end

function SettingsPanel.isOpen(): boolean
	return open ~= nil
end

local function row(
	parent: Instance,
	spec: SettingsView.Row,
	values: { [string]: any },
	order: number,
	apply: () -> ()
): GuiObject
	local line = Instance.new("Frame")
	line.Name = spec.key
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, -12, 0, 56) -- clear of the scroll bar
	line.LayoutOrder = order
	line.Parent = parent
	Type.label({
		parent = line,
		text = spec.label,
		role = Theme.type.body,
		color = Theme.text.onNight,
		box = UDim2.fromScale(0.5, 1),
	})
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.BorderSizePixel = 0
	divider.BackgroundColor3 = Theme.line.moon
	divider.BackgroundTransparency = Theme.alpha.moonLine
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.fromScale(0, 1)
	divider.Parent = line
	if spec.kind == "toggle" then
		-- The state is written (On / Off), never colour alone.
		local button: Controls.Button
		button = Controls.button({
			parent = line,
			text = SettingsView.format(spec, values[spec.key]),
			style = if values[spec.key] == true then "candle" else "quiet",
			size = UDim2.fromOffset(120, 44),
			position = UDim2.fromScale(1, 0.5),
			anchor = Vector2.new(1, 0.5),
			name = "Toggle",
			small = true,
			onClick = function()
				values[spec.key] = SettingsView.step(spec, values[spec.key], 1)
				button.setText(SettingsView.format(spec, values[spec.key]))
				button.setStyle(if values[spec.key] == true then "candle" else "quiet")
				apply()
			end,
		})
		return button.button
	end
	local box = Instance.new("Frame")
	box.Name = "Stepper"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromOffset(260, 48)
	box.AnchorPoint = Vector2.new(1, 0.5)
	box.Position = UDim2.fromScale(1, 0.5)
	box.Parent = line
	local readout = Type.label({
		parent = box,
		text = SettingsView.format(spec, values[spec.key]),
		role = Theme.type.currency,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -112, 1, 0),
		position = UDim2.fromOffset(56, 0),
		name = "Value",
	})
	local function change(direction: number)
		values[spec.key] = SettingsView.step(spec, values[spec.key], direction)
		readout.Text = SettingsView.format(spec, values[spec.key])
		apply()
	end
	local minus = Controls.button({
		parent = box,
		text = "−",
		style = "quiet",
		size = UDim2.fromOffset(48, 48),
		name = "Minus",
		onClick = function()
			change(-1)
		end,
	})
	local plus = Controls.button({
		parent = box,
		text = "+",
		style = "quiet",
		size = UDim2.fromOffset(48, 48),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		name = "Plus",
		onClick = function()
			change(1)
		end,
	})
	minus.button.NextSelectionRight = plus.button
	plus.button.NextSelectionLeft = minus.button
	return plus.button
end

export type Extras = {
	whatsNew: (() -> ())?, -- reopens What's New (Screens/Hub/WhatsNewBook)
}

function SettingsPanel.open(onClosed: (() -> ())?, extras: Extras?)
	SettingsPanel.close()
	local values = SettingsView.values(Session.settings())
	local gui = Kit.screen("SpooksideSettings", Theme.layer.settings)
	open = gui
	-- Saves what is shown and closes (DONE, or B on a gamepad: a preview is never left unsaved).
	local function finish()
		Session.saveSettings(values)
		SettingsPanel.close()
		if onClosed then
			onClosed()
		end
	end
	local root = Kit.root(gui)
	openScrim = Kit.backdrop(root, Theme.alpha.scrimMenu)
	local canvas = Kit.canvas(root)
	local height = math.min(720, canvas.h - 32)
	local sheet = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = root,
		size = UDim2.fromOffset(math.min(760, canvas.w - 32), height),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Settings",
		plate = "night",
		padding = 28,
	})
	sheet.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	openSheet = sheet.holder
	Kit.openModal("settings", finish, sheet.holder)
	releaseChat = ChatShade.hold()
	Type.label({
		parent = sheet.content,
		text = "Settings",
		role = Theme.type.screen,
		color = Theme.text.onNight,
		box = UDim2.new(1, 0, 0, 36),
	})
	local glyph = Glyphs.cap(sheet.content, "back", 26, true)
	glyph.holder.AnchorPoint = Vector2.new(1, 0)
	glyph.holder.Position = UDim2.fromScale(1, 0)

	local rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.Position = UDim2.fromOffset(0, 48)
	rows.Size = UDim2.new(1, 0, 1, -48 - 76)
	rows.CanvasSize = UDim2.new()
	rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rows.ScrollingDirection = Enum.ScrollingDirection.Y
	rows.ScrollBarThickness = 6
	rows.ScrollBarImageColor3 = Theme.text.onNightSecondary
	rows.Selectable = false
	rows.Parent = sheet.content
	Pieces.list(rows, 2, false).VerticalAlignment = Enum.VerticalAlignment.Top

	local function apply()
		Session.applySettings(values) -- preview at once; saved on close
	end
	local order = 0
	local section = ""
	for _, spec in SettingsView.rows(Glyphs.mode() == "touch") do
		if spec.section ~= section then
			section = spec.section
			order += 1
			Type.label({
				parent = rows,
				text = section,
				role = Theme.type.section,
				color = Theme.text.onNightSecondary,
				box = UDim2.new(1, 0, 0, 36),
				alignY = Enum.TextYAlignment.Bottom,
				order = order,
			})
		end
		order += 1
		row(rows, spec, values, order, apply)
	end

	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 60)
	actions.AnchorPoint = Vector2.new(0, 1)
	actions.Position = UDim2.fromScale(0, 1)
	actions.Parent = sheet.content
	Pieces.list(actions, 16, true, Enum.HorizontalAlignment.Right)
	local feedback = Controls.button({
		parent = actions,
		text = "Feedback",
		style = "paper",
		size = UDim2.fromOffset(190, 56),
		order = 1,
		name = "Feedback",
		onClick = function()
			Session.saveSettings(values)
			SettingsPanel.close()
			FeedbackPanel.open(onClosed)
		end,
	})
	local done = Controls.button({
		parent = actions,
		text = "Done",
		style = "candle",
		size = UDim2.fromOffset(220, 56),
		order = 3,
		onClick = finish,
	})
	done.button.NextSelectionLeft = feedback.button
	feedback.button.NextSelectionRight = done.button
	local openWhatsNew = extras and extras.whatsNew
	if openWhatsNew then
		local whatsNew = Controls.button({
			parent = actions,
			text = "What's New",
			style = "paper",
			size = UDim2.fromOffset(200, 56),
			order = 0,
			name = "WhatsNew",
			onClick = function()
				Session.saveSettings(values)
				SettingsPanel.close()
				if onClosed then
					onClosed()
				end
				openWhatsNew()
			end,
		})
		whatsNew.button.NextSelectionRight = feedback.button
		feedback.button.NextSelectionLeft = whatsNew.button
	end
	Motion.panelIn(sheet.holder, "settings")
	local start = Focus.apply("ST-01", { rows = rows, done = done.button })
	Kit.focus(start or done.button)
end

return SettingsPanel
