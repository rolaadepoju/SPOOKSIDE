--!strict
-- The one place Midnight Paper & Ink silhouettes are built (FINAL_PASS_V1_1 §6–§7,
-- UI_COMPONENT_LIBRARY_V1 §1). Every screen asks this module for a shape; no screen draws its own
-- edges.
--
-- EXPORTED ART REQUIRED. The approved build of every shape is two 9-slice ImageLabels from the
-- hand-inked Figma exports: the face (fill + ink edge, tintable) and the plate (same silhouette,
-- ink-tinted, offset). Those exports are not uploaded yet (no asset upload without approval), so
-- each kind falls back to a TEMP runtime approximation built from Frames, and every instance it
-- builds carries the attribute `TempArt = <kind>`. The TEMP fallback approximates the approved
-- silhouette (soft, crooked, hand-cut; user direction 2026-10-14): per-kind rounded corners, an ink
-- plate cut a little off-true, and on opaque paper a second hand-cut layer so the edge is never a
-- clean programmer rectangle. Ticket bites and perforations, doorway arches, stamps, inked borders
-- and candle glows are approximated, never presented as final. To ship the real art, put the
-- uploaded image ids in Ink/Art (and assets/ui/ui_art.json); nothing else changes.

local Theme = require(script.Parent.Parent.Theme)
local Art = require(script.Parent.Art)

local Shapes = {}

export type Kind =
	"panel" -- paper or night panel, modal, book page, reward tile
	| "sheet" -- a night sheet (scoreboard, settings, rewards)
	| "ticket" -- every button
	| "gateTicket" -- PLAY + Current Game: bites at both ends and a perforated stub
	| "plaque" -- HUD plaques, chips, the profile corner
	| "doorway" -- monster cards, the hero frame, portraits
	| "ribbon" -- Top 3 name ribbons
	| "tab" -- the Gate Ticket's index tabs
	| "slip" -- challenge slips, receipt lines, tooltips
	| "tag" -- toasts
	| "seal" -- round icon buttons (Settings, back, menu), touch action buttons
	| "stamp" -- PICKED, READY!, NEW, LIVE…
	| "tube" -- progress bars (the only rounded ends)

local KINDS: { Kind } = {
	"panel",
	"sheet",
	"ticket",
	"gateTicket",
	"plaque",
	"doorway",
	"ribbon",
	"tab",
	"slip",
	"tag",
	"seal",
	"stamp",
	"tube",
}

export type Material =
	"paper"
	| "paperRaised"
	| "paperShade"
	| "night"
	| "nightRaised"
	| "candle"
	| "candlePressed"
	| "ink"
	| "clear"

export type PlateSize = "s" | "m" | "l" | "night" | "none"

-- Authored 9-slice art per kind (Ink/Art: tools/ui-art/generate.mjs, assets/ui/ui_art.json). A
-- kind draws its texture only once Art has an uploaded id for its face; until then it keeps the TEMP
-- frames below. `states` are the button faces Ink/Feel swaps (rest, hover, press, disabled);
-- `baked` art carries its own night colours and is used for night materials only.
export type State = "rest" | "hover" | "press" | "disabled"
type KindArt = {
	face: string, -- Art.Name
	plate: string?,
	baked: boolean?,
	states: { [string]: string }?, -- State → Art.Name
}
local PANEL_ART: KindArt = { face = "frame_panel_torn", plate = "frame_panel_plate" }
local ART: { [string]: KindArt } = {
	panel = PANEL_ART,
	sheet = { face = "frame_sheet_night", plate = "frame_panel_plate", baked = true },
	ticket = {
		face = "button_plate_rest",
		plate = "button_plate_shadow",
		states = {
			rest = "button_plate_rest",
			hover = "button_plate_hover",
			press = "button_plate_press",
			disabled = "button_plate_disabled",
		},
	},
	tab = { face = "tab_index", plate = "tab_index_plate" },
	slip = { face = "slip_torn", plate = "slip_torn" },
	stamp = { face = "stamp_frame", plate = "stamp_frame" },
	seal = { face = "seal_wax", plate = "seal_wax" },
}

local function nightMaterial(material: Material): boolean
	return material == "night" or material == "nightRaised"
end

