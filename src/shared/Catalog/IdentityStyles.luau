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

export type Flourish = "none" | "moth" | "stitch" | "candle" | "star" | "key" | "seed" | "leaf"
export type Pattern =
	"plain"
	| "lanterns"
	| "fence"
	| "moths"
	| "stain"
	| "stars"
	| "postmarks"
	| "twine"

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
		flourish = "star",
	},
	-- Night Patron (Game Pass): a moonlit plaque, distinct from the Candlelight Patron bundle.
	night_patron = { shape = "plaque", face = "nightRaised", ink = "silver", flourish = "moth" },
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
	candlelight_patron = { base = "plumDeep", accent = "candle", pattern = "stars", edge = "gilt" },
	night_patron = { base = "nightSurface", accent = "silver", pattern = "moths", edge = "gilt" },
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
	-- Midnight Mail (pass).
	candlelight_patron = {
		shape = "seal",
		face = "plumDeep",
		ink = "candleBright",
		mark = "star",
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

local TITLES: { [string]: TitleStyle } = {
	plain = { ink = nil, italic = false },
	whisper = { ink = nil, italic = true },
}

local IdentityStyles = {}

IdentityStyles.NAMEPLATES = table.freeze(NAMEPLATES)
IdentityStyles.BANNERS = table.freeze(BANNERS)
IdentityStyles.BADGES = table.freeze(BADGES)
IdentityStyles.TITLES = table.freeze(TITLES)

-- Which table a kind's styles live in (nil: the kind has no style recipe, e.g. a skin).
local TABLE_OF: { [string]: { [string]: any } } = {
	nameplate = NAMEPLATES,
	banner = BANNERS,
	badge = BADGES,
	stamp = BADGES,
	title = TITLES,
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
