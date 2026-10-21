--!strict
-- Identity cosmetics in Midnight Paper & Ink: the renderers behind titles, nameplates, banners and
-- badges / stamps / seals (Catalog/IdentityStyles). The recipe IS the art: every look is built
-- from Ink/Shapes silhouettes and a few plain Frames tinted from Theme.palette, so none of it
-- needs an uploaded image (TEMP art in Shapes is replaced by the exported art in one place).
--
-- UX/IdentityView is the pure half: it resolves the recipe for a surface into palette keys, shapes
-- and text. This module only turns those keys into colours and builds the frames.
--
--   title(parent, ref, surface)            a line of text (a handwritten margin note when "whisper")
--   nameplate(parent, displayName, ref?)   the name on a ribbon / slip / plaque / tag with a mark
--   banner(parent, ref?)                   a patterned field (plain, lanterns, fence, moths, stain,
--                                          stars, postmarks, twine, bats, windows, cobweb, quilt,
--                                          rain) for the Profile card
--   badge(parent, ref?)                    a stamp or seal with a mark device and a short label
--   preview(parent, kind, ref, ...)        any of the four, for the Locker's live previews
--   inkwork(portrait, ref?)                a Mastery Inkwork (candle 4): ink frame, the monster's
--                                          corner devices, hatched foot and the candle seal
--
-- Rules: every recipe works on a "paper" and a "night" surface (the outline is chosen per
-- surface); a missing or unknown style draws the calm default, never an error; everything is built
-- once, with a handful of instances and no per-frame work.

local Theme = require(script.Parent.Parent.Theme)
local Shapes = require(script.Parent.Shapes)
local Type = require(script.Parent.Type)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local IdentityView = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("IdentityView")
)

local Identity = {}

export type Surface = IdentityView.Surface
export type Ref = IdentityView.Ref

local PALETTE = Theme.palette :: any

-- A palette key as a colour; an unknown key (never shipped: the static check proves them) is ink.
local function colour(key: string): Color3
	local value = PALETTE[key]
	return if typeof(value) == "Color3" then value else Theme.palette.ink
end
Identity.colour = colour

-- Readable text on a field: ink on a light field, bone on a dark one.
function Identity.textOn(key: string): Color3
	local c = colour(key)
	local luma = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	return if luma > 0.45 then Theme.text.onPaper else Theme.text.onNight
end

