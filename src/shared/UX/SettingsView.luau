--!strict
-- The Settings sheet's rows (HUB_MINIMUM_SLICE §3, F-04, F-16): every row is a real setting the
-- game applies (Input/ControlSettings is the schema the server sanitizes and saves). Steppers and
-- toggles instead of drag sliders, so keyboard, touch and gamepad all work the same. Pure: the
-- client panel draws these rows; nothing here saves anything.

local Shared = script.Parent.Parent
local ControlSettings = require(Shared.Input.ControlSettings)

local SettingsView = {}

export type Kind = "volume" | "toggle" | "unit" | "scale" | "choice"

export type Row = {
	key: string,
	label: string,
	kind: Kind,
	section: string,
	min: number?,
	max: number?,
	step: number?,
	choices: { string }?,
	touchOnly: boolean?,
}

SettingsView.ROWS = table.freeze({
	{
		key = "MasterVolume",
		label = "Master volume",
		kind = "volume",
		section = "Sound",
		min = 0,
		max = 1,
		step = 0.1,
	},
	{
		key = "MusicVolume",
		label = "Music",
		kind = "volume",
		section = "Sound",
		min = 0,
		max = 1,
		step = 0.1,
	},
	{
		key = "SfxVolume",
		label = "Sound effects",
		kind = "volume",
		section = "Sound",
		min = 0,
		max = 1,
		step = 0.1,
	},
	{
		key = "AmbienceVolume",
		label = "Ambience",
		kind = "volume",
		section = "Sound",
		min = 0,
		max = 1,
		step = 0.1,
	},
	{
		key = "UiVolume",
		label = "Menu sounds",
		kind = "volume",
		section = "Sound",
		min = 0,
		max = 1,
		step = 0.1,
	},
	{ key = "ReducedMotion", label = "Reduced motion", kind = "toggle", section = "Comfort" },
	{
		key = "ReducedCameraMotion",
		label = "Reduced camera motion",
		kind = "toggle",
		section = "Comfort",
	},
	{
		key = "CameraShake",
		label = "Camera shake",
		kind = "unit",
		section = "Comfort",
		min = 0,
		max = 1,
		step = 0.1,
	},
	{ key = "ReducedFlash", label = "Reduced flash", kind = "toggle", section = "Comfort" },
	{
		key = "UIScale",
		label = "Interface size",
		kind = "scale",
		section = "Display",
		min = 0.8,
		max = 1.4,
		step = 0.1,
	},
	{
		key = "ShowOthersFlair",
		label = "Others' names and titles",
		kind = "toggle",
		section = "Display",
	},
	{
		key = "MobileButtonSize",
		label = "Touch button size",
		kind = "choice",
		section = "Display",
		choices = { "small", "default", "large" },
		touchOnly = true,
	},
} :: { Row })

local CHOICE_LABELS: { [string]: string } =
	{ small = "Small", default = "Default", large = "Large" }

-- The value as the row shows it ("80%", "On", "Large").
function SettingsView.format(row: Row, value: any): string
	if row.kind == "toggle" then
		return if value == true then "On" else "Off"
	elseif row.kind == "choice" then
		return CHOICE_LABELS[value] or tostring(value)
	end
	local number = if typeof(value) == "number" then value else 0
	return string.format("%d%%", math.floor(number * 100 + 0.5))
end

-- The next value one step in `direction` (-1 / +1), clamped to the schema's range.
function SettingsView.step(row: Row, value: any, direction: number): any
	if row.kind == "toggle" then
		return not (value == true)
	elseif row.kind == "choice" then
		local choices = row.choices :: { string }
		local at = table.find(choices, value) or 1
		return choices[math.clamp(at + direction, 1, #choices)]
	end
	local step = row.step or 0.1
	local number = if typeof(value) == "number" then value else 0
	local next = math.floor((number + direction * step) / step + 0.5) * step
	return math.clamp(next, row.min or 0, row.max or 1)
end

-- The rows for this device (touch-only rows only where touch is the input).
function SettingsView.rows(touch: boolean): { Row }
	local rows = {}
	for _, row in SettingsView.ROWS do
		if not row.touchOnly or touch then
			table.insert(rows, row)
		end
	end
	return rows
end

-- The values the sheet starts from: the saved settings with the schema's defaults filled in.
function SettingsView.values(saved: { [string]: any }?): { [string]: any }
	return ControlSettings.sanitize(saved or {}) :: any
end

-- Touch button scale for MobileButtonSize (UX/UiLayout.hud keeps every size above its minimum).
SettingsView.BUTTON_SCALE = table.freeze({ small = 0.85, default = 1, large = 1.2 })

return table.freeze(SettingsView)