-- The texture a kind draws for a material, or nil (TEMP frames) while it is pending upload. A baked
-- night sheet in a paper material falls back to the tinted paper panel.
local function artFor(kind: Kind, material: Material): KindArt?
	local art = ART[kind]
	if art and art.baked and not nightMaterial(material) then
		art = PANEL_ART
	end
	if art and Art.ready(art.face) then
		return art
	end
	return nil
end

-- Every kind still rendered by the TEMP fallback (docs and the runtime validation record).
function Shapes.tempArtKinds(): { string }
	local kinds = {}
	for _, kind in KINDS do
		local art = ART[kind]
		if not art or not Art.ready(art.face) then
			table.insert(kinds, kind)
		end
	end
	table.sort(kinds)
	return kinds
end

type Look = { fill: Color3, fillAlpha: number, edge: Color3?, edgeAlpha: number, edgeWidth: number }

local S, L = Theme.surface, Theme.line
local LOOKS: { [Material]: Look } = {
	paper = { fill = S.paper, fillAlpha = 0, edge = L.ink, edgeAlpha = 0, edgeWidth = 3 },
	paperRaised = {
		fill = S.paperRaised,
		fillAlpha = 0,
		edge = L.ink,
		edgeAlpha = 0,
		edgeWidth = 3,
	},
	paperShade = {
		fill = S.paperShade,
		fillAlpha = 0,
		edge = L.ink,
		edgeAlpha = 0.25,
		edgeWidth = 3,
	},
	night = {
		fill = S.night,
		fillAlpha = Theme.alpha.nightPlaque,
		edge = L.moon,
		edgeAlpha = Theme.alpha.moonLine,
		edgeWidth = 2,
	},
	nightRaised = {
		fill = S.nightRaised,
		fillAlpha = 0,
		edge = L.moon,
		edgeAlpha = 0.2,
		edgeWidth = 2,
	},
	candle = { fill = S.candle, fillAlpha = 0, edge = L.ink, edgeAlpha = 0, edgeWidth = 3 },
	candlePressed = {
		fill = S.candlePressed,
		fillAlpha = 0,
		edge = L.ink,
		edgeAlpha = 0,
		edgeWidth = 3,
	},
	ink = { fill = L.ink, fillAlpha = 0, edge = nil, edgeAlpha = 1, edgeWidth = 0 },
	clear = { fill = L.ink, fillAlpha = 1, edge = L.ink, edgeAlpha = 0, edgeWidth = 3 },
}

local PLATES: { [PlateSize]: Vector2 } = {
	s = Theme.shape.plateS,
	m = Theme.shape.plateM,
	l = Theme.shape.plateL,
	night = Theme.shape.plateNight,
	none = Vector2.zero,
}

export type Options = {
	kind: Kind,
	material: Material?,
	parent: Instance?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	name: string?,
	plate: PlateSize?,
	padding: number?,
	tilt: number?, -- degrees; tilts the whole object (rotated GuiObjects do not clip children)
	stubFraction: number?, -- gateTicket: the stub's share of the width (perforation position)
	sign: boolean?, -- plaque: a little sign pinned with two nails (profile corner, objective)
	zIndex: number?,
	order: number?,
}

export type Shape = {
	kind: Kind,
	holder: Frame,
	outer: Frame, -- what the parent lays out: the holder, or its level slot when tilted in a layout
	face: GuiObject,
	plate: GuiObject?,
	content: Frame,
	setMaterial: (Material) -> (),
	setEdge: (Color3?, number?) -> (),
	setFill: (Color3, number?) -> (),
	setPlateVisible: (boolean) -> (),
	-- Shows a button state's authored face (Ink/Feel). False when this shape has no state art
	-- uploaded (Feel then animates the TEMP edge and plate instead).
	setState: (State) -> boolean,
}

