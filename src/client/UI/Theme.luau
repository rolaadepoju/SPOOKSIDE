--!strict
-- Midnight Paper & Ink V1.1 design tokens (docs/ui/UI_TOKENS_V1.md, docs/ui/FINAL_PASS_V1_1.md).
-- Every colour, size, duration and edge a runtime screen uses comes from here; screens never
-- carry their own RGB values.
--
-- The material rule (FINAL_PASS_V1_1 §1), visible in the token names:
--   night   places: the HUD, Hub chrome, every sheet and list (scoreboard, settings, books)
--   paper   things you hold or earn: tickets, monster cards, tabs, reward tiles, slips, notes
--   candle  act here, this is you, active, the moment. Used sparingly: the focus mat, PLAY, the
--           player's own row and ribbon, the current Mastery candle, the 1st-place halo
--
-- Sizes are pixels at the 1920×1080 reference canvas (Kit.screen scales the canvas to the
-- viewport and the player's UI size setting), so a phone in landscape gets the doc's ~0.6× sizes
-- from the same tokens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Typography = require(ReplicatedStorage.Shared.UX.Typography)

local Theme = {}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

-- Primitives (UI_TOKENS_V1 §1.1). Screens use the semantic roles below, not these.
local P = table.freeze({
	deepMoon = hex("#0E1018"),
	moonBase = hex("#151827"),
	nightSurface = hex("#1E2336"),
	nightRaised = hex("#2A3048"),
	nightLine = hex("#3A4260"),
	paper = hex("#EFE3CA"),
	paperRaised = hex("#F8F0DE"),
	paperShade = hex("#D9C9A8"),
	paperLine = hex("#BCA986"),
	ink = hex("#1B1626"),
	inkSecondary = hex("#4A4258"),
	inkMuted = hex("#5E5669"),
	bone = hex("#F3E9D6"),
	moonText = hex("#B9C0D8"),
	moonMuted = hex("#8A91AB"),
	candle = hex("#F6C55E"),
	candleBright = hex("#FFE29A"),
	candleDeep = hex("#C98E2A"),
	teal = hex("#5BB8B0"),
	tealInk = hex("#1F6E69"),
	tealDeep = hex("#13283A"),
	blue = hex("#8FB4F0"),
	blueInk = hex("#2F5FA8"),
	plumHaze = hex("#3B2552"),
	plumDeep = hex("#24162F"),
	pumpkin = hex("#F27A1F"),
	rose = hex("#F26B82"),
	roseInk = hex("#B02A44"),
	moss = hex("#7DCB7A"),
	mossInk = hex("#276A31"),
	amber = hex("#F0A040"),
	amberInk = hex("#84500C"),
	locked = hex("#5C5568"),
	coinCopper = hex("#D08A45"),
	coinPatina = hex("#7CC9AE"),
	coinDark = hex("#6B3A17"),
	silver = hex("#C9CFE0"),
})
Theme.palette = P

-- Semantic roles (UI_TOKENS_V1 §1.2, Default mode).
Theme.surface = table.freeze({
	scrim = P.deepMoon,
	night = P.moonBase,
	nightRaised = P.nightSurface,
	nightHover = P.nightRaised,
	paper = P.paper,
	paperRaised = P.paperRaised,
	paperShade = P.paperShade,
	plate = P.ink,
	candle = P.candle,
	candlePressed = P.candleDeep,
	ranked = P.tealDeep,
})

Theme.text = table.freeze({
	onPaper = P.ink,
	onPaperSecondary = P.inkSecondary,
	onPaperMuted = P.inkMuted,
	onNight = P.bone,
	onNightSecondary = P.moonText,
	onNightMuted = P.moonMuted,
	onCandle = P.ink,
})

Theme.line = table.freeze({
	ink = P.ink, -- every border on paper or candle, every plate
	moon = P.nightLine, -- edges and dividers on night
	bone = P.bone,
	paper = P.paperLine,
})

Theme.state = table.freeze({
	focus = P.candle,
	selected = P.candle,
	new = P.teal,
	newInk = P.tealInk,
	locked = P.locked,
	disabled = P.paperShade,
	success = P.moss,
	successInk = P.mossInk,
	danger = P.rose,
	dangerInk = P.roseInk,
	warning = P.amber,
	warningInk = P.amberInk,
})

Theme.accent = table.freeze({
	xp = P.blue,
	xpInk = P.blueInk,
	mastery = P.candleBright,
	coin = P.coinCopper,
	coinFace = P.coinPatina,
	coinDark = P.coinDark,
	ranked = P.silver,
	atmosphere = P.plumHaze,
	objective = P.pumpkin, -- the pumpkin, the carrier and score-while-carrying only
	carved = P.candleBright, -- carved-light eyes
})

-- Transparency (0 = opaque) of the night materials (FINAL_PASS_V1_1 §5).
Theme.alpha = table.freeze({
	nightPlaque = 0.1, -- HUD plaques: 90% Moon Base
	nightSheet = 0.04, -- sheets and books
	moonLine = 0.65, -- 35% moon line on night edges
	plateNight = 0.15, -- night plate: deep moon 85%
	scrimMenu = 0.3,
	scrimResults = 0.14,
	scrimStage = 0.9, -- over the 3D Top 3 stage: a faint night veil (0.78 hid the posed monsters)
	textShadow = 0.45, -- HUD text shadow (0,2) at 55%
	left = 0.5, -- a player who left, on the scoreboard
})

-- Typefaces come from the one shared definition (Shared/UX/Typography). The display face is
-- TEMP_FONT: a readable built-in stand-in for the future SPOOKSIDE Display typeface, used only for
-- expressive moments (PLAY, READY, monster names, result moments, stamps). Builder Sans carries
-- every functional word and number; Patrick Hand the one-line margin notes.
local function face(entry: Typography.Face, weight: string?): Font
	return Font.new(entry.family, (Enum.FontWeight :: any)[weight or entry.weight])
end
local COMPANION, WEIGHTS = Typography.COMPANION, Typography.COMPANION_WEIGHTS
Theme.font = table.freeze({
	display = face(Typography.DISPLAY), -- TEMP_FONT
	ui = face(COMPANION, WEIGHTS.ui),
	uiSemi = face(COMPANION, WEIGHTS.uiSemi),
	uiBold = face(COMPANION, WEIGHTS.uiBold),
	uiHeavy = face(COMPANION, WEIGHTS.uiHeavy),
	note = face(Typography.NOTE),
})
Theme.displayFontStatus = Typography.DISPLAY.status -- "TEMP_FONT" until SPOOKSIDE Display exists

-- Type roles (UI_TOKENS_V1 §3, desktop px). `caps` roles are written in upper case by the
-- component; `tracking` is extra letter spacing in percent (applied where Roblox supports it).
export type TypeRole = { font: Font, size: number, caps: boolean }
local function role(font: Font, size: number, caps: boolean): TypeRole
	return table.freeze({ font = font, size = size, caps = caps })
end
Theme.type = table.freeze({
	display = role(Theme.font.display, 88, true), -- PLAY, monster names, stamps; ≤ 3 words
	hero = role(Theme.font.display, 64, true), -- the ticket's big word
	title = role(Theme.font.display, 40, false), -- result moments (Top Keepers, Nice haunting!)
	screen = role(Theme.font.uiHeavy, 28, true), -- screen titles (Scoreboard, Locker, Settings)
	section = role(Theme.font.uiHeavy, 18, true),
	body = role(Theme.font.ui, 20, false),
	compact = role(Theme.font.ui, 17, false),
	caption = role(Theme.font.uiSemi, 15, false),
	button = role(Theme.font.uiHeavy, 22, true),
	buttonSmall = role(Theme.font.uiHeavy, 17, true),
	hudNumber = role(Theme.font.uiHeavy, 40, false),
	hudLabel = role(Theme.font.uiHeavy, 14, true),
	score = role(Theme.font.uiHeavy, 28, false),
	timer = role(Theme.font.uiHeavy, 50, false),
	currency = role(Theme.font.uiHeavy, 20, false),
	rank = role(Theme.font.display, 24, true),
	note = role(Theme.font.note, 22, false),
	kicker = role(Theme.font.uiHeavy, 14, true), -- "KEEP THE PUMPKIN · CROOKED SUBURB"
	tab = role(Theme.font.uiHeavy, 15, true),
	stamp = role(Theme.font.display, 26, true),
})

-- Spacing (4-base) and safe margins (UI_TOKENS_V1 §2, FINAL_PASS_V1_1 §5).
Theme.space = table.freeze({
	xxs = 2,
	xs = 4,
	s = 8,
	m = 12,
	l = 16,
	xl = 24,
	xxl = 32,
	x3 = 48,
	x4 = 64,
	x5 = 96,
})

Theme.margin = table.freeze({
	desktop = 32,
	phone = 16,
	tvX = 96,
	tvY = 54,
})

-- Shape tokens (UI_TOKENS_V1 §2). Plates are hard ink shadows (offset, no blur).
Theme.shape = table.freeze({
	cutS = 6,
	cutM = 10,
	cutL = 16,
	border = 2,
	borderStrong = 3,
	plateS = Vector2.new(3, 4),
	plateM = Vector2.new(4, 6),
	plateL = Vector2.new(6, 10),
	plateNight = Vector2.new(0, 4),
	radiusChip = 4, -- only progress bars and toggles round their ends
	focusOutset = 9,
	focusOutsetTv = 12,
})

-- Touch targets in device points (UI_TOKENS_V1 §2): converted to canvas pixels with Kit.scale().
Theme.touch = table.freeze({
	min = 44,
	primary = 56,
	hero = 88,
	gap = 8,
})

-- Ink Snap motion (docs/ui/UI_MOTION_V1.md §2). Seconds. Reduced Motion turns slides, drops and
-- overshoots into `reducedFade` cross-fades; Reduced Flash removes the ink-darken frame.
Theme.motion = table.freeze({
	hover = 0.09,
	pressIn = 0.07,
	pressOut = 0.14,
	focus = 0.11,
	panelIn = 0.2,
	panelOut = 0.14,
	modalIn = 0.18,
	modalOut = 0.12,
	select = 0.16,
	stamp = 0.18,
	stampSettle = 0.06,
	flip = 0.22,
	countMin = 0.3,
	countMax = 0.6,
	toastIn = 0.16,
	toastOut = 0.12,
	reveal = 0.24,
	shake = 0.18,
	reducedFade = 0.12,
	maxUiPulseHz = 1, -- nothing in the UI pulses faster
	maxPulseHz = 3, -- and nothing anywhere exceeds this (art bible §6)
})

-- Screen layers (UI_COMPONENT_LIBRARY_V1 §2 UiRoot): ScreenGui DisplayOrder.
Theme.layer = table.freeze({
	hud = 10, -- the Hub corner and ticket; the Keep HUD
	match = 20, -- match screens (loadout, results)
	menu = 40, -- Hub books (Locker, Rewards, Profile, Ranked)
	settings = 60,
	feedback = 61,
	toast = 70,
	transition = 90, -- Through the Gate
	travel = 100, -- Router and cross-server travel cards
})

-- Legacy names, kept as aliases onto the V1.1 tokens so screens not yet rebuilt (the Beginner
-- prompts, the cinematic title cards) wear the new materials. New code uses the roles above.
Theme.color = table.freeze({
	ink950 = P.deepMoon,
	ink900 = P.moonBase,
	plum800 = P.nightSurface,
	plum700 = P.nightRaised,
	plum600 = P.nightLine,
	teal800 = P.tealDeep,
	teal600 = P.nightLine,
	teal400 = P.teal,
	moon200 = P.moonText,
	bone100 = P.bone,
	bone300 = P.moonText,
	bone500 = P.moonMuted,
	candle400 = P.candle,
	amber500 = P.amber,
	pumpkin500 = P.pumpkin,
	rose400 = P.rose,
	moss400 = P.moss,
	silver300 = P.silver,
})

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

Theme.cut = Theme.shape.cutM
Theme.border = Theme.shape.borderStrong
Theme.shadow = 4

return table.freeze(Theme)