-- A plain tinted frame; `round` makes it an ellipse.
local function part(
	parent: Instance,
	name: string,
	tint: Color3,
	size: UDim2,
	position: UDim2,
	rotation: number?,
	round: boolean?,
	alpha: number?
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = tint
	f.BackgroundTransparency = alpha or 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = position
	f.Rotation = rotation or 0
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function ringPart(
	parent: Instance,
	name: string,
	tint: Color3,
	size: UDim2,
	position: UDim2,
	thickness: number,
	alpha: number?
): Frame
	local f = part(parent, name, tint, size, position, 0, true, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Color = tint
	stroke.Thickness = thickness
	stroke.Transparency = alpha or 0
	stroke.Parent = f
	return f
end

-- A square holder for a mark; marks scale with it.
local function squareHolder(parent: Instance, name: string, px: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(px, px)
	holder.Parent = parent
	return holder
end

-- The little devices (IdentityStyles.Flourish): two to four frames each, drawn in `tint`.
local function drawMark(holder: Frame, kind: string, tint: Color3)
	local scale = UDim2.fromScale
	if kind == "star" then
		part(holder, "BarA", tint, scale(0.16, 0.95), scale(0.5, 0.5), 0)
		part(holder, "BarB", tint, scale(0.95, 0.16), scale(0.5, 0.5), 0)
		part(holder, "Core", tint, scale(0.4, 0.4), scale(0.5, 0.5), 45)
	elseif kind == "stitch" then
		for i = 0, 2 do
			part(holder, "Dash", tint, scale(0.24, 0.12), scale(0.16 + i * 0.34, 0.5), 0)
		end
	elseif kind == "candle" then
		part(holder, "Wax", tint, scale(0.3, 0.52), scale(0.5, 0.68), 0)
		part(holder, "Flame", tint, scale(0.22, 0.34), scale(0.5, 0.26), 0, true)
	elseif kind == "key" then
		ringPart(holder, "Bow", tint, scale(0.4, 0.4), scale(0.28, 0.5), 2)
		part(holder, "Shaft", tint, scale(0.52, 0.12), scale(0.62, 0.5), 0)
		part(holder, "Tooth", tint, scale(0.1, 0.26), scale(0.82, 0.62), 0)
	elseif kind == "seed" then
		part(holder, "Seed", tint, scale(0.5, 0.84), scale(0.5, 0.5), 28, true)
		part(holder, "Vein", tint, scale(0.07, 0.4), scale(0.5, 0.5), 28, false, 0.5)
	elseif kind == "leaf" then
		part(holder, "Blade", tint, scale(0.7, 0.4), scale(0.52, 0.46), -30, true)
		part(holder, "Stem", tint, scale(0.4, 0.09), scale(0.3, 0.74), 30)
	elseif kind == "moth" then
		part(holder, "WingL", tint, scale(0.42, 0.62), scale(0.28, 0.46), -28, true)
		part(holder, "WingR", tint, scale(0.42, 0.62), scale(0.72, 0.46), 28, true)
		part(holder, "Body", tint, scale(0.1, 0.62), scale(0.5, 0.52), 0, true)
	elseif kind == "bat" then
		part(holder, "WingL", tint, scale(0.5, 0.3), scale(0.26, 0.42), -24, true)
		part(holder, "WingR", tint, scale(0.5, 0.3), scale(0.74, 0.42), 24, true)
		part(holder, "Body", tint, scale(0.16, 0.5), scale(0.5, 0.56), 0, true)
		part(holder, "EarL", tint, scale(0.07, 0.2), scale(0.45, 0.26), -12)
		part(holder, "EarR", tint, scale(0.07, 0.2), scale(0.55, 0.26), 12)
	elseif kind == "house" then
		part(holder, "Walls", tint, scale(0.5, 0.36), scale(0.5, 0.7), 0)
		part(holder, "Roof", tint, scale(0.4, 0.4), scale(0.5, 0.4), 45)
		part(holder, "Chimney", tint, scale(0.09, 0.2), scale(0.7, 0.26), 0)
	elseif kind == "bell" then
		part(holder, "Dome", tint, scale(0.56, 0.58), scale(0.5, 0.42), 0, true)
		part(holder, "Lip", tint, scale(0.74, 0.12), scale(0.5, 0.72), 0)
		part(holder, "Clapper", tint, scale(0.14, 0.14), scale(0.5, 0.88), 0, true)
	elseif kind == "web" then
		part(holder, "SpokeA", tint, scale(0.95, 0.07), scale(0.5, 0.5), 0)
		part(holder, "SpokeB", tint, scale(0.95, 0.07), scale(0.5, 0.5), 60)
		part(holder, "SpokeC", tint, scale(0.95, 0.07), scale(0.5, 0.5), 120)
		ringPart(holder, "Ring", tint, scale(0.6, 0.6), scale(0.5, 0.5), 2)
	elseif kind == "drop" then
		part(holder, "Bead", tint, scale(0.5, 0.5), scale(0.5, 0.66), 0, true)
		part(holder, "Tip", tint, scale(0.3, 0.3), scale(0.5, 0.38), 45)
	elseif kind == "claw" then
		for i = 0, 2 do
			part(holder, "Rake", tint, scale(0.1, 0.9), scale(0.24 + i * 0.26, 0.5), 24)
		end
	elseif kind == "hat" then
		part(holder, "Brim", tint, scale(0.9, 0.12), scale(0.5, 0.74), 0)
		part(holder, "Cone", tint, scale(0.42, 0.52), scale(0.5, 0.42), 45)
		part(holder, "Band", tint, scale(0.4, 0.09), scale(0.5, 0.64), 0, false, 0.4)
	elseif kind == "wisp" then
		part(holder, "Head", tint, scale(0.46, 0.5), scale(0.5, 0.38), 0, true)
		part(holder, "Tail", tint, scale(0.3, 0.42), scale(0.58, 0.72), 30, true)
		part(holder, "Trail", tint, scale(0.16, 0.26), scale(0.7, 0.9), 50, true, 0.35)
	elseif kind == "bone" then
		part(holder, "Shaft", tint, scale(0.8, 0.14), scale(0.5, 0.5), -35)
		part(holder, "KnobA", tint, scale(0.24, 0.24), scale(0.2, 0.74), 0, true)
		part(holder, "KnobB", tint, scale(0.24, 0.24), scale(0.8, 0.26), 0, true)
	elseif kind == "wrap" then
		for i = 0, 2 do
			part(holder, "Band", tint, scale(0.95, 0.15), scale(0.5, 0.2 + i * 0.3), -18)
		end
	elseif kind == "straw" then
		for i = 0, 3 do
			part(holder, "Stalk", tint, scale(0.07, 0.9), scale(0.2 + i * 0.2, 0.5), -24 + i * 16)
		end
		part(holder, "Tie", tint, scale(0.7, 0.1), scale(0.5, 0.66), 0)
	end
end

-- A mark of `px` on its own (for previews and tests).
function Identity.mark(parent: Instance, kind: string, px: number, tint: Color3): Frame
	local holder = squareHolder(parent, "Mark_" .. kind, px)
	drawMark(holder, kind, tint)
	return holder
end

-- Title ----------------------------------------------------------------------------------------

export type TextOptions = {
	size: number?,
	align: Enum.TextXAlignment?,
	order: number?,
	name: string?,
	box: UDim2?,
	secondary: boolean?, -- the quieter ink (a line under a name)
	shadow: boolean?, -- text over the 3D world (overhead plates): the HUD text shadow
}

-- The equipped title as a line of text; nil when nothing is equipped. "whisper" titles take the
-- handwritten margin-note face, the rest the companion face.
function Identity.title(parent: Instance, ref: Ref?, surface: Surface, o: TextOptions?): TextLabel?
	local opts = (o or {}) :: TextOptions
	local view = IdentityView.title(ref, surface, opts.secondary)
	if view == nil then
		return nil
	end
	local role = if view.italic then Theme.type.note else Theme.type.caption
	return Type.label({
		parent = parent,
		text = view.text,
		role = role,
		size = opts.size,
		color = colour(view.ink),
		align = opts.align,
		order = opts.order,
		name = opts.name or "Title",
		box = opts.box,
		scaled = opts.box ~= nil,
		shadow = opts.shadow,
	})
end

-- Nameplate ------------------------------------------------------------------------------------

export type NameplateOptions = {
	surface: Surface?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	textSize: number?,
	flat: boolean?, -- one rounded frame instead of a Shapes silhouette (overhead plates)
}

local SHAPE_KIND: { [string]: Shapes.Kind } = {
	ribbon = "ribbon",
	slip = "slip",
	plaque = "plaque",
	tag = "tag",
}

-- `displayName` on the equipped nameplate (the calm default plate without one). Returns the
-- holder; the name label is its descendant "Name".
function Identity.nameplate(
	parent: Instance,
	displayName: string,
	ref: Ref?,
	o: NameplateOptions?
): Frame
	local opts = (o or {}) :: NameplateOptions
	local surface: Surface = opts.surface or "night"
	local view = IdentityView.nameplate(IdentityView.styleOf(ref), surface)
	local size = opts.size or UDim2.fromOffset(260, 48)
	local face = colour(view.face)
	local ink = colour(view.ink)
	local edge = colour(view.edge)

	local holder: Frame
	local content: Instance
	if opts.flat then
		local f = Instance.new("Frame")
		f.Name = opts.name or "Nameplate"
		f.BackgroundColor3 = face
		f.BorderSizePixel = 0
		f.Size = size
		f.Position = opts.position or UDim2.new()
		f.AnchorPoint = opts.anchor or Vector2.zero
		f.LayoutOrder = opts.order or 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = f
		local stroke = Instance.new("UIStroke")
		stroke.Color = edge
		stroke.Thickness = 2
		stroke.Parent = f
		f.Parent = parent
		holder = f
		content = f
	else
		local shape = Shapes.new({
			kind = SHAPE_KIND[view.shape] or "slip",
			material = "paper",
			parent = parent,
			size = size,
			position = opts.position,
			anchor = opts.anchor,
			name = opts.name or "Nameplate",
			plate = if surface == "night" then "night" else "s",
			padding = 6,
			order = opts.order,
		})
		shape.setFill(face, 0)
		shape.setEdge(edge, 2)
		holder = shape.holder
		content = shape.content
	end

	local height = size.Y.Offset
	local markPx = if height > 0 then math.max(14, math.floor(height * 0.5)) else 20
	local hasMark = view.flourish ~= "none"
	if hasMark then
		local mark = squareHolder(content, "Mark", markPx)
		mark.AnchorPoint = Vector2.new(0, 0.5)
		mark.Position = UDim2.new(0, 6, 0.5, 0)
		drawMark(mark, view.flourish, ink)
	end
	local inset = if hasMark then markPx + 12 else 8
	Type.label({
		parent = content,
		text = displayName,
		role = Theme.type.score, -- the companion face, never upper-cased: a name is shown as written
		size = opts.textSize or 20,
		color = ink,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -(inset + 8), 1, 0),
		position = UDim2.fromOffset(inset, 0),
		scaled = true,
		name = "Name",
	})
	return holder
end

-- Banner ----------------------------------------------------------------------------------------

export type BannerOptions = {
	surface: Surface?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	zIndex: number?,
}

export type BannerResult = {
	holder: Frame,
	content: Frame, -- foreground goes here, over the pattern
	base: string, -- the field's palette key (for readable text: Identity.textOn)
}

-- Patterns in fractions of the banner, kept to the edges so the name stays clear.
local function drawPattern(content: Frame, pattern: string, tint: Color3)
	local scale = UDim2.fromScale
	if pattern == "lanterns" then
		part(content, "String", tint, scale(1, 0), scale(0.5, 0.1), 0, false, 0.2).Size =
			UDim2.new(1, 0, 0, 2)
		for i = 0, 4 do
			local lantern = part(
				content,
				"Lantern",
				tint,
				scale(0.5, 0.26),
				scale(0.1 + i * 0.2, 0.26 + (i % 2) * 0.05),
				0,
				true,
				0.1
			)
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 0.7
			ar.DominantAxis = Enum.DominantAxis.Height
			ar.Parent = lantern
		end
	elseif pattern == "fence" then
		part(content, "Rail", tint, scale(1, 0.07), scale(0.5, 0.82), 0, false, 0.3)
		for i = 0, 7 do
			local tall = 0.34 + ((i * 5) % 3) * 0.06
			part(
				content,
				"Picket",
				tint,
				scale(0.07, tall),
				scale(0.06 + i * 0.125, 1 - tall / 2),
				((i % 3) - 1) * 2.5,
				false,
				0.25
			)
		end
	elseif pattern == "moths" then
		for i, at in { Vector2.new(0.12, 0.3), Vector2.new(0.86, 0.68), Vector2.new(0.64, 0.2) } do
			local holder = Instance.new("Frame")
			holder.Name = "Moth"
			holder.BackgroundTransparency = 1
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = scale(at.X, at.Y)
			holder.Size = scale(0.5, 0.4)
			holder.Rotation = (i - 2) * 14
			holder.Parent = content
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.DominantAxis = Enum.DominantAxis.Height
			ar.Parent = holder
			drawMark(holder, "moth", tint)
		end
	elseif pattern == "stain" then
		ringPart(content, "StainA", tint, scale(0.5, 1.1), scale(0.82, 0.62), 3, 0.55)
		ringPart(content, "StainB", tint, scale(0.34, 0.76), scale(0.82, 0.62), 2, 0.7)
		part(content, "Drop", tint, scale(0.1, 0.22), scale(0.2, 0.78), 0, true, 0.6)
	elseif pattern == "stars" then
		for _, at in
			{
				Vector2.new(0.08, 0.2),
				Vector2.new(0.3, 0.78),
				Vector2.new(0.62, 0.16),
				Vector2.new(0.84, 0.7),
				Vector2.new(0.95, 0.2),
			}
		do
			local holder = Instance.new("Frame")
			holder.Name = "Star"
			holder.BackgroundTransparency = 1
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = scale(at.X, at.Y)
			holder.Size = scale(0.3, 0.18)
			holder.Parent = content
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.DominantAxis = Enum.DominantAxis.Height
			ar.Parent = holder
			drawMark(holder, "star", tint)
		end
	elseif pattern == "postmarks" then
		for i, at in { Vector2.new(0.16, 0.5), Vector2.new(0.84, 0.5) } do
			local ring =
				ringPart(content, "Postmark", tint, scale(0.5, 0.78), scale(at.X, at.Y), 2, 0.4)
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.DominantAxis = Enum.DominantAxis.Height
			ar.Parent = ring
			for line = 0, 2 do
				local wave = part(
					content,
					"Cancel",
					tint,
					scale(0.1, 0.05),
					scale(at.X + (if i == 1 then 0.17 else -0.17), 0.36 + line * 0.14),
					0,
					false,
					0.45
				)
				wave.Size = UDim2.new(0.1, 0, 0, 2)
			end
		end
	elseif pattern == "twine" then
		part(content, "StrandA", tint, UDim2.new(1.2, 0, 0, 3), scale(0.5, 0.5), 7, false, 0.3)
		part(content, "StrandB", tint, UDim2.new(1.2, 0, 0, 3), scale(0.5, 0.5), -7, false, 0.3)
		part(content, "Knot", tint, scale(0.06, 0.18), scale(0.5, 0.5), 0, true, 0.1)
	elseif pattern == "bats" then
		for i, at in { Vector2.new(0.1, 0.3), Vector2.new(0.9, 0.62), Vector2.new(0.7, 0.22) } do
			local holder = Instance.new("Frame")
			holder.Name = "Bat"
			holder.BackgroundTransparency = 1
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = scale(at.X, at.Y)
			holder.Size = scale(0.5, 0.36 - i * 0.04)
			holder.Rotation = (i - 2) * 12
			holder.Parent = content
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.DominantAxis = Enum.DominantAxis.Height
			ar.Parent = holder
			drawMark(holder, "bat", tint)
		end
	elseif pattern == "windows" then
		part(content, "Roofline", tint, scale(1, 0.05), scale(0.5, 0.9), 0, false, 0.35)
		for i = 0, 5 do
			local tall = 0.2 + ((i * 7) % 3) * 0.05
			part(
				content,
				"Window",
				tint,
				scale(0.07, tall),
				scale(0.07 + i * 0.172, 0.72 - tall / 2),
				((i % 2) * 2 - 1) * 1.5,
				false,
				0.2 + (i % 3) * 0.12
			)
		end
	elseif pattern == "cobweb" then
		for _, rotation in { 15, 45, 75 } do
			part(content, "Spoke", tint, scale(1.3, 0.04), scale(1, 0), rotation + 90, false, 0.4)
		end
		for _, radius in { 0.3, 0.55, 0.8 } do
			local ring =
				ringPart(content, "Ring", tint, scale(radius, radius * 2), scale(1, 0), 1, 0.45)
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.DominantAxis = Enum.DominantAxis.Height
			ar.Parent = ring
		end
	elseif pattern == "quilt" then
		for column = 0, 6 do
			for row = 0, 1 do
				if (column + row) % 2 == 0 then
					local patch = part(
						content,
						"Patch",
						tint,
						scale(0.1, 0.34),
						scale(0.07 + column * 0.143, 0.24 + row * 0.5),
						45,
						false,
						0.3 + ((column * 3 + row) % 3) * 0.15
					)
					local ar = Instance.new("UIAspectRatioConstraint")
					ar.AspectRatio = 1
					ar.DominantAxis = Enum.DominantAxis.Height
					ar.Parent = patch
				end
			end
		end
	elseif pattern == "rain" then
		for i = 0, 9 do
			part(
				content,
				"Streak",
				tint,
				scale(0.012, 0.3),
				scale(0.04 + i * 0.105, 0.22 + (i % 3) * 0.26),
				18,
				false,
				0.25 + (i % 2) * 0.2
			)
		end
	end
end

-- The equipped banner (the calm default field without one). Put foreground in `content`.
function Identity.banner(parent: Instance, ref: Ref?, o: BannerOptions?): BannerResult
	local opts = (o or {}) :: BannerOptions
	local surface: Surface = opts.surface or "night"
	local view = IdentityView.banner(IdentityView.styleOf(ref), surface)
	local shape = Shapes.new({
		kind = "panel",
		material = "paper",
		parent = parent,
		size = opts.size or UDim2.fromScale(1, 1),
		position = opts.position,
		anchor = opts.anchor,
		name = opts.name or "Banner",
		plate = if surface == "night" then "night" else "s",
		order = opts.order,
		zIndex = opts.zIndex,
	})
	shape.setFill(colour(view.base), 0)
	shape.setEdge(colour(view.edge), 3)
	shape.content.ClipsDescendants = true
	local pattern = Instance.new("Frame")
	pattern.Name = "Pattern"
	pattern.BackgroundTransparency = 1
	pattern.Size = UDim2.fromScale(1, 1)
	pattern.Parent = shape.content
	drawPattern(pattern, view.pattern, colour(view.accent))
	local foreground = Instance.new("Frame")
	foreground.Name = "Foreground"
	foreground.BackgroundTransparency = 1
	foreground.Size = UDim2.fromScale(1, 1)
	foreground.ZIndex = 3
	foreground.Parent = shape.content
	return { holder = shape.holder, content = foreground, base = view.base }
end

-- Badge -----------------------------------------------------------------------------------------

export type BadgeOptions = {
	surface: Surface?,
	size: number?, -- the badge's side in pixels (default 64)
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
}

-- A stamp (squared, hand-cut) or a seal (round) with its mark and, for Mastery, a short label.
function Identity.badge(parent: Instance, ref: Ref?, o: BadgeOptions?): Frame
	local opts = (o or {}) :: BadgeOptions
	local surface: Surface = opts.surface or "night"
	local view = IdentityView.badge(IdentityView.styleOf(ref), surface)
	local px = opts.size or 64
	local shape = Shapes.new({
		kind = if view.shape == "seal" then "seal" else "stamp",
		material = "paper",
		parent = parent,
		size = UDim2.fromOffset(px, px),
		position = opts.position,
		anchor = opts.anchor,
		name = opts.name or "Badge",
		plate = if surface == "night" then "night" else "s",
		order = opts.order,
	})
	shape.setFill(colour(view.face), 0)
	shape.setEdge(colour(view.edge), 2)
	local ink = colour(view.ink)
	local hasLabel = view.label ~= ""
	local markPx = math.floor(px * (if hasLabel then 0.4 else 0.56))
	local mark = squareHolder(shape.content, "Mark", markPx)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, if hasLabel then 0.34 else 0.5)
	drawMark(mark, view.mark, ink)
	if hasLabel then
		Type.label({
			parent = shape.content,
			text = view.label,
			role = Theme.type.stamp,
			size = math.max(11, math.floor(px * 0.24)),
			color = ink,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 0.34),
			position = UDim2.fromScale(0, 0.58),
			scaled = true,
			name = "Label",
		})
	end
	return shape.holder
