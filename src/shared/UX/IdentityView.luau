--!strict
-- How the profile identity cosmetics (title, nameplate, banner, badge) are DRAWN, as data: the
-- pure half of UI/Ink/Identity. It resolves a `style:<key>` recipe from Catalog/IdentityStyles for
-- a surface ("paper": Profile book pages, Shop slips; "night": the Locker sheet, HUD, overhead
-- plates) into palette KEYS (strings of Theme.palette), shapes and text, so the client renderer
-- only turns keys into colours and builds frames. Nothing here reads a Color3 or an Instance.
--
-- Rules:
--   * a missing, unknown or non-identity style resolves to a calm default (never an error, never
--     nil): the item is still shown, just plain;
--   * every recipe reads on both surfaces: the silhouette's edge is chosen per surface and is
--     never the colour of the ground it sits on, so a paper plate on a paper page (or a dark plate
--     on the night sheet) still has an outline;
--   * a badge label is at most 3 characters; a title is its text, never a rank.

local IdentityStyles = require(script.Parent.Parent.Catalog.IdentityStyles)

local IdentityView = {}

export type Surface = "paper" | "night"

-- What Meta/ProfileCard.identity hands out for one equipped cosmetic.
export type Ref = { id: string?, name: string?, style: string? }

-- The colour a surface is painted with (palette key): an edge of this colour would vanish.
IdentityView.GROUND = table.freeze({ paper = "paper", night = "moonBase" })
-- The thin outline of a plate or banner per surface when its recipe has no better edge.
IdentityView.OUTLINE = table.freeze({ paper = "ink", night = "moonMuted" })
-- Text on a surface (palette keys).
IdentityView.TEXT = table.freeze({ paper = "ink", night = "bone" })
IdentityView.TEXT_SECONDARY = table.freeze({ paper = "inkSecondary", night = "moonText" })

-- The Player attributes the server publishes for the overhead plate (server/Platform/IdentityFlair
-- writes them from the saved, owned, equipped items; the client controller reads them).
IdentityView.ATTR = table.freeze({
	title = "SS_Title",
	titleStyle = "SS_TitleStyle",
	nameplate = "SS_Nameplate",
})

-- Overhead plates in the Hub / Yard: at most this many at once, culled beyond this distance.
IdentityView.OVERHEAD_MAX = 16
IdentityView.OVERHEAD_DISTANCE = 48
IdentityView.BADGE_LABEL_MAX = 3

local function outlineFor(surface: Surface, wanted: string?): string
	if wanted == nil or wanted == IdentityView.GROUND[surface] then
		return IdentityView.OUTLINE[surface]
	end
	return wanted
end

-- Nameplate -------------------------------------------------------------------------------------

export type NameplateView = {
	known: boolean, -- false: the calm default stands in
	shape: string, -- "ribbon" | "slip" | "plaque" | "tag"
	face: string, -- palette key of the plate
	ink: string, -- palette key of the name text
	edge: string, -- palette key of the outline
	flourish: string, -- IdentityStyles.Flourish
}

local NAMEPLATE_DEFAULT = table.freeze({
	paper = { shape = "slip", face = "paperRaised", ink = "ink", flourish = "none" },
	night = { shape = "slip", face = "nightRaised", ink = "bone", flourish = "none" },
})

function IdentityView.nameplate(styleKey: string?, surface: Surface): NameplateView
	local style = IdentityStyles.get("nameplate", styleKey)
	local known = typeof(style) == "table"
	local recipe = if known then style else NAMEPLATE_DEFAULT[surface]
	return {
		known = known,
		shape = recipe.shape,
		face = recipe.face,
		ink = recipe.ink,
		edge = outlineFor(surface, if known then recipe.ink else nil),
		flourish = recipe.flourish,
	}
end

-- Banner ----------------------------------------------------------------------------------------

export type BannerView = {
	known: boolean,
	base: string, -- palette key of the field
	accent: string, -- palette key of the pattern
	pattern: string, -- IdentityStyles.Pattern
	edge: string, -- palette key of the outline
}

local BANNER_DEFAULT = table.freeze({
	paper = { base = "paperShade", accent = "paperLine", pattern = "plain", edge = "ink" },
	night = { base = "nightSurface", accent = "nightLine", pattern = "plain", edge = "paper" },
})

local EDGE_KEY: { [string]: string } = { ink = "ink", paper = "paper", gilt = "candleDeep" }

function IdentityView.banner(styleKey: string?, surface: Surface): BannerView
	local style = IdentityStyles.get("banner", styleKey)
	local known = typeof(style) == "table"
	local recipe = if known then style else BANNER_DEFAULT[surface]
	local edge = EDGE_KEY[recipe.edge] or IdentityView.OUTLINE[surface]
	-- The recipe's "ink" edge is invisible on night; its "paper" edge on a paper page.
	if recipe.edge == "ink" and surface == "night" then
		edge = IdentityView.OUTLINE.night
	end
	return {
		known = known,
		base = recipe.base,
		accent = recipe.accent,
		pattern = recipe.pattern,
		edge = outlineFor(surface, edge),
	}
end

-- Badge -----------------------------------------------------------------------------------------

export type BadgeView = {
	known: boolean,
	shape: string, -- "stamp" | "seal"
	face: string,
	ink: string,
	edge: string,
	mark: string, -- the device inside (IdentityStyles.Flourish)
	label: string, -- upper case, at most BADGE_LABEL_MAX characters
}

local BADGE_DEFAULT = table.freeze({
	paper = {
		shape = "stamp",
		face = "paperRaised",
		ink = "inkSecondary",
		mark = "none",
		label = "",
	},
	night = { shape = "stamp", face = "nightRaised", ink = "moonText", mark = "none", label = "" },
})

