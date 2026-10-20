--!strict
-- How each profile identity cosmetic LOOKS (titles, nameplates, banners, badges, stamps): the
-- data the client renderers (UI/Ink/Identity) draw from. Built from the Midnight Paper & Ink kit
-- (Ink/Shapes silhouettes, Theme palette keys, Ink/Type faces), so these items need no uploaded
-- image: the recipe IS the art. A LaunchCatalog row points here through `previewRef`
-- ("style:<key>"); Catalog/CosmeticReadiness refuses a FINAL identity item whose key is missing.
--
-- Rules (art bible §5, CRATE_AND_COSMETICS_RULES):
--   * purchased looks never imitate rank insignia or earned Mastery: no `rank`/`mastery` frame
--     language, no candle-flame crowns, no tier numerals;
--   * the reserved objective/attack colours stay out of large fills (pumpkin orange, rose);
--   * every style reads on both paper and night surfaces (the renderer tests both).
--
-- Palette values are Theme.palette KEYS (strings), so this stays engine-free and shared.

export type Flourish =
	"none"
	| "moth"
	| "stitch"
	| "candle"
	| "star"
	| "key"
	| "seed"
	| "leaf"
	| "bat"
	| "house"
	| "bell"
	| "web"
	| "drop"
	| "claw"
	| "hat"
	| "wisp"
	| "bone"
	| "wrap"
	| "straw"
export type Pattern =
	"plain"
	| "lanterns"
	| "fence"
	| "moths"
	| "stain"
	| "stars"
	| "postmarks"
	| "twine"
	| "bats"
	| "windows"
	| "cobweb"
	| "quilt"
	| "rain"

export type NameplateStyle = {
	shape: "ribbon" | "slip" | "plaque" | "tag",
	face: string, -- palette key of the plate's face
	ink: string, -- palette key of the name text and edge
	flourish: Flourish, -- a small mark beside the name
}

export type BannerStyle = {
	base: string, -- palette key of the banner field
	accent: string, -- palette key of the pattern
	pattern: Pattern,
	edge: "ink" | "paper" | "gilt",
}

export type BadgeStyle = {
	shape: "stamp" | "seal",
	face: string,
	ink: string,
	mark: Flourish, -- the device inside the badge
	label: string, -- at most 3 characters, drawn inside (never a rank tier or number)
}

-- A Mastery Inkwork (candle 4): the monster's own Midnight Paper & Ink illustration frame, drawn
-- over its portrait on the profile card. Earned only; the candle device is part of every one.
export type Hatch = "slant" | "cross" | "ruled" | "stipple"
export type InkworkStyle = {
	ground: string, -- palette key of the mat under the hatching
	line: string, -- palette key of the ink line and the corner devices
	accent: string, -- palette key of the candle (always a candle tone)
	motif: Flourish, -- the monster's device, drawn in the four corners
	hatch: Hatch, -- how the lower margin is shaded
}

export type TitleStyle = {
	ink: string?, -- nil: the surface's normal text colour
	italic: boolean,
}

local NAMEPLATES: { [string]: NameplateStyle } = {
	ink_stain = { shape = "slip", face = "paper", ink = "ink", flourish = "none" },
	candlelit = { shape = "ribbon", face = "plumDeep", ink = "candleBright", flourish = "candle" },
	moth_wing = { shape = "tag", face = "paperShade", ink = "inkSecondary", flourish = "moth" },
	paper_slip = { shape = "slip", face = "paperRaised", ink = "tealInk", flourish = "stitch" },
	harvest_moon = { shape = "plaque", face = "nightRaised", ink = "amber", flourish = "leaf" },
	moonlit_formal = { shape = "ribbon", face = "tealDeep", ink = "silver", flourish = "star" },
	rolaworks_neighbour = { shape = "tag", face = "paperRaised", ink = "tealInk", flourish = "key" },
	-- Midnight Mail (pass).
	candlelight_patron = {
		shape = "plaque",
		face = "plumDeep",
		ink = "candleBright",
		flourish = "house",
	},
	-- Night Patron (Game Pass): a moonlit plaque, distinct from the Candlelight Patron bundle.
	night_patron = { shape = "plaque", face = "nightRaised", ink = "silver", flourish = "moth" },
	-- Curio Shop collection (Coins): street, porch and belfry looks.
	hedgerow = { shape = "tag", face = "tealDeep", ink = "bone", flourish = "leaf" },
	porch_light = { shape = "plaque", face = "plumDeep", ink = "candleBright", flourish = "house" },
	wax_letter = { shape = "slip", face = "plumHaze", ink = "bone", flourish = "stitch" },
	cellar_door = { shape = "plaque", face = "nightRaised", ink = "silver", flourish = "key" },
	ticket_stub = { shape = "ribbon", face = "paperRaised", ink = "ink", flourish = "bell" },
	weather_vane = { shape = "tag", face = "paperShade", ink = "inkSecondary", flourish = "drop" },
	belfry = { shape = "ribbon", face = "plumDeep", ink = "moonText", flourish = "bat" },
	cobweb_corner = { shape = "slip", face = "nightRaised", ink = "moonText", flourish = "web" },
	mm_twine_knot = { shape = "tag", face = "paperShade", ink = "coinDark", flourish = "stitch" },
	mm_moth_mail = { shape = "slip", face = "plumDeep", ink = "paper", flourish = "moth" },
}

