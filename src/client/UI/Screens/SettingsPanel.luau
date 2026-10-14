--!strict
-- Settings essentials for the slice (HUB_MINIMUM_SLICE §3, F-04, F-16): volumes (Master, Music,
-- SFX, Ambience, UI), accessibility (Reduced Motion, Reduced Camera Motion, Reduced Flash, camera
-- shake), UI scale. Steppers instead of drag sliders so keyboard, touch and gamepad all work the
-- same. Changes preview at once and are saved when the panel closes (server-clamped). FEEDBACK opens
-- the player feedback form (FeedbackPanel) after saving.

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local FeedbackPanel = require(script.Parent.FeedbackPanel)

local C = Theme.color

local SettingsPanel = {}

type Row = { key: string, label: string, kind: "volume" | "toggle" | "scale" | "unit" }

local ROWS: { Row } = {
	{ key = "MasterVolume", label = "Master volume", kind = "volume" },
	{ key = "MusicVolume", label = "Music", kind = "volume" },
	{ key = "SfxVolume", label = "Sound effects", kind = "volume" },
	{ key = "AmbienceVolume", label = "Ambience", kind = "volume" },
	{ key = "UiVolume", label = "Menu sounds", kind = "volume" },
	{ key = "ReducedMotion", label = "Reduced motion", kind = "toggle" },
	{ key = "ReducedCameraMotion", label = "Reduced camera motion", kind = "toggle" },
	{ key = "CameraShake", label = "Camera shake", kind = "unit" },
	{ key = "ReducedFlash", label = "Reduced flash", kind = "toggle" },
	{ key = "UIScale", label = "Interface size", kind = "scale" },
}

local DEFAULTS: { [string]: any } = {
	MasterVolume = 1,
	MusicVolume = 0.8,
	SfxVolume = 1,
	AmbienceVolume = 0.8,
	UiVolume = 1,
	ReducedMotion = false,
	ReducedCameraMotion = false,
	CameraShake = 1,
	ReducedFlash = false,
	UIScale = 1,
}

local open: ScreenGui? = nil

local function valueText(row: Row, value: any): string
	if row.kind == "toggle" then
		return if value then "On" else "Off"
	elseif row.kind == "scale" then
		return string.format("%d%%", math.floor(value * 100 + 0.5))
	end
	return string.format("%d%%", math.floor(value * 100 + 0.5))
end

function SettingsPanel.close()
	local gui = open
	open = nil
	Kit.closeModal("settings")
	if gui then
		gui:Destroy()
	end
end

function SettingsPanel.isOpen(): boolean
	return open ~= nil
end

function SettingsPanel.open(onClosed: (() -> ())?)
	SettingsPanel.close()
	local values = Session.settings()
	for key, default in DEFAULTS do
		if values[key] == nil then
			values[key] = default
		end
	end
	local gui = Kit.screen("SpooksideSettings", 60)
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
	Kit.openModal("settings", finish, root)
	local scrim = Instance.new("Frame")
	scrim.BackgroundColor3 = C.ink950
	scrim.BackgroundTransparency = 0.3
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = root
	-- Fits the screen: the reference canvas is only ~650 px tall on a phone in landscape, so the
	-- card takes the height available (up to 700) and the rows scroll.
	local holder, face = Kit.card({
		parent = root,
		size = UDim2.new(0, 720, 1, -48),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		fill = C.plum800,
		name = "Settings",
	})
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(720, 700)
	cap.Parent = holder
	Kit.padding(face, 32)
	Kit.list(face, 10)
	Kit.text({
		parent = face,
		text = "Settings",
		size = Theme.size.displayL,
		font = Theme.font.display,
		color = C.bone100,
		order = 0,
	})
	local rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.Size = UDim2.new(1, 0, 1, -150)
	rows.CanvasSize = UDim2.new()
	rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rows.ScrollingDirection = Enum.ScrollingDirection.Y
	rows.ScrollBarThickness = 6
	rows.ScrollBarImageColor3 = C.moon200
	rows.LayoutOrder = 1
	rows.Parent = face
	Kit.list(rows, 6).VerticalAlignment = Enum.VerticalAlignment.Top
	for index, row in ROWS do
		local line = Instance.new("Frame")
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, -12, 0, 48) -- clear of the scroll bar
		line.LayoutOrder = index
		line.Parent = rows
		Kit.text({
			parent = line,
			text = row.label,
			size = Theme.size.bodyM,
			box = UDim2.fromScale(0.55, 1),
		})
		local valueLabel = Kit.text({
			parent = line,
			text = valueText(row, values[row.key]),
			size = Theme.size.bodyM,
			font = Theme.font.uiBold,
			color = C.candle400,
			align = Enum.TextXAlignment.Center,
			box = UDim2.new(0, 90, 1, 0),
			position = UDim2.new(0.55, 54, 0, 0),
		})
		local function set(value: any)
			values[row.key] = value
			valueLabel.Text = valueText(row, value)
			Session.applySettings(values)
		end
		if row.kind == "toggle" then
			Kit.button({
				parent = line,
				text = "Switch",
				size = UDim2.fromOffset(110, 44),
				position = UDim2.new(1, -110, 0, 2),
				onClick = function()
					set(not values[row.key])
				end,
			})
		else
			local step = if row.kind == "scale" then 0.1 else 0.1
			local low = if row.kind == "scale" then 0.8 else 0
			local high = if row.kind == "scale" then 1.4 else 1
			Kit.button({
				parent = line,
				text = "−",
				size = UDim2.fromOffset(48, 44),
				position = UDim2.new(0.55, 0, 0, 2),
				onClick = function()
					set(math.clamp(math.floor((values[row.key] - step) * 10 + 0.5) / 10, low, high))
				end,
			})
			Kit.button({
				parent = line,
				text = "+",
				size = UDim2.fromOffset(48, 44),
				position = UDim2.new(0.55, 150, 0, 2),
				onClick = function()
					set(math.clamp(math.floor((values[row.key] + step) * 10 + 0.5) / 10, low, high))
				end,
			})
		end
	end
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 60)
	actions.LayoutOrder = 2
	actions.Parent = face
	Kit.list(actions, 16, true, Enum.HorizontalAlignment.Center)
	local done = Kit.button({
		parent = actions,
		text = "Done",
		kind = "primary",
		size = UDim2.fromOffset(220, 56),
		order = 1,
		onClick = finish,
	})
	Kit.button({
		parent = actions,
		text = "Feedback",
		size = UDim2.fromOffset(180, 56),
		order = 2,
		name = "Feedback",
		onClick = function()
			Session.saveSettings(values)
			SettingsPanel.close()
			FeedbackPanel.open(onClosed)
		end,
	})
	Kit.focus(done.button)
end

return SettingsPanel
