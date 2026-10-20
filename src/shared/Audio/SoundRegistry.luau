--!strict
-- The one runtime registry of SPOOKSIDE's sounds (the audio counterpart of UI/Ink/Art). Every
-- sound the game can play is a named cue here; the client (Audio/AudioPlayer) is the only code that
-- turns a cue into a Sound, and no other module may name an rbxassetid for audio
-- (tools/tests/ui-static-checks.mjs rule 14). docs/audio/AUDIO_RUNTIME.md has the mapping table.
--
-- Two tables:
--
--   ASSETS  the owner-approved masters (assets/audio/audio_approval_2026-10-15.json, the chosen
--           take of each): the ONLY sounds that can ever hold an asset id. Each row keeps the
--           sound's group and the measured loudness of the chosen take (integrated LUFS, true peak
--           dBTP) for level matching. `node tools/audio/apply-uploads.mjs <map.json>` writes the
--           ids here and into assets/audio/audio_manifest.json; `--check` (run by the static
--           checks) fails when the two disagree or an id sits on anything unapproved.
--   cues    every hook's sound. `source` names the approved master it plays (a cue with no source
--           is silent by design); `pending` names the master a silent cue waits for (unapproved
--           or not made yet), for the docs only. A cue's id is its source's id: 0 = silent.
--
-- Levels: each cue sits in a mix tier (gameplay-critical > world > UI, ambience a low bed) with a
-- target loudness; its Sound.Volume is the gain from the master's measured loudness to that
-- target, capped so the true peak stays under HEADROOM and the gain under MAX_VOLUME.
--
-- Pure data: replicated to clients, no secrets.

local Mix = require(script.Parent.AudioMix)
local FirstKnockAudio = require(script.Parent.Parent.Tutorial.FirstKnockAudio)

export type Tier = "critical" | "world" | "ui" | "ambience"

export type Asset = { id: number, group: Mix.Group, lufs: number, peak: number }

export type Cue = {
	id: number,
	group: Mix.Group,
	tier: Tier,
	volume: number,
	pitch: { number }, -- PlaybackSpeed range { min, max }
	loop: boolean,
	spatial: boolean, -- plays from a part or attachment (3D) when the caller gives one
	rolloff: { number }?, -- { RollOffMinDistance, RollOffMaxDistance } in studs (InverseTapered)
	gap: number, -- minimum seconds between two plays (CueThrottle)
	burst: number?, -- at most this many attempts per `window` seconds
	window: number?,
	masks: { string }?, -- cues this one silences for a moment (a bigger beat over a smaller one)
	source: string?, -- the approved master (an ASSETS key); nil = silent by design
	pending: string?, -- what a silent cue waits for (documentation)
}

type Options = {
	source: string?,
	pending: string?,
	level: number?, -- target loudness (LUFS) when it differs from the tier's
	pitch: { number }?,
	loop: boolean?,
	spatial: boolean?,
	rolloff: { number }?,
	gap: number?,
	burst: number?,
	window: number?,
	masks: { string }?,
}

local function asset(id: number, group: Mix.Group, lufs: number, peak: number): Asset
	return table.freeze({ id = id, group = group, lufs = lufs, peak = peak })
end

