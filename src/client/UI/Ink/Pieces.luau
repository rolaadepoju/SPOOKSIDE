--!strict
-- Display pieces (UI_COMPONENT_LIBRARY_V1 §3): night plaques, the Coin chip, the level hex and XP
-- tube, stamps, toasts, reward tiles, monster doorway cards with a live portrait, the attack card
-- and the Lit Fuse pips. Built on Ink/Shapes (TEMP art until the exports exist) and Theme tokens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lettering =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("Lettering"))
local Theme = require(script.Parent.Parent.Theme)
local Shapes = require(script.Parent.Shapes)
local Motion = require(script.Parent.Motion)
local Type = require(script.Parent.Type)
local Icons = require(script.Parent.Icons)

local Presentation = script.Parent.Parent.Parent:WaitForChild("Presentation")
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))

-- The sound each toast kind lands with (Shared/Audio/SoundRegistry; rate-limited per cue).
local TOAST_SOUND: { [string]: string } = {
	success = "UI_Success",
	warning = "UI_Toast",
	error = "UI_Error",
}

local Pieces = {}

local function list(
	parent: Instance,
	gap: number,
	horizontal: boolean,
	align: Enum.HorizontalAlignment?
): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, gap)
	layout.FillDirection = if horizontal
		then Enum.FillDirection.Horizontal
		else Enum.FillDirection.Vertical
	layout.HorizontalAlignment = align or Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end
Pieces.list = list

-- A night plaque (HUD, chips, the profile corner). `sign`: a little physical sign (opaque,
-- hand-cut, pinned with two nails) for the profile corner and the objective. Returns the shape;
-- children go in `content`.
function Pieces.plaque(
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	name: string?,
	sign: boolean?
): Shapes.Shape
	return Shapes.new({
		kind = "plaque",
		material = if sign then "nightRaised" else "night",
		parent = parent,
		size = size,
		position = position,
		anchor = anchor,
		name = name or "Plaque",
		plate = if sign then "m" else "night",
		sign = sign,
	})
end

-- The Coin amount (copper rim, patina face) with its count. Returns (holder, count label).
function Pieces.coins(
	parent: Instance,
	amount: number,
	size: number?,
	order: number?
): (Frame, TextLabel)
	local s = size or Theme.type.currency.size
	local holder = Instance.new("Frame")
	holder.Name = "Coins"
	holder.BackgroundTransparency = 1
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Size = UDim2.fromOffset(0, s + 4)
	holder.LayoutOrder = order or 0
	list(holder, 6, true)
	Icons.new("coin", s, holder)
	local count = Type.label({
		parent = holder,
		text = Pieces.number(amount),
		role = Theme.type.currency,
		size = s,
		color = Theme.text.onNight,
		box = UDim2.fromOffset(0, s + 4),
		order = 1,
	})
	count.AutomaticSize = Enum.AutomaticSize.X
	holder.Parent = parent
	return holder, count
end

-- "1,240".
function Pieces.number(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local grouped, n = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if n == 0 then
			return text
		end
	end
end

-- The level hex (candle edge, number inside). TEMP: a square plaque turned 0°; the exported hex
-- replaces it. Returns (holder, number label).
function Pieces.levelHex(
	parent: Instance,
	level: number,
	size: number,
	order: number?
): (Frame, TextLabel)
	local shape = Shapes.new({
		kind = "stamp",
		material = "night",
		parent = parent,
		size = UDim2.fromOffset(size, size),
		name = "LevelHex",
		plate = "none",
		order = order,
	})
	shape.setEdge(Theme.state.focus, 2)
	local number = Type.label({
		parent = shape.content,
		text = tostring(level),
		role = Theme.type.buttonSmall,
		size = math.floor(size * 0.55),
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
	})
	return shape.holder, number
end

-- A progress tube (the only rounded ends). Returns (holder, setter 0..1).
function Pieces.tube(
	parent: Instance,
	size: UDim2,
	fill: Color3,
	order: number?
): (Frame, (number) -> ())
	local shape = Shapes.new({
		kind = "tube",
		material = "night",
		parent = parent,
		size = size,
		name = "Tube",
		plate = "none",
		order = order,
	})
	shape.setFill(Theme.surface.scrim, 0.2)
	local bar = Instance.new("Frame")
	bar.Name = "Fill"
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = fill
	bar.Size = UDim2.fromScale(0, 1)
	bar.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = bar
	bar.Parent = shape.content
	return shape.holder,
		function(fraction: number)
			Motion.tween(
				bar,
				Theme.motion.select,
				{ Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1) }
			)
		end
end

