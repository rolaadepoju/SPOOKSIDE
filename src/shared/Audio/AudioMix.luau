--!strict
-- The sound-group mix (docs/audio/AUDIO_RUNTIME.md): SoundService.Master holds Music, SFX,
-- Ambience and UI, and each group's volume comes from its own Settings slider times Master.
--
-- Pure: the client (Audio/AudioPlayer) applies these numbers to the SoundGroups. The master factor
-- is folded into every child group and the Master group itself stays at 1, so the result is the
-- same whether or not the engine compounds nested SoundGroup volumes.

local ControlSettings = require(script.Parent.Parent.Input.ControlSettings)

export type Group = "Music" | "SFX" | "Ambience" | "UI"
export type Volumes = { Master: number, Music: number, SFX: number, Ambience: number, UI: number }

local AudioMix = {}

AudioMix.MASTER = "Master"
AudioMix.GROUPS = table.freeze({ "Music", "SFX", "Ambience", "UI" } :: { Group })

-- Settings key (ControlSettings, the Settings panel's sliders) for each group.
AudioMix.SETTING = table.freeze({
	Master = "MasterVolume", -- "Master"
	Music = "MusicVolume", -- "Music"
	SFX = "SfxVolume", -- "Sound effects"
	Ambience = "AmbienceVolume", -- "Ambience"
	UI = "UiVolume", -- "Menu sounds"
} :: { [string]: string })

-- An authored cue's bus (e.g. Maps/<map>/Audio) to its group. Unknown buses fall back to SFX.
local BUS: { [string]: Group } = {
	music = "Music",
	sfx = "SFX",
	ambience = "Ambience",
	ui = "UI",
}

function AudioMix.isGroup(name: string): boolean
	return table.find(AudioMix.GROUPS, name :: any) ~= nil
end

function AudioMix.groupForBus(bus: string?): Group
	return (bus and BUS[string.lower(bus)]) or "SFX"
end

-- Every group's effective volume: own slider x Master. Master itself is reported as 1 (see top).
function AudioMix.volumes(settings: { [string]: any }?): Volumes
	local clean = ControlSettings.sanitize(settings or {}) :: any
	local function get(key: string): number
		local value = clean[key]
		return if typeof(value) == "number" then math.clamp(value, 0, 1) else 1
	end
	local master = get(AudioMix.SETTING.Master)
	return {
		Master = 1,
		Music = master * get(AudioMix.SETTING.Music),
		SFX = master * get(AudioMix.SETTING.SFX),
		Ambience = master * get(AudioMix.SETTING.Ambience),
		UI = master * get(AudioMix.SETTING.UI),
	}
end

return table.freeze(AudioMix)