-- stylua: ignore start
local ASSETS: { [string]: Asset } = {
	SPK_AMB_Hub_DistantBell = asset(91727525184977, "Ambience", -35.5, -24.2),
	SPK_AMB_Hub_WindChime = asset(79315903300965, "Ambience", -34.2, -27.9),
	SPK_KEEP_Carry_Start = asset(128179498645849, "SFX", -29.0, -12.9),
	SPK_KEEP_HeavyThrow_Release = asset(126975101807485, "SFX", -19.9, -4.4),
	SPK_KEEP_LeaderChange = asset(84816688584855, "SFX", -26.5, -9.8),
	SPK_KEEP_LeaderLost = asset(71465189267740, "SFX", -30.2, -17.7),
	SPK_KEEP_LitFuse_Burst = asset(82285598087008, "SFX", -17.1, -3.3),
	SPK_KEEP_LitFuse_Stage1 = asset(124995789245621, "SFX", -31.0, -15.4),
	SPK_KEEP_LitFuse_Stage2 = asset(85300912962506, "SFX", -27.0, -14.1),
	SPK_KEEP_NewCarrier = asset(130020541933179, "SFX", -17.9, -4.6),
	SPK_KEEP_Pumpkin_Appear = asset(118567055790187, "SFX", -25.5, -8.5),
	SPK_KEEP_Pumpkin_Reset = asset(76170558578905, "SFX", -23.4, -8.7),
	SPK_KEEP_QuickThrow = asset(131694131263085, "SFX", -22.0, -7.6),
	SPK_KEEP_Regrab_SamePlayer = asset(72523395703349, "SFX", -24.0, -8.3),
	SPK_KEEP_ScoreTick_Subtle = asset(110013414030216, "SFX", -35.0, -22.2),
	SPK_MAP_CS_BellStinger = asset(101362716432028, "SFX", -26.5, -13.8),
	SPK_MAP_CS_BellToll = asset(106279400199939, "SFX", -23.8, -11.7),
	SPK_MAP_CS_LanternIgnite = asset(108880055498899, "SFX", -24.7, -10.6),
	SPK_MATCH_Countdown_1 = asset(129248077047648, "SFX", -24.3, -3.6),
	SPK_MATCH_Countdown_2 = asset(135019435121617, "SFX", -24.5, -5.6),
	SPK_MATCH_Countdown_3 = asset(90592547120829, "SFX", -25.0, -4.7),
	SPK_MATCH_End = asset(97060428174746, "SFX", -22.7, -8.3),
	SPK_MATCH_Final10 = asset(130501956452988, "SFX", -22.9, -9.9),
	SPK_MATCH_Final10_Tick = asset(126174170211161, "SFX", -27.0, -13.9),
	SPK_MATCH_Final30 = asset(105918317020130, "SFX", -25.3, -14.1),
	SPK_MATCH_Intermission_Start = asset(139232073108983, "UI", -30.6, -18.3),
	SPK_MATCH_Live_Start = asset(140138290869932, "SFX", -22.5, -5.6),
	SPK_MATCH_Loadout_Open = asset(83239438731870, "UI", -28.9, -14.3),
	SPK_MATCH_PlayNext = asset(93850544131500, "UI", -27.5, -11.7),
	SPK_MATCH_Ready_All = asset(129206617688736, "UI", -25.4, -14.1),
	SPK_MATCH_ReturnSocial = asset(79593985393821, "UI", -28.9, -15.6),
	SPK_MATCH_Rewards = asset(89794770015606, "UI", -30.2, -13.7),
	SPK_MATCH_Scoreboard = asset(115397153314382, "UI", -30.0, -15.5),
	SPK_MON_Ghost_Phase_End = asset(76087220443762, "SFX", -23.4, -12.4),
	SPK_MON_Ghost_Phase_Start = asset(111980825462513, "SFX", -22.5, -12.8),
	SPK_MON_Ghost_ResultPose = asset(79889657116493, "SFX", -26.6, -14.4),
	SPK_MON_Ghost_Select = asset(123191717105947, "UI", -29.4, -19.4),
	SPK_MON_Ghost_Spawn = asset(88119598807491, "SFX", -26.8, -16.4),
	SPK_MON_Skeleton_RattleApart_Burst = asset(91842623435625, "SFX", -26.5, -11.4),
	SPK_MON_Skeleton_RattleApart_Reform = asset(130134178991859, "SFX", -18.7, -3.2),
	SPK_MON_Skeleton_RattleApart_Start = asset(87855985813653, "SFX", -19.6, -8.8),
	SPK_MON_Skeleton_ResultPose = asset(85030194530457, "SFX", -25.9, -10.7),
	SPK_MON_Skeleton_Select = asset(129605063188816, "UI", -27.0, -13.1),
	SPK_MON_Skeleton_Spawn = asset(73341580201168, "SFX", -24.3, -12.1),
	SPK_MON_Werewolf_Pounce_Air = asset(74636613902160, "SFX", -22.7, -10.2),
	SPK_MON_Werewolf_ResultPose = asset(90374714590888, "SFX", -26.3, -11.2),
	SPK_MON_Werewolf_Select = asset(98251824156946, "UI", -29.0, -14.6),
	SPK_MON_Werewolf_Spawn = asset(75802098052613, "SFX", -26.9, -13.0),
	SPK_MON_Witch_HexGust_Cast = asset(97943815797701, "SFX", -24.6, -11.3),
	SPK_MON_Witch_HexGust_Impact = asset(75720302831933, "SFX", -23.3, -6.6),
	SPK_MON_Witch_HexGust_Travel = asset(137374612483337, "SFX", -23.2, -10.3),
	SPK_MON_Witch_ResultPose = asset(128737151231232, "SFX", -25.4, -12.6),
	SPK_MON_Witch_Select = asset(135934229032071, "UI", -28.1, -17.2),
	SPK_MON_Witch_Spawn = asset(81124376857286, "SFX", -26.7, -12.3),
	SPK_UI_Back = asset(119719556782532, "UI", -30.0, -14.7),
	SPK_UI_Challenge_Complete = asset(136584720031981, "UI", -25.7, -12.1),
	SPK_UI_Challenge_Progress = asset(140697416721508, "UI", -32.5, -23.2),
	SPK_UI_Close_Panel = asset(100469589867090, "UI", -32.5, -16.5),
	SPK_UI_Coin_Gain = asset(102302740965315, "UI", -31.4, -14.8),
	SPK_UI_Countdown_Final = asset(91945644731669, "UI", -29.4, -11.4),
	SPK_UI_Countdown_Tick = asset(122173271070520, "UI", -27.0, -13.6),
	SPK_UI_Error = asset(132233734789710, "UI", -29.6, -15.2),
	SPK_UI_Focus_Controller = asset(111850036892761, "UI", -33.0, -17.0),
	SPK_UI_Hover_Subtle = asset(131602605137836, "UI", -38.0, -21.0),
	SPK_UI_Leader_Change = asset(134563589286621, "UI", -28.2, -13.1),
	SPK_UI_Level_Up = asset(97031115053970, "UI", -25.2, -7.2),
	SPK_UI_MatchFound = asset(120437364462119, "UI", -27.7, -17.4),
	SPK_UI_Open_Panel = asset(114922125326662, "UI", -32.0, -14.9),
	SPK_UI_Press_Primary = asset(130561900504904, "UI", -27.0, -8.2),
	SPK_UI_Press_Secondary = asset(126195703110909, "UI", -30.0, -12.3),
	SPK_UI_Ready_Lock = asset(70582703629257, "UI", -28.1, -8.1),
	SPK_UI_Reward_Unlock = asset(84710601696471, "UI", -26.8, -10.0),
	SPK_UI_Save = asset(86742866642451, "UI", -32.3, -19.7),
	SPK_UI_Score_Gain = asset(134284946490215, "UI", -32.9, -21.1),
	SPK_UI_Select = asset(87580149578789, "UI", -30.0, -12.8),
	SPK_UI_Success = asset(77149538036858, "UI", -30.2, -13.5),
	SPK_UI_Tab = asset(98770942899364, "UI", -30.0, -9.2),
	SPK_UI_Toast = asset(89773417816778, "UI", -31.5, -21.5),
	SPK_UI_XP_Gain = asset(134508690238757, "UI", -34.7, -16.3),
	SPK_YARD_Tutorial_Hint = asset(132933007948272, "UI", -33.1, -20.9),
	SPK_YARD_Tutorial_Objective = asset(82400408685261, "UI", -27.4, -12.3),
	SPK_YARD_Tutorial_StepComplete = asset(131155483985781, "UI", -28.2, -10.1),
	-- Music (original, owner pre-approved 2026-10-19; docs/audio/MUSIC_DESIGN.md). Id 0 = not
	-- uploaded yet = silent. lufs/peak are measured from the masters (tools/music/analyze.mjs);
	-- the id comes from tools/audio/apply-uploads.mjs once a master is uploaded.
	SS_Hub_Theme = asset(137967771840350, "Music", -20.0, -5.62),
	SS_Yard_Theme = asset(71672766787740, "Music", -20.0, -6.1),
	SS_Keep_Normal = asset(135324404671165, "Music", -18.0, -1.63),
	SS_Keep_Hot = asset(139217304405378, "Music", -18.0, -2.34),
	SS_Shop_Theme = asset(72139739862941, "Music", -20.0, -3.87),
	SS_MonsterSelect = asset(79780061593939, "Music", -18.0, -3.79),
	SS_Ranked_Theme = asset(114582607774417, "Music", -18.0, -3.74),
	SS_Ready_Sting = asset(128498352332150, "Music", -17.0, -6.21),
	SS_Results_TopKeepers = asset(97616648171998, "Music", -17.01, -1.01),
	SS_Results_Finish = asset(132384670634017, "Music", -17.01, -1.05),
	SS_Results_Practice = asset(82388586365174, "Music", -17.0, -4.96),
	SS_LevelUp_Sting = asset(132292824429206, "Music", -17.0, -5.35),
	SS_Unlock_Sting = asset(76112508879134, "Music", -17.0, -3.18),
	SS_Mastery_Sting = asset(82062152065961, "Music", -17.0, -3.35),
	SS_RankUp_Sting = asset(77698915024128, "Music", -17.0, -6.77),
	SS_Graduation_Sting = asset(139108822100665, "Music", -17.0, -1.05),
	-- Launch monster ability one-shots (original, mono; owner pre-approved 2026-10-19; rendered by
	-- tools/music/sfx.mjs and measured from the written files). Id 0 = not uploaded yet = silent.
	SPK_MON_Gargoyle_StoneDrop_Dive = asset(127808996853151, "SFX", -22.0, -10.8),
	SPK_MON_Gargoyle_StoneDrop_Land = asset(84539958146600, "SFX", -19.6, -2.1),
	SPK_MON_Mummy_TangleWrap = asset(127662823021097, "SFX", -22.0, -4.2),
	SPK_MON_Patchwork_StaticSlam = asset(107506561389461, "SFX", -20.0, -7.8),
	SPK_MON_Scarecrow_CrowScatter = asset(108553113175705, "SFX", -22.0, -7.3),
	SPK_MON_Slime_SludgeSlide = asset(105538459127256, "SFX", -22.0, -10.5),
	SPK_MON_Vampire_BatBurst = asset(101623015166239, "SFX", -22.0, -7.7),
	SPK_UI_Crate_Latch = asset(105754145301175, "SFX", -24.0, -9.5),
	SPK_UI_Crate_LidOpen = asset(99101733905597, "SFX", -23.0, -7.5),
}
-- stylua: ignore end

