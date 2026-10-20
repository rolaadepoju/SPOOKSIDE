--!strict
-- The audio runtime's pure parts (docs/audio/AUDIO_RUNTIME.md), headless: the SoundGroup mix from
-- the Settings sliders (Ambience follows its own slider, map buses land in their groups), the one
-- sound registry (only the owner-approved sounds hold ids, every cue mapped or deliberately silent,
-- the mix hierarchy), the rate limits that keep sweeps and bursts quiet, and the cue derivation
-- from the pumpkin's, the actors', the board's and the match's replicated state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local AmbienceSchedule = require(Shared.Audio.AmbienceSchedule)
local AudioMix = require(Shared.Audio.AudioMix)
local CharacterSounds = require(Shared.Audio.CharacterSounds)
local CueThrottle = require(Shared.Audio.CueThrottle)
local MatchAudioCues = require(Shared.Audio.MatchAudioCues)
local MonsterAudioCues = require(Shared.Audio.MonsterAudioCues)
local PumpkinAudioCues = require(Shared.Audio.PumpkinAudioCues)
local ScoreAudioCues = require(Shared.Audio.ScoreAudioCues)
local SoundRegistry = require(Shared.Audio.SoundRegistry)
local ControlSettings = require(Shared.Input.ControlSettings)
local CrookedSuburbAudio = require(Shared.Maps.CrookedSuburb.Audio)
local FirstKnockAudio = require(Shared.Tutorial.FirstKnockAudio)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)

local YARD_HOOKS = { "Yard_Bell", "Yard_DoorWake", "Yard_DoorOpen", "Yard_Choose", "Yard_GateOpen" }

-- TEMP_AUDIO sounds that were never on the approval sheet: no cue may play them.
local UNAPPROVED = {
	"SPK_KEEP_Pickup",
	"SPK_KEEP_Impact_Light",
	"SPK_KEEP_Impact_Heavy",
	"SPK_MON_Werewolf_Pounce_Start",
	"SPK_KEEP_LitFuse_Stage3",
	"SPK_MATCH_Top3_First",
	"SPK_MAP_CS_IntroSting",
	"SPK_MAP_CS_OutroSting",
	"SPK_AMB_CrookedSuburb_Bed",
	"SPK_MON_Werewolf_Footstep",
	"SPK_UI_Warning",
}

-- Cues left silent because no approved sound honestly fits (docs/audio/AUDIO_RUNTIME.md).
local EXPECTED_SILENT = {
	"Capture_CandleWarn",
	"Capture_Fumble",
	"Capture_Jostle",
	"Capture_LastStand",
	"Capture_Overtime",
	"Capture_Pending",
	"Capture_ReturnedMine",
	"Capture_ReturnedTheirs",
	"Capture_ScoredMine",
	"Capture_ScoredTheirs",
	"Capture_StolenMine",
	"Capture_StolenTheirs",
	"Hit_Heavy",
	"Map_CS_Ambience",
	"Map_CS_IntroSting",
	"Map_CS_OutroSting",
	"Match_Top3",
	"Pumpkin_Impact",
	"Tutorial_DashGate",
	"Tutorial_DoorOpen",
	"Tutorial_GateOpen",
	"Tutorial_Knock",
	"Tutorial_LitFuseLesson",
	"Tutorial_MonsterPreview",
	"Yard_DoorWake",
}

-- The approved sounds more than one cue plays, and exactly which cues.
local SHARED: { [string]: { string } } = {
	SPK_KEEP_LitFuse_Stage2 = { "Fuse_Stage2", "Fuse_Stage3" },
	SPK_KEEP_Pumpkin_Appear = { "Map_CS_PumpkinCue", "Tutorial_PumpkinReveal" },
	SPK_MAP_CS_BellToll = { "Map_CS_BellToll", "Tutorial_FinalBell", "Yard_Bell" },
	SPK_MAP_CS_LanternIgnite = { "Map_CS_LanternIgnite", "Tutorial_Bell" },
	SPK_UI_Level_Up = { "Mastery_CandleTen", "Rewards_LevelUp" },
	SPK_UI_Reward_Unlock = { "Roster_Unlock", "Tutorial_Reward" },
	SPK_UI_Select = { "UI_Stamp", "Yard_Choose" },
	-- The crate family's latch and lid voices (UX/CrateTypes): the crate masters at their own pitch.
	SPK_UI_Crate_Latch = {
		"Crate_Curio_Turn",
		"Crate_Latch",
		"Crate_Monster_Bolt",
		"Crate_Seasonal_Hook",
	},
	SPK_UI_Crate_LidOpen = {
		"Crate_Curio_Lid",
		"Crate_LidOpen",
		"Crate_Monster_Lid",
		"Crate_Seasonal_Lid",
	},
	SPK_UI_Open_Panel = { "Crate_Parcel_Peel", "UI_Paper_Open" },
	SPK_UI_Close_Panel = { "Crate_Parcel_Lid", "UI_Paper_Close" },
}