export type StampOptions = {
	parent: Instance,
	text: string,
	tone: ("candle" | "ink" | "paper" | "success")?,
	size: number?,
	tilt: number?,
	position: UDim2?,
	anchor: Vector2?,
	name: string?,
	icon: Icons.Name?,
	-- The word in SPOOKSIDE lettering (Shared/UX/Lettering) when an uploaded image says `text`
	-- (EQUIPPED, PICKED, READY, NEW, LOCKED…), inked in the stamp's colour; the text label while it
	-- is pending. Only where the hand-cut word reads better than type (big, short, celebratory).
	lettering: boolean?,
}

-- A stamp (PICKED, READY!, NEW, LIVE, LEVEL 8): exported 9-slice frame + runtime text or
-- lettering, rotated as a group. Lands with the Ink Snap stamp motion.
function Pieces.stamp(o: StampOptions): Frame
	local tone = o.tone or "ink"
	local role = Theme.type.stamp
	local textSize = o.size or role.size
	local material: Shapes.Material = if tone == "candle"
		then "candle"
		elseif tone == "paper" then "paperRaised"
		else "paperRaised"
	local shape = Shapes.new({
		kind = "stamp",
		material = material,
		parent = o.parent,
		size = UDim2.fromOffset(0, textSize + 14),
		position = o.position,
		anchor = o.anchor,
		name = o.name or "Stamp",
		plate = "none",
		tilt = o.tilt or -6,
	})
	shape.holder.AutomaticSize = Enum.AutomaticSize.X
	local inkColor = if tone == "success" then Theme.state.successInk else Theme.text.onPaper
	shape.setEdge(inkColor, 2.5)
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromScale(0, 1)
	row.ZIndex = 4 -- above the opaque face (a lower row would hide the stamp's word)
	row.Parent = shape.holder
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = row
	list(row, 6, true)
	if o.icon then
		Icons.new(o.icon, math.floor(textSize * 0.8), row, inkColor)
	end
	local entry = if o.lettering then Lettering.forWord(o.text) else nil
	local image = entry and Lettering.image(entry.name)
	if entry and image then
		-- The image carries padding around the letters (~0.53 cap of its height): sized so its
		-- capitals match the label's, overhanging the stamp's edge a touch like a real impression.
		local height = math.floor(textSize * 1.3)
		local art = Instance.new("ImageLabel")
		art.Name = "Lettering"
		art.BackgroundTransparency = 1
		art.Image = image
		art.ImageColor3 = inkColor
		art.ScaleType = Enum.ScaleType.Fit
		art.Size = UDim2.fromOffset(math.floor(height * entry.w / entry.h), height)
		art.LayoutOrder = 1
		art.ZIndex = 4
		art.Parent = row
	else
		local label = Type.label({
			parent = row,
			text = o.text,
			role = role,
			size = textSize,
			color = inkColor,
			box = UDim2.fromScale(0, 1),
			order = 1,
		})
		label.AutomaticSize = Enum.AutomaticSize.X
		label.ZIndex = 4
	end
	Motion.stamp(shape.holder, o.tilt or -6)
	return shape.holder
end

export type ToastKind = "success" | "warning" | "error"

-- A toast tag from its edge (LOW 2.5 s, MEDIUM 4 s, HIGH until resolved).
function Pieces.toast(
	parent: Instance,
	kind: ToastKind,
	title: string,
	detail: string?,
	seconds: number?
): Frame
	local shape = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = parent,
		size = UDim2.fromOffset(420, if detail then 64 else 48),
		position = UDim2.new(0.5, 0, 0, 96),
		anchor = Vector2.new(0.5, 0),
		name = "Toast",
		plate = "s",
		padding = 10,
	})
	if kind == "error" then
		shape.setEdge(Theme.state.dangerInk, 3)
	end
	list(shape.content, 2, false)
	Type.label({
		parent = shape.content,
		text = title,
		role = Theme.type.caption,
		size = 17,
		color = Theme.text.onPaper,
		order = 1,
	})
	if detail then
		Type.label({
			parent = shape.content,
			text = detail,
			role = Theme.type.compact,
			size = 15,
			color = Theme.text.onPaperSecondary,
			order = 2,
		})
	end
	Motion.enter(shape.holder, Vector2.new(0, -24), Theme.motion.toastIn)
	local sound = TOAST_SOUND[kind]
	if sound then
		AudioPlayer.play(sound)
	end
	if kind == "error" then
		task.delay(Theme.motion.toastIn, function()
			Motion.shake(shape.holder, shape.holder.Position) -- ±4 twice; none with Reduced Motion
		end)
	end
	if kind ~= "error" or seconds then
		task.delay(seconds or (if kind == "success" then 2.5 else 4), function()
			if shape.holder.Parent then
				shape.holder:Destroy()
			end
		end)
	end
	return shape.holder
end

