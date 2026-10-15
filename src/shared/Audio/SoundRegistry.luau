--!strict
-- The one runtime registry of SPOOKSIDE's sounds (the audio counterpart of UI/Ink/Art). Every
-- sound the game can play is a named cue here; the client (Audio/AudioPlayer) is the only code that
-- turns a cue into a Sound, and no other module may name an rbxassetid for audio
-- (tools/tests/ui-static-checks.mjs rule 14).
--
-- An id of 0 means silent: the hook is wired and fires, nothing plays. No audio is uploaded or
-- approved yet (docs/audio/AUDIO_REVIEW_2026-10-15.md). To ship a cue: a human listens to its
-- master in assets/audio/review/, approves it, uploads it, and puts the asset id here AND in
-- assets/audio/audio_manifest.json (robloxId). Nothing else changes.
--
-- `source` names the reviewed master (the generator's SPK id) when one exists, `review` is that
-- master's objective classification (REVIEW = passes the objective checks, pending a human ear;
-- TEMP_AUDIO = placeholder quality by policy or by the generator's own notes; GAP = no master
-- exists for this cue yet, `nearest` names the closest one).
--
-- Pure data: replicated to clients, no secrets.

local Mix = require(script.Parent.AudioMix)
local FirstKnockAudio = require(script.Parent.Parent.Tutorial.FirstKnockAudio)

export type Review = "REVIEW" | "TEMP_AUDIO" | "REJECT" | "GAP"

export type Cue = {
	id: number,
	group: Mix.Group,
	volume: number,
	pitch: { number }, -- PlaybackSpeed range { min, max }
	loop: boolean,
	spatial: boolean, -- plays from a part or attachment (3D) when the caller gives one
	rolloff: { number }?, -- { RollOffMinDistance, RollOffMaxDistance } in studs (InverseTapered)
	gap: number, -- minimum seconds between two plays (CueThrottle)
	burst: number?, -- at most this many attempts per `window` seconds
	window: number?,
	masks: { string }?, -- cues this one silences for a moment (a bigger beat over a smaller one)
	source: string?,
	nearest: string?,
	review: Review,
}

type Options = {
	id: number?,
	volume: number?,
	pitch: { number }?,
	loop: boolean?,
	spatial: boolean?,
	rolloff: { number }?,
	gap: number?,
	burst: number?,
	window: number?,
	masks: { string }?,
	source: string?,
	nearest: string?,
	review: Review?,
}

local function cue(group: Mix.Group, o: Options): Cue
	return table.freeze({
		id = o.id or 0,
		group = group,
		volume = o.volume or 0.5,
		pitch = table.freeze(table.clone(o.pitch or { 1, 1 })),
		loop = o.loop == true,
		spatial = o.spatial == true,
		rolloff = if o.rolloff then table.freeze(table.clone(o.rolloff)) else nil,
		gap = o.gap or 0.05,
		burst = o.burst,
		window = o.window,
		masks = if o.masks then table.freeze(table.clone(o.masks)) else nil,
		source = o.source,
		nearest = o.nearest,
		review = o.review or (if o.source then "REVIEW" :: Review else "GAP" :: Review),
	})
end

local PUMPKIN = { 12, 180 }
local ATTACK = { 10, 140 }
local IMPACT = { 10, 160 }
local WORLD = { 20, 260 }

