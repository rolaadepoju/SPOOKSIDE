--!strict
-- Player control, camera and accessibility settings (CROSS_PLATFORM_REQUIREMENTS.md §2, §3, §7),
-- stored under Profile.Settings. Every value has a range; `sanitize` clamps whatever a client sent
-- (settings are cosmetic and comfort only, but they are still validated before saving).

export type Settings = {
	MouseSensitivity: number,
	GamepadSensitivity: number,
	TouchSensitivity: number,
	GamepadDeadzone: number, -- left and right stick inner deadzone
	InvertY: boolean,
	CameraZoom: number, -- preferred zoom, always inside CameraConfig's limits
	ReducedCameraMotion: boolean,
	CameraShake: number, -- 0..1 scale on impulses
	ReducedFlash: boolean,
	UIScale: number,
	MobileButtonSize: string, -- "small" | "default" | "large"
	Subtitles: boolean,
	Haptics: boolean,
	MasterVolume: number,
	MusicVolume: number,
	SfxVolume: number,
	AmbienceVolume: number,
	UiVolume: number,
	ReducedMotion: boolean, -- UI motion (stamps, slides, pulses); camera motion is separate
	ShowOthersFlair: boolean, -- other players' overhead nameplate and title in the Hub / Yard (shown by default)
}

local CameraConfig = require(script.Parent.CameraConfig)

type Range = { min: number, max: number, default: number }

local NUMBERS: { [string]: Range } = {
	MouseSensitivity = { min = 0.1, max = 3, default = 1 },
	GamepadSensitivity = { min = 0.1, max = 3, default = 1 },
	TouchSensitivity = { min = 0.1, max = 3, default = 1 },
	GamepadDeadzone = { min = 0.05, max = 0.4, default = 0.15 },
	CameraZoom = {
		min = CameraConfig.MIN_ZOOM,
		max = CameraConfig.MAX_ZOOM,
		default = CameraConfig.DEFAULT_ZOOM,
	},
	CameraShake = { min = 0, max = 1, default = 1 },
	UIScale = { min = 0.8, max = 1.4, default = 1 },
	MasterVolume = { min = 0, max = 1, default = 1 },
	MusicVolume = { min = 0, max = 1, default = 0.8 },
	SfxVolume = { min = 0, max = 1, default = 1 },
	AmbienceVolume = { min = 0, max = 1, default = 0.8 },
	UiVolume = { min = 0, max = 1, default = 1 },
}

local BOOLEANS: { [string]: boolean } = {
	InvertY = false,
	ReducedCameraMotion = false,
	ReducedFlash = false,
	Subtitles = false,
	Haptics = true,
	ReducedMotion = false,
	ShowOthersFlair = true,
}

local BUTTON_SIZES = { small = true, default = true, large = true }

local ControlSettings = {}

function ControlSettings.defaults(): Settings
	local settings: { [string]: any } = { MobileButtonSize = "default" }
	for key, range in NUMBERS do
		settings[key] = range.default
	end
	for key, value in BOOLEANS do
		settings[key] = value
	end
	return settings :: any
end

-- Builds valid settings from untrusted input: unknown keys dropped, wrong types defaulted,
-- numbers clamped (NaN rejected).
function ControlSettings.sanitize(input: unknown): Settings
	local settings: { [string]: any } = ControlSettings.defaults() :: any
	if typeof(input) ~= "table" then
		return settings :: any
	end
	local raw = input :: { [any]: any }
	for key, range in NUMBERS do
		local value = raw[key]
		if typeof(value) == "number" and value == value then
			settings[key] = math.clamp(value, range.min, range.max)
		end
	end
	for key in BOOLEANS do
		if typeof(raw[key]) == "boolean" then
			settings[key] = raw[key]
		end
	end
	if typeof(raw.MobileButtonSize) == "string" and BUTTON_SIZES[raw.MobileButtonSize] then
		settings.MobileButtonSize = raw.MobileButtonSize
	end
	return settings :: any
end

-- Applies the known keys present in `input` (validated like `sanitize`) over `current`. Keys this
-- module does not know (a future `Controls` block) are kept as stored, never wiped.
function ControlSettings.merge(current: unknown, input: unknown): { [string]: any }
	local merged: { [string]: any } = {}
	if typeof(current) == "table" then
		for key, value in current :: { [any]: any } do
			if typeof(key) == "string" then
				merged[key] = value
			end
		end
	end
	local base: { [string]: any } = ControlSettings.sanitize(merged) :: any
	for key, value in base do
		merged[key] = value
	end
	if typeof(input) ~= "table" then
		return merged
	end
	local clean: { [string]: any } = ControlSettings.sanitize(input) :: any
	for key in input :: { [any]: any } do
		if typeof(key) == "string" and clean[key] ~= nil then
			merged[key] = clean[key]
		end
	end
	return merged
end

-- Effective camera-impulse scale: Reduced Camera Motion removes impulses entirely.
function ControlSettings.impulseScale(settings: Settings): number
	return if settings.ReducedCameraMotion then 0 else settings.CameraShake
end

-- Look sensitivity for an input type, combining the platform default and the player setting.
function ControlSettings.lookSensitivity(settings: Settings, device: string): number
	local base = CameraConfig.SENSITIVITY[device] or 1
	local scale = if device == "gamepad"
		then settings.GamepadSensitivity
		elseif device == "touch" then settings.TouchSensitivity
		else settings.MouseSensitivity
	return base * scale
end

return table.freeze(ControlSettings)