local BANNERS: { [string]: BannerStyle } = {
	midnight_paper = { base = "moonBase", accent = "paper", pattern = "plain", edge = "paper" },
	lantern_row = { base = "plumDeep", accent = "candle", pattern = "lanterns", edge = "ink" },
	crooked_fence = { base = "tealDeep", accent = "moonText", pattern = "fence", edge = "ink" },
	moth_ledger = { base = "paper", accent = "inkMuted", pattern = "moths", edge = "ink" },
	tea_stain = { base = "paperShade", accent = "coinCopper", pattern = "stain", edge = "paper" },
	moonlit_frame = { base = "nightSurface", accent = "silver", pattern = "stars", edge = "gilt" },
	-- Midnight Mail (pass): postage, wax, twine, paper moths, night letters.
	-- Candlelight Collection (bundle only): lit windows of a hearth, not a supporter mark.
	candlelight_patron = {
		base = "plumDeep",
		accent = "candle",
		pattern = "windows",
		edge = "gilt",
	},
	night_patron = { base = "nightSurface", accent = "silver", pattern = "moths", edge = "gilt" },
	-- Curio Shop collection (Coins).
	belfry_bats = { base = "plumDeep", accent = "moonText", pattern = "bats", edge = "gilt" },
	crooked_windows = { base = "tealDeep", accent = "candle", pattern = "windows", edge = "ink" },
	cobweb_corner = {
		base = "nightSurface",
		accent = "moonMuted",
		pattern = "cobweb",
		edge = "paper",
	},
	patchwork_quilt = { base = "paper", accent = "coinCopper", pattern = "quilt", edge = "ink" },
	drizzle = { base = "tealDeep", accent = "blue", pattern = "rain", edge = "paper" },
	porch_lanterns = {
		base = "nightSurface",
		accent = "candleBright",
		pattern = "lanterns",
		edge = "gilt",
	},
	rooftop_stars = { base = "plumHaze", accent = "silver", pattern = "stars", edge = "gilt" },
	harvest_fence = { base = "paperShade", accent = "mossInk", pattern = "fence", edge = "ink" },
	-- Curtain Call (Vampire Spotlight bundle only): the velvet house, bats in the rafters.
	spotlight_curtain_call = {
		base = "plumHaze",
		accent = "silver",
		pattern = "bats",
		edge = "gilt",
	},
	premium_moonglow = { base = "tealDeep", accent = "silver", pattern = "plain", edge = "paper" },
	mm_airmail_border = {
		base = "paperRaised",
		accent = "blueInk",
		pattern = "postmarks",
		edge = "ink",
	},
	mm_sorting_office = {
		base = "nightRaised",
		accent = "paperShade",
		pattern = "fence",
		edge = "paper",
	},
	mm_moth_mail = { base = "plumDeep", accent = "paper", pattern = "moths", edge = "gilt" },
	mm_wax_and_wick = { base = "moonBase", accent = "candle", pattern = "lanterns", edge = "ink" },
	mm_midnight_route = {
		base = "tealDeep",
		accent = "moonText",
		pattern = "postmarks",
		edge = "gilt",
	},
	mm_lantern_dispatch = {
		base = "plumHaze",
		accent = "candleBright",
		pattern = "lanterns",
		edge = "gilt",
	},
	mm_dead_letter_drawer = {
		base = "paperShade",
		accent = "inkSecondary",
		pattern = "twine",
		edge = "ink",
	},
	mm_postmark = { base = "paper", accent = "inkMuted", pattern = "postmarks", edge = "ink" },
	mm_paper_border = {
		base = "paperRaised",
		accent = "paperLine",
		pattern = "plain",
		edge = "paper",
	},
	mm_midnight_mail = { base = "deepMoon", accent = "paper", pattern = "twine", edge = "gilt" },
}

