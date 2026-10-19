--!strict
-- The Capture team marks, built from UI frames only (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §5,
-- §9): team symbol + pattern + colour on a BADGE, ally-round / enemy-diamond tags, the Hearth's
-- stand-light ring, the wax Candle and the Jostle crack. Used by the Capture HUD, the pumpkin and
-- body markers (CaptureMarkers) and the results. Code-built marks are UI, decals and billboards
-- only: no 3D prop is made here.
--
-- Never hue alone. A team is its SYMBOL (Moon: crescent, Bone: crossbones), its PATTERN (dotted vs
-- dashed rim) and its colour; friend vs foe is the badge SHAPE (round vs diamond). The colours are
-- Midnight Paper & Ink palette tokens (UX/CaptureTeamView names them); the reserved objective,
-- danger and candle colours are never a team fill. Everything is built once from events: nothing
-- here runs per frame (the Candle's flame flicker is stepped by its owner at <= 3 Hz).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local CaptureTeamView = require(UX:WaitForChild("CaptureTeamView"))
local Theme = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("Theme"))

local TeamMark = {}

local function palette(key: string): Color3
	return (Theme.palette :: any)[key] :: Color3
end

-- The kit colours of a team: fill, edge and ink (text and strokes on the fill).
function TeamMark.colors(team: number): (Color3, Color3, Color3)
	local kit = CaptureTeamView.kit(team)
	if not kit then
		return Theme.surface.nightRaised, Theme.line.moon, Theme.text.onNight
	end
	return palette(kit.fill), palette(kit.edge), palette(kit.ink)
end

