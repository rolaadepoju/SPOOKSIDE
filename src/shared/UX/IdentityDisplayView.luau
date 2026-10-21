--!strict
-- The Curiosity Shop's PHYSICAL display of profile identity merchandise (titles, nameplates "tags",
-- banners "profile frames", badges / stamps / seals) and of whole bundles: the pure half of
-- Presentation/Shop/IdentityDisplay. Nothing here touches the engine. It answers WHICH shop-kit
-- piece stands for each thing, at what size, where, tinted by which palette key, and what words /
-- treatment go on its SurfaceGui; the client turns that into cloned kit meshes.
--
-- The merchandise is built ONLY from meshes that already exist in ReplicatedStorage.ShopKit (no new
-- upload): SHOP_TagRail (the rod and the hanging SHOP_TagRail_Tag1..8 tags), SHOP_Ticket (paper
-- placard / place card), SHOP_WaxSeal and SHOP_Stage. Colour comes from the identity recipe
-- (Catalog/IdentityStyles through UX/IdentityView), never from a new texture.
--
-- Space ("viewer space"): u to the viewer's right, v up, d away from the viewer (the kit's front is
-- -Z, the camera looks along +Z, so the client maps (u, v, d) to world (-u, v, d)). A part's centre
-- is its bounding-box centre. roll is degrees counter-clockwise as seen; pitch is degrees the top
-- leans BACK (away). Sizes are studs. 1 stud of a face is CANVAS_PPS canvas pixels.
--
-- Rules:
--   * a purchased look never imitates rank or Mastery: the trim is paper, wax and warm light, never
--     candle numerals or tier language;
--   * a premium row (Robux or bundle-only) gets DISTINCT trim, not only a colour: a second paper
--     layer behind, a wax seal pinned on, and a warmer light;
--   * the words on a face are the real ones: a title is its text, a nameplate carries the viewer's
--     own name, a badge its mark and label, a card the piece's name and an OWNED stamp when owned;
--   * a saving is never invented (UX/ShopBundleView.valueLine decides that).

local IdentityView = require(script.Parent.IdentityView)

local IdentityDisplayView = {}

IdentityDisplayView.CANVAS_PPS = 100
IdentityDisplayView.OWNED_STAMP = "OWNED"
IdentityDisplayView.WHOLE_LABEL = "WHOLE BUNDLE"

-- The pieces of the shop kit used (all already imported; assets/shop/shop_kit.json).
IdentityDisplayView.SOURCES = table.freeze({
	rail = "SHOP_TagRail",
	ticket = "SHOP_Ticket",
	seal = "SHOP_WaxSeal",
	stage = "SHOP_Stage",
	-- The bundle's packaging (assets/shop/shop_kit.json merch.bundlePackage): the gift box, its lid
	-- and a parcel. Optional meshes: a kit without them shows the marked TEMP greybox block.
	box = "SHOP_Bundle_Box",
	lid = "SHOP_Bundle_Box_Lid",
	parcel = "SHOP_Parcel",
})
-- The eight hanging tags: natural width (studs); every tag is 1.06 high and 0.1 thick.
IdentityDisplayView.TAGS = table.freeze({
	SHOP_TagRail_Tag1 = 1.7,
	SHOP_TagRail_Tag2 = 1.7,
	SHOP_TagRail_Tag3 = 1.15,
	SHOP_TagRail_Tag4 = 2.0,
	SHOP_TagRail_Tag5 = 1.35,
	SHOP_TagRail_Tag6 = 1.45,
	SHOP_TagRail_Tag7 = 1.35,
	SHOP_TagRail_Tag8 = 1.1,
} :: { [string]: number })
local TAG_H, TAG_T = 1.06, 0.1
-- Natural sizes (w, h, t) from the kit manifest.
local RAIL = { 13.04, 1.45, 0.34 }
local TICKET = { 5.6, 2.1, 0.13 }
local SEAL = { 1.76, 1.72, 0.30 }
-- Where a piece's rod / stub sits from its bounding-box centre at natural scale.
local RAIL_ROD_BELOW_CENTRE = 0.524 -- the rod is this far below the rail mesh's centre
local TICKET_SEAL_STUB = 2.8 -- the seal stub's centre, toward the viewer's right

-- Natural sizes (x, height, depth) of the packaging meshes; the lid and the box centres sit on the
-- box's own origin: the box's centre is BOX[2] / 2 up, the lid's centre is LID_CENTRE up.
IdentityDisplayView.BOX = table.freeze({ 3.28, 1.92, 3.75 })
IdentityDisplayView.LID = table.freeze({ 3.48, 0.88, 3.3 })
IdentityDisplayView.LID_CENTRE = 2.34
IdentityDisplayView.PARCEL = table.freeze({ 1.65, 1.1, 1.31 })

IdentityDisplayView.NATURAL = table.freeze({
	rail = table.freeze(RAIL),
	ticket = table.freeze(TICKET),
	seal = table.freeze(SEAL),
})

export type Role = "title" | "nameplate" | "banner" | "badge" | "card"
export type PieceName = "rail" | "tag" | "ticket" | "seal" | "stage" | "figure" | "package"

export type Tint = { key: string, strength: number } -- a Theme.palette key, 0..1 toward it

