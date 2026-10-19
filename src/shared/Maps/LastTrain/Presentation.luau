--!strict
-- Last Train presentation data: the authored intro and outro sequences (beats against camera markers
-- in Layout) and the title/mode/objective strings. Played by the client's Presentation/Cinematic
-- SequencePlayer; registered in UX/SequenceRegistry as "MapIntro:last_train" / "MapOutro:last_train"
-- with hard time caps.
--
-- Intro (5.6 s inside the 8 s Intro phase): darkness over the yard with the moon and the engine's
-- silhouette, a far whistle -> the lamps ignite outside-in (pods and gates, platforms and the track
-- field) -> across the platform to the west depot -> the engine and the turntable settle into frame
-- -> the hub catches the pumpkin light -> title, mode and objective cards land -> a pull-back over
-- the yard hands the camera to the players for the countdown.
-- Outro (4.2 s inside the 5 s Outro phase): the hub flares, the lamps gutter out inside-out, the
-- camera climbs to the engine and out over the yard.
-- A Capture intro variant swaps the mode and objective cards; the catalog entry points at the Keep
-- the Pumpkin pair and the variant is selected by the client once per-mode sequences land.
--
-- Strings are PROVISIONAL copy; final typography and layout come from Figma.

local MapSequences = require(script.Parent.Parent.MapSequences)

local function intro(id: string, modeText: string, objectiveText: string): MapSequences.Sequence
	return {
		id = id,
		moment = "MapIntro",
		duration = 5.6,
		beats = {
			{ at = 0, kind = "fade", value = 1, seconds = 0 },
			{ at = 0, kind = "lanterns", value = 0, seconds = 0 }, -- every lamp out
			{ at = 0, kind = "camera", marker = "intro_wide", seconds = 0, cut = true },
			{ at = 0.1, kind = "fade", value = 0, seconds = 0.6 },
			{ at = 0.2, kind = "sound", cue = "intro_sting" },
			{ at = 0.4, kind = "sound", cue = "whistle" },
			{ at = 0.5, kind = "lanterns", value = 1, seconds = 1.0 }, -- pods, gates, door lamps
			{
				at = 0.9,
				kind = "camera",
				marker = "intro_lamps",
				seconds = 0.9,
				cut = true,
				push = 14,
			},
			{ at = 1.1, kind = "sound", cue = "lantern_ignite" },
			{ at = 1.6, kind = "lanterns", value = 2, seconds = 0.6 }, -- platforms and the track field
			{
				at = 1.8,
				kind = "camera",
				marker = "intro_depot",
				seconds = 1.0,
				cut = true,
				push = 6,
			},
			{ at = 2.6, kind = "camera", marker = "intro_engine", seconds = 0, cut = true },
			{ at = 2.6, kind = "sound", cue = "engine_hiss" },
			{ at = 2.9, kind = "camera", marker = "intro_hub", seconds = 0, cut = true },
			{ at = 2.9, kind = "lanterns", value = 3, seconds = 0.4 }, -- the hub
			{ at = 3.0, kind = "objective", value = 1, seconds = 0.5 }, -- pumpkin light blooms
			{ at = 3.0, kind = "sound", cue = "pumpkin_cue" },
			{ at = 3.1, kind = "title", text = "mapTitle", seconds = 1.6 },
			{ at = 3.6, kind = "title", text = modeText, seconds = 1.2 },
			{ at = 4.2, kind = "title", text = objectiveText, seconds = 1.3 },
			{ at = 4.2, kind = "camera", marker = "intro_land", seconds = 1.4 },
		},
	}
end

local outro: MapSequences.Sequence = {
	id = "last_train_outro",
	moment = "MapOutro",
	duration = 4.2,
	beats = {
		{ at = 0, kind = "camera", marker = "outro_hub", seconds = 0, cut = true },
		{ at = 0, kind = "sound", cue = "outro_sting" },
		{ at = 0.1, kind = "objective", value = 2, seconds = 0.5 }, -- hub flare
		{ at = 0.4, kind = "sound", cue = "whistle" },
		{ at = 0.6, kind = "lanterns", value = -3, seconds = 0.5 }, -- the hub out first
		{ at = 1.0, kind = "lanterns", value = -2, seconds = 0.5 },
		{ at = 1.2, kind = "camera", marker = "outro_engine", seconds = 1.4 },
		{ at = 1.4, kind = "lanterns", value = -1, seconds = 0.5 },
		{ at = 2.6, kind = "camera", marker = "outro_wide", seconds = 1.4 },
		{ at = 3.4, kind = "fade", value = 1, seconds = 0.8 },
	},
}

return table.freeze({
	strings = table.freeze({
		mapTitle = "LAST TRAIN",
		mapSubtitle = "THE MOONLIT TRAINYARD",
		modeTitle = "KEEP THE PUMPKIN",
		objective = "HOLD THE PUMPKIN TO SCORE",
		modeTitleCapture = "CAPTURE THE PUMPKIN",
		objectiveCapture = "STEAL THEIRS. BRING IT HOME.",
	}),
	sequences = table.freeze({
		intro("last_train_intro", "modeTitle", "objective"),
		intro("last_train_intro_capture", "modeTitleCapture", "objectiveCapture"),
		outro,
	}),
})