local BADGES: { [string]: BadgeStyle } = {
	ink_lantern = { shape = "seal", face = "paper", ink = "amberInk", mark = "star", label = "" },
	paper_moth = {
		shape = "stamp",
		face = "paperRaised",
		ink = "inkSecondary",
		mark = "moth",
		label = "",
	},
	crooked_key = { shape = "seal", face = "nightRaised", ink = "silver", mark = "key", label = "" },
	pumpkin_seed = { shape = "stamp", face = "paper", ink = "mossInk", mark = "seed", label = "" },
	-- Curio Shop collection (Coins).
	crooked_house = {
		shape = "seal",
		face = "plumDeep",
		ink = "candleBright",
		mark = "house",
		label = "",
	},
	belfry_bat = { shape = "stamp", face = "nightRaised", ink = "silver", mark = "bat", label = "" },
	brass_bell = {
		shape = "seal",
		face = "paperRaised",
		ink = "amberInk",
		mark = "bell",
		label = "",
	},
	cobweb_stamp = {
		shape = "stamp",
		face = "paperShade",
		ink = "inkSecondary",
		mark = "web",
		label = "",
	},
	raindrop = { shape = "stamp", face = "paperRaised", ink = "blueInk", mark = "drop", label = "" },
	cellar_key = { shape = "seal", face = "tealDeep", ink = "candle", mark = "key", label = "" },
	hedge_leaf = { shape = "stamp", face = "paper", ink = "mossInk", mark = "leaf", label = "" },
	mended_stitch = {
		shape = "stamp",
		face = "paperShade",
		ink = "coinDark",
		mark = "stitch",
		label = "",
	},
	lamp_moth = { shape = "seal", face = "plumHaze", ink = "paper", mark = "moth", label = "" },
	welcome_mat = {
		shape = "stamp",
		face = "paperRaised",
		ink = "tealInk",
		mark = "star",
		label = "",
	},
	-- Candlelight Collection (bundle only).
	hearth_stamp = {
		shape = "stamp",
		face = "plumDeep",
		ink = "candleBright",
		mark = "house",
		label = "",
	},
	-- Curtain Call (Vampire Spotlight bundle only).
	spotlight_curtain_call = {
		shape = "seal",
		face = "plumHaze",
		ink = "silver",
		mark = "bat",
		label = "",
	},
	-- Candlelight Collection seal (bundle only).
	candlelight_patron = {
		shape = "seal",
		face = "plumDeep",
		ink = "candleBright",
		mark = "house",
		label = "",
	},
	night_patron = {
		shape = "seal",
		face = "nightRaised",
		ink = "silver",
		mark = "moth",
		label = "NP",
	},
	mm_wax_seal = { shape = "seal", face = "plumHaze", ink = "paper", mark = "star", label = "MM" },
	mm_mailroom = {
		shape = "stamp",
		face = "paperRaised",
		ink = "tealInk",
		mark = "key",
		label = "",
	},
	mm_crooked_parcel = {
		shape = "stamp",
		face = "paperShade",
		ink = "coinDark",
		mark = "stitch",
		label = "",
	},
	mm_opening_postmark = {
		shape = "stamp",
		face = "paper",
		ink = "inkSecondary",
		mark = "star",
		label = "1",
	},
	mm_moth_dispatch = {
		shape = "stamp",
		face = "paperRaised",
		ink = "plumHaze",
		mark = "moth",
		label = "",
	},
	mm_night_route = {
		shape = "stamp",
		face = "nightRaised",
		ink = "moonText",
		mark = "leaf",
		label = "",
	},
	mm_sealed_envelope = {
		shape = "seal",
		face = "plumDeep",
		ink = "candle",
		mark = "star",
		label = "",
	},
	mm_returned_letter = {
		shape = "stamp",
		face = "paper",
		ink = "blueInk",
		mark = "key",
		label = "RTS",
	},
}