-- What the SurfaceGui on a part carries.
export type Face = {
	role: Role,
	kind: string, -- the catalog kind the words belong to (title, nameplate, banner, badge, ...)
	styleKey: string?, -- Catalog/IdentityStyles key
	text: string, -- the real words: the title, the viewer's name, the badge label, the card name
	sub: string?, -- a second line (a card's kicker, the profile card's line)
	stamp: string?, -- OWNED, on a card whose piece the player owns
	ink: string?, -- palette key of the text (the recipe's ink)
	mark: string?, -- IdentityStyles.Flourish drawn beside / inside the words ("none" or nil: no mark)
	italic: boolean?, -- a whisper title is a margin note
	canvasW: number,
	canvasH: number,
}

export type Part = {
	id: string,
	piece: PieceName,
	source: string, -- the ShopKit mesh name ("" for the figure)
	u: number,
	v: number,
	d: number,
	w: number,
	h: number,
	t: number,
	scale: number, -- the uniform scale of the natural mesh (a stage / figure uses it directly)
	roll: number,
	pitch: number,
	tint: Tint?,
	face: Face?,
	frame: boolean, -- counts toward the camera's framing of the whole arrangement
	focusId: string?, -- the bundle piece this part presents
}

export type Piece = {
	id: string,
	kind: string, -- title | nameplate | banner | badge | skin | emote | ...
	name: string,
	styleKey: string?,
	premium: boolean,
	owned: boolean,
	monsterId: string?,
}

export type Figure = { u: number, v: number, d: number, height: number }

export type Layout = {
	parts: { Part },
	premium: boolean,
	warm: boolean, -- the light is the candle's, not the moon's
	sway: number, -- degrees of slow yaw either way of the camera (0: still)
	-- bundle only: where the monster figure stands (viewer space centre), its piece ids
	figure: Figure?,
	stage: { scale: number, ground: number }?,
	targets: { [string]: string }, -- bundle piece id -> the id of the part the camera frames
	-- A single item's showcase: the largest share of the view's width / height its prop may cover,
	-- so a placard sits on the shelf at the size of the price slip instead of filling the room.
	fill: { w: number, h: number }?,
}

-- Premium & pieces -------------------------------------------------------------------------------

-- A LaunchCatalog acquisition list that makes a row premium: sold for Robux, or only in a bundle.
function IdentityDisplayView.premium(acquisition: { string }?): boolean
	if typeof(acquisition) ~= "table" then
		return false
	end
	return table.find(acquisition, "ROBUX") ~= nil or table.find(acquisition, "BUNDLE") ~= nil
end

local KICKER: { [string]: string } = {
	title = "TITLE",
	nameplate = "TAG",
	banner = "BANNER",
	badge = "BADGE",
	stamp = "BADGE",
	skin = "SKIN",
	emote = "EMOTE",
}

function IdentityDisplayView.kicker(kind: string): string
	return KICKER[kind] or string.upper(kind)
end

-- Which kinds have a physical identity display (a monster skin or an emote is not merchandise on
-- a tag: the stage shows the monster).
local IDENTITY_KIND: { [string]: string } = {
	title = "title",
	nameplate = "nameplate",
	banner = "banner",
	badge = "badge",
	stamp = "badge",
}

function IdentityDisplayView.isIdentityKind(kind: any): boolean
	return typeof(kind) == "string" and IDENTITY_KIND[kind] ~= nil
end

-- A piece from a shop row (UX/ShopCosmeticsView.Entry shape: id, kind, name, previewRef,
-- acquire, sale, owned, monsterId).
export type Row = {
	id: string,
	kind: string,
	name: string,
	previewRef: string?,
	acquire: string?,
	sale: string?,
	owned: boolean?,
	monsterId: string?,
}

function IdentityDisplayView.pieceOfRow(row: Row): Piece
	local ref = row.previewRef
	return {
		id = row.id,
		kind = row.kind,
		name = row.name,
		styleKey = if typeof(ref) == "string" then string.match(ref, "^style:([%w_]+)$") else nil,
		premium = row.acquire == "PREMIUM" or row.sale == "robux",
		owned = row.owned == true,
		monsterId = if row.monsterId ~= "" then row.monsterId else nil,
	}
end

-- A piece from a LaunchCatalog item (the bundle pieces are not always on a shelf of their own).
export type Item = {
	id: string,
	kind: string,
	displayName: string,
	previewRef: string?,
	acquisition: { string },
	monsterId: string?,
}

function IdentityDisplayView.pieceOfItem(item: Item, owned: boolean?, fallbackName: string?): Piece
	local ref = item.previewRef
	return {
		id = item.id,
		kind = item.kind,
		name = if item.displayName ~= "" then item.displayName else (fallbackName or item.id),
		styleKey = if typeof(ref) == "string" then string.match(ref, "^style:([%w_]+)$") else nil,
		premium = IdentityDisplayView.premium(item.acquisition),
		owned = owned == true,
		monsterId = item.monsterId,
	}
end

-- A small, stable tilt (degrees, -3..3) per id: the tags hang a little crooked, the same way each
-- time (the kit's own tags lean -3.5 to 2.5 degrees).
function IdentityDisplayView.lean(id: string): number
	local sum = 0
	for index = 1, #id do
		sum = (sum * 31 + string.byte(id, index)) % 997
	end
	return (sum % 7) - 3
end

-- Parts --------------------------------------------------------------------------------------------

local function round(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

local function part(fields: { [string]: any }): Part
	local w, h, t = fields.w :: number, fields.h :: number, fields.t :: number
	return {
		id = fields.id,
		piece = fields.piece,
		source = fields.source,
		u = round(fields.u),
		v = round(fields.v),
		d = round(fields.d),
		w = round(w),
		h = round(h),
		t = round(t),
		scale = fields.scale or 1,
		roll = fields.roll or 0,
		pitch = fields.pitch or 0,
		tint = fields.tint,
		face = fields.face,
		frame = fields.frame == true,
		focusId = fields.focusId,
	} :: Part
end

type FaceExtra = {
	sub: string?,
	stamp: string?,
	ink: string?,
	mark: string?,
	italic: boolean?,
}

local function face(
	role: Role,
	kind: string,
	styleKey: string?,
	text: string,
	w: number,
	h: number,
	extra: FaceExtra?
): Face
	local pps = IdentityDisplayView.CANVAS_PPS
	local more: FaceExtra = extra or {}
	return {
		role = role,
		kind = kind,
		styleKey = styleKey,
		text = text,
		sub = more.sub,
		stamp = more.stamp,
		ink = more.ink,
		mark = if more.mark ~= "none" then more.mark else nil,
		italic = more.italic,
		canvasW = math.max(8, math.floor(w * pps + 0.5)),
		canvasH = math.max(8, math.floor(h * pps + 0.5)),
	}
end

-- The tag mesh and uniform scale that carry `width` studs of face.
local function tagFor(source: string, width: number): (number, number, number, number)
	local natural = IdentityDisplayView.TAGS[source] or 2.0
	local s = width / natural
	return natural * s, TAG_H * s, TAG_T * s, s
end

-- A tag hanging from a rod at (u, rodV, d): the tag's top edge is at the rod.
local function hangingTag(
	id: string,
	source: string,
	width: number,
	u: number,
	rodV: number,
	d: number,
	extra: {
		roll: number?,
		tint: Tint?,
		face: Face?,
		frame: boolean?,
		focusId: string?,
	}
): Part
	local w, h, t, s = tagFor(source, width)
	return part({
		id = id,
		piece = "tag",
		source = source,
		u = u,
		v = rodV - h / 2,
		d = d - 0.05 * s,
		w = w,
		h = h,
		t = t,
		scale = s,
		roll = extra.roll,
		tint = extra.tint,
		face = extra.face,
		frame = extra.frame,
		focusId = extra.focusId,
	})
end

-- The rod, at the scale of the tags that hang from it (so it is the kit's own rail, only larger) and
-- long enough to run off both sides of the picture. `d` is the plane the rod hangs its tags in.
local function railPart(id: string, scale: number, u: number, rodV: number, d: number): Part
	local s = scale
	return part({
		id = id,
		piece = "rail",
		source = IdentityDisplayView.SOURCES.rail,
		u = u,
		v = rodV + RAIL_ROD_BELOW_CENTRE * s,
		d = d,
		w = RAIL[1] * s,
		h = RAIL[2] * s,
		t = RAIL[3] * s,
		scale = s,
		frame = false,
	})
end

local TAG_FOR_SHAPE: { [string]: string } = {
	ribbon = "SHOP_TagRail_Tag4",
	slip = "SHOP_TagRail_Tag2",
	plaque = "SHOP_TagRail_Tag1",
	tag = "SHOP_TagRail_Tag6",
}

local function backingTint(): Tint
	return { key = "plumDeep", strength = 0.92 }
end

-- The wax seal pinned on a premium tag's upper corner.
local function pinSeal(id: string, u: number, v: number, d: number, size: number): Part
	local s = size / SEAL[1]
	return part({
		id = id,
		piece = "seal",
		source = IdentityDisplayView.SOURCES.seal,
		u = u,
		v = v,
		d = d - 0.12,
		w = SEAL[1] * s,
		h = SEAL[2] * s,
		t = SEAL[3] * s,
		scale = s,
		roll = -12,
		tint = { key = "plumHaze", strength = 0.8 },
		frame = true,
	})
end

-- A title on a hanging tag. `name` is the title's text, written as the catalog spells it.
local function titleParts(
	piece: Piece,
	withTrim: boolean,
	focusId: string?,
	scaleUp: number
): { Part }
	local text = piece.name
	local width = math.clamp(2 + #text * 0.42, 4.4, 8.6) * scaleUp
	local source = "SHOP_TagRail_Tag4"
	local lean = IdentityDisplayView.lean(piece.id)
	local view = IdentityView.title({ name = text, style = piece.styleKey }, "paper")
	local ink = if view then view.ink else "ink"
	local out: { Part } = {}
	local rodV = 0
	local w, h = tagFor(source, width)
	if withTrim then
		-- A second, larger tag behind, crooked the other way: two layers of card, not a border.
		local back = hangingTag(
			piece.id .. ":back",
			"SHOP_TagRail_Tag2",
			width * 1.12,
			0.14 * width,
			rodV,
			0.16,
			{
				roll = -lean - 4,
				tint = backingTint(),
				frame = true,
				focusId = focusId,
			}
		)
		table.insert(out, back)
	end
	table.insert(
		out,
		hangingTag(piece.id, source, width, 0, rodV, 0, {
			roll = lean,
			tint = { key = if withTrim then "paperRaised" else "paper", strength = 0.5 },
			face = face("title", piece.kind, piece.styleKey, text, w, h, {
				ink = ink,
				italic = view ~= nil and view.italic,
			}),
			frame = true,
			focusId = focusId,
		})
	)
	if withTrim then
		table.insert(
			out,
			pinSeal(piece.id .. ":seal", w / 2 - 0.1 * width, -h * 0.12, 0, width * 0.2)
		)
	end
	return out
end

-- A nameplate tag carrying the viewer's own name.
local function nameplateParts(
	piece: Piece,
	sample: string,
	withTrim: boolean,
	focusId: string?,
	scaleUp: number
): { Part }
	local view = IdentityView.nameplate(piece.styleKey, "paper")
	local source = TAG_FOR_SHAPE[view.shape] or "SHOP_TagRail_Tag2"
	local width = math.clamp(2.4 + #sample * 0.3, 4.2, 7.4) * scaleUp
	local lean = IdentityDisplayView.lean(piece.id)
	local w, h = tagFor(source, width)
	local out: { Part } = {}
	if withTrim or view.shape == "plaque" then
		-- A plaque has a frame behind it; a premium plate a second layer as well.
		table.insert(
			out,
			hangingTag(piece.id .. ":back", source, width * 1.1, 0, 0.06, 0.14, {
				roll = -lean * 0.5,
				tint = { key = view.ink, strength = 0.85 },
				frame = true,
				focusId = focusId,
			})
		)
	end
	table.insert(
		out,
		hangingTag(piece.id, source, width, 0, 0, 0, {
			roll = lean,
			tint = { key = view.face, strength = 0.85 },
			face = face("nameplate", piece.kind, piece.styleKey, sample, w, h, {
				ink = view.ink,
				mark = view.flourish,
			}),
			frame = true,
			focusId = focusId,
		})
	)
	if withTrim then
		table.insert(
			out,
			pinSeal(piece.id .. ":seal", w / 2 - 0.1 * width, -h * 0.12, 0, width * 0.2)
		)
	end
	return out
end

-- A banner (profile frame): the ticket as a paper placard pinned to a rod by two small tags, with
-- a mock profile card inside the frame (a silhouette and the viewer's name).
local function bannerParts(
	piece: Piece,
	sample: string,
	withTrim: boolean,
	focusId: string?,
	width: number,
	rodV: number
): { Part }
	local view = IdentityView.banner(piece.styleKey, "paper")
	local s = width / TICKET[1]
	local w, h, t = TICKET[1] * s, TICKET[2] * s, TICKET[3] * s
	local top = rodV - 0.25 * s
	local centreV = top - h / 2
	local lean = IdentityDisplayView.lean(piece.id) * 0.5
	local out: { Part } = {}
	if withTrim then
		table.insert(
			out,
			part({
				id = piece.id .. ":back",
				piece = "ticket",
				source = IdentityDisplayView.SOURCES.ticket,
				u = 0.12 * width,
				v = centreV - 0.06 * h,
				d = 0.14,
				w = w * 1.08,
				h = h * 1.08,
				t = t,
				scale = s * 1.08,
				roll = -lean - 3,
				tint = backingTint(),
				frame = true,
				focusId = focusId,
			})
		)
	end
	table.insert(
		out,
		part({
			id = piece.id,
			piece = "ticket",
			source = IdentityDisplayView.SOURCES.ticket,
			u = 0,
			v = centreV,
			d = 0,
			w = w,
			h = h,
			t = t,
			scale = s,
			roll = lean,
			tint = { key = view.base, strength = 0.9 },
			face = face("banner", piece.kind, piece.styleKey, sample, w, h, {
				sub = "YOUR PROFILE",
			}),
			frame = true,
			focusId = focusId,
		})
	)
	-- The two pins: small tags hung from the rod over the placard's top corners.
	for index, side in { -1, 1 } do
		local pin = hangingTag(
			piece.id .. ":pin" .. tostring(index),
			"SHOP_TagRail_Tag3",
			0.5 * s,
			side * (w / 2 - 0.4 * s),
			rodV,
			-t / 2 - 0.04,
			{ roll = side * 2, tint = { key = "paperShade", strength = 0.7 }, frame = false }
		)
		table.insert(out, pin)
	end
	if withTrim then
		table.insert(
			out,
			pinSeal(piece.id .. ":seal", w / 2 - 0.5 * s, centreV - h * 0.05, 0, h * 0.34)
		)
	end
	return out
end

-- A badge: a collectible card (the ticket) with the wax seal pressed on its seal stub and the
-- badge's name on its price stub's side.
local function badgeParts(
	piece: Piece,
	withTrim: boolean,
	focusId: string?,
	width: number
): { Part }
	local view = IdentityView.badge(piece.styleKey, "paper")
	local s = width / TICKET[1]
	local w, h, t = TICKET[1] * s, TICKET[2] * s, TICKET[3] * s
	local out: { Part } = {}
	if withTrim then
		table.insert(
			out,
			part({
				id = piece.id .. ":back",
				piece = "ticket",
				source = IdentityDisplayView.SOURCES.ticket,
				u = 0.1 * width,
				v = -0.07 * h,
				d = 0.14,
				w = w * 1.06,
				h = h * 1.06,
				t = t,
				scale = s * 1.06,
				roll = -4,
				tint = backingTint(),
				frame = true,
				focusId = focusId,
			})
		)
	end
	table.insert(
		out,
		part({
			id = piece.id,
			piece = "ticket",
			source = IdentityDisplayView.SOURCES.ticket,
			u = 0,
			v = 0,
			d = 0,
			w = w,
			h = h,
			t = t,
			scale = s,
			roll = 2,
			tint = { key = "paper", strength = 0.5 },
			face = face("card", piece.kind, piece.styleKey, piece.name, w, h, {
				sub = IdentityDisplayView.kicker(piece.kind),
				stamp = if piece.owned then IdentityDisplayView.OWNED_STAMP else nil,
			}),
			frame = true,
			focusId = focusId,
		})
	)
	local sealSize = h * 0.92
	local sealScale = sealSize / SEAL[2]
	table.insert(
		out,
		part({
			id = piece.id .. ":seal",
			piece = "seal",
			source = IdentityDisplayView.SOURCES.seal,
			u = TICKET_SEAL_STUB * s,
			v = 0,
			d = -(t / 2 + SEAL[3] * sealScale / 2) + 0.01,
			w = SEAL[1] * sealScale,
			h = SEAL[2] * sealScale,
			t = SEAL[3] * sealScale,
			scale = sealScale,
			roll = -8,
			tint = { key = view.face, strength = 0.9 },
			face = face(
				"badge",
				piece.kind,
				piece.styleKey,
				view.label,
				SEAL[1] * sealScale,
				SEAL[2] * sealScale,
				{ ink = view.ink, mark = view.mark }
			),
			frame = true,
			focusId = focusId,
		})
	)
	return out
end

-- Single items -------------------------------------------------------------------------------------

local SWAY_SINGLE = 4
local SWAY_BUNDLE = 5
-- The share of the showcase a single prop (with its trim) may cover.
IdentityDisplayView.SINGLE_FILL_W = 0.38
IdentityDisplayView.SINGLE_FILL_H = 0.5
IdentityDisplayView.SWAY_SECONDS = 5.5

local function scaleOf(parts: { Part }, id: string): number
	for _, p in parts do
		if p.id == id then
			return p.scale
		end
	end
	return 1
end

-- The display for one identity item (nil: this kind has no physical display). `sample` is the
-- viewer's own name, for the nameplate and the profile card.
function IdentityDisplayView.single(piece: Piece, sample: string): Layout?
	local role = IDENTITY_KIND[piece.kind]
	if role == nil then
		return nil
	end
	local name = if sample ~= "" then sample else "Keeper"
	local parts: { Part } = {}
	local rodV = 0
	local withTrim = piece.premium
	if role == "title" then
		parts = titleParts(piece, withTrim, nil, 1)
		table.insert(parts, 1, railPart(piece.id .. ":rail", scaleOf(parts, piece.id), 0, rodV, 0))
	elseif role == "nameplate" then
		parts = nameplateParts(piece, name, withTrim, nil, 1)
		table.insert(parts, 1, railPart(piece.id .. ":rail", scaleOf(parts, piece.id), 0, rodV, 0))
	elseif role == "banner" then
		parts = bannerParts(piece, name, withTrim, nil, 6.4, rodV)
		local board = scaleOf(parts, piece.id)
		table.insert(
			parts,
			1,
			railPart(
				piece.id .. ":rail",
				math.max(1, board),
				0,
				rodV,
				-(TICKET[3] * board) / 2 - 0.04
			)
		)
	else
		parts = badgeParts(piece, withTrim, nil, 5.6)
	end
	local targets: { [string]: string } = {}
	targets[piece.id] = piece.id
	return {
		parts = parts,
		premium = piece.premium,
		warm = piece.premium,
		sway = SWAY_SINGLE,
		targets = targets,
		fill = { w = IdentityDisplayView.SINGLE_FILL_W, h = IdentityDisplayView.SINGLE_FILL_H },
	}
end

-- Bundles --------------------------------------------------------------------------------------------

export type Focus = { id: string?, label: string, kind: string? } -- id nil: the whole bundle

-- The focus list of a bundle: the whole bundle, then each piece in the bundle's order.
function IdentityDisplayView.focusList(pieces: { Piece }): { Focus }
	local out: { Focus } = { { id = nil, label = IdentityDisplayView.WHOLE_LABEL, kind = nil } }
	for _, piece in pieces do
		table.insert(out, { id = piece.id, label = piece.name, kind = piece.kind })
	end
	return out
end

-- The next focus index (wraps both ways).
function IdentityDisplayView.stepFocus(index: number, direction: number, count: number): number
	if count <= 0 then
		return 1
	end
	return ((index - 1 + direction) % count) + 1
end

-- The kit stage's footprint width and ground height; `packaging` false leaves the gift box out (a
-- display of profile pieces that are not a bundle, e.g. the Night Patron pass).
export type Stage = { w: number, ground: number, packaging: boolean? }

IdentityDisplayView.STAGE_WIDTH = 7.6 -- studs the arrangement spans
IdentityDisplayView.FIGURE_HEIGHT = 3.4 -- the monster's height (Presentation/Crate/CrateItemPreview)
-- How far in front of the stage's centre its place cards stand, in the authored stage's studs
-- (tools/blender/store/shop_kit/shop_pieces.py stage(): rope stanchions at 5.2, footlights at 6.1).
IdentityDisplayView.STAGE_FOOT = 6.6
-- The front of the velvet rope's arc (its middle stanchion), in the same studs.
IdentityDisplayView.ROPE_FRONT = 5.2

-- The arrangement of a whole bundle on the stage: the featured skin's monster in the middle (when
-- the bundle has a skin), the banner behind on the rod, the title and the tag hung beside, the
-- badge seal in front, and every included piece as a small paper ticket card along the front lip.
function IdentityDisplayView.bundle(pieces: { Piece }, sample: string, stage: Stage?): Layout
	local name = if sample ~= "" then sample else "Keeper"
	local spec: Stage = stage or { w = 10.6, ground = 1.06 }
	local scale = IdentityDisplayView.STAGE_WIDTH / math.max(spec.w, 0.1)
	local ground = spec.ground * scale
	local width = IdentityDisplayView.STAGE_WIDTH
	local byKind: { [string]: Piece } = {}
	local cards: { Piece } = {}
	for _, piece in pieces do
		local role = IDENTITY_KIND[piece.kind] or piece.kind
		if byKind[role] == nil then
			byKind[role] = piece
		end
		table.insert(cards, piece)
	end
	local parts: { Part } = {}
	local targets: { [string]: string } = {}
	local rodV = ground + 4.7
	local railD = 2.0
	local figure: Figure? = nil
	local hasFigure = byKind.skin ~= nil

	table.insert(
		parts,
		part({
			id = "stage",
			piece = "stage",
			source = IdentityDisplayView.SOURCES.stage,
			u = 0,
			v = 0,
			d = 0,
			w = spec.w * scale,
			h = 2.45 * scale,
			t = 11.7 * scale,
			scale = scale,
			frame = false,
		})
	)
	table.insert(parts, railPart("rail", 0.9, 0, rodV, railD - 0.1))

	-- The bundle's packaging on the stage floor, front left: a closed gift box (body and lid) and a
	-- wrapped parcel beside it, so the thing on show reads as a package you are about to open. Not
	-- a bundle piece (no focus, no card); it is set dressing from the same kit.
	if spec.packaging ~= false then
		local boxScale = 0.62
		local boxU, boxD = -2.35, -1.7
		local box = IdentityDisplayView.BOX
		local lid = IdentityDisplayView.LID
		table.insert(
			parts,
			part({
				id = "package",
				piece = "package",
				source = IdentityDisplayView.SOURCES.box,
				u = boxU,
				v = ground + box[2] * boxScale / 2,
				d = boxD,
				w = box[1] * boxScale,
				h = box[2] * boxScale,
				t = box[3] * boxScale,
				scale = boxScale,
				roll = 2,
				frame = false,
			})
		)
		table.insert(
			parts,
			part({
				id = "package:lid",
				piece = "package",
				source = IdentityDisplayView.SOURCES.lid,
				u = boxU,
				v = ground + IdentityDisplayView.LID_CENTRE * boxScale,
				d = boxD,
				w = lid[1] * boxScale,
				h = lid[2] * boxScale,
				t = lid[3] * boxScale,
				scale = boxScale,
				roll = 2,
				frame = false,
			})
		)
		local parcel = IdentityDisplayView.PARCEL
		local parcelScale = 0.6
		table.insert(
			parts,
			part({
				id = "package:parcel",
				piece = "package",
				source = IdentityDisplayView.SOURCES.parcel,
				u = boxU - 1.75,
				v = ground + parcel[2] * parcelScale / 2,
				d = boxD + 0.5,
				w = parcel[1] * parcelScale,
				h = parcel[2] * parcelScale,
				t = parcel[3] * parcelScale,
				scale = parcelScale,
				roll = -4,
				frame = false,
			})
		)
	end

	local function add(list: { Part }, shiftU: number, shiftV: number, shiftD: number)
		for _, p in list do
			p.u = round(p.u + shiftU)
			p.v = round(p.v + shiftV)
			p.d = round(p.d + shiftD)
			table.insert(parts, p)
		end
	end

	-- The banner hangs behind the middle (or is left out: the figure stands there).
	local sideU = if hasFigure then 2.7 else 3.7
	local banner = byKind.banner
	if banner then
		add(bannerParts(banner, name, banner.premium, banner.id, 4.0, 0), 0, rodV, railD)
		targets[banner.id] = banner.id
	end
	local title = byKind.title
	if title then
		add(titleParts(title, title.premium, title.id, 0.34), sideU, rodV, railD - 0.1)
		targets[title.id] = title.id
	end
	local plate = byKind.nameplate
	if plate then
		add(nameplateParts(plate, name, plate.premium, plate.id, 0.34), -sideU, rodV, railD - 0.1)
		targets[plate.id] = plate.id
	end
	local badge = byKind.badge
	if badge then
		local seal = badgeParts(badge, false, badge.id, 3.0)
		-- Only the seal stands in front of the stage (the card is the front lip's own ticket).
		for _, p in seal do
			if p.piece == "seal" then
				p.u = 2.0
				p.v = ground + 1.2
				p.d = -2.1
				p.pitch = 14
				table.insert(parts, p)
			end
		end
		targets[badge.id] = badge.id .. ":seal"
	end

	if hasFigure then
		local placed: Figure = {
			u = 0,
			v = ground + IdentityDisplayView.FIGURE_HEIGHT / 2,
			d = 0,
			height = IdentityDisplayView.FIGURE_HEIGHT,
		}
		figure = placed
		table.insert(
			parts,
			part({
				id = "figure",
				piece = "figure",
				source = "",
				u = 0,
				v = placed.v,
				d = 0,
				w = 2.4,
				h = IdentityDisplayView.FIGURE_HEIGHT,
				t = 2.0,
				scale = 1,
				frame = true,
			})
		)
		local skin = byKind.skin :: Piece
		targets[skin.id] = "figure"
		local emote = byKind.emote
		if emote then
			targets[emote.id] = "figure"
		end
	end

	-- The place cards at the foot of the stage: one small ticket per included piece, leaning on the
	-- floor in front of the footlights. The authored stage's velvet rope runs in an arc over the
	-- front lip (stanchions 5.2 studs out, the rope 1.65-2.0 up), so a card on the lip itself would
	-- be crossed by it from any shot; STAGE_FOOT is past the rope and the candles (6.1 out).
	local count = #cards
	if count > 0 then
		local cardW = math.clamp((width - 0.12 * (count - 1)) / count, 1.4, 2.2)
		local s = cardW / TICKET[1]
		local cardH = TICKET[2] * s
		local total = cardW * count + 0.12 * (count - 1)
		for index, piece in cards do
			local u = -total / 2 + cardW / 2 + (index - 1) * (cardW + 0.12)
			table.insert(
				parts,
				part({
					id = piece.id .. ":card",
					piece = "ticket",
					source = IdentityDisplayView.SOURCES.ticket,
					u = u,
					v = cardH / 2 + 0.02,
					d = -IdentityDisplayView.STAGE_FOOT * scale,
					w = cardW,
					h = cardH,
					t = TICKET[3] * s,
					scale = s,
					roll = ((index % 2) * 2 - 1) * 1.5,
					pitch = 24,
					tint = { key = if piece.owned then "paperShade" else "paper", strength = 0.45 },
					face = face("card", piece.kind, piece.styleKey, piece.name, cardW, cardH, {
						sub = IdentityDisplayView.kicker(piece.kind),
						stamp = if piece.owned then IdentityDisplayView.OWNED_STAMP else nil,
					}),
					frame = true,
					focusId = piece.id,
				})
			)
			if targets[piece.id] == nil then
				targets[piece.id] = piece.id .. ":card"
			end
		end
	end

	local premium = false
	for _, piece in pieces do
		premium = premium or piece.premium
	end
	return {
		parts = parts,
		premium = premium,
		warm = premium,
		sway = SWAY_BUNDLE,
		figure = figure,
		stage = { scale = scale, ground = ground },
		targets = targets,
	}
end

-- Camera -------------------------------------------------------------------------------------------------

export type Shot = {
	u: number, -- the point looked at (viewer space)
	v: number,
	d: number,
	distance: number, -- studs from the point, straight toward the viewer
	elevation: number, -- degrees the camera is raised above the point's height
	fov: number, -- vertical degrees
}

IdentityDisplayView.FOV = 34
IdentityDisplayView.ELEVATION = 3
IdentityDisplayView.MARGIN = 1.14

local function extent(p: Part): (number, number, number, number)
	local r = math.rad(p.roll)
	local c, s = math.abs(math.cos(r)), math.abs(math.sin(r))
	local hw = (p.w * c + p.h * s) / 2
	local hh = (p.w * s + p.h * c) / 2
	return p.u - hw, p.u + hw, p.v - hh, p.v + hh
end

-- How far inside the view's edges (and above the bar) every framed corner must land, in NDC.
local SETTLE_PAD = 0.04
local SETTLE_STEPS = 16

-- The framed parts' corners on the view (NDC: x right, y up, -1..1) through `shot`'s camera, the
-- same camera the client builds (Presentation/Shop/IdentityDisplay eye(): world = (-u, v, d), raised
-- by the elevation, looking at the point). Returns the extremes; nil when a corner is behind it.
local function viewExtent(
	shot: Shot,
	parts: { Part },
	aspect: number
): (number?, number?, number?, number?)
	local lift = math.rad(shot.elevation)
	local sn, cs = math.sin(lift), math.cos(lift)
	local tanHalf = math.tan(math.rad(shot.fov / 2))
	-- The camera, relative to the point looked at: up by sin and toward the viewer (-d) by cos.
	local camV, camD = sn * shot.distance, -cs * shot.distance
	local loX, hiX, loY, hiY = math.huge, -math.huge, math.huge, -math.huge
	for _, p in parts do
		local a, b, c, d = extent(p)
		for _, corner in { { a, c }, { a, d }, { b, c }, { b, d } } do
			local ru = corner[1] - shot.u
			local rv = corner[2] - shot.v - camV
			local rd = p.d - shot.d - camD
			-- Camera space: right = +u, up = (0, cos, sin), forward = (0, -sin, cos).
			local depth = -sn * rv + cs * rd
			if depth <= IdentityDisplayView.NEAR then
				return nil, nil, nil, nil
			end
			local x = ru / depth / (tanHalf * aspect)
			local y = (cs * rv + sn * rd) / depth / tanHalf
			loX, hiX = math.min(loX, x), math.max(hiX, x)
			loY, hiY = math.min(loY, y), math.max(hiY, y)
		end
	end
	return loX, hiX, loY, hiY
end

-- The flat (u, v) framing ignores depth: a part nearer the viewer than the average (a bundle's place
-- cards at the stage's foot) draws lower and wider, under the bottom bar. Through the real camera,
-- centre the framed corners in the view above the bar, and step back until they all fit.
local function settle(shot: Shot, parts: { Part }, aspect: number, covered: number): Shot
	local tanHalf = math.tan(math.rad(shot.fov / 2))
	local floor = -1 + 2 * covered + SETTLE_PAD
	local ceiling = 1 - SETTLE_PAD
	local edge = 1 - SETTLE_PAD
	local out = table.clone(shot)
	for _ = 1, SETTLE_STEPS do
		local loX, hiX, loY, hiY = viewExtent(out, parts, aspect)
		if loX == nil or hiX == nil or loY == nil or hiY == nil then
			out.distance = round(out.distance * 1.1)
			continue
		end
		local fitsX = loX >= -edge and hiX <= edge
		local fitsY = loY >= floor and hiY <= ceiling
		if fitsX and fitsY then
			break
		end
		if hiY - loY <= ceiling - floor and fitsX then
			-- Tall enough room: move the point looked at so the corners sit centred above the bar.
			local shift = ((loY + hiY) / 2 - (floor + ceiling) / 2) * tanHalf * out.distance
			out.v = round(out.v + shift)
			if math.abs(shift) < 0.01 then
				out.distance = round(out.distance * 1.06)
			end
		else
			out.distance = round(out.distance * 1.06)
		end
	end
	return out
end

-- The shot that frames a part (by id), or every `frame` part when `partId` is nil. `aspect` is the
-- viewport's width over height; `inset` (0..0.5) the fraction of its height a strip at the bottom
-- covers (the bundle's previous / next bar): the picture is framed in the part above it.
function IdentityDisplayView.shot(
	layout: Layout,
	partId: string?,
	aspect: number,
	inset: number?
): Shot
	local loU, hiU, loV, hiV = math.huge, -math.huge, math.huge, -math.huge
	local depth, count = 0, 0
	local framed: { Part } = {}
	local function take(p: Part)
		local a, b, c, d = extent(p)
		loU, hiU = math.min(loU, a), math.max(hiU, b)
		loV, hiV = math.min(loV, c), math.max(hiV, d)
		depth += p.d
		count += 1
		table.insert(framed, p)
	end
	if partId then
		for _, p in layout.parts do
			-- A focused prop and its trim (backing layer, pinned seal) frame together.
			local own = p.id == partId
			local trim = string.sub(p.id, 1, #partId + 1) == partId .. ":"
				and not string.find(p.id, ":pin", 1, true)
				and not string.find(p.id, ":card", 1, true)
			if (own or trim) and p.piece ~= "rail" then
				take(p)
			end
		end
	end
	if count == 0 then
		for _, p in layout.parts do
			if p.frame then
				take(p)
			end
		end
	end
	if count == 0 then
		return {
			u = 0,
			v = 0,
			d = 0,
			distance = 8,
			elevation = IdentityDisplayView.ELEVATION,
			fov = IdentityDisplayView.FOV,
		}
	end
	local halfW, halfH = (hiU - loU) / 2, (hiV - loV) / 2
	local tanHalf = math.tan(math.rad(IdentityDisplayView.FOV / 2))
	local covered = math.clamp(inset or 0, 0, 0.5)
	-- A single item stands back until it covers at most `fill` of the view; a bundle fills it.
	local fill = layout.fill
	local fillW = if fill then math.clamp(fill.w, 0.1, 1) else 1
	local fillH = if fill then math.clamp(fill.h, 0.1, 1) else 1
	local byHeight = halfH / (tanHalf * (1 - covered) * fillH)
	local byWidth = halfW / (tanHalf * math.max(aspect, 0.2) * fillW)
	local distance = round(math.max(byHeight, byWidth, 1.5) * IdentityDisplayView.MARGIN + 0.6)
	local flat: Shot = {
		u = (loU + hiU) / 2,
		-- Looking a little below the picture lifts it into the part of the view above the bar.
		v = (loV + hiV) / 2 - covered * distance * tanHalf,
		d = depth / count,
		distance = distance,
		elevation = IdentityDisplayView.ELEVATION,
		fov = IdentityDisplayView.FOV,
	}
	-- A lone item keeps its `fill` framing (it stands back on purpose); a whole arrangement settles.
	if partId == nil and #framed > 1 then
		return settle(flat, framed, math.max(aspect, 0.2), covered)
	end
	return flat
end

-- The framed parts' extremes on the view through `shot` (NDC), for the specs.
function IdentityDisplayView.viewExtent(
	shot: Shot,
	layout: Layout,
	aspect: number
): (number?, number?, number?, number?)
	local parts: { Part } = {}
	for _, p in layout.parts do
		if p.frame then
			table.insert(parts, p)
		end
	end
	return viewExtent(shot, parts, aspect)
end

-- Projection (the overlay's rectangles) -------------------------------------------------------------
-- Roblox does not draw a SurfaceGui inside a ViewportFrame, so the words of a face are 2D labels laid
-- over the viewport. These are the maths that put them where the prop's face is on screen. Points
-- are in CAMERA space (camera.CFrame:PointToObjectSpace(world)): x right, y up, the camera looks
-- down -z. Plain numbers, so the maths run headless.

export type Point = { x: number, y: number, z: number }

IdentityDisplayView.NEAR = 0.1

-- A camera-space point on the viewport (pixels from its top-left); nil when it is behind the camera.
-- `fov` is the camera's VERTICAL field of view in degrees; the aspect is width over height.
function IdentityDisplayView.project(
	p: Point,
	fov: number,
	width: number,
	height: number
): (number?, number?)
	if p.z > -IdentityDisplayView.NEAR or width <= 0 or height <= 0 then
		return nil, nil
	end
	local tanHalf = math.tan(math.rad(fov) / 2)
	local aspect = width / height
	local xNdc = (p.x / -p.z) / (tanHalf * aspect)
	local yNdc = (p.y / -p.z) / tanHalf
	return (xNdc + 1) / 2 * width, (1 - yNdc) / 2 * height
end

export type Rect = {
	x: number, -- centre, pixels
	y: number,
	w: number, -- the face's width / height as drawn, pixels
	h: number,
	rotation: number, -- degrees clockwise (the face's roll and the camera's)
}

-- The on-screen rectangle of a face from its four corners as the viewer sees them (top-left,
-- top-right, bottom-left, bottom-right), in camera space. nil when any corner is behind the camera
-- (the face is hidden) or the face has no area.
function IdentityDisplayView.faceRect(
	tl: Point,
	tr: Point,
	bl: Point,
	br: Point,
	fov: number,
	width: number,
	height: number
): Rect?
	local ax, ay = IdentityDisplayView.project(tl, fov, width, height)
	local bx, by = IdentityDisplayView.project(tr, fov, width, height)
	local cx, cy = IdentityDisplayView.project(bl, fov, width, height)
	local dx, dy = IdentityDisplayView.project(br, fov, width, height)
	if ax == nil or ay == nil or bx == nil or by == nil then
		return nil
	end
	if cx == nil or cy == nil or dx == nil or dy == nil then
		return nil
	end
	local function dist(x1: number, y1: number, x2: number, y2: number): number
		return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	end
	local w = (dist(ax, ay, bx, by) + dist(cx, cy, dx, dy)) / 2
	local h = (dist(ax, ay, cx, cy) + dist(bx, by, dx, dy)) / 2
	if w < 1 or h < 1 then
		return nil
	end
	return {
		x = (ax + bx + cx + dx) / 4,
		y = (ay + by + cy + dy) / 4,
		w = w,
		h = h,
		rotation = math.deg(math.atan2(by - ay, bx - ax)),
	}
end

-- The part a bundle focus frames: the whole arrangement for nil.
function IdentityDisplayView.focusPart(layout: Layout, pieceId: string?): string?
	if pieceId == nil then
		return nil
	end
	return layout.targets[pieceId]
end

return table.freeze(IdentityDisplayView)