-- Mix tiers: the target loudness (LUFS, before the SoundGroup sliders) of a cue in each tier.
local TIER_LEVEL: { [Tier]: number } = {
	critical = -21,
	world = -24,
	ui = -31,
	ambience = -38,
}
local HEADROOM = -1 -- dBTP: a gain never pushes the chosen take's true peak above this
local MAX_VOLUME = 2 -- at most +6 dB over the master
local MIN_VOLUME = 0.05

-- The Sound.Volume that brings `source` to `level` LUFS within the headroom and gain caps.
local function volumeFor(source: Asset, level: number): number
	local gainDb = math.min(level - source.lufs, HEADROOM - source.peak)
	return math.clamp(10 ^ (gainDb / 20), MIN_VOLUME, MAX_VOLUME)
end

local function cue(group: Mix.Group, tier: Tier, o: Options): Cue
	local source = if o.source then ASSETS[o.source] else nil
	assert(o.source == nil or source ~= nil, "unapproved sound source " .. tostring(o.source))
	local level = o.level or TIER_LEVEL[tier]
	return table.freeze({
		id = if source then source.id else 0,
		group = group,
		tier = tier,
		volume = if source then volumeFor(source, level) else 0.5,
		pitch = table.freeze(table.clone(o.pitch or { 1, 1 })),
		loop = o.loop == true,
		spatial = o.spatial == true,
		rolloff = if o.rolloff then table.freeze(table.clone(o.rolloff)) else nil,
		gap = o.gap or 0.05,
		burst = o.burst,
		window = o.window,
		masks = if o.masks then table.freeze(table.clone(o.masks)) else nil,
		source = o.source,
		pending = o.pending,
	})