-- A live 3D portrait of a monster's default skin in a ViewportFrame (preferred over renders; no
-- beauty-render upload needed). Falls back to the monster's initial when no template is loaded.
function Pieces.portrait(
	parent: Instance,
	monsterId: string,
	size: UDim2,
	yaw: number?
): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.Size = size
	viewport.Ambient = Color3.fromRGB(150, 150, 170)
	viewport.LightColor = Theme.palette.candleBright
	-- Candle light from above the camera's shoulder (the camera sits on the monster's front, -Z).
	viewport.LightDirection = Vector3.new(-0.5, -1, 0.7)
	viewport.Parent = parent
	local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
	local name = PresentationRegistry.templateFor(monsterId, nil)
	local template = templates and name and templates:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		Type.label({
			parent = viewport,
			text = string.upper(string.sub(monsterId, 1, 1)),
			role = Theme.type.display,
			size = 48,
			color = Theme.text.onNightMuted,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
		})
		return viewport
	end
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local model = template:Clone()
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		elseif descendant:IsA("Script") or descendant:IsA("LocalScript") then
			descendant:Destroy()
		end
	end
	-- Templates face -Z, toward the camera; a small yaw gives the three-quarter view.
	model:PivotTo(CFrame.Angles(0, math.rad(yaw or 20), 0))
	model.Parent = world
	local boxCFrame, boxSize = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local height = boxSize.Y
	local distance = (height * 0.62) / math.tan(math.rad(camera.FieldOfView / 2))
	local focus = boxCFrame.Position
	camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, height * 0.06, -distance), focus)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

export type DoorwayOptions = {
	parent: Instance,
	monsterId: string,
	name: string,
	size: UDim2,
	position: UDim2?,
	order: number?,
	tilt: number?,
}

-- A monster doorway card (raised paper, arch window with the live portrait, name in serif).
-- Returns the shape; the caller adds the hit area and PICKED stamp.
function Pieces.doorway(o: DoorwayOptions): Shapes.Shape
	local shape = Shapes.new({
		kind = "doorway",
		material = "paperRaised",
		parent = o.parent,
		size = o.size,
		position = o.position,
		name = o.monsterId,
		plate = "m",
		order = o.order,
		tilt = o.tilt,
	})
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.BackgroundTransparency = 1
	window.BorderSizePixel = 0
	window.Size = UDim2.new(1, -16, 0.74, -8)
	window.Position = UDim2.fromOffset(8, 8)
	window.ZIndex = 4
	window.Parent = shape.content
	-- TEMP arch window: a round-topped cap over a square body (the exported doorway art replaces it).
	local archTop = Instance.new("Frame")
	archTop.Name = "ArchTop"
	archTop.BorderSizePixel = 0
	archTop.BackgroundColor3 = Theme.surface.nightRaised
	archTop.Size = UDim2.fromScale(1, 0.6)
	archTop.ZIndex = 4
	local archRound = Instance.new("UICorner")
	archRound.CornerRadius = UDim.new(0.5, 0)
	archRound.Parent = archTop
	archTop:SetAttribute("TempArt", "doorwayWindow")
	archTop.Parent = window
	local archBody = Instance.new("Frame")
	archBody.Name = "ArchBody"
	archBody.BorderSizePixel = 0
	archBody.BackgroundColor3 = Theme.surface.nightRaised
	archBody.Position = UDim2.fromScale(0, 0.32)
	archBody.Size = UDim2.fromScale(1, 0.68)
	archBody.ZIndex = 4
	local bodyRound = Instance.new("UICorner")
	bodyRound.CornerRadius = UDim.new(0, 8)
	bodyRound.Parent = archBody
	archBody.Parent = window
	local portrait = Pieces.portrait(window, o.monsterId, UDim2.fromScale(1, 1))
	portrait.ZIndex = 5
	Type.label({
		parent = shape.content,
		text = o.name,
		role = Theme.type.title,
		size = 18,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -8, 0.26, -6),
		position = UDim2.new(0, 4, 0.74, 2),
		scaled = true,
		zIndex = 4,
	})
	return shape
end

-- A locked doorway (the launch roster, Meta/MonsterRoster): a night veil over the card with the
-- lock and the line saying when it unlocks ("Unlocks at Level 2"). The card underneath stays
-- previewable; only selecting it is refused. `width` is the card's width in pixels.
function Pieces.lockVeil(holder: GuiObject, line: string, width: number): Frame
	local veil = Instance.new("Frame")
	veil.Name = "LockVeil"
	veil.BackgroundColor3 = Theme.surface.scrim
	veil.BackgroundTransparency = 0.38
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 7
	veil:SetAttribute("TempArt", "lockVeil")
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 8)
	round.Parent = veil
	veil.Parent = holder
	local lockSize = math.clamp(math.floor(width * 0.24), 18, 40)
	local lock = Icons.new("lock", lockSize, veil, Theme.text.onNight)
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.38)
	lock.ZIndex = 8
	local label = Type.label({
		parent = veil,
		text = line,
		role = Theme.type.caption,
		size = math.clamp(math.floor(width * 0.1), 11, 16),
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -8, 0.3, 0),
		position = UDim2.new(0, 4, 0.54, 0),
		wrap = true,
		shadow = true,
		name = "UnlockLine",
	})
	label.ZIndex = 8
	return veil