end

-- Inkwork -----------------------------------------------------------------------------------------

export type InkworkOptions = {
	surface: Surface?,
	name: string?,
}

local CORNER_PX = 26
local CORNER_INSET = 14
local SEAL_PX = 38

-- The hatching of the lower margin: a handful of plain Frames in the recipe's line colour.
local function drawHatch(band: Frame, hatch: string, tint: Color3)
	local scale = UDim2.fromScale
	if hatch == "slant" or hatch == "cross" then
		for i = 0, 13 do
			part(band, "Slant", tint, scale(0.012, 1.8), scale(i / 13, 0.5), 28, false, 0.4)
			if hatch == "cross" then
				part(band, "Cross", tint, scale(0.012, 1.8), scale(i / 13, 0.5), -28, false, 0.55)
			end
		end
	elseif hatch == "ruled" then
		for i = 0, 2 do
			part(band, "Rule", tint, scale(0.92, 0.05), scale(0.5, 0.2 + i * 0.3), 0, false, 0.4)
		end
	else
		for row = 0, 1 do
			for i = 0, 11 do
				part(
					band,
					"Dot",
					tint,
					UDim2.fromOffset(4, 4),
					scale((i + 0.5 * row + 0.5) / 12.5, 0.3 + row * 0.4),
					0,
					true,
					0.35
				)
			end
		end
	end