local function frame(parent: Instance, name: string, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Parent = parent
	return f
end

local function round(f: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(1, 0)
	corner.Parent = f
end

local function stroke(f: GuiObject, color: Color3, thickness: number)
	local edge = Instance.new("UIStroke")
	edge.Color = color
	edge.Thickness = thickness
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = f
end

-- The symbol, centred in a `size` square: Moon is a crescent (a disc with a bite of the badge's own
-- colour), Bone is two crossed bones.
function TeamMark.symbol(parent: Instance, team: number, size: number): Frame
	local fill, _, ink = TeamMark.colors(team)
	local kit = CaptureTeamView.kit(team)
	local holder = Instance.new("Frame")
	holder.Name = "Symbol"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent
	if kit and kit.symbol == "crescent" then
		local moon = frame(holder, "Moon", ink)
		moon.Position = UDim2.fromScale(0.44, 0.5)
		moon.Size = UDim2.fromScale(0.66, 0.66)
		round(moon)
		local bite = frame(holder, "Bite", fill)
		bite.Position = UDim2.fromScale(0.6, 0.42)
		bite.Size = UDim2.fromScale(0.56, 0.56)
		round(bite)
	else
		for index, angle in { 40, -40 } do
			local bone = frame(holder, "Bone" .. index, ink)
			bone.Position = UDim2.fromScale(0.5, 0.5)
			bone.Size = UDim2.fromScale(0.82, 0.15)
			bone.Rotation = angle
			round(bone)
			-- The knobbed ends: two small discs per bone.
			for end_, sign in { -1, 1 } do
				local knob = frame(bone, "Knob" .. end_, ink)
				knob.Position = UDim2.fromScale(0.5 + sign * 0.46, 0.5)
				knob.Size = UDim2.fromScale(0.2, 1.5)
				round(knob)
			end
		end
	end
	return holder
end

-- A ring of `count` pattern elements on a circle of `radius` (fraction of the frame, centred):
-- Moon dots, Bone radial dashes.
local function rimPattern(
	parent: Instance,
	team: number,
	color: Color3,
	radius: number,
	count: number
)
	local kit = CaptureTeamView.kit(team)
	local dots = kit == nil or kit.pattern == "dots"
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		local mark = frame(parent, "Pattern" .. index, color)
		mark.Position =
			UDim2.fromScale(0.5 + math.sin(angle) * radius, 0.5 - math.cos(angle) * radius)
		if dots then
			mark.Size = UDim2.fromScale(0.09, 0.09)
			round(mark)
		else
			mark.Size = UDim2.fromScale(0.07, 0.15)
			mark.Rotation = math.deg(angle)
		end
	end
end

export type BadgeOptions = {
	parent: Instance,
	team: number,
	relation: CaptureTeamView.Relation, -- ally: round, enemy: diamond, neutral: round
	size: number, -- the badge's square, pixels
	pattern: boolean?, -- the rim pattern (default: on from 30 px up)
	name: string?,
}

-- The team badge: shape (round / diamond) in the team fill with the kit edge, the pattern rim and
-- the symbol. A square Frame of `size`; the caller positions it.
function TeamMark.badge(o: BadgeOptions): Frame
	local fill, edge, ink = TeamMark.colors(o.team)
	local holder = Instance.new("Frame")
	holder.Name = o.name or "TeamBadge"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(o.size, o.size)
	holder:SetAttribute("Team", o.team)
	local diamond = o.relation == "enemy"
	local body = frame(holder, "Body", fill)
	body.Position = UDim2.fromScale(0.5, 0.5)
	if diamond then
		body.Size = UDim2.fromScale(0.72, 0.72)
		body.Rotation = 45
		round(body, UDim.new(0, math.max(2, math.floor(o.size * 0.06))))
	else
		body.Size = UDim2.fromScale(1, 1)
		round(body)
	end
	stroke(body, edge, math.max(1.5, o.size * 0.06))
	local withPattern = if o.pattern == nil then o.size >= 30 else o.pattern
	if withPattern then
		rimPattern(holder, o.team, ink, if diamond then 0.34 else 0.4, 8)
	end
	TeamMark.symbol(holder, o.team, o.size * (if withPattern then 0.5 else 0.62))
	return holder
end

-- The Hearth's stand-light ring, for a SurfaceGui on the ground: a thick ring in the team colours,
-- the pattern rim, the symbol large and faint in the middle, and a lock that shows while the home
-- rule blocks a capture. `size` is the square in pixels. Returns the root and the lock's setter.
function TeamMark.ring(parent: Instance, team: number, size: number): (Frame, (boolean) -> ())
	local fill, edge, ink = TeamMark.colors(team)
	local root = Instance.new("Frame")
	root.Name = "HearthRing"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = parent
	local disc = frame(root, "Floor", fill)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.96, 0.96)
	disc.BackgroundTransparency = 0.82
	round(disc)
	local rim = frame(root, "Rim", fill)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.fromScale(0.96, 0.96)
	rim.BackgroundTransparency = 1
	round(rim)
	stroke(rim, edge, size * 0.035)
	local inner = frame(root, "Inner", fill)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.88, 0.88)
	inner.BackgroundTransparency = 1
	round(inner)
	stroke(inner, fill, size * 0.02)
	rimPattern(root, team, ink, 0.42, 16)
	local symbol = TeamMark.symbol(root, team, size * 0.34)
	for _, d in symbol:GetDescendants() do
		if d:IsA("Frame") then
			d.BackgroundTransparency = 0.25
		end
	end
	-- The lock: shown on a Hearth while its team's pumpkin is away (the home rule).
	local lock = Instance.new("Frame")
	lock.Name = "Lock"
	lock.BackgroundTransparency = 1
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.78)
	lock.Size = UDim2.fromOffset(size * 0.16, size * 0.18)
	lock.Visible = false
	lock.Parent = root
	local shackle = frame(lock, "Shackle", ink)
	shackle.Position = UDim2.fromScale(0.5, 0.25)
	shackle.Size = UDim2.fromScale(0.6, 0.55)
	round(shackle, UDim.new(0.5, 0))
	shackle.BackgroundTransparency = 1
	stroke(shackle, ink, size * 0.012)
	local boxPlate = frame(lock, "Box", ink)
	boxPlate.Position = UDim2.fromScale(0.5, 0.68)
	boxPlate.Size = UDim2.fromScale(0.9, 0.55)
	round(boxPlate, UDim.new(0.18, 0))
	stroke(boxPlate, edge, size * 0.01)
	return root, function(on: boolean)
		if lock.Visible ~= on then
			lock.Visible = on
		end
	end
end

-- The wax Candle (never sparks, never the Lit Fuse): a cream stub that burns down with a small
-- warm flame on a black wick and a drip, and, only in its last seconds, a number. `height` is the
-- full candle's height in pixels (the stub shrinks inside it).
export type Candle = {
	holder: Frame,
	setWax: (fraction: number) -> (), -- 1 → 0
	setGutter: (guttering: boolean, dim: boolean) -> (), -- the last seconds: a lower, flickering flame
	setNumber: (number?) -> (),
	destroy: () -> (),
}

