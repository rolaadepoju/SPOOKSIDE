--!strict
-- Midnight Paper & Ink tokens for the slice's runtime screens (docs/ux/MIDNIGHT_PAPER_AND_INK.md
-- §2–§5). Pre-Figma: the values are the spec's RECOMMENDATION starting points; Figma stays the
-- source of truth for the final screens, which replace these layouts (FIGMA_PRIORITY_SLICE).

local Theme = {}

Theme.color = table.freeze({
	ink950 = Color3.fromHex("#140B1F"),
	ink900 = Color3.fromHex("#1D1129"),
	plum800 = Color3.fromHex("#2B1A3B"),
	plum700 = Color3.fromHex("#3B2552"),
	plum600 = Color3.fromHex("#523474"),
	teal800 = Color3.fromHex("#10303A"),
	teal600 = Color3.fromHex("#1F5A63"),
	teal400 = Color3.fromHex("#4FA3A5"),
	moon200 = Color3.fromHex("#CFC6E8"),
	bone100 = Color3.fromHex("#F3E9D6"),
	bone300 = Color3.fromHex("#D8C9AE"),
	bone500 = Color3.fromHex("#A8977D"),
	candle400 = Color3.fromHex("#F6C55E"),
	amber500 = Color3.fromHex("#E39A3B"),
	pumpkin500 = Color3.fromHex("#F27A1F"), -- the objective only (§2.3)
	rose400 = Color3.fromHex("#EE7387"),
	moss400 = Color3.fromHex("#93CF8C"),
	silver300 = Color3.fromHex("#C9CED8"),
})

-- Built-in Roblox families only (§3.1): Grenze Gotisch for stamps and titles, Builder Sans for UI.
Theme.font = table.freeze({
	display = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Bold),
	ui = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	uiBold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	note = Font.new("rbxasset://fonts/families/PatrickHand.json"),
})

-- Desktop reference sizes (§3.2); UIScale and the player's UI scale setting adjust them.
Theme.size = table.freeze({
	displayXl = 72,
	displayL = 48,
	headingM = 32,
	headingS = 24,
	bodyL = 22,
	bodyM = 18,
	caption = 16,
	numericL = 40,
	numericM = 28,
})

Theme.space = table.freeze({ 4, 8, 12, 16, 24, 32, 48, 64 })

Theme.cut = 12 -- cut-corner size (§5, desktop)
Theme.border = 2 -- ink border on cards
Theme.shadow = 4 -- hard ink shadow offset

return table.freeze(Theme)