end

-- A Mastery Inkwork over a monster's portrait (`parent`, usually the portrait window): an ink
-- frame with a fine inner rule, the monster's own device in the four corners, a hatched margin
-- along the foot and the Mastery candle seal centred on it. Static: a dozen Frames built once, no
-- per-frame work. A missing or unknown style draws a plain ink frame, never an error.
function Identity.inkwork(parent: GuiObject, ref: Ref?, o: InkworkOptions?): Frame
	local opts = (o or {}) :: InkworkOptions
	local surface: Surface = opts.surface or "night"
	local view = IdentityView.inkwork(IdentityView.styleOf(ref), surface)
	local line, accent, ground = colour(view.line), colour(view.accent), colour(view.ground)

	local holder = Instance.new("Frame")
	holder.Name = opts.name or "Inkwork"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 5
	holder.Parent = parent

	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(1, -10, 1, -10)
	frame.Parent = holder
	local outer = Instance.new("UIStroke")
	outer.Color = colour(view.edge)
	outer.Thickness = 3
	outer.Parent = frame
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BackgroundTransparency = 1
	rule.BorderSizePixel = 0
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Position = UDim2.fromScale(0.5, 0.5)
	rule.Size = UDim2.new(1, -18, 1, -18)
	rule.Parent = holder
	local inner = Instance.new("UIStroke")
	inner.Color = accent
	inner.Thickness = 1
	inner.Transparency = 0.2
	inner.Parent = rule

	local band = Instance.new("Frame")
	band.Name = "Hatch"
	band.BackgroundColor3 = ground
	band.BackgroundTransparency = 0.25
	band.BorderSizePixel = 0
	band.AnchorPoint = Vector2.new(0.5, 1)
	band.Position = UDim2.new(0.5, 0, 1, -9)
	band.Size = UDim2.new(1, -20, 0.16, 0)
	band.ClipsDescendants = true
	band.Parent = holder
	drawHatch(band, view.hatch, line)

	for index, anchor in
		{ Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }
	do
		local corner = squareHolder(holder, "Corner" .. index, CORNER_PX)
		corner.AnchorPoint = anchor
		corner.Position = UDim2.new(
			anchor.X,
			(if anchor.X == 0 then CORNER_INSET else -CORNER_INSET),
			anchor.Y,
			(if anchor.Y == 0 then CORNER_INSET else -CORNER_INSET - 18)
		)
		drawMark(corner, view.motif, line)
	end

	local seal = part(
		holder,
		"Seal",
		ground,
		UDim2.fromOffset(SEAL_PX, SEAL_PX),
		UDim2.new(0.5, 0, 1, -34),
		0,
		true
	)
	local sealRing = Instance.new("UIStroke")
	sealRing.Color = accent
	sealRing.Thickness = 2
	sealRing.Parent = seal
	local candle = squareHolder(seal, "Candle", math.floor(SEAL_PX * 0.62))
	candle.AnchorPoint = Vector2.new(0.5, 0.5)
	candle.Position = UDim2.fromScale(0.5, 0.5)
	drawMark(candle, "candle", accent)
	return holder
