--!strict
-- Crooked Suburb presentation data: the authored intro and outro sequences (beats against camera
-- markers in Layout) and the title/mode/objective strings. Played by the client's
-- Presentation/Cinematic SequencePlayer; registered in UX/SequenceRegistry as
-- "MapIntro:crooked_suburb" / "MapOutro:crooked_suburb" with hard time caps.
--
-- Intro (5.6 s inside the 8 s Intro phase): darkness over the woods with the moon and the tower
-- silhouette → the lanterns ignite outside-in → down the Leaning Row alley → the bell tower settles
-- into frame on a bell stinger → the shrine catches the pumpkin light → title, mode and objective
-- cards land → a pull-back over the plaza hands the camera to the players for the countdown.
-- Outro (4.2 s inside the 5 s Outro phase): the bell tolls, the lanterns gutter out inside-out,
-- the shrine flares, the camera climbs to the tower and out to the moon, then hands off to Top 3.
--
-- Strings are PROVISIONAL copy; final typography and layout come from Figma.

local MapSequences = require(script.Parent.Parent.MapSequences)

local intro: MapSequences.Sequence = {
	id = "crooked_suburb_intro",
	moment = "MapIntro",
	duration = 5.6,
	beats = {
		{ at = 0, kind = "fade", value = 1, seconds = 0 },
		{ at = 0, kind = "lanterns", value = 0, seconds = 0 }, -- every lantern out
		{ at = 0, kind = "camera", marker = "intro_wide", seconds = 0, cut = true },
		{ at = 0.1, kind = "fade", value = 0, seconds = 0.6 },
		{ at = 0.2, kind = "sound", cue = "intro_sting" },
		{ at = 0.5, kind = "lanterns", value = 1, seconds = 1.0 }, -- alleys, gates, patch
		{ at = 0.9, kind = "camera", marker = "intro_lamps", seconds = 0.9, cut = true, push = 14 },
		{ at = 1.1, kind = "sound", cue = "lantern_ignite" },
		{ at = 1.6, kind = "lanterns", value = 2, seconds = 0.6 }, -- ring and terrace
		{ at = 1.8, kind = "camera", marker = "intro_tower", seconds = 1.0, cut = true, push = 6 },
		{ at = 2.0, kind = "sound", cue = "bell_stinger" },
		{ at = 2.9, kind = "camera", marker = "intro_shrine", seconds = 0, cut = true },
		{ at = 2.9, kind = "lanterns", value = 3, seconds = 0.4 }, -- plaza
		{ at = 3.0, kind = "objective", value = 1, seconds = 0.5 }, -- pumpkin light blooms
		{ at = 3.0, kind = "sound", cue = "pumpkin_cue" },
		{ at = 3.1, kind = "title", text = "mapTitle", seconds = 1.6 },
		{ at = 3.6, kind = "title", text = "modeTitle", seconds = 1.2 },
		{ at = 4.2, kind = "title", text = "objective", seconds = 1.3 },
		{ at = 4.2, kind = "camera", marker = "intro_land", seconds = 1.4 },
	},
}

local outro: MapSequences.Sequence = {
	id = "crooked_suburb_outro",
	moment = "MapOutro",
	duration = 4.2,
	beats = {
		{ at = 0, kind = "camera", marker = "outro_shrine", seconds = 0, cut = true },
		{ at = 0, kind = "sound", cue = "outro_sting" },
		{ at = 0.1, kind = "objective", value = 2, seconds = 0.5 }, -- shrine flare
		{ at = 0.4, kind = "sound", cue = "bell_toll" },
		{ at = 0.6, kind = "lanterns", value = -3, seconds = 0.5 }, -- plaza out first
		{ at = 1.0, kind = "lanterns", value = -2, seconds = 0.5 },
		{ at = 1.2, kind = "camera", marker = "outro_tower", seconds = 1.4 },
		{ at = 1.4, kind = "lanterns", value = -1, seconds = 0.5 },
		{ at = 2.6, kind = "camera", marker = "outro_wide", seconds = 1.4 },
		{ at = 3.4, kind = "fade", value = 1, seconds = 0.8 },
	},
}

return table.freeze({
	strings = table.freeze({
		mapTitle = "THE CROOKED SUBURB",
		mapSubtitle = "AT THE EDGE OF THE WOODS",
		modeTitle = "KEEP THE PUMPKIN",
		objective = "HOLD THE PUMPKIN TO SCORE",
	}),
	sequences = table.freeze({ intro, outro }),
})