local function corner(target: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = target
end

-- TEMP softness per kind (canvas px): soft and a little bubbly, never full pills (only seals and
-- tubes are round).
local RADIUS: { [Kind]: number } = {
	panel = 18,
	sheet = 22,
	ticket = 16,
	gateTicket = 20,
	plaque = 16,
	doorway = 14,
	ribbon = 14,
	tab = 14,
	slip = 12,
	tag = 18,
	stamp = 10,
}

-- How far the ink plate is cut off-true (degrees): every silhouette reads hand-cut.
local PLATE_SKEW: { [Kind]: number } = {
	panel = 0.7,
	sheet = 0.35,
	ticket = 1.6,
	gateTicket = 1.1,
	plaque = 1.4,
	doorway = 1.2,
	ribbon = 1.8,
	tab = 2.2,
	slip = 1.5,
	tag = 1.8,
	stamp = 1.5,
}

local function roundness(kind: Kind): UDim?
	if kind == "seal" or kind == "tube" then
		return UDim.new(1, 0)
	end
	local radius = RADIUS[kind]
	return if radius then UDim.new(0, radius) else nil
end

-- A stable left or right lean from a shape's name, so neighbours never lean the same way in step.
local function lean(name: string): number
	local sum = 0
	for index = 1, #name do
		sum += string.byte(name, index) * index
	end
	return if sum % 2 == 0 then 1 else -1
end

-- Doorway cards are fixed 2:3 art (FINAL_PASS_V1_1 §5). TEMP: the arch is a circle cap clipped
-- to its upper half over the top 34% of the card, a strip hides the seam where the cap meets the
-- body. Returns the pieces to recolour.
local DOORWAY_ASPECT = 0.68
local ARCH = DOORWAY_ASPECT / 2

local function doorwayCap(holder: Frame, face: Frame, plate: GuiObject?, look: Look): { Frame }
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = DOORWAY_ASPECT
	aspect.Parent = holder
	face.Position = UDim2.fromScale(0, ARCH)
	face.Size = UDim2.fromScale(1, 1 - ARCH)
	if plate then
		plate.Position = UDim2.new(0, plate.Position.X.Offset, ARCH, plate.Position.Y.Offset)
		plate.Size = UDim2.fromScale(1, 1 - ARCH)
	end
	local cap = Instance.new("Frame")
	cap.Name = "ArchCap"
	cap.BackgroundTransparency = 1
	cap.ClipsDescendants = true
	cap.Size = UDim2.fromScale(1, ARCH)
	cap.ZIndex = 2
	local circle = Instance.new("Frame")
	circle.Name = "Arch"
	circle.BorderSizePixel = 0
	circle.Size = UDim2.fromScale(1, 2)
	circle.BackgroundColor3 = look.fill
	circle.BackgroundTransparency = look.fillAlpha
	corner(circle, UDim.new(1, 0))
	if look.edge then
		local stroke = Instance.new("UIStroke")
		stroke.Color = look.edge
		stroke.Thickness = look.edgeWidth
		stroke.Transparency = look.edgeAlpha
		stroke.Parent = circle
	end
	circle.Parent = cap
	cap.Parent = holder
	local seam = Instance.new("Frame")
	seam.Name = "Seam"
	seam.BorderSizePixel = 0
	seam.BackgroundColor3 = look.fill
	seam.BackgroundTransparency = look.fillAlpha
	seam.Position = UDim2.new(0, look.edgeWidth, ARCH, -look.edgeWidth - 1)
	seam.Size = UDim2.new(1, -2 * look.edgeWidth, 0, 2 * look.edgeWidth + 2)
	seam.ZIndex = 3
	seam.Parent = holder
	return { circle, seam }
end

-- A round notch cut into the ticket: an ink circle clipped to the paper, so only the half-moon
-- inside the edge shows. `height` is the circle's share of the ticket height.
local function notch(clip: Frame, name: string, x: number, y: number, height: number)
	local bite = Instance.new("Frame")
	bite.Name = name
	bite.BorderSizePixel = 0
	bite.BackgroundColor3 = Theme.line.ink
	bite.AnchorPoint = Vector2.new(0.5, 0.5)
	bite.Position = UDim2.fromScale(x, y)
	bite.Size = UDim2.fromScale(0, height)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	-- The default FitWithinMaxSize would fit the circle inside the 0-wide frame (0 × 0).
	aspect.AspectType = Enum.AspectType.ScaleWithParentSize
	aspect.Parent = bite
	corner(bite, UDim.new(1, 0))
	bite.ZIndex = 3
	bite.Parent = clip
end

-- The Gate Ticket's bites and perforation (TEMP): a deep half-moon bite at each end, two small
-- notches where the stub tears off, and a dashed line between them.
local function gateDetails(face: Frame, stubFraction: number)
	local clip = Instance.new("Frame")
	clip.Name = "Bites"
	clip.BackgroundTransparency = 1
	clip.Size = UDim2.fromScale(1, 1)
	clip.ClipsDescendants = true
	clip.ZIndex = 3
	clip:SetAttribute("TempArt", "ticketBites")
	clip.Parent = face
	notch(clip, "BiteLeft", 0, 0.5, 0.3)
	notch(clip, "BiteRight", 1, 0.5, 0.3)
	notch(clip, "StubTop", 1 - stubFraction, 0, 0.14)
	notch(clip, "StubBottom", 1 - stubFraction, 1, 0.14)
	local perforation = Instance.new("Frame")
	perforation.Name = "Perforation"
	perforation.BackgroundTransparency = 1
	perforation.AnchorPoint = Vector2.new(0.5, 0.5)
	perforation.Position = UDim2.fromScale(1 - stubFraction, 0.5)
	perforation.Size = UDim2.new(0, 3, 0.78, 0)
	perforation.ZIndex = 3
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.Padding = UDim.new(0, 6)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = perforation
	for index = 1, 12 do
		local dash = Instance.new("Frame")
		dash.Name = "Dash"
		dash.BorderSizePixel = 0
		dash.BackgroundColor3 = Theme.line.ink
		dash.Size = UDim2.fromOffset(3, 7)
		dash.LayoutOrder = index
		dash.Parent = perforation
	end
	perforation.Parent = face
end

-- Two nails pinning a sign (profile corner, objective): a plaque reads as a physical sign.
local function nails(holder: Frame)
	for _, x in { 0, 1 } do
		local nail = Instance.new("Frame")
		nail.Name = "Nail"
		nail.BorderSizePixel = 0
		nail.BackgroundColor3 = Theme.palette.bone
		nail.AnchorPoint = Vector2.new(0.5, 0.5)
		nail.Position = UDim2.new(x, if x == 0 then 8 else -8, 0, 8) -- the corners, clear of a portrait
		nail.Size = UDim2.fromOffset(9, 9)
		nail.ZIndex = 6
		corner(nail, UDim.new(1, 0))
		local head = Instance.new("UIStroke")
		head.Color = Theme.line.ink
		head.Thickness = 1.5
		head.Parent = nail
		nail:SetAttribute("TempArt", "signNail")
		nail.Parent = holder
	end
end

-- A toast is a luggage tag: a punched hole near its left end.
local function tagHole(holder: Frame)
	local hole = Instance.new("Frame")
	hole.Name = "TagHole"
	hole.BorderSizePixel = 0
	hole.BackgroundColor3 = Theme.line.ink
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.new(0, 14, 0.5, 0)
	hole.Size = UDim2.fromOffset(10, 10)
	hole.ZIndex = 4
	corner(hole, UDim.new(1, 0))
	hole:SetAttribute("TempArt", "tagHole")
	hole.Parent = holder
end

-- A rubber stamp: a second, thinner inked border just inside the first.
local function stampBorder(face: GuiObject)
	local inner = Instance.new("Frame")
	inner.Name = "InnerBorder"
	inner.BackgroundTransparency = 1
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -8, 1, -8)
	inner.ZIndex = 3
	corner(inner, UDim.new(0, 6))
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.line.ink
	stroke.Thickness = 1.5
	stroke.Transparency = 0.2
	stroke.Parent = inner
	inner:SetAttribute("TempArt", "stampBorder")
	inner.Parent = face
