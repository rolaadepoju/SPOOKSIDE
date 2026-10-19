--!strict
-- Lighting profile "last_train_moonlit" (MapCatalog lightingProfile): a moonlit trainyard. Plum and
-- teal ambient, candle-yellow lamp pools, an oversized moon, a denser haze for steam and cold air.
-- Applied on the server by Server/Maps/MapEnvironment (Lighting replicates). Play lanes stay
-- readable: ambient is never pitch black, bloom is restrained, saturated glowing orange is kept for
-- the objective (art-bible section 5) and team marks are moon silver and bone cream, never orange,
-- red, magenta, yellow or cyan. TUNABLE values: first pass, for Studio review.

export type RGB = { number }

return table.freeze({
	id = "last_train_moonlit",
	-- Place setting (not script-settable): Lighting.Technology = ShadowMap in the map's place
	-- project (moon shadows; lantern lights never cast shadows, so Future is not needed).
	technology = "ShadowMap",
	lighting = table.freeze({
		-- Midnight at latitude -44 puts a low moon due north (-Z), framed over the engine and the
		-- turntable in the intro's wide shot (the same geometry as the Crooked Suburb; check in Studio).
		ClockTime = 0,
		GeographicLatitude = -44,
		Brightness = 1.7,
		Ambient = { 56, 58, 90 },
		OutdoorAmbient = { 108, 114, 152 },
		ColorShift_Top = { 128, 160, 188 }, -- cool teal-lavender; never the Hex Gust magenta
		ColorShift_Bottom = { 44, 34, 66 },
		EnvironmentDiffuseScale = 0.55,
		EnvironmentSpecularScale = 0.5,
		ExposureCompensation = 0.25,
		ShadowSoftness = 0.35,
		GlobalShadows = true,
	}),
	atmosphere = table.freeze({
		Density = 0.36,
		Offset = 0.1,
		Color = { 70, 84, 116 },
		Decay = { 80, 62, 108 },
		Glare = 0.12,
		Haze = 1.5,
	}),
	sky = table.freeze({
		MoonAngularSize = 24,
		StarCount = 1500,
		CelestialBodiesShown = true,
	}),
	bloom = table.freeze({ Intensity = 0.5, Size = 22, Threshold = 2.4 }),
	grade = table.freeze({
		Saturation = 0.05,
		Contrast = 0.08,
		Brightness = 0,
		Tint = { 236, 238, 255 },
	}),
	-- Lamp pools (Map lantern posts): candle-yellow, never objective orange.
	lantern = table.freeze({
		Color = { 255, 206, 132 },
		Range = 22,
		Brightness = 2.3,
		Shadows = false,
	}),
	-- The objective's own warm light at the turntable hub (orange is reserved for the pumpkin).
	objectiveLight = table.freeze({
		Color = { 255, 150, 64 },
		Range = 16,
		Brightness = 1.4,
		Shadows = false,
	}),
	-- Team stands in Capture: a soft moon-silver and bone-cream wash (never saturated).
	teamLights = table.freeze({
		table.freeze({ Color = { 176, 192, 232 }, Range = 18, Brightness = 1.0, Shadows = false }),
		table.freeze({ Color = { 232, 222, 190 }, Range = 18, Brightness = 1.0, Shadows = false }),
	}),
	-- Presentation only: the engine stack and the yard's low steam. The engine and the turntable
	-- never move players; a slow turntable spin would be presentation on a separate visual part and
	-- is not built yet (no moving-platform physics).
	steam = table.freeze({
		engineStack = table.freeze({
			rate = 4,
			size = { 1.2, 5.5 },
			lifetime = { 4, 6 },
			color = { 176, 170, 196 },
		}),
		yardMist = table.freeze({
			rate = 2,
			size = { 3, 9 },
			lifetime = { 6, 9 },
			color = { 120, 130, 160 },
		}),
	}),
})
