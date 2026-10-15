--!strict
-- Lighting profile "crooked_suburb_night" (MapCatalog lightingProfile): moonlit plum/teal ambient,
-- warm candle-yellow lantern pools, an oversized moon, light atmosphere. Applied on the server by
-- Server/Maps/MapEnvironment (Lighting replicates). Play lanes stay readable: ambient is never
-- pitch black, bloom is restrained, and saturated glowing orange is kept for the objective
-- (art-bible §5). TUNABLE values; first pass for Studio review.

export type RGB = { number }

return table.freeze({
	id = "crooked_suburb_night",
	-- Place setting (not script-settable): Lighting.Technology = ShadowMap in the map's place
	-- project (moon shadows; lantern lights never cast shadows, so Future is not needed).
	technology = "ShadowMap",
	lighting = table.freeze({
		-- Midnight at latitude -44 puts a low moon due north (-Z), framed above the bell tower
		-- in the intro's wide shot (verified in Studio).
		ClockTime = 0,
		GeographicLatitude = -44,
		Brightness = 1.8,
		-- Raised after the art pass (Studio review): the spawn back lanes read as moonlit dirt roads,
		-- not black, while the lantern pools stay the warm focal points.
		Ambient = { 62, 56, 88 },
		OutdoorAmbient = { 118, 112, 150 },
		ColorShift_Top = { 140, 156, 190 }, -- cool lavender-teal; never the Hex Gust magenta
		ColorShift_Bottom = { 46, 34, 64 },
		EnvironmentDiffuseScale = 0.55,
		EnvironmentSpecularScale = 0.45,
		ExposureCompensation = 0.25,
		ShadowSoftness = 0.35,
		GlobalShadows = true,
	}),
	atmosphere = table.freeze({
		Density = 0.32,
		Offset = 0.12,
		Color = { 74, 82, 112 },
		Decay = { 86, 58, 104 },
		Glare = 0.15,
		Haze = 1.1,
	}),
	sky = table.freeze({
		MoonAngularSize = 26, -- the huge stylized moon (art-bible §9); default moon texture
		StarCount = 1600,
		CelestialBodiesShown = true,
	}),
	-- Threshold 1.7 -> 2.4 (lighting audit 2026-10-15): pale skins (Ghost, Skeleton) next to a
	-- lantern crossed 1.7 and bloomed into a white halo; lamp glass and neon still bloom at 2.4.
	bloom = table.freeze({ Intensity = 0.55, Size = 22, Threshold = 2.4 }),
	grade = table.freeze({
		Saturation = 0.06,
		Contrast = 0.08,
		Brightness = 0,
		Tint = { 240, 234, 255 },
	}),
	-- Lantern pools (Map lantern posts): candle-yellow, never objective orange.
	lantern = table.freeze({
		Color = { 255, 210, 140 },
		Range = 20,
		Brightness = 2.2,
		Shadows = false,
	}),
	-- The objective's own warm light at the shrine (orange is reserved for the pumpkin).
	objectiveLight = table.freeze({
		Color = { 255, 150, 64 },
		Range = 16,
		Brightness = 1.4,
		Shadows = false,
	}),
})