end

-- Preview -----------------------------------------------------------------------------------------

export type PreviewKind = "title" | "nameplate" | "banner" | "badge"

-- A live preview of an item of `kind` (the Locker rows): a title as its text, a nameplate on a
-- sample name, a banner as a short field, a badge as itself. Returns the built GuiObject.
function Identity.preview(
	parent: Instance,
	kind: string,
	ref: Ref?,
	surface: Surface,
	sampleName: string?,
	order: number?,
	width: number?
): GuiObject?
	local w = math.clamp(width or 190, 80, 190)
	if kind == "title" then
		-- Centred in a box of the preview's width: a long title shrinks instead of spilling past the edge.
		return Identity.title(parent, ref, surface, {
			order = order,
			name = "Preview",
			size = 20,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromOffset(w, 26),
		})
	elseif kind == "nameplate" then
		return Identity.nameplate(parent, sampleName or "Keeper", ref, {
			surface = surface,
			size = UDim2.fromOffset(w, 44),
			order = order,
			name = "Preview",
			textSize = 18,
		})
	elseif kind == "banner" then
		return Identity.banner(parent, ref, {
			surface = surface,
			size = UDim2.fromOffset(w, 56),
			order = order,
			name = "Preview",
		}).holder
	elseif kind == "badge" then
		return Identity.badge(parent, ref, {
			surface = surface,
			size = 56,
			order = order,
			name = "Preview",
		})
	end
	return nil
end

return table.freeze(Identity)