end

-- A ribbon has forked tails peeking out behind both ends (a banner, not a bar).
local function ribbonTails(holder: Frame, look: Look): { Frame }
	local tails = {}
	for _, x in { 0, 1 } do
		local tail = Instance.new("Frame")
		tail.Name = "Tail"
		tail.BorderSizePixel = 0
		tail.BackgroundColor3 = look.fill
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Position = UDim2.new(x, if x == 0 then 4 else -4, 0.62, 0)
		tail.Size = UDim2.fromScale(0, 0.7)
		tail.Rotation = 45
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.DominantAxis = Enum.DominantAxis.Height
		aspect.AspectType = Enum.AspectType.ScaleWithParentSize
		aspect.Parent = tail
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.line.ink
		stroke.Thickness = 2
		stroke.Parent = tail
		tail.ZIndex = 1
		tail:SetAttribute("TempArt", "ribbonTail")
		tail.Parent = holder
		table.insert(tails, tail)
	end
	return tails
end

local function applyLook(face: GuiObject, look: Look)
	face.BackgroundColor3 = look.fill
	face.BackgroundTransparency = look.fillAlpha
	local stroke = face:FindFirstChildOfClass("UIStroke")
	if look.edge then
		if not stroke then
			local made = Instance.new("UIStroke")
			made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			made.Parent = face
			stroke = made
		end
		local s = stroke :: UIStroke
		s.Color = look.edge
		s.Thickness = look.edgeWidth
		s.Transparency = look.edgeAlpha
	elseif stroke then
		stroke:Destroy()
	end