-- How many of `attempts` evenly spread over `seconds` a cue's own rate limit lets through.
local function plays(name: string, attempts: number, seconds: number): number
	local cue = SoundRegistry.get(name) :: SoundRegistry.Cue
	local state = CueThrottle.new()
	local rule = { gap = cue.gap, burst = cue.burst, window = cue.window }
	local count = 0
	for index = 0, attempts - 1 do
		if CueThrottle.allow(state, name, index * seconds / attempts, rule) then
			count += 1
		end
	end
	return count
end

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

	["registry: a cue's id is its approved source's id; a cue with no source is silent"] = function()
		for name, cue in SoundRegistry.CUES do
			if cue.source then
				local asset = SoundRegistry.ASSETS[cue.source]
				Expect.truthy(asset ~= nil, name .. ": source " .. cue.source .. " is approved")
				Expect.equal(cue.id, asset.id, name .. " id")
				Expect.equal(SoundRegistry.silent(name), asset.id <= 0, name)
			else
				Expect.equal(cue.id, 0, name .. " has no source, so no id")
				Expect.truthy(SoundRegistry.silent(name), name)
				Expect.equal(SoundRegistry.uri(name), nil, name)
				Expect.truthy(cue.pending ~= nil, name .. ": a silent cue says what it waits for")
			end
		end
		Expect.truthy(SoundRegistry.silent("No_Such_Cue"))
	end,

	["registry: exactly the 82 approved effects, 7 original ability one-shots, 2 crate sounds and 16 music masters can hold an asset id"] = function()
		local count = 0
		local music = 0
		for name, asset in SoundRegistry.ASSETS do
			count += 1
			local stem = string.sub(name, 1, 3) == "SS_"
			if stem then
				music += 1
				Expect.equal(asset.group, "Music", name .. " is a music stem")
			end
			Expect.truthy(stem or string.sub(name, 1, 4) == "SPK_", name)
			Expect.truthy(AudioMix.isGroup(asset.group), name .. " group")
			Expect.truthy(asset.id >= 0 and asset.id == math.floor(asset.id), name .. " id")
			Expect.truthy(asset.lufs < -10 and asset.lufs > -45, name .. " lufs")
			Expect.truthy(asset.peak < 0, name .. " peak")
		end
		Expect.equal(count - music, 82 + 7 + 2)
		Expect.equal(music, 16)
		for _, unapproved in UNAPPROVED do
			Expect.equal(SoundRegistry.ASSETS[unapproved], nil, unapproved .. " is not approved")
			for name, cue in SoundRegistry.CUES do
				Expect.truthy(cue.source ~= unapproved, name .. " plays unapproved " .. unapproved)
			end
		end
	end,

	["registry: every cue is well formed and plays in its source's group"] = function()
		for name, cue in SoundRegistry.CUES do
			Expect.truthy(AudioMix.isGroup(cue.group), name .. " group")
			Expect.truthy(
				cue.volume > 0 and cue.volume <= SoundRegistry.MAX_VOLUME,
				name .. " volume"
			)
			Expect.truthy(cue.pitch[1] <= cue.pitch[2] and cue.pitch[1] > 0, name .. " pitch")
			Expect.truthy(cue.gap >= 0, name .. " gap")
			if cue.rolloff then
				Expect.truthy(cue.spatial, name .. " rolloff only on spatial cues")
				Expect.truthy(cue.rolloff[1] < cue.rolloff[2], name .. " rolloff")
			end
			if cue.source then
				Expect.equal(cue.group, SoundRegistry.ASSETS[cue.source].group, name .. " group")
			end
			for _, other in cue.masks or {} do
				Expect.truthy(SoundRegistry.get(other) ~= nil, name .. " masks " .. other)
			end
			Expect.falsy(CharacterSounds.isDefault(name), name .. " collides with a default name")
		end
	end,

	["mapping: the silent cues are exactly the ones with no honest approved fit"] = function()
		local silent = {}
		for name, cue in SoundRegistry.CUES do
			if not cue.source then
				table.insert(silent, name)
			end
		end
		table.sort(silent)
		Expect.deepEqual(silent, EXPECTED_SILENT)
	end,

	["mapping: a sound shared by several cues is shared only by the listed cues"] = function()
		local users: { [string]: { string } } = {}
		for name, cue in SoundRegistry.CUES do
			if cue.source then
				users[cue.source] = users[cue.source] or {}
				table.insert(users[cue.source], name)
			end
		end
		for source, list in users do
			table.sort(list)
			if #list > 1 then
				Expect.deepEqual(list, SHARED[source], source .. " is shared by unlisted cues")
			end
		end
		for source, list in SHARED do
			Expect.deepEqual(users[source], list, source)
		end
	end,

	["mapping: every approved sound is hooked except the two with no runtime event"] = function()
		local unused = {}
		for name in SoundRegistry.ASSETS do
			local used = false
			for _, cue in SoundRegistry.CUES do
				if cue.source == name then
					used = true
				end
			end
			if not used then
				table.insert(unused, name)
			end
		end
		table.sort(unused)
		-- SS_Mastery_Sting is the alternate for Mastery_CandleTen once uploaded (that cue keeps its
		-- approved effect until then).
		Expect.deepEqual(unused, { "SPK_UI_Challenge_Progress", "SPK_UI_Save", "SS_Mastery_Sting" })
	end,

	["mapping: the remaps that replace unapproved sources"] = function()
		local function source(name: string): string?
			return (SoundRegistry.get(name) :: SoundRegistry.Cue).source
		end
		Expect.equal(source("Pumpkin_Pickup"), "SPK_KEEP_Carry_Start")
		Expect.equal(source("Ability_Werewolf"), "SPK_MON_Werewolf_Pounce_Air")
		Expect.equal(source("Mastery_CandleLit"), "SPK_UI_Challenge_Complete")
		Expect.equal(source("Mastery_CandleTen"), "SPK_UI_Level_Up")
		Expect.equal(source("Yard_Bell"), "SPK_MAP_CS_BellToll")
		Expect.equal(source("UI_Stamp"), "SPK_UI_Select")
		Expect.equal(source("Fuse_Stage3"), "SPK_KEEP_LitFuse_Stage2")
		local stage2 = SoundRegistry.get("Fuse_Stage2") :: SoundRegistry.Cue
		local stage3 = SoundRegistry.get("Fuse_Stage3") :: SoundRegistry.Cue
		Expect.truthy(stage3.pitch[1] > stage2.pitch[2], "stage 3 runs faster than stage 2")
		Expect.truthy(stage3.volume > stage2.volume, "and louder")
	end,

	["mix: gameplay-critical over world over UI, ambience a low bed"] = function()
		local function loudness(cue: SoundRegistry.Cue): number
			local asset = SoundRegistry.ASSETS[cue.source :: string]
			return asset.lufs + 20 * math.log10(cue.volume)
		end
		local sums: { [string]: number } = {}
		local counts: { [string]: number } = {}
		local lowest: { [string]: number } = {}
		local highest: { [string]: number } = {}
		for name, cue in SoundRegistry.CUES do
			if cue.source and not cue.loop then
				local level = loudness(cue)
				sums[cue.tier] = (sums[cue.tier] or 0) + level
				counts[cue.tier] = (counts[cue.tier] or 0) + 1
				lowest[cue.tier] = math.min(lowest[cue.tier] or math.huge, level)
				highest[cue.tier] = math.max(highest[cue.tier] or -math.huge, level)
				local asset = SoundRegistry.ASSETS[cue.source :: string]
				local peak = asset.peak + 20 * math.log10(cue.volume)
				Expect.truthy(
					peak <= SoundRegistry.HEADROOM + 1e-6,
					name .. " clips past the headroom"
				)
			end
		end
		local function mean(tier: string): number
			return sums[tier] / counts[tier]
		end
		Expect.truthy(mean("critical") > mean("world"), "critical over world")
		Expect.truthy(mean("world") > mean("ui"), "world over UI")
		Expect.truthy(mean("ui") > mean("ambience"), "UI over ambience")
		Expect.truthy(
			lowest.critical > highest.ui,
			"the quietest gameplay beat beats the loudest UI"
		)
		Expect.truthy(highest.ambience < lowest.critical - 10, "ambience stays a bed")
		-- The burst is the loudest one-shot in the game (art bible §6).
		local burst = loudness(SoundRegistry.get("Fuse_Burst") :: SoundRegistry.Cue)
		for name, cue in SoundRegistry.CUES do
			if cue.source and not cue.loop and name ~= "Fuse_Burst" then
				Expect.truthy(loudness(cue) < burst, name .. " louder than the burst")
			end
		end
	end,

	["mix: the level match follows the measured loudness, capped by headroom and gain"] = function()
		local asset = SoundRegistry.ASSETS.SPK_UI_Select
		Expect.near(SoundRegistry.volumeFor(asset, asset.lufs), 1, 1e-9, "at its own level: unity")
		Expect.near(SoundRegistry.volumeFor(asset, asset.lufs - 6), 10 ^ (-6 / 20), 1e-9)
		Expect.near(SoundRegistry.volumeFor(asset, 0), SoundRegistry.MAX_VOLUME, 1e-9, "gain cap")
		local hot = SoundRegistry.ASSETS.SPK_MATCH_Countdown_1 -- peak -3.6 dBTP
		local capped = SoundRegistry.volumeFor(hot, hot.lufs + 6)
		Expect.near(20 * math.log10(capped), SoundRegistry.HEADROOM - hot.peak, 1e-6, "peak cap")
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
		Expect.equal(MatchAudioCues.timer("Intro", 3.1, 2.9), nil, "only the timed phases")
	end,

	["match: the loadout's last five seconds tick, the last one is final"] = function()
		Expect.equal(MatchAudioCues.timer("Loadout", 6, 5.9), nil)
		Expect.equal(MatchAudioCues.timer("Loadout", 5.05, 4.95), "Match_LoadoutTick")
		Expect.equal(MatchAudioCues.timer("Loadout", 2.05, 1.95), "Match_LoadoutTick")
		Expect.equal(MatchAudioCues.timer("Loadout", 1.05, 0.95), "Match_LoadoutFinal")
		Expect.truthy(MatchAudioCues.TIMED.Loadout and MatchAudioCues.TIMED.Live)
	end,

	["match: a new round's intermission plays on the live change back to Waiting"] = function()
		Expect.equal(MatchAudioCues.forPhase("Rewards", "Waiting"), "Match_Intermission")
		Expect.equal(MatchAudioCues.forPhase(nil, "Waiting"), nil, "the first phase seen")
		Expect.equal(MatchAudioCues.forPhase("Waiting", "Waiting"), nil)
		Expect.equal(MatchAudioCues.forPhase("Waiting", "Loadout"), nil)
	end,

	["match: everyone ready only during loadout"] = function()
		Expect.truthy(MatchAudioCues.allReady("Loadout", 4, 4))
		Expect.falsy(MatchAudioCues.allReady("Loadout", 3, 4))
		Expect.falsy(MatchAudioCues.allReady("Loadout", 0, 0), "an empty lobby")
		Expect.falsy(MatchAudioCues.allReady("Live", 4, 4))
	end,

	["pumpkin: the last carrier again within FUSE_PERSIST is a re-grab"] = function()
		local charged = KeepThePumpkin.CHARGED_THROW
		local memory =
			PumpkinAudioCues.memory(KeepThePumpkin.FUSE_PERSIST, KeepThePumpkin.STEAL_WINDOW)
		PumpkinAudioCues.diff(snap(), snap({ holder = 5 }), charged, memory, 0)
		-- A throw clears the holder and stamps thrownBy (here in two separate changes).
		PumpkinAudioCues.diff(snap({ holder = 5 }), snap(), charged, memory, 1)
		PumpkinAudioCues.diff(
			snap(),
			snap({ thrownBy = 5, thrownCharge = 0.1 }),
			charged,
			memory,
			1
		)
		Expect.equal(memory.release, "throw")
		Expect.deepEqual(
			PumpkinAudioCues.diff(
				snap({ thrownBy = 5 }),
				snap({ holder = 5 }),
				charged,
				memory,
				2.5
			),
			{ "Pumpkin_Regrab" }
		)
		-- Too late: a plain pickup.
		PumpkinAudioCues.diff(snap({ holder = 5 }), snap(), charged, memory, 3)
		Expect.deepEqual(
			PumpkinAudioCues.diff(
				snap(),
				snap({ holder = 5 }),
				charged,
				memory,
				3 + KeepThePumpkin.FUSE_PERSIST + 0.1
			),
			{ "Pumpkin_Pickup" }
		)
	end,

	["pumpkin: another player right after a drop is a new carrier; after a throw it is a pickup"] = function()
		local charged = KeepThePumpkin.CHARGED_THROW
		local memory =
			PumpkinAudioCues.memory(KeepThePumpkin.FUSE_PERSIST, KeepThePumpkin.STEAL_WINDOW)
		PumpkinAudioCues.diff(snap(), snap({ holder = 5 }), charged, memory, 0)
		PumpkinAudioCues.diff(snap({ holder = 5 }), snap(), charged, memory, 1) -- knocked loose
		Expect.deepEqual(
			PumpkinAudioCues.diff(snap(), snap({ holder = 7 }), charged, memory, 2),
			{ "Pumpkin_NewCarrier" }
		)
		PumpkinAudioCues.diff(snap({ holder = 7 }), snap({ thrownBy = 7 }), charged, memory, 3)
		Expect.deepEqual(
			PumpkinAudioCues.diff(
				snap({ thrownBy = 7 }),
				snap({ holder = 9 }),
				charged,
				memory,
				3.5
			),
			{ "Pumpkin_Pickup" },
			"catching a throw is not a steal"
		)
		PumpkinAudioCues.diff(snap({ holder = 9 }), snap({ burstAt = 9 }), charged, memory, 5)
		Expect.deepEqual(
			PumpkinAudioCues.diff(
				snap({ burstAt = 9 }),
				snap({ holder = 9, burstAt = 9 }),
				charged,
				memory,
				5.5
			),
			{ "Pumpkin_Pickup" },
			"a burst clears the fuse: never a re-grab"
		)
	end,

	["scores: a whole point while carrying ticks; the lead taken, lost and changed"] = function()
		local me, other, third = 10, 20, 30
		local state = ScoreAudioCues.start({}, me)
		Expect.deepEqual(ScoreAudioCues.update(state, { { u = me, s = 0.5 } }, me, me), {
			"Keep_LeaderTaken",
		})
		Expect.deepEqual(
			ScoreAudioCues.update(state, { { u = me, s = 1.0 } }, me, me),
			{ "Keep_ScoreTick" },
			"a whole point while I carry"
		)
		Expect.deepEqual(
			ScoreAudioCues.update(state, { { u = me, s = 1.5 } }, me, me),
			{},
			"no new point"
		)
		Expect.deepEqual(
			ScoreAudioCues.update(state, { { u = me, s = 2 }, { u = other, s = 2 } }, me, other),
			{},
			"a tie at the top is nobody's lead"
		)
		Expect.deepEqual(
			ScoreAudioCues.update(state, { { u = other, s = 2.5 }, { u = me, s = 2 } }, me, other),
			{ "Keep_LeaderLost" }
		)
		Expect.deepEqual(
			ScoreAudioCues.update(
				state,
				{ { u = third, s = 3 }, { u = other, s = 2.5 } },
				me,
				third
			),
			{ "UI_LeaderChange" }
		)
		Expect.deepEqual(
			ScoreAudioCues.update(state, {}, me, 0),
			{},
			"a new round clears the board"
		)
		Expect.equal(state.leader, 0)
	end,

	["monsters: each ability's beats, timed from the stamps of the same step"] = function()
		local function attrs(t: { [string]: any }): (string) -> any
			return function(name: string)
				return t[name]
			end
		end
		Expect.deepEqual(
			MonsterAudioCues.ability("werewolf", attrs({ abAt = 10, pwStart = 10.15 })),
			{ { cue = "Ability_Werewolf", delay = 10.15 - 10 } }
		)
		Expect.deepEqual(
			MonsterAudioCues.ability("werewolf", attrs({ abAt = 10, pwStart = 0 })),
			{ { cue = "Ability_Werewolf", delay = 0 } },
			"no trusted windup: at once"
		)
		local ghost = MonsterAudioCues.ability("ghost", attrs({ abAt = 4, phEnd = 4.6 }))
		Expect.equal(ghost[2].cue, "Ghost_PhaseEnd")
		Expect.near(ghost[2].delay, 0.6, 1e-9)
		local skeleton = MonsterAudioCues.ability("skeleton", attrs({ abAt = 1, collEnd = 2 }))
		Expect.equal(skeleton[2].cue, "Skeleton_Burst")
		Expect.equal(skeleton[3].cue, "Skeleton_Reform")
		Expect.near(skeleton[3].delay, 1 - MonsterAudioCues.REFORM_LEAD, 1e-9)
		Expect.equal(skeleton[3].guard, "collEnd", "a broken collapse never reforms")
		Expect.deepEqual(MonsterAudioCues.ability("ghost", attrs({ abAt = 4, phEnd = 99 })), {
			{ cue = "Ability_Ghost", delay = 0 },
		}, "an untrusted end beat is skipped")
		Expect.deepEqual(MonsterAudioCues.ability("coming_soon_1", attrs({})), {})
		-- The five monsters that had no ability sound, each its own cue at once.
		for monster, cue in
			{
				mummy = "Ability_Mummy",
				patchwork = "Ability_Patchwork",
				scarecrow = "Ability_Scarecrow",
				slime = "Ability_Slime",
			}
		do
			Expect.deepEqual(
				MonsterAudioCues.ability(monster, attrs({ abAt = 1 })),
				{ { cue = cue, delay = 0 } },
				monster
			)
		end
		-- The Gargoyle's press is silent; its dive and landing come from their own stamps.
		Expect.deepEqual(MonsterAudioCues.ability("gargoyle", attrs({ abAt = 1, sdAt = 1.4 })), {})
		Expect.equal(MonsterAudioCues.stoneBeat("sdDive", 3.2), "Ability_Gargoyle")
		Expect.equal(MonsterAudioCues.stoneBeat("sdLand", 4.1), "Gargoyle_StoneLand")
		Expect.equal(MonsterAudioCues.stoneBeat("sdDive", 0), nil, "the 0 written at the press")
		Expect.equal(MonsterAudioCues.stoneBeat("sdLand", "x"), nil)
		Expect.equal(MonsterAudioCues.stoneBeat("sdEnd", 5), nil)
		-- The Vampire plays its own cue once it has a sound, the borrowed air rush until then.
		local vampire = MonsterAudioCues.ability("vampire", attrs({ abAt = 1 }))
		Expect.equal(#vampire, 1)
		Expect.equal(
			vampire[1].cue,
			if SoundRegistry.silent("Ability_Vampire")
				then "Ability_Werewolf"
				else "Ability_Vampire"
		)
		Expect.falsy(SoundRegistry.silent(vampire[1].cue), "the Vampire never goes silent")
		for _, monster in { "werewolf", "witch", "ghost", "skeleton" } do
			for _, beat in
				MonsterAudioCues.ability(monster, attrs({ abAt = 1, phEnd = 1.5, collEnd = 2 }))
			do
				Expect.truthy(SoundRegistry.get(beat.cue) ~= nil, beat.cue)
			end
			for _, kind in { "Select", "Spawn", "ResultPose" } do
				local name = SoundRegistry.monsterCue(monster, kind)
				Expect.truthy(
					name ~= nil and not SoundRegistry.silent(name :: string),
					monster .. " " .. kind
				)
			end
		end
		Expect.equal(SoundRegistry.monsterCue("coming_soon_1", "Select"), nil)
	end,

	["abilities: the six new ability sounds are original SFX mapped to their own critical spatial cues"] = function()
		local expected = {
			Ability_Vampire = "SPK_MON_Vampire_BatBurst",
			Ability_Mummy = "SPK_MON_Mummy_TangleWrap",
			Ability_Patchwork = "SPK_MON_Patchwork_StaticSlam",
			Ability_Scarecrow = "SPK_MON_Scarecrow_CrowScatter",
			Ability_Gargoyle = "SPK_MON_Gargoyle_StoneDrop_Dive",
			Gargoyle_StoneLand = "SPK_MON_Gargoyle_StoneDrop_Land",
			Ability_Slime = "SPK_MON_Slime_SludgeSlide",
		}
		for name, source in expected do
			local cue = SoundRegistry.get(name) :: SoundRegistry.Cue
			Expect.equal(cue.source, source, name)
			Expect.equal(cue.group, "SFX", name)
			Expect.equal(cue.spatial, true, name)
			-- Silent exactly while the asset has no uploaded id.
			Expect.equal(SoundRegistry.silent(name), SoundRegistry.ASSETS[source].id <= 0, name)
			local asset = SoundRegistry.ASSETS[source]
			Expect.truthy(asset.peak <= -1, name .. " true peak")
			Expect.truthy(asset.lufs >= -23 and asset.lufs <= -18, name .. " loudness")
		end
	end,

	["throttle: 20 hovers in one second play at most three"] = function()
		Expect.truthy(plays("UI_Hover", 20, 1) <= 3)
		Expect.truthy(plays("UI_Hover", 20, 1) >= 1, "but the sweep is still heard")
		Expect.truthy(plays("UI_Tab", 20, 1) <= 4)
		Expect.truthy(plays("UI_Stamp", 20, 1) <= 3)
	end,

	["throttle: score ticks and countdown ticks never machine-gun"] = function()
		Expect.truthy(plays("Keep_ScoreTick", 20, 1) <= 2, "score ticks")
		Expect.truthy(plays("Keep_ScoreTick", 30, 30) <= 6, "a long carry goes quiet after a few")
		for _, name in
			{ "Match_Final10Tick", "Match_LoadoutTick", "Match_Countdown3", "Match_Countdown1" }
		do
			Expect.truthy(plays(name, 20, 1) <= 2, name)
		end
		Expect.truthy(plays("Witch_GustImpact", 20, 1) <= 3, "a gust hitting a crowd")
		Expect.truthy(plays("Spawn_Werewolf", 16, 1) <= 3, "sixteen bodies spawning at once")
	end,

	["routing: every cue plays in its own group, and each group follows only its slider"] = function()
		local sliders = {
			Music = "MusicVolume",
			SFX = "SfxVolume",
			Ambience = "AmbienceVolume",
			UI = "UiVolume",
		}
		for name, cue in SoundRegistry.CUES do
			local settings = {
				MasterVolume = 1,
				MusicVolume = 1,
				SfxVolume = 1,
				AmbienceVolume = 1,
				UiVolume = 1,
			}
			settings[sliders[cue.group]] = 0
			local volumes = AudioMix.volumes(settings) :: any
			Expect.near(volumes[cue.group], 0, 1e-9, name .. " follows its own slider")
			for group in sliders do
				if group ~= cue.group then
					Expect.near(volumes[group], 1, 1e-9, name .. ": " .. group .. " untouched")
				end
			end
		end
		-- The map slots SequencePlayer plays: the bed under Ambience, the stings under Music, the
		-- world beats under Sound effects (never a raw Sound outside the groups: static rule 14).
		local expected = {
			ambience = "Ambience",
			intro_sting = "Music",
			outro_sting = "Music",
			lantern_ignite = "SFX",
			bell_stinger = "SFX",
			pumpkin_cue = "SFX",
			bell_toll = "SFX",
		}
		for slot, entry in CrookedSuburbAudio do
			local cue = SoundRegistry.get(entry.cue) :: SoundRegistry.Cue
			Expect.equal(cue.group, expected[slot], slot)
			Expect.falsy(cue.loop and slot ~= "ambience", slot .. " is a one-shot")
		end
	end,

	["ambience: the Hub's one-shots are sparse, random and in the Ambience group"] = function()
		for _, entry in AmbienceSchedule.HUB do
			local cue = SoundRegistry.get(entry.cue) :: SoundRegistry.Cue
			Expect.equal(cue.group, "Ambience", entry.cue)
			Expect.falsy(cue.spatial or cue.loop, entry.cue)
			Expect.truthy(entry.min >= 15 and entry.max > entry.min, entry.cue .. " stays sparse")
			Expect.near(AmbienceSchedule.delay(entry, 0), entry.min, 1e-9)
			Expect.near(AmbienceSchedule.delay(entry, 1), entry.max, 1e-9)
			Expect.near(AmbienceSchedule.delay(entry, 7), entry.max, 1e-9, "rolls clamp")
		end
	end,

	["character sounds: the stock humanoid sounds are listed and never ours"] = function()
		Expect.equal(#CharacterSounds.NAMES, 9)
		for _, name in { "Running", "Jumping", "Landing", "FreeFalling", "Died" } do
			Expect.truthy(CharacterSounds.isDefault(name), name)
		end
		Expect.falsy(CharacterSounds.isDefault("Pumpkin_Pickup"))
	end,
}
