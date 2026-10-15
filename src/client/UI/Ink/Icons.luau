--!strict
-- Icons (docs/ui/UI_ICON_DIRECTION_V1.md). The approved icons are exported SVG/PNG sprites: the
-- Curl, carved eyes, Coin (copper rim, patina face), XP lantern, pumpkin, lock, tab glyphs.
-- None is uploaded yet (no image upload without approval), so each name falls back to a TEMP
-- shape built from a few frames and carries `TempArt = "icon:<name>"`. To ship the real art, put
-- the uploaded image ids in Ink/Art; callers do not change.

local Theme = require(script.Parent.Parent.Theme)
local Art = require(script.Parent.Art)

local Icons = {}

export type Name =
	"coin"
	| "xp"
	| "pumpkin"
	| "curl"
	| "lock"
	| "check"
	| "gear"
	| "back"
	| "locker"
	| "rewards"
	| "profile"
	| "ranked"
	| "eyes"
	| "flame"
	| "close"
	| "grab"
	| "dash"
	| "candle"
	| "bell"

-- The authored hand-inked icon for each name (Ink/Art, assets/ui/icon_*.png): white brush strokes
-- tinted by `color`. Shown once uploaded; the coin, XP lantern, pumpkin, curl and carved eyes are
-- coloured prints still to come and keep their TEMP shapes.
local ART: { [Name]: Art.Name } = {
	locker = "icon_locker",
	rewards = "icon_rewards",
	profile = "icon_profile",
	ranked = "icon_ranked",
	gear = "icon_settings",
	grab = "icon_grab",
	dash = "icon_dash",
	flame = "icon_flame",
	candle = "icon_candle",
	bell = "icon_bell",
	lock = "icon_lock",
	check = "icon_check",
	close = "icon_close",
	back = "icon_back",
}

-- The coloured prints rendered from Blender models (tools/blender/ui/build_reward_art.py): the
-- SPOOKSIDE Coin and the Account XP tally tag. Their colours are baked, so `color` never tints them.
local PRINTS: { [Name]: Art.Name } = {
	coin = "reward_coin_icon",
	xp = "reward_xp_icon",
}

local function printFor(name: Name): string?
	local art = PRINTS[name]
	return if art then Art.image(art) else nil
end

local function artFor(name: Name): string?
	local art = ART[name]
	return if art then Art.image(art) else printFor(name)
end

local P = Theme.palette

local function part(
	parent: Instance,
	color: Color3,
	size: UDim2,
	position: UDim2,
	round: boolean?,
	rotation: number?
): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Size = size
	f.Position = position
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Rotation = rotation or 0
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function ring(
	parent: Instance,
	color: Color3,
	size: number,
	thickness: number,
	position: UDim2?
): Frame
	local f = part(
		parent,
		color,
		UDim2.fromScale(size, size),
		position or UDim2.fromScale(0.5, 0.5),
		true
	)
	f.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = f
	return f
end