function IdentityView.badgeLabel(label: any): string
	if typeof(label) ~= "string" then
		return ""
	end
	return string.upper(string.sub(label, 1, IdentityView.BADGE_LABEL_MAX))
end

function IdentityView.badge(styleKey: string?, surface: Surface): BadgeView
	local style = IdentityStyles.get("badge", styleKey)
	local known = typeof(style) == "table"
	local recipe = if known then style else BADGE_DEFAULT[surface]
	return {
		known = known,
		shape = recipe.shape,
		face = recipe.face,
		ink = recipe.ink,
		edge = outlineFor(surface, if known then recipe.ink else nil),
		mark = recipe.mark,
		label = IdentityView.badgeLabel(recipe.label),
	}
end

-- Inkwork ---------------------------------------------------------------------------------------

export type InkworkView = {
	known: boolean,
	ground: string, -- palette key of the mat under the hatching
	line: string, -- palette key of the ink line and the corner devices
	edge: string, -- palette key of the outer frame stroke (never the surface's own colour)
	accent: string, -- palette key of the candle
	motif: string, -- IdentityStyles.Flourish, drawn in the four corners
	hatch: string, -- IdentityStyles.Hatch
}

-- A Mastery Inkwork frames the portrait with a plain ink line when its recipe is unknown.
local INKWORK_DEFAULT = table.freeze({
	paper = {
		ground = "paperShade",
		line = "ink",
		accent = "candle",
		motif = "none",
		hatch = "ruled",
	},
	night = {
		ground = "nightRaised",
		line = "moonText",
		accent = "candle",
		motif = "none",
		hatch = "ruled",
	},
})

function IdentityView.inkwork(styleKey: string?, surface: Surface): InkworkView
	local style = IdentityStyles.get("inkwork", styleKey)
	local known = typeof(style) == "table"
	local recipe = if known then style else INKWORK_DEFAULT[surface]
	return {
		known = known,
		ground = recipe.ground,
		line = recipe.line,
		edge = outlineFor(surface, recipe.line),
		accent = recipe.accent,
		motif = recipe.motif,
		hatch = recipe.hatch,
	}
end

-- Title -----------------------------------------------------------------------------------------

export type TitleView = {
	text: string,
	italic: boolean,
	ink: string, -- palette key
}

-- A title is its text. nil when nothing is equipped (or the name is empty).
function IdentityView.title(ref: Ref?, surface: Surface, secondary: boolean?): TitleView?
	if ref == nil or typeof(ref.name) ~= "string" or ref.name == "" then
		return nil
	end
	local style = IdentityStyles.get("title", ref.style)
	local italic = typeof(style) == "table" and style.italic == true
	local ink = if typeof(style) == "table" and typeof(style.ink) == "string"
		then style.ink
		elseif secondary then IdentityView.TEXT_SECONDARY[surface]
		else IdentityView.TEXT[surface]
	return { text = ref.name, italic = italic, ink = ink }
end

-- The recipe key behind an identity ref ("moth_wing"), or nil.
function IdentityView.styleOf(ref: Ref?): string?
	if ref == nil or typeof(ref.style) ~= "string" then
		return nil
	end
	return ref.style
end

-- Overhead plate lines (Hub / Yard bodies): the display name and, under it, the equipped title.
export type Overhead = { name: string, title: string?, nameplate: string? }

function IdentityView.overhead(displayName: string, title: any, nameplate: any): Overhead
	return {
		name = displayName,
		title = if typeof(title) == "string" and title ~= "" then title else nil,
		nameplate = if typeof(nameplate) == "string" and nameplate ~= "" then nameplate else nil,
	}
end

local SURFACES: { Surface } = { "paper", "night" }

-- Every palette key the recipes and defaults can ask for (the static check proves each exists in
-- Theme.palette; the renderer relies on that).
function IdentityView.paletteKeys(): { string }
	local seen: { [string]: boolean } = {}
	local function add(key: any)
		if typeof(key) == "string" then
			seen[key] = true
		end
	end
	for _, surface: Surface in SURFACES do
		add(IdentityView.GROUND[surface])
		add(IdentityView.OUTLINE[surface])
		add(IdentityView.TEXT[surface])
		add(IdentityView.TEXT_SECONDARY[surface])
		local plate = NAMEPLATE_DEFAULT[surface]
		add(plate.face)
		add(plate.ink)
		local banner = BANNER_DEFAULT[surface]
		add(banner.base)
		add(banner.accent)
		add(EDGE_KEY[banner.edge])
		local badge = BADGE_DEFAULT[surface]
		add(badge.face)
		add(badge.ink)
		for key in IdentityStyles.NAMEPLATES do
			local view = IdentityView.nameplate(key, surface)
			add(view.face)
			add(view.ink)
			add(view.edge)
		end
		for key in IdentityStyles.BANNERS do
			local view = IdentityView.banner(key, surface)
			add(view.base)
			add(view.accent)
			add(view.edge)
		end
		for key in IdentityStyles.BADGES do
			local view = IdentityView.badge(key, surface)
			add(view.face)
			add(view.ink)
			add(view.edge)
		end
		for key in IdentityStyles.TITLES do
			local view = IdentityView.title({ name = "x", style = key }, surface)
			add(if view then view.ink else nil)
		end
		local inkwork = INKWORK_DEFAULT[surface]
		add(inkwork.ground)
		add(inkwork.line)
		add(inkwork.accent)
		for key in IdentityStyles.INKWORKS do
			local view = IdentityView.inkwork(key, surface)
			add(view.ground)
			add(view.line)
			add(view.edge)
			add(view.accent)
		end
	end
	local out = {}
	for key in seen do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

return table.freeze(IdentityView)
