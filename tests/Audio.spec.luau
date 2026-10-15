--!strict
-- The audio runtime's pure parts (docs/audio/AUDIO_RUNTIME.md), headless: the SoundGroup mix from
-- the Settings sliders (Ambience follows its own slider, map buses land in their groups), the one
-- sound registry (every cue silent at id 0, hooks covered), the rate limits that keep sweeps and
-- bursts quiet, and the cue derivation from the pumpkin's and the match's replicated state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local AudioMix = require(Shared.Audio.AudioMix)
local CueThrottle = require(Shared.Audio.CueThrottle)
local MatchAudioCues = require(Shared.Audio.MatchAudioCues)
local PumpkinAudioCues = require(Shared.Audio.PumpkinAudioCues)
local SoundRegistry = require(Shared.Audio.SoundRegistry)
local ControlSettings = require(Shared.Input.ControlSettings)
local CrookedSuburbAudio = require(Shared.Maps.CrookedSuburb.Audio)
local FirstKnockAudio = require(Shared.Tutorial.FirstKnockAudio)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)

local YARD_HOOKS = { "Yard_Bell", "Yard_DoorWake", "Yard_DoorOpen", "Yard_Choose", "Yard_GateOpen" }

local function snap(overrides: { [string]: any }?): PumpkinAudioCues.Snapshot
	local made: { [string]: any } = { holder = 0, thrownBy = 0, thrownCharge = 0, fuse = 0 }
	for key, value in overrides or {} do
		made[key] = value
	end
	return PumpkinAudioCues.read(function(name: string)
		return made[name]
	end)
end