function TeamMark.candle(parent: Instance, height: number): Candle
	local wax = palette("paperRaised")
	local width = math.max(8, math.floor(height * 0.34))
	local holder = Instance.new("Frame")
	holder.Name = "Candle"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(math.floor(width * 2.2), height)
	holder.Parent = parent
	local stub = Instance.new("Frame")
	stub.Name = "Wax"
	stub.BorderSizePixel = 0
	stub.BackgroundColor3 = wax
	stub.AnchorPoint = Vector2.new(0.5, 1)
	stub.Position = UDim2.fromScale(0.5, 1)
	stub.Size = UDim2.new(0, width, 1, -math.floor(height * 0.22))
	stub.Parent = holder
	round(stub, UDim.new(0, math.max(2, math.floor(width * 0.25))))
	stroke(stub, palette("paperLine"), 1)
	local drip = frame(stub, "Drip", wax)
	drip.AnchorPoint = Vector2.new(0.5, 0)
	drip.Position = UDim2.fromScale(0.78, 0.04)
	drip.Size = UDim2.fromScale(0.28, 0.42)
	round(drip)
	local wick = frame(holder, "Wick", palette("ink"))
	wick.AnchorPoint = Vector2.new(0.5, 1)
	wick.Size = UDim2.fromOffset(2, math.max(3, math.floor(height * 0.1)))
	local flame = frame(holder, "Flame", palette("candleBright"))
	flame.AnchorPoint = Vector2.new(0.5, 1)
	flame.Size = UDim2.fromOffset(
		math.max(5, math.floor(width * 0.62)),
		math.max(7, math.floor(height * 0.26))
	)
	round(flame)
	local core = frame(flame, "Core", palette("candle"))
	core.AnchorPoint = Vector2.new(0.5, 1)
	core.Position = UDim2.fromScale(0.5, 0.95)
	core.Size = UDim2.fromScale(0.5, 0.6)
	round(core)
	local numberLabel = Instance.new("TextLabel")
	numberLabel.Name = "Seconds"
	numberLabel.BackgroundTransparency = 1
	numberLabel.AnchorPoint = Vector2.new(0, 0.5)
	numberLabel.Position = UDim2.new(1, 2, 0.5, 0)
	numberLabel.Size = UDim2.fromOffset(28, 20)
	numberLabel.Text = ""
	numberLabel.TextXAlignment = Enum.TextXAlignment.Left
	numberLabel.FontFace = Theme.font.uiBold
	numberLabel.TextSize = math.max(12, math.floor(height * 0.5))
	numberLabel.TextColor3 = Theme.text.onNight
	numberLabel.Visible = false
	numberLabel.Parent = holder

	local usable = height - math.floor(height * 0.22)
	local lastWax = -1
	local function setWax(fraction: number)
		local f = math.clamp(fraction, 0, 1)
		-- Quantised to the pixel: the layout only changes when the stub really moves.
		local px = math.floor(usable * f + 0.5)
		if px == lastWax then
			return
		end
		lastWax = px
		stub.Size = UDim2.fromOffset(width, math.max(2, px))
		local top = height - math.max(2, px)
		wick.Position = UDim2.new(0.5, 0, 0, top + 1)
		flame.Position = UDim2.new(0.5, 0, 0, top - wick.Size.Y.Offset + 2)
	end
	setWax(1)
	return {
		holder = holder,
		setWax = setWax,
		setGutter = function(guttering: boolean, dim: boolean)
			flame.BackgroundTransparency = if guttering and dim then 0.35 else 0
			flame.Size = if guttering
				then UDim2.fromOffset(
					math.max(4, math.floor(width * 0.5)),
					math.max(5, math.floor(height * (if dim then 0.16 else 0.22)))
				)
				else UDim2.fromOffset(
					math.max(5, math.floor(width * 0.62)),
					math.max(7, math.floor(height * 0.26))
				)
		end,
		setNumber = function(value: number?)
			if value == nil then
				if numberLabel.Visible then
					numberLabel.Visible = false
				end
			else
				local text = tostring(value)
				if numberLabel.Text ~= text then
					numberLabel.Text = text
				end
				if not numberLabel.Visible then
					numberLabel.Visible = true
				end
			end
		end,
		destroy = function()
			holder:Destroy()
		end,
	}
end

-- The Jostle crack: a small dark zig-zag of three ink strokes, centred in a `size` square. Shown on
-- the carried pumpkin after one Jostle and healed when it expires; subtle by design.
function TeamMark.crack(parent: Instance, size: number): Frame
	local ink = palette("ink")
	local holder = Instance.new("Frame")
	holder.Name = "Crack"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent
	local strokes = {
		{ x = 0.42, y = 0.3, len = 0.32, angle = 62 },
		{ x = 0.52, y = 0.5, len = 0.3, angle = -58 },
		{ x = 0.46, y = 0.7, len = 0.3, angle = 70 },
	}
	for index, s in strokes do
		local bar = frame(holder, "Seg" .. index, ink)
		bar.Position = UDim2.fromScale(s.x, s.y)
		bar.Size = UDim2.fromScale(s.len, 0.07)
		bar.Rotation = s.angle
		round(bar)
	end
	return holder
end

return TeamMark
