--!strict
-- The one place Midnight Paper & Ink silhouettes are built (FINAL_PASS_V1_1 §6–§7,
-- UI_COMPONENT_LIBRARY_V1 §1). Every screen asks this module for a shape; no screen draws its own
-- edges.
--
-- EXPORTED ART REQUIRED. The approved build of every shape is two 9-slice ImageLabels from the
-- hand-inked Figma exports: the face (fill + ink edge, tintable) and the plate (same silhouette,
-- ink-tinted, offset). Those exports are not uploaded yet (no asset upload without approval), so
-- each kind falls back to a TEMP runtime approximation built from Frames, and every instance it
-- builds carries the attribute `TempArt = <kind>`. TEMP shapes are square-cornered and plain on
-- purpose: crooked paper edges, ticket bites and perforations, doorway arches, stamps, inked
-- borders and candle glows are approximated, never presented as final. To ship the real art, put
-- the uploaded image ids in ART below; nothing else changes.

local Theme = require(script.Parent.Parent.Theme)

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

-- Exported 9-slice art per kind (FINAL_PASS_V1_1 §7: exported at 2×, SliceScale 0.5, caps in
-- source pixels). `image` stays nil until the user approves and uploads the exports.
type Art = { image: string?, plate: string?, sliceCenter: Rect, sliceScale: number }
local ART: { [Kind]: Art } = {
	panel = { image = nil, plate = nil, sliceCenter = Rect.new(40, 64, 192, 216), sliceScale = 0.5 },
	sheet = { image = nil, plate = nil, sliceCenter = Rect.new(40, 64, 192, 216), sliceScale = 0.5 },
	ticket = { image = nil, plate = nil, sliceCenter = Rect.new(32, 32, 160, 96), sliceScale = 0.5 },
	gateTicket = {
		image = nil,
		plate = nil,
		sliceCenter = Rect.new(120, 52, 780, 288),
		sliceScale = 0.5,
	},
	plaque = {
		image = nil,
		plate = nil,
		sliceCenter = Rect.new(28, 28, 100, 100),
		sliceScale = 0.5,
	},
	doorway = { image = nil, plate = nil, sliceCenter = Rect.new(0, 0, 0, 0), sliceScale = 1 },
	ribbon = { image = nil, plate = nil, sliceCenter = Rect.new(40, 24, 320, 88), sliceScale = 0.5 },
	tab = { image = nil, plate = nil, sliceCenter = Rect.new(28, 28, 206, 104), sliceScale = 0.5 },
	slip = { image = nil, plate = nil, sliceCenter = Rect.new(40, 64, 192, 216), sliceScale = 0.5 },
	tag = { image = nil, plate = nil, sliceCenter = Rect.new(40, 32, 216, 96), sliceScale = 0.5 },
	seal = { image = nil, plate = nil, sliceCenter = Rect.new(0, 0, 0, 0), sliceScale = 1 },
	stamp = { image = nil, plate = nil, sliceCenter = Rect.new(24, 24, 136, 56), sliceScale = 0.5 },
	tube = { image = nil, plate = nil, sliceCenter = Rect.new(16, 14, 240, 18), sliceScale = 0.5 },
}

-- Every kind still rendered by the TEMP fallback (docs and the runtime validation record).
function Shapes.tempArtKinds(): { string }
	local kinds = {}
	for kind, art in ART do
		if art.image == nil then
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
	zIndex: number?,
	order: number?,
}

export type Shape = {
	kind: Kind,
	holder: Frame,
	face: GuiObject,
	plate: GuiObject?,
	content: Frame,
	setMaterial: (Material) -> (),
	setEdge: (Color3?, number?) -> (),
	setFill: (Color3, number?) -> (),
	setPlateVisible: (boolean) -> (),
}

local function corner(target: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = target
end

local function roundness(kind: Kind): UDim?
	if kind == "seal" then
		return UDim.new(1, 0)
	elseif kind == "tube" then
		return UDim.new(1, 0)
	end
	return nil -- everything else keeps square TEMP corners (the chamfers are exported art)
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

-- The Gate Ticket's bites and perforation (TEMP): two ink half-moons at the ends and a dashed
-- line at the stub.
local function gateDetails(face: Frame, stubFraction: number)
	for _, x in { 0, 1 } do
		local bite = Instance.new("Frame")
		bite.Name = if x == 0 then "BiteLeft" else "BiteRight"
		bite.BorderSizePixel = 0
		bite.BackgroundColor3 = Theme.line.ink
		bite.AnchorPoint = Vector2.new(0.5, 0.5)
		bite.Position = UDim2.fromScale(x, 0.5)
		bite.Size = UDim2.fromScale(0, 0.22)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.DominantAxis = Enum.DominantAxis.Height
		aspect.Parent = bite
		corner(bite, UDim.new(1, 0))
		bite.ZIndex = 3
		bite.Parent = face
	end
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
	local art = ART[kind]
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

	if art.image then
		local image = Instance.new("ImageLabel")
		image.Name = "Face"
		image.BackgroundTransparency = 1
		image.Image = art.image
		image.ScaleType = Enum.ScaleType.Slice
		image.SliceCenter = art.sliceCenter
		image.SliceScale = art.sliceScale
		image.Size = UDim2.fromScale(1, 1)
		image.ZIndex = 2
		face = image
		if plateSize ~= "none" then
			local p = image:Clone()
			p.Name = "Plate"
			p.Image = art.plate or art.image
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
			p.BackgroundColor3 = if plateSize == "night"
				then Theme.surface.scrim
				else Theme.line.ink
			p.BackgroundTransparency = if plateSize == "night" then Theme.alpha.plateNight else 0
			p.Size = UDim2.fromScale(1, 1)
			p.Position = UDim2.fromOffset(PLATES[plateSize].X, PLATES[plateSize].Y)
			p.ZIndex = 1
			if radius then
				corner(p, radius)
			end
			p.Parent = holder
			plate = p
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
		if kind == "doorway" then
			recolour = doorwayCap(holder, f, plate, look)
		elseif kind == "gateTicket" then
			gateDetails(f, o.stubFraction or 0.26)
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
	if o.parent then
		holder.Parent = o.parent
	end

	local shape: Shape
	shape = {
		kind = kind,
		holder = holder,
		face = face,
		plate = plate,
		content = content,
		setMaterial = function(next: Material)
			material = next
			local look = LOOKS[next]
			if face:IsA("ImageLabel") then
				face.ImageColor3 = look.fill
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
				face.ImageColor3 = color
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
	}
	return shape
end

return table.freeze(Shapes)