return {
	["mix: each group is its own slider times Master; Master itself stays at 1"] = function()
		local v = AudioMix.volumes({
			MasterVolume = 0.5,
			MusicVolume = 0.4,
			SfxVolume = 1,
			AmbienceVolume = 0.2,
			UiVolume = 0.6,
		})
		Expect.near(v.Master, 1, 1e-9)
		Expect.near(v.Music, 0.2, 1e-9)
		Expect.near(v.SFX, 0.5, 1e-9)
		Expect.near(v.Ambience, 0.1, 1e-9, "Ambience follows the Ambience slider, not SFX")
		Expect.near(v.UI, 0.3, 1e-9, "Menu sounds")
	end,

	["mix: Ambience never scales from Sound effects"] = function()
		local loudSfx = AudioMix.volumes({ SfxVolume = 1, AmbienceVolume = 0 })
		Expect.near(loudSfx.Ambience, 0, 1e-9)
		local quietSfx = AudioMix.volumes({ SfxVolume = 0, AmbienceVolume = 1 })
		Expect.near(quietSfx.Ambience, 1, 1e-9)
		Expect.near(quietSfx.SFX, 0, 1e-9)
	end,

	["mix: missing or invalid sliders take the Settings defaults, out-of-range values clamp"] = function()
		local defaults = ControlSettings.defaults() :: any
		local v = AudioMix.volumes(nil)
		Expect.near(v.Music, defaults.MasterVolume * defaults.MusicVolume, 1e-9)
		Expect.near(v.Ambience, defaults.MasterVolume * defaults.AmbienceVolume, 1e-9)
		local odd = AudioMix.volumes({ MasterVolume = 7, MusicVolume = -1, SfxVolume = 0 / 0 })
		Expect.near(odd.Music, 0, 1e-9)
		Expect.near(odd.SFX, defaults.SfxVolume, 1e-9, "NaN is rejected")
	end,

	["mix: every Settings volume slider drives exactly one group"] = function()
		local seen: { [string]: boolean } = {}
		for group, key in AudioMix.SETTING do
			Expect.truthy(group == AudioMix.MASTER or AudioMix.isGroup(group), group)
			Expect.falsy(seen[key], key .. " used twice")
			seen[key] = true
			Expect.truthy((ControlSettings.defaults() :: any)[key] ~= nil, key .. " is a setting")
		end
		Expect.equal(#AudioMix.GROUPS, 4)
	end,

	["mix: map buses land in their own groups (ambience is Ambience)"] = function()
		Expect.equal(AudioMix.groupForBus("music"), "Music")
		Expect.equal(AudioMix.groupForBus("sfx"), "SFX")
		Expect.equal(AudioMix.groupForBus("ambience"), "Ambience")
		Expect.equal(AudioMix.groupForBus("ui"), "UI")
		Expect.equal(AudioMix.groupForBus(nil), "SFX")
	end,

	["registry: every cue is silent until a human approves an upload (id 0)"] = function()
		for name, cue in SoundRegistry.CUES do
			Expect.equal(cue.id, 0, name .. " has no approved asset yet")
			Expect.truthy(SoundRegistry.silent(name), name)
			Expect.equal(SoundRegistry.uri(name), nil, name)
		end
		Expect.truthy(SoundRegistry.silent("No_Such_Cue"))
	end,

	["registry: every cue is well formed"] = function()
		for name, cue in SoundRegistry.CUES do
			Expect.truthy(AudioMix.isGroup(cue.group), name .. " group")
			Expect.truthy(cue.volume > 0 and cue.volume <= 1, name .. " volume")
			Expect.truthy(cue.pitch[1] <= cue.pitch[2] and cue.pitch[1] > 0, name .. " pitch")
			Expect.truthy(cue.gap >= 0, name .. " gap")
			if cue.rolloff then
				Expect.truthy(cue.spatial, name .. " rolloff only on spatial cues")
				Expect.truthy(cue.rolloff[1] < cue.rolloff[2], name .. " rolloff")
			end
			if cue.review == "GAP" then
				Expect.equal(cue.source, nil, name .. ": a GAP has no master")
			else
				Expect.truthy(cue.source ~= nil, name .. ": a reviewed cue names its master")
			end
			for _, other in cue.masks or {} do
				Expect.truthy(SoundRegistry.get(other) ~= nil, name .. " masks " .. other)
			end
		end
	end,

	["registry: the UI, progression, Yard and First Knock hooks all have cues"] = function()
		for _, name in
			{
				"UI_Hover",
				"UI_Focus",
				"UI_Press_Primary",
				"UI_Press_Secondary",
				"UI_Back",
				"UI_Tab",
				"UI_Ready",
				"UI_Paper_Open",
				"UI_Paper_Close",
				"UI_Stamp",
				"Mastery_CandleLit",
				"Mastery_CandleTen",
				"Roster_Unlock",
			}
		do
			Expect.equal(SoundRegistry.get(name) and SoundRegistry.get(name).group, "UI", name)
		end
		for _, hook in YARD_HOOKS do
			Expect.truthy(SoundRegistry.get(hook) ~= nil, hook)
		end
		for hook in FirstKnockAudio.HOOKS do
			local cue = SoundRegistry.get(hook)
			Expect.truthy(cue ~= nil, hook)
			Expect.equal(cue and cue.group, FirstKnockAudio.GROUPS[hook], hook .. " group")
		end
	end,

	["registry: hover is rate-limited as a sweep; focus has a gap"] = function()
		local hover = SoundRegistry.get("UI_Hover") :: SoundRegistry.Cue
		Expect.truthy(hover.burst ~= nil and hover.gap >= 0.05)
		Expect.truthy((SoundRegistry.get("UI_Focus") :: SoundRegistry.Cue).gap >= 0.1)
	end,

	["registry: every launch monster's ability has a cue"] = function()
		for _, monster in { "werewolf", "witch", "ghost", "skeleton" } do
			Expect.truthy(MonsterCatalog.get(monster) ~= nil, monster .. " in the catalog")
			local cue = SoundRegistry.abilityCue(monster)
			Expect.truthy(cue ~= nil and SoundRegistry.get(cue :: string) ~= nil, monster)
		end
		Expect.equal(SoundRegistry.abilityCue("coming_soon_1"), nil)
		Expect.equal(SoundRegistry.abilityCue(nil), nil)
	end,

	["registry: the Crooked Suburb slots name registry cues"] = function()
		for slot, entry in CrookedSuburbAudio do
			Expect.truthy(SoundRegistry.get(entry.cue) ~= nil, slot)
			Expect.truthy(entry.volume > 0 and entry.volume <= 1, slot)
		end
		local bed = SoundRegistry.get(CrookedSuburbAudio.ambience.cue) :: SoundRegistry.Cue
		Expect.equal(bed.group, "Ambience", "the bed plays under the Ambience slider")
		Expect.equal(
			(SoundRegistry.get(CrookedSuburbAudio.intro_sting.cue) :: SoundRegistry.Cue).group,
			"Music"
		)
	end,

	["throttle: a gap holds between two plays of one key"] = function()
		local s = CueThrottle.new()
		local rule = { gap = 0.1 }
		Expect.truthy(CueThrottle.allow(s, "a", 0, rule))
		Expect.falsy(CueThrottle.allow(s, "a", 0.05, rule))
		Expect.truthy(CueThrottle.allow(s, "b", 0.05, rule), "keys are independent")
		Expect.truthy(CueThrottle.allow(s, "a", 0.11, rule))
	end,

	["throttle: sweeping across a row of buttons goes quiet, a pause wakes it"] = function()
		local s = CueThrottle.new()
		local rule = { gap = 0.08, burst = 3, window = 0.6 }
		local played = 0
		-- A fast sweep: a new button every 0.1 s for 1.5 s.
		for step = 0, 15 do
			if CueThrottle.allow(s, "hover", step * 0.1, rule) then
				played += 1
			end
		end
		Expect.equal(played, 3, "only the first few hovers of a sweep sound")
		Expect.falsy(CueThrottle.allow(s, "hover", 1.6, rule), "still sweeping")
		Expect.truthy(CueThrottle.allow(s, "hover", 2.4, rule), "after a pause")
	end,

	["throttle: focus settles; only the latest mark is still current"] = function()
		local s = CueThrottle.new()
		local first = CueThrottle.mark(s, "focus")
		local second = CueThrottle.mark(s, "focus")
		Expect.falsy(CueThrottle.settled(s, "focus", first), "moved on")
		Expect.truthy(CueThrottle.settled(s, "focus", second))
		Expect.truthy(CueThrottle.SETTLE > 0 and CueThrottle.SETTLE < 0.2)
	end,

	["pumpkin: pickup, quick and charged throws, landing"] = function()
		local charged = KeepThePumpkin.CHARGED_THROW
		Expect.deepEqual(PumpkinAudioCues.diff(snap(), snap({ holder = 5 }), charged), {
			"Pumpkin_Pickup",
		})
		Expect.deepEqual(
			PumpkinAudioCues.diff(
				snap({ holder = 5 }),
				snap({ thrownBy = 5, thrownCharge = 0.2 }),
				charged
			),
			{ "Pumpkin_Throw" }
		)
		Expect.deepEqual(
			PumpkinAudioCues.diff(
				snap({ holder = 5 }),
				snap({ thrownBy = 5, thrownCharge = charged }),
				charged
			),
			{ "Pumpkin_ThrowHeavy" }
		)
		Expect.deepEqual(
			PumpkinAudioCues.diff(snap({ thrownBy = 5 }), snap(), charged),
			{ "Pumpkin_Impact" },
			"the throw landed"
		)
		Expect.deepEqual(
			PumpkinAudioCues.diff(snap({ thrownBy = 5 }), snap({ holder = 7 }), charged),
			{ "Pumpkin_Pickup" },
			"caught: a pickup, not an impact"
		)
		Expect.deepEqual(PumpkinAudioCues.diff(snap(), snap(), charged), {}, "nothing changed")
	end,

	["pumpkin: a burst and a reset; a reset replaces every other beat"] = function()
		Expect.deepEqual(
			PumpkinAudioCues.diff(snap({ holder = 5, fuse = 3 }), snap({ burstAt = 12 }), 0.6),
			{ "Fuse_Burst" }
		)
		Expect.deepEqual(
			PumpkinAudioCues.diff(snap({ thrownBy = 2 }), snap({ resetAt = 30, holder = 0 }), 0.6),
			{ "Pumpkin_Reset" }
		)
	end,

	["pumpkin: the Lit Fuse loop follows the replicated stage while carried"] = function()
		Expect.equal(PumpkinAudioCues.loopFor(snap({ holder = 5, fuse = 0 })), nil)
		Expect.equal(PumpkinAudioCues.loopFor(snap({ holder = 5, fuse = 1 })), "Fuse_Stage1")
		Expect.equal(PumpkinAudioCues.loopFor(snap({ holder = 5, fuse = 3 })), "Fuse_Stage3")
		Expect.equal(PumpkinAudioCues.loopFor(snap({ holder = 0, fuse = 2 })), nil, "dropped")
		Expect.equal(PumpkinAudioCues.loopFor(snap({ holder = 5, fuse = 9 })), "Fuse_Stage3")
		for stage = 1, 3 do
			Expect.truthy(SoundRegistry.get("Fuse_Stage" .. stage) ~= nil)
			Expect.truthy((SoundRegistry.get("Fuse_Stage" .. stage) :: SoundRegistry.Cue).loop)
		end
	end,

	["pumpkin: every cue it can ask for exists"] = function()
		for _, name in
			{
				"Pumpkin_Pickup",
				"Pumpkin_Throw",
				"Pumpkin_ThrowHeavy",
				"Pumpkin_Impact",
				"Pumpkin_Reset",
				"Fuse_Burst",
			}
		do
			Expect.truthy(SoundRegistry.get(name) ~= nil, name)
		end
	end,

	["match: every phase cue maps to a registry cue (Countdown uses the timer)"] = function()
		for phase, cue in MatchLifecycle.CUES do
			local sound = MatchAudioCues.forCue(cue)
			if sound then
				Expect.truthy(SoundRegistry.get(sound) ~= nil, phase .. " -> " .. sound)
			end
		end
		Expect.equal(MatchAudioCues.forCue("MatchStart"), "Match_LiveStart")
		Expect.equal(MatchAudioCues.forCue("Countdown"), nil)
		Expect.equal(MatchAudioCues.forCue(42), nil)
	end,

	["match: 3 / 2 / 1 on the server deadline, never on the first sample"] = function()
		Expect.equal(MatchAudioCues.timer("Countdown", nil, 2.9), nil, "joined mid-countdown")
		Expect.equal(MatchAudioCues.timer("Countdown", math.huge, 2.95), "Match_Countdown3")
		Expect.equal(MatchAudioCues.timer("Countdown", 2.05, 1.95), "Match_Countdown2")
		Expect.equal(MatchAudioCues.timer("Countdown", 1.05, 0.95), "Match_Countdown1")
		Expect.equal(MatchAudioCues.timer("Countdown", 1.9, 1.8), nil, "between marks")
		Expect.equal(
			MatchAudioCues.timer("Countdown", 3.2, 0.9),
			"Match_Countdown1",
			"a hitch plays only the latest mark"
		)
	end,

	["match: final 30, final 10 and the last ticks while Live"] = function()
		Expect.equal(MatchAudioCues.timer("Live", 30.05, 29.95), "Match_Final30")
		Expect.equal(MatchAudioCues.timer("Live", 10.05, 9.95), "Match_Final10")
		Expect.equal(MatchAudioCues.timer("Live", 9.05, 8.95), "Match_Final10Tick")
		Expect.equal(MatchAudioCues.timer("Live", 1.05, 0.95), "Match_Final10Tick")
		Expect.equal(MatchAudioCues.timer("Live", 0.5, 0.4), nil)
		Expect.equal(MatchAudioCues.timer("Live", 29, 30), nil, "time never runs backwards")
		Expect.equal(MatchAudioCues.timer("Loadout", 3.1, 2.9), nil, "only Countdown and Live")
	end,

	["match: everyone ready only during loadout"] = function()
		Expect.truthy(MatchAudioCues.allReady("Loadout", 4, 4))
		Expect.falsy(MatchAudioCues.allReady("Loadout", 3, 4))
		Expect.falsy(MatchAudioCues.allReady("Loadout", 0, 0), "an empty lobby")
		Expect.falsy(MatchAudioCues.allReady("Live", 4, 4))
	end,
}