end

local PUMPKIN = { 12, 180 }
local ATTACK = { 10, 140 }
local WORLD = { 20, 260 }
local VARY = { 0.97, 1.03 }

local cues: { [string]: Cue } = {
	-- UI: the shared button feel (Ink/Feel), panel motion (Ink/Motion), toasts (Ink/Pieces).
	UI_Hover = cue("UI", "ui", {
		source = "SPK_UI_Hover_Subtle",
		level = -38,
		pitch = VARY,
		gap = 0.08,
		burst = 3,
		window = 0.6,
	}),
	UI_Focus = cue("UI", "ui", { source = "SPK_UI_Focus_Controller", level = -34, gap = 0.12 }),
	UI_Press_Primary = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Press_Primary", level = -29, pitch = VARY }
	),
	UI_Press_Secondary = cue("UI", "ui", { source = "SPK_UI_Press_Secondary", pitch = VARY }),
	UI_Back = cue("UI", "ui", { source = "SPK_UI_Back", pitch = VARY }),
	UI_Tab = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Tab", pitch = VARY, gap = 0.08, burst = 4, window = 0.6 }
	),
	UI_Ready = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Ready_Lock", level = -29, gap = 0.5, masks = { "UI_Stamp" } }
	),
	UI_Paper_Open = cue("UI", "ui", { source = "SPK_UI_Open_Panel", level = -33, gap = 0.15 }),
	UI_Paper_Close = cue("UI", "ui", { source = "SPK_UI_Close_Panel", level = -33, gap = 0.15 }),
	UI_Stamp = cue("UI", "ui", { source = "SPK_UI_Select", gap = 0.12, burst = 3, window = 0.8 }),
	UI_Toast = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Toast", level = -32, gap = 0.3, burst = 3, window = 2 }
	),
	UI_Error = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Error", level = -30, gap = 0.3, burst = 3, window = 2 }
	),
	UI_Success = cue("UI", "ui", { source = "SPK_UI_Success", level = -30, gap = 0.3 }),
	UI_LeaderChange = cue("UI", "ui", { source = "SPK_UI_Leader_Change", gap = 2 }),
	UI_MatchFound = cue("UI", "ui", { source = "SPK_UI_MatchFound", level = -29, gap = 2 }),

	-- Progression moments.
	Mastery_CandleLit = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Challenge_Complete", level = -30, gap = 0.1, burst = 4, window = 1.5 }
	),
	Mastery_CandleTen = cue("UI", "ui", {
		source = "SPK_UI_Level_Up",
		level = -28,
		gap = 1,
		masks = { "Mastery_CandleLit", "UI_Stamp" },
	}),
	Roster_Unlock = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Reward_Unlock", level = -29, gap = 1, masks = { "UI_Stamp" } }
	),
	Rewards_Coin = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Coin_Gain", level = -32, pitch = VARY, gap = 0.3 }
	),
	Rewards_XP = cue("UI", "ui", { source = "SPK_UI_XP_Gain", level = -33, gap = 0.3 }),
	Rewards_Score = cue("UI", "ui", { source = "SPK_UI_Score_Gain", level = -33, gap = 0.3 }),
	Rewards_LevelUp = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Level_Up", level = -28, gap = 1, masks = { "UI_Stamp" } }
	),

	-- The Yard (Presentation/Cinematic/YardPresentation hooks): monster doors and graduation.
	Yard_Bell = cue("SFX", "world", { source = "SPK_MAP_CS_BellToll", gap = 1 }),
	Yard_DoorWake = cue("SFX", "world", { pending = "a door master (none recorded)", gap = 0.3 }),
	-- The Wardrobe Trunk (Presentation/Crate/CrateReveal): the padlock and the heavy lid.
	Crate_Latch = cue("SFX", "ui", { source = "SPK_UI_Crate_Latch", gap = 0.5 }),
	Crate_LidOpen = cue("SFX", "ui", { source = "SPK_UI_Crate_LidOpen", gap = 0.5 }),
	-- The crate family (UX/CrateTypes): each crate's own latch and lid voice. Until each has its own
	-- master they are the approved crate (and paper panel) masters at their own pitch: a light brass
	-- turn-button, a heavy iron bolt, a paper band and box lid, a small bronze hook.
	Crate_Curio_Turn = cue(
		"SFX",
		"ui",
		{ source = "SPK_UI_Crate_Latch", pitch = { 1.2, 1.26 }, gap = 0.5 }
	),
	Crate_Curio_Lid = cue(
		"SFX",
		"ui",
		{ source = "SPK_UI_Crate_LidOpen", pitch = { 1.08, 1.12 }, gap = 0.5 }
	),
	Crate_Monster_Bolt = cue(
		"SFX",
		"ui",
		{ source = "SPK_UI_Crate_Latch", pitch = { 0.78, 0.82 }, gap = 0.5 }
	),
	Crate_Monster_Lid = cue(
		"SFX",
		"ui",
		{ source = "SPK_UI_Crate_LidOpen", pitch = { 0.8, 0.84 }, gap = 0.5 }
	),
	Crate_Parcel_Peel = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Open_Panel", pitch = { 0.84, 0.88 }, gap = 0.5 }
	),
	Crate_Parcel_Lid = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Close_Panel", pitch = { 0.72, 0.76 }, gap = 0.5 }
	),
	Crate_Seasonal_Hook = cue(
		"SFX",
		"ui",
		{ source = "SPK_UI_Crate_Latch", pitch = { 1.34, 1.4 }, gap = 0.5 }
	),
	Crate_Seasonal_Lid = cue(
		"SFX",
		"ui",
		{ source = "SPK_UI_Crate_LidOpen", pitch = { 1.16, 1.2 }, gap = 0.5 }
	),
	Yard_DoorOpen = cue("Music", "world", { source = "SS_Unlock_Sting", level = -26, gap = 0.3 }),
	Yard_Choose = cue("UI", "ui", { source = "SPK_UI_Select", gap = 0.5 }),
	Yard_GateOpen = cue("Music", "world", { source = "SS_Graduation_Sting", level = -25, gap = 1 }),

	-- The First Knock's screens (UI/Screens/TutorialScreens) and the Keep HUD's contextual tips.
	Tutorial_Objective = cue(
		"UI",
		"ui",
		{ source = "SPK_YARD_Tutorial_Objective", level = -29, gap = 1 }
	),
	Tutorial_StepComplete = cue("UI", "ui", {
		source = "SPK_YARD_Tutorial_StepComplete",
		level = -29,
		gap = 1,
		masks = { "UI_Stamp" },
	}),
	Tutorial_Hint = cue(
		"UI",
		"ui",
		{ source = "SPK_YARD_Tutorial_Hint", level = -33, gap = 3, masks = { "UI_Stamp" } }
	),

	-- Keep the Pumpkin (PumpkinAudioCues from the objective's replicated attributes).
	Pumpkin_Pickup = cue("SFX", "critical", {
		source = "SPK_KEEP_Carry_Start",
		pitch = { 0.98, 1.02 },
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_NewCarrier = cue("SFX", "critical", {
		source = "SPK_KEEP_NewCarrier",
		level = -19,
		pitch = VARY,
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_Regrab = cue(
		"SFX",
		"critical",
		{ source = "SPK_KEEP_Regrab_SamePlayer", spatial = true, rolloff = PUMPKIN, gap = 0.15 }
	),
	Pumpkin_Throw = cue("SFX", "critical", {
		source = "SPK_KEEP_QuickThrow",
		pitch = { 0.96, 1.04 },
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_ThrowHeavy = cue("SFX", "critical", {
		source = "SPK_KEEP_HeavyThrow_Release",
		level = -19,
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_Impact = cue("SFX", "critical", {
		pending = "SPK_KEEP_Impact_Light (TEMP_AUDIO, not approved)",
		spatial = true,
		rolloff = PUMPKIN,
		gap = 0.15,
	}),
	Pumpkin_Reset = cue("SFX", "critical", {
		source = "SPK_KEEP_Pumpkin_Reset",
		level = -22,
		spatial = true,
		rolloff = WORLD,
		gap = 0.5,
	}),
	Fuse_Stage1 = cue("SFX", "critical", {
		source = "SPK_KEEP_LitFuse_Stage1",
		level = -27,
		loop = true,
		spatial = true,
		rolloff = PUMPKIN,
	}),
	Fuse_Stage2 = cue("SFX", "critical", {
		source = "SPK_KEEP_LitFuse_Stage2",
		level = -25,
		loop = true,
		spatial = true,
		rolloff = PUMPKIN,
	}),
	-- No approved Stage 3 loop (SPK_KEEP_LitFuse_Stage3 is TEMP_AUDIO): the Stage 2 loop runs a
	-- touch faster and louder so the escalation never drops to silence at the most urgent moment.
	Fuse_Stage3 = cue("SFX", "critical", {
		source = "SPK_KEEP_LitFuse_Stage2",
		pending = "SPK_KEEP_LitFuse_Stage3 (TEMP_AUDIO, not approved)",
		level = -23,
		pitch = { 1.12, 1.12 },
		loop = true,
		spatial = true,
		rolloff = PUMPKIN,
	}),
	Fuse_Burst = cue("SFX", "critical", {
		source = "SPK_KEEP_LitFuse_Burst",
		level = -17,
		spatial = true,
		rolloff = WORLD,
		gap = 0.5,
	}),

	-- Live scores (ScoreAudioCues over MatchState.Scores): the local carrier's points and the lead.
	Keep_ScoreTick = cue("SFX", "world", {
		source = "SPK_KEEP_ScoreTick_Subtle",
		level = -35,
		pitch = { 0.98, 1.02 },
		gap = 0.9,
		burst = 6,
		window = 8,
	}),
	Keep_LeaderTaken = cue(
		"SFX",
		"world",
		{ source = "SPK_KEEP_LeaderChange", level = -25, gap = 3, masks = { "UI_LeaderChange" } }
	),
	Keep_LeaderLost = cue(
		"SFX",
		"world",
		{ source = "SPK_KEEP_LeaderLost", level = -28, gap = 3, masks = { "UI_LeaderChange" } }
	),

	-- Capture the Pumpkin (UX/CaptureHudView.CUES, played by GameAudio from MatchState.CaptureEvents).
	-- No approved master fits any of them yet, so every one is SILENT until the sound pass makes,
	-- approves and uploads it (id 0 = silent; `pending` names the sound each waits for). Each has a
	-- visual equivalent on the HUD (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §8) and team-relative
	-- variants so "ours" and "theirs" can sound different once they exist.
	Capture_StolenMine = cue("SFX", "critical", {
		pending = "capture steal alarm, owners: a cracked bell and a hollow knock",
		gap = 1,
	}),
	Capture_StolenTheirs = cue("SFX", "world", {
		pending = "capture steal, everyone else: a wooden creak",
		gap = 1,
	}),
	Capture_ReturnedMine = cue("SFX", "critical", {
		pending = "capture return, owners: a warm reassuring chime",
		gap = 1,
	}),
	Capture_ReturnedTheirs = cue("SFX", "world", {
		pending = "capture return, attackers: a muted 'denied' pluck",
		gap = 1,
	}),
	Capture_ScoredMine = cue("SFX", "critical", {
		pending = "capture sting, scoring team: short triumphant sting (2 s or less)",
		gap = 1,
	}),
	Capture_ScoredTheirs = cue("SFX", "critical", {
		pending = "capture sting, other team: a low drum (2 s or less)",
		gap = 1,
	}),
	Capture_LastStand = cue("SFX", "world", {
		pending = "overtime start: a single bell toll (Last Stand)",
		gap = 2,
	}),
	Capture_Overtime = cue("SFX", "world", {
		pending = "overtime start: a single bell toll (Sudden Death)",
		gap = 2,
	}),
	Capture_CandleWarn = cue("SFX", "world", {
		pending = "Candle warning: a slow guttering tick, at most 2 per second",
		gap = 0.5,
	}),
	Capture_Jostle = cue("SFX", "critical", {
		pending = "Jostle: a dry crack on the carried pumpkin",
		gap = 0.3,
	}),
	Capture_Fumble = cue("SFX", "critical", {
		pending = "fumble: a pop and a rattle, distinct from the Jostle",
		gap = 0.3,
	}),
	Capture_Pending = cue("SFX", "world", {
		pending = "pending capture: a soft held tone, patience not alarm",
		gap = 3,
	}),

	-- Monster abilities (MonsterAudioCues from the actor's replicated attributes), heavy hits.
	Ability_Werewolf = cue("SFX", "critical", {
		source = "SPK_MON_Werewolf_Pounce_Air",
		pitch = { 0.96, 1.04 },
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Witch = cue("SFX", "critical", {
		source = "SPK_MON_Witch_HexGust_Cast",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Ghost = cue("SFX", "critical", {
		source = "SPK_MON_Ghost_Phase_Start",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Skeleton = cue("SFX", "critical", {
		source = "SPK_MON_Skeleton_RattleApart_Start",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Witch_GustTravel = cue("SFX", "critical", {
		source = "SPK_MON_Witch_HexGust_Travel",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Witch_GustImpact = cue("SFX", "critical", {
		source = "SPK_MON_Witch_HexGust_Impact",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.1,
		burst = 3,
		window = 0.5,
	}),
	Ghost_PhaseEnd = cue("SFX", "critical", {
		source = "SPK_MON_Ghost_Phase_End",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Skeleton_Burst = cue("SFX", "critical", {
		source = "SPK_MON_Skeleton_RattleApart_Burst",
		level = -24,
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Skeleton_Reform = cue("SFX", "critical", {
		source = "SPK_MON_Skeleton_RattleApart_Reform",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	-- The five launch monsters that had no ability sound, plus the Vampire's own Bat Burst (until
	-- it has an uploaded id MonsterAudioCues keeps playing Ability_Werewolf for it). Silent until
	-- uploaded (id 0). The Gargoyle's dive and landing are two beats (MonsterAudioCues.stoneBeat).
	Ability_Vampire = cue("SFX", "critical", {
		source = "SPK_MON_Vampire_BatBurst",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Mummy = cue("SFX", "critical", {
		source = "SPK_MON_Mummy_TangleWrap",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Patchwork = cue("SFX", "critical", {
		source = "SPK_MON_Patchwork_StaticSlam",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Scarecrow = cue("SFX", "critical", {
		source = "SPK_MON_Scarecrow_CrowScatter",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Gargoyle = cue("SFX", "critical", {
		source = "SPK_MON_Gargoyle_StoneDrop_Dive",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Gargoyle_StoneLand = cue("SFX", "critical", {
		source = "SPK_MON_Gargoyle_StoneDrop_Land",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Ability_Slime = cue("SFX", "critical", {
		source = "SPK_MON_Slime_SludgeSlide",
		pitch = VARY,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.2,
	}),
	Hit_Heavy = cue("SFX", "critical", {
		pending = "SPK_KEEP_Impact_Heavy (TEMP_AUDIO, not approved)",
		spatial = true,
		rolloff = ATTACK,
		gap = 0.15,
	}),

	-- Match lifecycle (MatchState Cue / Phase / PhaseEndsAt; MatchAudioCues).
	Match_Intermission = cue("UI", "ui", { source = "SPK_MATCH_Intermission_Start", gap = 2 }),
	Match_LoadoutOpen = cue(
		"UI",
		"ui",
		{ source = "SPK_MATCH_Loadout_Open", level = -30, gap = 1 }
	),
	Match_LoadoutTick = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Countdown_Tick", level = -31, gap = 0.5 }
	),
	Match_LoadoutFinal = cue(
		"UI",
		"ui",
		{ source = "SPK_UI_Countdown_Final", level = -30, gap = 0.5 }
	),
	Match_ReadyAll = cue("UI", "ui", { source = "SPK_MATCH_Ready_All", level = -29, gap = 2 }),
	Match_Countdown3 = cue("SFX", "world", { source = "SPK_MATCH_Countdown_3", gap = 0.5 }),
	Match_Countdown2 = cue("SFX", "world", { source = "SPK_MATCH_Countdown_2", gap = 0.5 }),
	Match_Countdown1 = cue("SFX", "world", { source = "SPK_MATCH_Countdown_1", gap = 0.5 }),
	Match_LiveStart = cue(
		"SFX",
		"world",
		{ source = "SPK_MATCH_Live_Start", level = -22, gap = 1 }
	),
	Match_Final30 = cue("SFX", "world", { source = "SPK_MATCH_Final30", gap = 1 }),
	Match_Final10 = cue("SFX", "world", { source = "SPK_MATCH_Final10", gap = 1 }),
	Match_Final10Tick = cue(
		"SFX",
		"world",
		{ source = "SPK_MATCH_Final10_Tick", level = -27, gap = 0.5 }
	),
	Match_End = cue("SFX", "world", { source = "SPK_MATCH_End", level = -23, gap = 1 }),
	Match_Top3 = cue(
		"Music",
		"world",
		{ pending = "SPK_MATCH_Top3_First (TEMP_AUDIO, not approved)", gap = 1 }
	),
	Match_Scoreboard = cue("UI", "ui", { source = "SPK_MATCH_Scoreboard", gap = 1 }),
	Match_Rewards = cue("UI", "ui", { source = "SPK_MATCH_Rewards", level = -30, gap = 1 }),
	Match_Return = cue("UI", "ui", { source = "SPK_MATCH_ReturnSocial", level = -30, gap = 1 }),
	Match_PlayNext = cue("UI", "ui", { source = "SPK_MATCH_PlayNext", level = -29, gap = 1 }),

	-- Crooked Suburb presentation slots (Maps/CrookedSuburb/Audio, played by SequencePlayer).
	Map_CS_IntroSting = cue(
		"Music",
		"world",
		{ pending = "SPK_MAP_CS_IntroSting (TEMP_AUDIO, not approved)" }
	),
	Map_CS_LanternIgnite = cue(
		"SFX",
		"world",
		{ source = "SPK_MAP_CS_LanternIgnite", level = -25 }
	),
	Map_CS_BellStinger = cue("SFX", "world", { source = "SPK_MAP_CS_BellStinger" }),
	Map_CS_PumpkinCue = cue("SFX", "world", { source = "SPK_KEEP_Pumpkin_Appear" }),
	Map_CS_OutroSting = cue(
		"Music",
		"world",
		{ pending = "SPK_MAP_CS_OutroSting (TEMP_AUDIO, not approved)" }
	),
	Map_CS_BellToll = cue("SFX", "world", { source = "SPK_MAP_CS_BellToll" }),
	Map_CS_Ambience = cue(
		"Ambience",
		"ambience",
		{ pending = "SPK_AMB_CrookedSuburb_Bed (TEMP_AUDIO, not approved)", loop = true }
	),

	-- The Hub's sparse one-shots (Presentation/Audio/HubAmbience, Shared/Audio/AmbienceSchedule).
	Hub_DistantBell = cue("Ambience", "ambience", { source = "SPK_AMB_Hub_DistantBell", gap = 20 }),
	Hub_WindChime = cue(
		"Ambience",
		"ambience",
		{ source = "SPK_AMB_Hub_WindChime", level = -39, gap = 8 }
	),

	-- Music (Presentation/Audio/MusicDirector; Shared/Audio/MusicState picks the state). Beds sit
	-- well under the SFX tiers (the Music slider has its own group); a cue is silent until its
	-- stem has an uploaded id (ASSETS). The loops are never played as one-shots: the director owns
	-- the one music channel.
	Music_Hub = cue("Music", "world", { source = "SS_Hub_Theme", level = -29, loop = true }),
	Music_Yard = cue("Music", "world", { source = "SS_Yard_Theme", level = -29, loop = true }),
	Music_KeepNormal = cue(
		"Music",
		"world",
		{ source = "SS_Keep_Normal", level = -28, loop = true }
	),
	Music_KeepHot = cue("Music", "world", { source = "SS_Keep_Hot", level = -28, loop = true }),
	Music_Shop = cue("Music", "world", { source = "SS_Shop_Theme", level = -29, loop = true }),
	Music_MonsterSelect = cue(
		"Music",
		"world",
		{ source = "SS_MonsterSelect", level = -28, loop = true }
	),
	Music_Ranked = cue("Music", "world", { source = "SS_Ranked_Theme", level = -28, loop = true }),
	Sting_Ready = cue("Music", "world", { source = "SS_Ready_Sting", level = -26, gap = 1 }),
	Sting_TopKeepers = cue(
		"Music",
		"world",
		{ source = "SS_Results_TopKeepers", level = -25, gap = 1 }
	),
	Sting_Finish = cue("Music", "world", { source = "SS_Results_Finish", level = -25, gap = 1 }),
	Sting_Practice = cue(
		"Music",
		"world",
		{ source = "SS_Results_Practice", level = -26, gap = 1 }
	),
	-- A rank moment on the Ranked result slip (Promoted / Ranked!).
	Sting_RankUp = cue("Music", "world", { source = "SS_RankUp_Sting", level = -25, gap = 2 }),
}

-- Monster presentation: the card picked (Select), the body entering the map (Spawn) and the Top 3
-- pose (ResultPose), one approved master per monster.
local MONSTERS: { [string]: string } = {
	werewolf = "Werewolf",
	witch = "Witch",
	ghost = "Ghost",
	skeleton = "Skeleton",
}
for _, key in MONSTERS do
	cues["Select_" .. key] = cue(
		"UI",
		"ui",
		{ source = "SPK_MON_" .. key .. "_Select", level = -30, gap = 0.4, burst = 3, window = 2 }
	)
	cues["Spawn_" .. key] = cue("SFX", "world", {
		source = "SPK_MON_" .. key .. "_Spawn",
		level = -26,
		spatial = true,
		rolloff = ATTACK,
		gap = 0.3,
		burst = 3,
		window = 2,
	})
	cues["ResultPose_" .. key] =
		cue("SFX", "world", { source = "SPK_MON_" .. key .. "_ResultPose", level = -27, gap = 0.3 })
end

-- The First Knock's hooks (Tutorial/FirstKnockAudio), in the group that module assigns.
local TUTORIAL: { [string]: Options } = {
	Tutorial_FinalBell = { source = "SPK_MAP_CS_BellToll" },
	Tutorial_Bell = { source = "SPK_MAP_CS_LanternIgnite", level = -25 }, -- the lanterns wake
	Tutorial_Reward = { source = "SPK_UI_Reward_Unlock", level = -29 },
	Tutorial_PumpkinReveal = { source = "SPK_KEEP_Pumpkin_Appear" },
	Tutorial_Arrival = { source = "SS_LevelUp_Sting", level = -26 }, -- the Curl rising: the title card
	Tutorial_Knock = { pending = "a door knock master (none recorded)" },
	Tutorial_DoorOpen = { pending = "a door master (none recorded)" },
	Tutorial_DashGate = { pending = "a gate master (none recorded)" },
	Tutorial_LitFuseLesson = { pending = "nothing: the pumpkin's own fuse loop already sounds" },
	Tutorial_MonsterPreview = { pending = "nothing: the display's ability cue already sounds" },
	Tutorial_GateOpen = { pending = "a gate master (none recorded)" },
}
for hook in FirstKnockAudio.HOOKS do
	local group: Mix.Group = FirstKnockAudio.GROUPS[hook] :: any
	local tier: Tier = if FirstKnockAudio.GROUPS[hook] == "UI" then "ui" else "world"
	local o = table.clone(TUTORIAL[hook] or {})
	o.gap = 0.3
	cues[hook] = cue(group, tier, o)
end

local SoundRegistry = {}

SoundRegistry.ASSETS = table.freeze(ASSETS)
SoundRegistry.CUES = table.freeze(cues)
SoundRegistry.TIER_LEVEL = table.freeze(TIER_LEVEL)
SoundRegistry.HEADROOM = HEADROOM
SoundRegistry.MAX_VOLUME = MAX_VOLUME
SoundRegistry.volumeFor = volumeFor

function SoundRegistry.get(name: string): Cue?
	return cues[name]
end

-- True when the cue is unknown or has no uploaded approved asset (id 0): nothing may play.
function SoundRegistry.silent(name: string): boolean
	local entry = cues[name]
	return entry == nil or entry.id <= 0
end

-- The SoundId for a playable cue, or nil while it is silent.
function SoundRegistry.uri(name: string): string?
	local entry = cues[name]
	if entry == nil or entry.id <= 0 then
		return nil
	end
	return "rbxassetid://" .. tostring(entry.id)
end

-- The ability cue for a monster id (MonsterCatalog), or nil.
function SoundRegistry.abilityCue(monster: any): string?
	local key = if typeof(monster) == "string" then MONSTERS[monster] else nil
	return if key then "Ability_" .. key else nil
end

-- A monster's presentation cue ("Select", "Spawn" or "ResultPose"), or nil.
function SoundRegistry.monsterCue(monster: any, kind: string): string?
	local key = if typeof(monster) == "string" then MONSTERS[monster] else nil
	local name = if key then kind .. "_" .. key else nil
	return if name and cues[name] then name else nil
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