end

-- The one attack card (paper): icon tile with its signal stripe, name, one line, carrier tag.
function Pieces.attackCard(
	parent: Instance,
	size: UDim2,
	position: UDim2?
): (Shapes.Shape, (string, string, string?) -> ())
	local shape = Shapes.new({
		kind = "panel",
		tilt = -1.2, -- a physical card on the table, not a flat box
		material = "paperRaised",
		parent = parent,
		size = size,
		position = position,
		name = "AttackCard",
		plate = "s",
		padding = 12,
	})
	local tile = Instance.new("Frame")
	tile.Name = "AttackIcon"
	tile.BackgroundColor3 = Theme.palette.ink
	tile.BorderSizePixel = 0
	tile.Size = UDim2.new(0, 56, 1, 0)
	tile.Parent = shape.content
	local tileAspect = Instance.new("UIAspectRatioConstraint")
	tileAspect.AspectRatio = 1
	tileAspect.Parent = tile
	local stripe = Instance.new("Frame")
	stripe.Name = "Signal"
	stripe.BorderSizePixel = 0
	stripe.BackgroundColor3 = Theme.state.danger
	stripe.Size = UDim2.new(1, 0, 0, 5)
	stripe.Position = UDim2.fromScale(0, 1)
	stripe.AnchorPoint = Vector2.new(0, 1)
	stripe.Parent = tile
	tile:SetAttribute("TempArt", "attackIcon")
	local tileRound = Instance.new("UICorner")
	tileRound.CornerRadius = UDim.new(0, 10)
	tileRound.Parent = tile
	-- TEMP mark until each attack's exported icon exists (UI_ICON_DIRECTION).
	local mark = Icons.new("flame", 30, tile, Theme.state.focus)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.45)
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, -72, 1, 0)
	text.Position = UDim2.fromOffset(72, 0)
	text.Parent = shape.content
	list(text, 2, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local name = Type.label({
		parent = text,
		text = "",
		role = Theme.type.screen,
		size = 24,
		color = Theme.text.onPaper,
		order = 1,
	})
	local line = Type.label({
		parent = text,
		text = "",
		role = Theme.type.compact,
		color = Theme.text.onPaperSecondary,
		wrap = true,
		order = 2,
	})
	local tag = Type.label({
		parent = text,
		text = "",
		role = Theme.type.caption,
		size = 14,
		color = Theme.state.warningInk,
		order = 3,
	})
	return shape,
		function(attackName: string, description: string, carrierTag: string?)
			Type.set(name, Theme.type.screen, attackName)
			line.Text = description
			tag.Text = carrierTag or ""
			tag.Visible = carrierTag ~= nil
		end
end

-- The Lit Fuse pips: three discrete pips + the stage word (never a number). Returns a setter.
function Pieces.fusePips(
	parent: Instance,
	order: number?
): (Frame, (stage: number, word: string?) -> ())
	local holder = Instance.new("Frame")
	holder.Name = "LitFuse"
	holder.BackgroundTransparency = 1
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Size = UDim2.fromOffset(0, 20)
	holder.LayoutOrder = order or 0
	list(holder, 4, true)
	local pips = {}
	for index = 1, 3 do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. index
		pip.BorderSizePixel = 0
		pip.Size = UDim2.fromOffset(16, 8)
		pip.LayoutOrder = index
		pip.Rotation = -8
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.palette.bone
		edge.Thickness = 1.5
		edge.Parent = pip
		pip.Parent = holder
		pips[index] = pip
	end
	local word = Type.label({
		parent = holder,
		text = "",
		role = Theme.type.hudLabel,
		color = Theme.text.onNight,
		box = UDim2.fromOffset(0, 20),
		order = 4,
		shadow = true,
	})
	word.AutomaticSize = Enum.AutomaticSize.X
	holder.Parent = parent
	return holder,
		function(stage: number, text: string?)
			for index, pip in pips do
				local lit = index <= stage
				pip.BackgroundColor3 = if lit
					then (if stage >= 3 then Theme.state.danger else Theme.accent.objective)
					else Theme.surface.scrim
				pip.BackgroundTransparency = if lit then 0 else 0.4
			end
			word.Text = text or ""
			word.TextColor3 = if stage >= 3 then Theme.state.danger else Theme.text.onNight
		end
end

return table.freeze(Pieces)