local cues: { [string]: Cue } = {
	-- UI: the shared button feel (Ink/Feel) and panel motion (Ink/Motion). Subtle and throttled.
	UI_Hover = cue("UI", {
		source = "SPK_UI_Hover_Subtle",
		pitch = { 0.97, 1.03 },
		volume = 0.35,
		gap = 0.08,
		burst = 3,
		window = 0.6,
	}),
	UI_Focus = cue(
		"UI",
		{ source = "SPK_UI_Focus_Controller", pitch = { 0.98, 1.02 }, gap = 0.12 }
	),
	UI_Press_Primary = cue("UI", { source = "SPK_UI_Press_Primary", pitch = { 0.97, 1.03 } }),
	UI_Press_Secondary = cue("UI", { source = "SPK_UI_Press_Secondary", pitch = { 0.97, 1.03 } }),
	UI_Back = cue("UI", { source = "SPK_UI_Back", pitch = { 0.97, 1.02 } }),
	UI_Tab = cue("UI", { source = "SPK_UI_Tab", pitch = { 0.96, 1.04 }, gap = 0.08 }),
	UI_Ready = cue("UI", { source = "SPK_UI_Ready_Lock", gap = 0.5, masks = { "UI_Stamp" } }),
	UI_Paper_Open = cue("UI", { source = "SPK_UI_Open_Panel", gap = 0.15 }),
	UI_Paper_Close = cue("UI", { source = "SPK_UI_Close_Panel", gap = 0.15 }),
	UI_Stamp = cue("UI", { nearest = "SPK_UI_Select", gap = 0.12, burst = 3, window = 0.8 }),

	-- Progression moments.
	Mastery_CandleLit = cue("UI", { nearest = "SPK_UI_Challenge_Complete", gap = 0.1 }),
	Mastery_CandleTen = cue(
		"UI",
		{ nearest = "SPK_UI_Level_Up", gap = 1, masks = { "Mastery_CandleLit", "UI_Stamp" } }
	),
	Roster_Unlock = cue("UI", { source = "SPK_UI_Reward_Unlock", gap = 1, masks = { "UI_Stamp" } }),

	-- The Yard (Presentation/Cinematic/YardPresentation hooks): monster doors and graduation.
	Yard_Bell = cue("SFX", { nearest = "SPK_MAP_CS_BellToll", gap = 1 }),
	Yard_DoorWake = cue("SFX", { gap = 0.3 }),
	Yard_DoorOpen = cue("SFX", { gap = 0.3 }),
	Yard_Choose = cue("UI", { nearest = "SPK_UI_Select", gap = 0.5 }),
	Yard_GateOpen = cue("SFX", { gap = 1 }),

	-- Keep the Pumpkin (PumpkinAudioCues from the objective's replicated attributes).
	Pumpkin_Pickup = cue("SFX", {
		source = "SPK_KEEP_Pickup",
		review = "TEMP_AUDIO",
		pitch = { 0.96, 1.04 },
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_Throw = cue("SFX", {
		source = "SPK_KEEP_QuickThrow",
		pitch = { 0.96, 1.04 },
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_ThrowHeavy = cue(
		"SFX",
		{ source = "SPK_KEEP_HeavyThrow_Release", spatial = true, rolloff = PUMPKIN, gap = 0.15 }
	),
	Pumpkin_Impact = cue("SFX", {
		source = "SPK_KEEP_Impact_Light",
		review = "TEMP_AUDIO",
		pitch = { 0.95, 1.05 },
		spatial = true,
		rolloff = IMPACT,
		gap = 0.15,
	}),
	Pumpkin_Reset = cue(
		"SFX",
		{ source = "SPK_KEEP_Pumpkin_Reset", spatial = true, rolloff = WORLD, gap = 0.5 }
	),
	Fuse_Stage1 = cue(
		"SFX",
		{ source = "SPK_KEEP_LitFuse_Stage1", loop = true, spatial = true, rolloff = PUMPKIN }
	),
	Fuse_Stage2 = cue(
		"SFX",
		{ source = "SPK_KEEP_LitFuse_Stage2", loop = true, spatial = true, rolloff = PUMPKIN }
	),
	Fuse_Stage3 = cue("SFX", {
		source = "SPK_KEEP_LitFuse_Stage3",
		review = "TEMP_AUDIO",
		loop = true,
		spatial = true,
		rolloff = PUMPKIN,
	}),
	Fuse_Burst = cue(
		"SFX",
		{ source = "SPK_KEEP_LitFuse_Burst", spatial = true, rolloff = WORLD, gap = 0.5 }
	),

	-- Monster abilities (the actor's replicated abAt) and heavy hits (hTier 2).
	Ability_Werewolf = cue("SFX", {
		source = "SPK_MON_Werewolf_Pounce_Start",
		review = "TEMP_AUDIO",
		pitch = { 0.96, 1.04 },
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Witch = cue("SFX", {
		source = "SPK_MON_Witch_HexGust_Cast",
		pitch = { 0.97, 1.03 },
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Ghost = cue("SFX", {
		source = "SPK_MON_Ghost_Phase_Start",
		pitch = { 0.97, 1.03 },
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Skeleton = cue("SFX", {
		source = "SPK_MON_Skeleton_RattleApart_Start",
		pitch = { 0.97, 1.03 },
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Hit_Heavy = cue("SFX", {
		source = "SPK_KEEP_Impact_Heavy",
		review = "TEMP_AUDIO",
		pitch = { 0.97, 1.03 },
		spatial = true,
		rolloff = IMPACT,
		gap = 0.15,
	}),

	-- Match lifecycle (MatchState Cue / Phase / PhaseEndsAt; MatchAudioCues).
	Match_LoadoutOpen = cue("UI", { source = "SPK_MATCH_Loadout_Open", gap = 1 }),
	Match_ReadyAll = cue("UI", { source = "SPK_MATCH_Ready_All", gap = 2 }),
	Match_Countdown3 = cue("SFX", { source = "SPK_MATCH_Countdown_3", gap = 0.5 }),
	Match_Countdown2 = cue("SFX", { source = "SPK_MATCH_Countdown_2", gap = 0.5 }),
	Match_Countdown1 = cue("SFX", { source = "SPK_MATCH_Countdown_1", gap = 0.5 }),
	Match_LiveStart = cue("SFX", { source = "SPK_MATCH_Live_Start", gap = 1 }),
	Match_Final30 = cue("SFX", { source = "SPK_MATCH_Final30", gap = 1 }),
	Match_Final10 = cue("SFX", { source = "SPK_MATCH_Final10", gap = 1 }),
	Match_Final10Tick = cue("SFX", { source = "SPK_MATCH_Final10_Tick", gap = 0.5 }),
	Match_End = cue("SFX", { source = "SPK_MATCH_End", gap = 1 }),
	Match_Top3 = cue("Music", { source = "SPK_MATCH_Top3_First", review = "TEMP_AUDIO", gap = 1 }),
	Match_Scoreboard = cue("UI", { source = "SPK_MATCH_Scoreboard", gap = 1 }),
	Match_Rewards = cue("UI", { source = "SPK_MATCH_Rewards", gap = 1 }),
	Match_Return = cue("UI", { source = "SPK_MATCH_ReturnSocial", gap = 1 }),

	-- Crooked Suburb presentation slots (Maps/CrookedSuburb/Audio, played by SequencePlayer).
	Map_CS_IntroSting = cue("Music", { source = "SPK_MAP_CS_IntroSting", review = "TEMP_AUDIO" }),
	Map_CS_LanternIgnite = cue("SFX", { source = "SPK_MAP_CS_LanternIgnite" }),
	Map_CS_BellStinger = cue("SFX", { source = "SPK_MAP_CS_BellStinger" }),
	Map_CS_PumpkinCue = cue("SFX", { source = "SPK_KEEP_Pumpkin_Appear" }),
	Map_CS_OutroSting = cue("Music", { source = "SPK_MAP_CS_OutroSting", review = "TEMP_AUDIO" }),
	Map_CS_BellToll = cue("SFX", { source = "SPK_MAP_CS_BellToll" }),
	Map_CS_Ambience = cue(
		"Ambience",
		{ source = "SPK_AMB_CrookedSuburb_Bed", review = "TEMP_AUDIO", loop = true }
	),
}

-- The First Knock's hooks (Tutorial/FirstKnockAudio), in the group that module assigns.
local TUTORIAL_NEAREST: { [string]: string } = {
	Tutorial_FinalBell = "SPK_MAP_CS_BellToll",
	Tutorial_Bell = "SPK_AMB_Hub_DistantBell",
	Tutorial_Reward = "SPK_UI_Reward_Unlock",
	Tutorial_PumpkinReveal = "SPK_KEEP_Pumpkin_Appear",
}
for hook in FirstKnockAudio.HOOKS do
	cues[hook] = cue(
		FirstKnockAudio.GROUPS[hook] :: Mix.Group,
		{ nearest = TUTORIAL_NEAREST[hook], gap = 0.3 }
	)
end

local ABILITY: { [string]: string } = {
	werewolf = "Ability_Werewolf",
	witch = "Ability_Witch",
	ghost = "Ability_Ghost",
	skeleton = "Ability_Skeleton",
}

local SoundRegistry = {}

SoundRegistry.CUES = table.freeze(cues)

function SoundRegistry.get(name: string): Cue?
	return cues[name]
end

-- True when the cue is unknown or has no approved asset yet (id 0): nothing may play.
function SoundRegistry.silent(name: string): boolean
	local entry = cues[name]
	return entry == nil or entry.id <= 0
end

-- The SoundId for an approved cue, or nil while it is silent.
function SoundRegistry.uri(name: string): string?
	local entry = cues[name]
	if entry == nil or entry.id <= 0 then
		return nil
	end
	return "rbxassetid://" .. tostring(entry.id)
end

-- The ability cue for a monster id (MonsterCatalog), or nil.
function SoundRegistry.abilityCue(monster: any): string?
	return if typeof(monster) == "string" then ABILITY[monster] else nil
end

function SoundRegistry.names(): { string }
	local out = {}
	for name in cues do
		table.insert(out, name)
	end
	table.sort(out)
	return out
end

return table.freeze(SoundRegistry)