-- Mastery stamps (candle 1) and seals (candle 7): earned only. The candle device marks them as
-- Mastery; no purchasable badge may use mark = "candle".
local MASTERY_INITIALS: { [string]: string } = {
	werewolf = "WW",
	witch = "WI",
	ghost = "GH",
	skeleton = "SK",
	vampire = "VA",
	mummy = "MU",
	patchwork = "PW",
	scarecrow = "SC",
	gargoyle = "GA",
	slime = "SL",
}
for monsterId, initials in MASTERY_INITIALS do
	BADGES["mastery_stamp_" .. monsterId] =
		{ shape = "stamp", face = "paper", ink = "plumHaze", mark = "candle", label = initials }
	BADGES["mastery_seal_" .. monsterId] =
		{ shape = "seal", face = "plumDeep", ink = "candle", mark = "candle", label = initials }
end

-- Mastery Inkwork (candle 4), one per launch monster: a drawing of that monster's own device in the
-- corners, a hatch style and a mat of its own, every one finished with the Mastery candle.
local INKWORKS: { [string]: InkworkStyle } = {
	mastery_inkwork_werewolf = {
		ground = "paperShade",
		line = "ink",
		accent = "candle",
		motif = "claw",
		hatch = "slant",
	},
	mastery_inkwork_witch = {
		ground = "paper",
		line = "plumHaze",
		accent = "candleBright",
		motif = "hat",
		hatch = "ruled",
	},
	mastery_inkwork_ghost = {
		ground = "paperRaised",
		line = "tealInk",
		accent = "candle",
		motif = "wisp",
		hatch = "stipple",
	},
	mastery_inkwork_skeleton = {
		ground = "paperShade",
		line = "inkSecondary",
		accent = "candleBright",
		motif = "bone",
		hatch = "cross",
	},
	mastery_inkwork_vampire = {
		ground = "plumDeep",
		line = "bone",
		accent = "candleBright",
		motif = "bat",
		hatch = "slant",
	},
	mastery_inkwork_mummy = {
		ground = "paperShade",
		line = "coinDark",
		accent = "candle",
		motif = "wrap",
		hatch = "ruled",
	},
	mastery_inkwork_patchwork = {
		ground = "paper",
		line = "coinCopper",
		accent = "candleBright",
		motif = "stitch",
		hatch = "cross",
	},
	mastery_inkwork_scarecrow = {
		ground = "paperShade",
		line = "mossInk",
		accent = "candle",
		motif = "straw",
		hatch = "stipple",
	},
	mastery_inkwork_gargoyle = {
		ground = "nightRaised",
		line = "silver",
		accent = "candleBright",
		motif = "bell",
		hatch = "cross",
	},
	mastery_inkwork_slime = {
		ground = "tealDeep",
		line = "bone",
		accent = "candle",
		motif = "drop",
		hatch = "stipple",
	},
}

local TITLES: { [string]: TitleStyle } = {
	plain = { ink = nil, italic = false },
	whisper = { ink = nil, italic = true },
}

local IdentityStyles = {}

IdentityStyles.NAMEPLATES = table.freeze(NAMEPLATES)
IdentityStyles.BANNERS = table.freeze(BANNERS)
IdentityStyles.BADGES = table.freeze(BADGES)
IdentityStyles.TITLES = table.freeze(TITLES)
IdentityStyles.INKWORKS = table.freeze(INKWORKS)

-- Which table a kind's styles live in (nil: the kind has no style recipe, e.g. a skin).
local TABLE_OF: { [string]: { [string]: any } } = {
	nameplate = NAMEPLATES,
	banner = BANNERS,
	badge = BADGES,
	stamp = BADGES,
	title = TITLES,
	inkwork = INKWORKS,
}

-- "style:<key>" -> "<key>"; nil for any other reference.
function IdentityStyles.keyOf(previewRef: string?): string?
	if typeof(previewRef) ~= "string" then
		return nil
	end
	return string.match(previewRef, "^style:([%w_]+)$")
end

function IdentityStyles.isStyled(kind: string): boolean
	return TABLE_OF[kind] ~= nil
end

-- The recipe for a kind and style key, or nil when it does not exist.
function IdentityStyles.get(kind: string, key: string?): any
	local styles = TABLE_OF[kind]
	if styles == nil or key == nil then
		return nil
	end
	return styles[key]
end

return table.freeze(IdentityStyles)
