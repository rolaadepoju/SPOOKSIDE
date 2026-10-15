--!strict
-- The map-intro title language (Presentation/Cinematic/MapTitle): pure decisions, headless-tested.
--
-- A map's title is a crooked painted paper sign hung over the top of the view, with the world
-- still visible behind and around it: the map's drawn sign (Shared/UX/Lettering `map_<id>`, a
-- baked image) or, until that is uploaded or for a map without one, the same banner shape in
-- the display font. Under it, at most two short ink lines: the mode, then the objective. Never a
-- centre slab, never input-blocking, readable for a beat (`hold`) and gone before play.
-- The countdown (3, 2, 1, GO!) is inked numerals in the same upper band, never a card.

local Lettering = require(script.Parent.Lettering)

local MapTitleView = {}

-- Seconds a title stays readable (the authored beat asks; this keeps it in a readable window).
MapTitleView.MIN_HOLD = 1.2
MapTitleView.MAX_HOLD = 2.6
-- Fallback banner aspect when no sign image exists (the drawn signs are about 4:1).
MapTitleView.FALLBACK_ASPECT = 4.2

export type Kind = "sign" | "mode" | "objective" | "count" | "banner"

export type Sign = {
	image: string?, -- the uploaded sign, or nil: draw the fallback banner with `text`
	aspect: number, -- width / height of the sign
	text: string, -- the semantic title (and the fallback's words)
}

function MapTitleView.hold(seconds: number?): number
	return math.clamp(
		seconds or MapTitleView.MIN_HOLD,
		MapTitleView.MIN_HOLD,
		MapTitleView.MAX_HOLD
	)
end

-- The sign for a map: its drawn lettering when uploaded, else the title in the fallback banner.
function MapTitleView.sign(mapId: string?, title: string): Sign
	local entry = if mapId then Lettering.forMap(mapId) else nil
	local image = entry and Lettering.image(entry.name)
	if entry and image then
		return { image = image, aspect = entry.w / entry.h, text = entry.text }
	end
	return { image = nil, aspect = MapTitleView.FALLBACK_ASPECT, text = string.upper(title) }
end

export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = {
	sign: Rect, -- the hung sign, top-centre
	lines: Rect, -- the mode / objective lines under it
	count: Rect, -- the countdown numerals
}

-- Where the title sits in a safe area of `w` × `h` points. The sign is at most 62% of the width
-- (a phone keeps the world visible at both sides), at most 40% of the height with its lines, and
-- hangs below the top bar strip (12%: the Keep HUD's timer row) so it never covers a control.
function MapTitleView.layout(w: number, h: number, aspect: number): Layout
	local signW = math.min(w * 0.62, 640, h * 0.24 * aspect)
	local signH = signW / aspect
	local top = math.max(h * 0.12, 24)
	local sign = { x = (w - signW) / 2, y = top, w = signW, h = signH }
	local lineH = math.max(signH * 0.56, 36)
	local lines = { x = (w - signW * 1.1) / 2, y = top + signH + 6, w = signW * 1.1, h = lineH }
	local countH = math.max(h * 0.2, 64)
	local count = { x = (w - countH * 2) / 2, y = top, w = countH * 2, h = countH }
	return { sign = sign, lines = lines, count = count }
end

return table.freeze(MapTitleView)