local BUILDERS: { [Name]: (Frame, Color3?) -> () } = {
	coin = function(icon)
		part(icon, P.coinCopper, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), true)
		part(icon, P.coinPatina, UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), true)
		part(icon, P.coinDark, UDim2.fromScale(0.26, 0.4), UDim2.fromScale(0.56, 0.5), true)
	end,
	xp = function(icon)
		part(icon, P.blueInk, UDim2.fromScale(0.62, 0.78), UDim2.fromScale(0.5, 0.56))
		part(icon, P.blue, UDim2.fromScale(0.36, 0.5), UDim2.fromScale(0.5, 0.58), true)
		part(icon, P.ink, UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.5, 0.12))
	end,
	pumpkin = function(icon)
		part(icon, P.pumpkin, UDim2.fromScale(0.92, 0.78), UDim2.fromScale(0.5, 0.58), true)
		part(icon, P.amberInk, UDim2.fromScale(0.12, 0.3), UDim2.fromScale(0.52, 0.16))
	end,
	curl = function(icon, color)
		local c = color or P.ink
		ring(icon, c, 0.92, 3)
		ring(icon, c, 0.52, 3, UDim2.fromScale(0.54, 0.5))
		part(icon, c, UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.56, 0.5), true)
	end,
	lock = function(icon, color)
		local c = color or P.ink
		ring(icon, c, 0.5, 3, UDim2.fromScale(0.5, 0.36))
		part(icon, c, UDim2.fromScale(0.74, 0.5), UDim2.fromScale(0.5, 0.68))
	end,
	check = function(icon, color)
		local c = color or P.mossInk
		part(icon, c, UDim2.fromScale(0.18, 0.42), UDim2.fromScale(0.34, 0.6), false, -45)
		part(icon, c, UDim2.fromScale(0.18, 0.78), UDim2.fromScale(0.62, 0.48), false, 40)
	end,
	gear = function(icon, color)
		local c = color or P.bone
		ring(icon, c, 0.7, 3)
		for index = 0, 3 do
			part(icon, c, UDim2.fromScale(0.16, 0.98), UDim2.fromScale(0.5, 0.5), false, index * 45)
		end
		part(
			icon,
			Theme.surface.night,
			UDim2.fromScale(0.52, 0.52),
			UDim2.fromScale(0.5, 0.5),
			true
		)
		ring(icon, c, 0.3, 3)
	end,
	back = function(icon, color)
		local c = color or P.bone
		part(icon, c, UDim2.fromScale(0.14, 0.5), UDim2.fromScale(0.44, 0.34), false, 45)
		part(icon, c, UDim2.fromScale(0.14, 0.5), UDim2.fromScale(0.44, 0.66), false, -45)
	end,
	close = function(icon, color)
		local c = color or P.bone
		part(icon, c, UDim2.fromScale(0.14, 0.86), UDim2.fromScale(0.5, 0.5), false, 45)
		part(icon, c, UDim2.fromScale(0.14, 0.86), UDim2.fromScale(0.5, 0.5), false, -45)
	end,
	locker = function(icon, color)
		local c = color or P.ink
		ring(icon, c, 0.8, 2.5)
		part(icon, c, UDim2.fromScale(0.08, 0.8), UDim2.fromScale(0.5, 0.5))
	end,
	rewards = function(icon, color)
		local c = color or P.ink
		ring(icon, c, 0.56, 2.5, UDim2.fromScale(0.5, 0.36))
		part(icon, c, UDim2.fromScale(0.14, 0.42), UDim2.fromScale(0.38, 0.78), false, 15)
		part(icon, c, UDim2.fromScale(0.14, 0.42), UDim2.fromScale(0.62, 0.78), false, -15)
	end,
	profile = function(icon, color)
		local c = color or P.ink
		ring(icon, c, 0.42, 2.5, UDim2.fromScale(0.5, 0.3))
		part(icon, c, UDim2.fromScale(0.8, 0.12), UDim2.fromScale(0.5, 0.84), true)
	end,
	ranked = function(icon, color)
		local c = color or P.ink
		part(icon, c, UDim2.fromScale(0.82, 0.82), UDim2.fromScale(0.5, 0.5), true)
		part(icon, P.paper, UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.66, 0.4), true)
	end,
	eyes = function(icon)
		part(icon, P.candleBright, UDim2.fromScale(0.3, 0.2), UDim2.fromScale(0.28, 0.5), false, 12)
		part(
			icon,
			P.candleBright,
			UDim2.fromScale(0.3, 0.2),
			UDim2.fromScale(0.72, 0.5),
			false,
			-12
		)
	end,
	flame = function(icon, color)
		local c = color or P.ink
		part(icon, c, UDim2.fromScale(0.56, 0.56), UDim2.fromScale(0.5, 0.64), true)
		part(icon, c, UDim2.fromScale(0.3, 0.4), UDim2.fromScale(0.5, 0.32), false, 45)
	end,
	grab = function(icon, color)
		local c = color or P.ink
		part(icon, c, UDim2.fromScale(0.7, 0.36), UDim2.fromScale(0.5, 0.74), true)
		for index, x in { 0.24, 0.42, 0.6, 0.78 } do
			part(
				icon,
				c,
				UDim2.fromScale(0.12, 0.44),
				UDim2.fromScale(x, 0.36),
				false,
				(index - 2.5) * 8
			)
		end
	end,
	dash = function(icon, color)
		local c = color or P.ink
		part(icon, c, UDim2.fromScale(0.14, 0.48), UDim2.fromScale(0.64, 0.34), false, -45)
		part(icon, c, UDim2.fromScale(0.14, 0.48), UDim2.fromScale(0.64, 0.66), false, 45)
		for _, y in { 0.34, 0.5, 0.66 } do
			part(icon, c, UDim2.fromScale(0.36, 0.08), UDim2.fromScale(0.26, y))
		end
	end,
	candle = function(icon, color)
		local c = color or P.ink
		part(icon, c, UDim2.fromScale(0.36, 0.46), UDim2.fromScale(0.5, 0.7))
		part(icon, c, UDim2.fromScale(0.16, 0.24), UDim2.fromScale(0.5, 0.26), false, 45)
	end,
	bell = function(icon, color)
		local c = color or P.ink
		part(icon, c, UDim2.fromScale(0.56, 0.56), UDim2.fromScale(0.5, 0.46), true)
		part(icon, c, UDim2.fromScale(0.8, 0.1), UDim2.fromScale(0.5, 0.72))
		part(icon, c, UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.5, 0.86), true)
	end,
}

-- An icon `size` canvas pixels square. `color` tints monochrome icons (ink on paper, bone on
-- night); the coin, XP lantern, pumpkin and carved eyes keep their own colours.
function Icons.new(name: Name, size: number, parent: Instance?, color: Color3?): GuiObject
	local image = artFor(name)
	if image then
		local label = Instance.new("ImageLabel")
		label.Name = "Icon"
		label.BackgroundTransparency = 1
		label.Image = image
		label.Size = UDim2.fromOffset(size, size)
		if color and not printFor(name) then
			label.ImageColor3 = color
		end
		if parent then
			label.Parent = parent
		end
		return label
	end
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(size, size)
	icon:SetAttribute("TempArt", "icon:" .. name)
	BUILDERS[name](icon, color)
	if parent then
		icon.Parent = parent
	end
	return icon
end

function Icons.tempNames(): { string }
	local names: { string } = {}
	for name: Name in BUILDERS do
		if not artFor(name) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

return table.freeze(Icons)