end

-- Builds a shape. Children go in `content` (padded); position and size the `holder`.
function Shapes.new(o: Options): Shape
	local kind: Kind = o.kind
	local material: Material = o.material or "paper"
	local art = artFor(kind, material)
	local holder = Instance.new("Frame")
	holder.Name = o.name or kind
	holder.BackgroundTransparency = 1
	holder.Size = o.size or UDim2.fromOffset(200, 80)
	holder.Position = o.position or UDim2.new()
	holder.AnchorPoint = o.anchor or Vector2.zero
	holder.Rotation = o.tilt or 0
	holder.LayoutOrder = o.order or 0
	if o.zIndex then
		holder.ZIndex = o.zIndex
	end

	local plateSize: PlateSize = o.plate
		or (if material == "night" or material == "nightRaised" then "night" else "s")
	local plate: GuiObject? = nil
	local face: GuiObject
	local recolour: { Frame } = {}

	if art then
		local image = Instance.new("ImageLabel")
		image.Name = "Face"
		image.BackgroundTransparency = 1
		Art.apply(image, art.face)
		image.Size = UDim2.fromScale(1, 1)
		image.ZIndex = 2
		local look = LOOKS[material]
		image.ImageColor3 = if art.baked then Color3.new(1, 1, 1) else look.fill
		image.ImageTransparency = if art.baked then 0 else look.fillAlpha
		face = image
		if plateSize ~= "none" then
			local p = Instance.new("ImageLabel")
			p.Name = "Plate"
			p.BackgroundTransparency = 1
			p.Size = UDim2.fromScale(1, 1)
			if not (art.plate and Art.apply(p, art.plate)) then
				Art.apply(p, art.face)
			end
			p.ImageColor3 = if plateSize == "night" then Theme.surface.scrim else Theme.line.ink
			p.ImageTransparency = if plateSize == "night" then Theme.alpha.plateNight else 0
			p.Position = UDim2.fromOffset(PLATES[plateSize].X, PLATES[plateSize].Y)
			p.ZIndex = 1
			p.Parent = holder
			plate = p
		end
	else
		holder:SetAttribute("TempArt", kind)
		local look = LOOKS[material]
		local radius = roundness(kind)
		if plateSize ~= "none" then
			local p = Instance.new("Frame")
			p.Name = "Plate"
			p.BorderSizePixel = 0
			-- Paper casts a slate plate: pure ink vanishes on night sheets and the dark world, so the
			-- chunky physical edge would read as flat paper.
			local paperLike = material == "paper"
				or material == "paperRaised"
				or material == "paperShade"
			p.BackgroundColor3 = if plateSize == "night"
				then Theme.surface.scrim
				elseif paperLike then Theme.palette.nightLine
				else Theme.line.ink
			p.BackgroundTransparency = if plateSize == "night" then Theme.alpha.plateNight else 0
			p.Size = UDim2.fromScale(1, 1)
			p.Position = UDim2.fromOffset(PLATES[plateSize].X, PLATES[plateSize].Y)
			p.ZIndex = 1
			if radius then
				corner(p, radius)
			end
			p.Rotation = (PLATE_SKEW[kind] or 0) * lean(holder.Name)
			p.Parent = holder
			plate = p
		end
		if look.fillAlpha == 0 and radius and kind ~= "doorway" and kind ~= "seal" then
			-- Hand-cut: a second paper layer turned the other way peeks past the inked edge at two
			-- corners, so the silhouette is never a clean rectangle. Opaque fills only.
			local cut = Instance.new("Frame")
			cut.Name = "Cut"
			cut.BorderSizePixel = 0
			cut.BackgroundColor3 = look.fill
			cut.Size = UDim2.fromScale(1, 1)
			cut.Rotation = -0.6 * (PLATE_SKEW[kind] or 1) * lean(holder.Name)
			cut.ZIndex = 2
			corner(cut, UDim.new(0, (RADIUS[kind] or 12) + 6))
			cut:SetAttribute("TempArt", "handCut")
			cut.Parent = holder
			table.insert(recolour, cut)
		end
		local f = Instance.new("Frame")
		f.Name = "Face"
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = 2
		applyLook(f, look)
		if radius then
			corner(f, radius)
		end
		-- The authored paper grain over a paper face once it is uploaded (clipped to the corners).
		if look.fillAlpha == 0 and not nightMaterial(material) then
			local grain = Art.grain(f)
			if grain and radius then
				corner(grain, radius)
			end
		end
		if kind == "doorway" then
			recolour = doorwayCap(holder, f, plate, look)
		elseif kind == "gateTicket" then
			gateDetails(f, o.stubFraction or 0.26)
		elseif kind == "plaque" and o.sign then
			nails(holder)
		elseif kind == "tag" then
			tagHole(holder)
		elseif kind == "stamp" then
			stampBorder(f)
		elseif kind == "ribbon" then
			for _, tail in ribbonTails(holder, look) do
				table.insert(recolour, tail)
			end
		end
		face = f
	end
	face.Parent = holder

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 1)
	content.ZIndex = 3
	if o.padding then
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, o.padding)
		pad.PaddingRight = UDim.new(0, o.padding)
		pad.PaddingTop = UDim.new(0, o.padding)
		pad.PaddingBottom = UDim.new(0, o.padding)
		pad.Parent = content
	end
	content.Parent = holder
	local parent = o.parent
	local tilt = o.tilt or 0
	local outer = holder
	if
		parent
		and tilt ~= 0
		and kind ~= "stamp"
		and parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
	then
		-- A layout child never renders its Rotation, so a tilted shape in a list or grid sits in
		-- a level slot (the layout child) and leans inside it.
		local slot = Instance.new("Frame")
		slot.Name = holder.Name .. "Slot"
		slot.BackgroundTransparency = 1
		slot.Size = holder.Size
		slot.LayoutOrder = holder.LayoutOrder
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(1, 1)
		holder.Parent = slot
		slot.Parent = parent
		outer = slot
	elseif parent then
		holder.Parent = parent
	end

	local shape: Shape
	shape = {
		kind = kind,
		holder = holder,
		outer = outer,
		face = face,
		plate = plate,
		content = content,
		setMaterial = function(next: Material)
			material = next
			local look = LOOKS[next]
			if face:IsA("ImageLabel") then
				if art and art.baked then
					face.ImageTransparency = look.fillAlpha
					return
				end
				face.ImageColor3 = look.fill
				face.ImageTransparency = look.fillAlpha
			else
				applyLook(face, look)
				for _, piece in recolour do
					piece.BackgroundColor3 = look.fill
					piece.BackgroundTransparency = look.fillAlpha
				end
			end
		end,
		setEdge = function(color: Color3?, width: number?)
			if face:IsA("ImageLabel") then
				return -- the exported art carries its own edge
			end
			local stroke = face:FindFirstChildOfClass("UIStroke")
			if color == nil then
				if stroke then
					stroke.Transparency = 1
				end
				return
			end
			if not stroke then
				local made = Instance.new("UIStroke")
				made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				made.Parent = face
				stroke = made
			end
			local s = stroke :: UIStroke
			s.Color = color
			s.Transparency = 0
			s.Thickness = width or Theme.shape.borderStrong
		end,
		setFill = function(color: Color3, alpha: number?)
			if face:IsA("ImageLabel") then
				if not (art and art.baked) then
					face.ImageColor3 = color
				end
				face.ImageTransparency = alpha or 0
			else
				face.BackgroundColor3 = color
				face.BackgroundTransparency = alpha or 0
				for _, piece in recolour do
					piece.BackgroundColor3 = color
					piece.BackgroundTransparency = alpha or 0
				end
			end
		end,
		setPlateVisible = function(on: boolean)
			if plate then
				plate.Visible = on
			end
		end,
		setState = function(state: State): boolean
			local states = art and art.states
			local name = states and states[state]
			if not name or not face:IsA("ImageLabel") then
				return false
			end
			return Art.apply(face :: ImageLabel, name)
		end,
	}
	return shape
end

return table.freeze(Shapes)
