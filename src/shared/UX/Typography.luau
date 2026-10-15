--!strict
-- The one definition of every typeface the game shows (docs/ui/SPOOKSIDE_DISPLAY_TYPEFACE.md).
-- Screens never name a font: the client Theme (UI/Theme) and the cinematic title cards
-- (Presentation/Cinematic/TitleCard) build their Font objects from these entries, and CI rejects a
-- font family or Enum.Font anywhere else in the client (tools/tests/ui-static-checks.mjs).
--
-- DISPLAY is TEMP_FONT. SPOOKSIDE will have its own custom display typeface (chunky, crooked,
-- slightly bubbly, hand-cut, storybook; readable for ages 9–15). Until it exists, a built-in
-- Roblox family stands in so display moments stay readable. Merriweather is not SPOOKSIDE
-- branding. Replacing it is one edit: set DISPLAY.family to the uploaded font family id (and its
-- weight); nothing else changes.
--
-- The companion face carries body copy, HUD numbers, settings and every dense line, and never
-- depends on the expressive display face. Pure data, so it is shared and headless-tested.

local Typography = {}

export type Face = {
	family: string, -- a Roblox font family (rbxasset://fonts/families/… or an uploaded rbxassetid)
	weight: string, -- an Enum.FontWeight name
	status: string, -- "TEMP_FONT" until the approved SPOOKSIDE face replaces it
	note: string,
}

local BUILDER_SANS = "rbxasset://fonts/families/BuilderSans.json"

-- PLAY, READY, monster names, THROUGH THE GATE, TOP KEEPERS, screen titles, stamps, world signs.
Typography.DISPLAY = table.freeze({
	family = "rbxasset://fonts/families/Merriweather.json",
	weight = "Heavy",
	status = "TEMP_FONT",
	note = "Merriweather Heavy (built-in) stands in for the custom SPOOKSIDE Display face",
} :: Face)

-- Body, HUD, settings and every functional word or number (readability first).
Typography.COMPANION = table.freeze({
	family = BUILDER_SANS,
	weight = "Medium",
	status = "companion",
	note = "Builder Sans (built-in), the readable companion face",
} :: Face)

-- One-line margin notes ("Here's your haul.").
Typography.NOTE = table.freeze({
	family = "rbxasset://fonts/families/PatrickHand.json",
	weight = "Regular",
	status = "companion",
	note = "Patrick Hand (built-in), margin notes only",
} :: Face)

-- Companion weights the UI uses (all Builder Sans).
Typography.COMPANION_WEIGHTS = table.freeze({
	ui = "Medium",
	uiSemi = "SemiBold",
	uiBold = "Bold",
	uiHeavy = "ExtraBold",
})

return table.freeze(Typography)
