--!strict
-- The map-intro title language (TitleCardController in PRESENTATION_ARCHITECTURE.md §2), replacing
-- the TEMP title cards. Decisions live in Shared/UX/MapTitleView; this module only draws them.
--
--   sign       the map's crooked painted paper sign (Lettering `map_<id>`, baked colours) hung
--              over the top of the view: it drops in on its nails, swings once and settles, then
--              lifts away. Until the sign is uploaded (or for a map without one) the same banner
--              in the display font, TEMP frames marked TempArt.
--   mode       one short ink line under the sign (candle caps), e.g. KEEP THE PUMPKIN
--   objective  a second line (bone), e.g. HOLD THE PUMPKIN TO SCORE
--   count      3 · 2 · 1 · GO! as inked numerals in the same upper band (no card)
--   banner     a one-off paper strip (the Yard's graduation line)
--   fade       the full-screen ink fade a sequence uses
--
-- The world stays visible: everything sits in the upper band, nothing is a centre slab and nothing
-- takes input (no GuiButtons, no Active frames), so controls never wait on it. Phone-safe: drawn
-- inside the Core UI safe insets and sized from the safe area (MapTitleView.layout). Reduced
-- Motion: things fade in and out, nothing drops or swings. Self-contained (Presentation is also
-- mounted by the character harness without UI/Ink): settings through PresentationSettings, faces
-- through Shared/UX/Typography.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local MapTitleView = require(UX:WaitForChild("MapTitleView"))
local Typography = require(UX:WaitForChild("Typography"))
local PresentationSettings = require(script.Parent.Parent:WaitForChild("PresentationSettings"))

local MapTitle = {}

local function font(face: Typography.Face, weight: string?): Font
	return Font.new(face.family, (Enum.FontWeight :: any)[weight or face.weight])
end
local DISPLAY = font(Typography.DISPLAY)
local LINE = font(Typography.COMPANION, Typography.COMPANION_WEIGHTS.uiHeavy)

-- Midnight Paper & Ink primitives (UI/Theme mirrors these; Presentation cannot require UI).
local INK = Color3.fromHex("#1B1626")
local DEEP_MOON = Color3.fromHex("#0E1018")
local PAPER = Color3.fromHex("#EFE3CA")
local PAPER_SHADE = Color3.fromHex("#D9C9A8")
local PLUM = Color3.fromHex("#3B2552")
local CANDLE = Color3.fromHex("#F6C55E")
local BONE = Color3.fromHex("#F3E9D6")

type Slot = { group: CanvasGroup, token: number }

local fadeGui: ScreenGui? = nil
local fadeFrame: Frame? = nil
local titleGui: ScreenGui? = nil
local root: Frame? = nil
local slots: { [string]: Slot } = {}
local placers: { [string]: () -> () } = {}

local function reduced(): boolean
	return PresentationSettings.get().ReducedMotion == true
end

local function tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

local function ensure(): (Frame, Frame)
	local frame = root
	local fade = fadeFrame
	if frame and fade and frame.Parent and fade.Parent then
		return frame, fade
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- The fade covers the whole screen, under the title layer.
	local fadeScreen = Instance.new("ScreenGui")
	fadeScreen.Name = "MapPresentationFade"
	fadeScreen.ResetOnSpawn = false
	fadeScreen.IgnoreGuiInset = true
	fadeScreen.ScreenInsets = Enum.ScreenInsets.None
	fadeScreen.DisplayOrder = 50
	local newFade = Instance.new("Frame")
	newFade.Name = "Fade"
	newFade.Size = UDim2.fromScale(1, 1)
	newFade.BackgroundColor3 = INK
	newFade.BackgroundTransparency = 1
	newFade.BorderSizePixel = 0
	newFade.Parent = fadeScreen
	fadeScreen.Parent = playerGui
	-- The title layer sits inside the Core UI safe area (notches, the top bar, rounded corners).
	local titleScreen = Instance.new("ScreenGui")
	titleScreen.Name = "MapTitle"
	titleScreen.ResetOnSpawn = false
	titleScreen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	titleScreen.DisplayOrder = 51
	local newRoot = Instance.new("Frame")
	newRoot.Name = "Band"
	newRoot.BackgroundTransparency = 1
	newRoot.Size = UDim2.fromScale(1, 1)
	newRoot.Parent = titleScreen
	titleScreen.Parent = playerGui
	-- Re-placed only when the safe area changes (rotation, resize), never per frame.
	newRoot:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, place in placers do
			place()
		end
	end)
	fadeGui, fadeFrame, titleGui, root = fadeScreen, newFade, titleScreen, newRoot
	return newRoot, newFade
end

local function layoutFor(aspect: number): MapTitleView.Layout
	local frame = root :: Frame
	local size = frame.AbsoluteSize
	return MapTitleView.layout(math.max(size.X, 1), math.max(size.Y, 1), aspect)
end

local function place(object: GuiObject, rect: MapTitleView.Rect)
	object.Position = UDim2.fromOffset(rect.x + rect.w / 2, rect.y + rect.h / 2)
	object.Size = UDim2.fromOffset(rect.w, rect.h)
end

-- Removes whatever holds `key` now (a newer sign replaces an older one at once).
local function drop(key: string)
	local slot = slots[key]
	slots[key] = nil
	placers[key] = nil
	if slot then
		slot.group:Destroy()
	end
end

-- A fresh, centred-anchored CanvasGroup for `key`, faded out, with its placement.
local function open(key: string, rect: () -> MapTitleView.Rect): (CanvasGroup, number)
	local frame = ensure()
	drop(key)
	local group = Instance.new("CanvasGroup")
	group.Name = key
	group.BackgroundTransparency = 1
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.GroupTransparency = 1
	group.Parent = frame
	local token = os.clock()
	slots[key] = { group = group, token = token }
	local function replace()
		place(group, rect())
	end
	placers[key] = replace
	replace()
	return group, token
end

-- In: hung signs drop on their nails and swing once; lines slide a touch; counts pop. Out after
-- `seconds`: a short lift and fade. Reduced Motion: fades only.
local function play(key: string, group: CanvasGroup, token: number, seconds: number, move: string)
	local rest = group.Position
	if reduced() then
		tween(group, 0.2, { GroupTransparency = 0 })
	elseif move == "hang" then
		group.Position = rest - UDim2.fromOffset(0, 40)
		group.Rotation = -5
		tween(group, 0.16, { GroupTransparency = 0 })
		tween(group, 0.38, { Position = rest, Rotation = 2.2 }, Enum.EasingStyle.Back)
		task.delay(0.38, function()
			if group.Parent then
				tween(group, 0.5, { Rotation = 0 }, Enum.EasingStyle.Sine)
			end
		end)
	elseif move == "pop" then
		local scale = Instance.new("UIScale")
		scale.Scale = 1.35
		scale.Parent = group
		tween(group, 0.1, { GroupTransparency = 0 })
		tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	else
		group.Position = rest + UDim2.fromOffset(0, 10)
		tween(group, 0.2, { GroupTransparency = 0, Position = rest })
	end
	task.delay(seconds, function()
		local slot = slots[key]
		if not slot or slot.token ~= token then
			return
		end
		if reduced() then
			tween(group, 0.2, { GroupTransparency = 1 })
		else
			tween(group, 0.22, {
				GroupTransparency = 1,
				Position = group.Position - UDim2.fromOffset(0, if move == "hang" then 24 else 8),
			})
		end
		task.delay(0.24, function()
			if slots[key] and slots[key].token == token then
				drop(key)
			end
		end)
	end)
end

-- The fallback banner: the drawn sign's shape in frames (paper face, ink edge, dropped ink plate,
-- two nails) with the title in the display face. TEMP until every map has its drawn sign.
local function fallbackBanner(parent: GuiObject, text: string, face: Color3)
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BackgroundColor3 = DEEP_MOON
	plate.BackgroundTransparency = 0.15
	plate.BorderSizePixel = 0
	plate.Position = UDim2.fromOffset(5, 8)
	plate.Size = UDim2.new(1, -10, 1, -10)
	plate:SetAttribute("TempArt", "mapSign")
	plate.Parent = parent
	local paper = Instance.new("Frame")
	paper.Name = "Paper"
	paper.BackgroundColor3 = PAPER
	paper.BorderSizePixel = 0
	paper.Position = UDim2.fromOffset(0, 0)
	paper.Size = UDim2.new(1, -10, 1, -10)
	paper:SetAttribute("TempArt", "mapSign")
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = paper
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = 3
	edge.Parent = paper
	local wash = Instance.new("UIGradient")
	wash.Rotation = 90
	wash.Color = ColorSequence.new(PAPER, PAPER_SHADE)
	wash.Parent = paper
	paper.Parent = parent
	for index, x in { 0.1, 0.9 } do
		local nail = Instance.new("Frame")
		nail.Name = "Nail" .. index
		nail.BackgroundColor3 = INK
		nail.BorderSizePixel = 0
		nail.AnchorPoint = Vector2.new(0.5, 0.5)
		nail.Position = UDim2.new(x, 0, 0, 12)
		nail.Size = UDim2.fromOffset(8, 8)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = nail
		nail.Parent = paper
	end
	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.52)
	label.Size = UDim2.fromScale(0.84, 0.62)
	label.FontFace = DISPLAY
	label.Text = text
	label.TextColor3 = face
	label.TextScaled = true
	label.Parent = paper
end

-- The map's sign, hung for `seconds` (MapTitleView.hold keeps it readable).
function MapTitle.sign(mapId: string?, title: string, seconds: number)
	local sign = MapTitleView.sign(mapId, title)
	local group, token = open("sign", function()
		return layoutFor(sign.aspect).sign
	end)
	if sign.image then
		local art = Instance.new("ImageLabel")
		art.Name = "Sign"
		art.BackgroundTransparency = 1
		art.Image = sign.image
		art.ScaleType = Enum.ScaleType.Fit
		art.Size = UDim2.fromScale(1, 1)
		art.Parent = group
	else
		fallbackBanner(group, sign.text, PLUM)
	end
	play("sign", group, token, MapTitleView.hold(seconds), "hang")
end

-- An inked line under the sign: the mode (candle) on the upper half, the objective (bone) below.
-- Both sit on one soft ink wash that fades out at its ends (never a box).
function MapTitle.line(text: string, seconds: number, kind: "mode" | "objective")
	local key = kind
	local group, token = open(key, function()
		local lines = layoutFor(MapTitleView.FALLBACK_ASPECT).lines
		local half = lines.h / 2
		return {
			x = lines.x,
			y = lines.y + (if kind == "objective" then half else 0),
			w = lines.w,
			h = half,
		}
	end)
	local wash = Instance.new("Frame")
	wash.Name = "InkWash"
	wash.BackgroundColor3 = DEEP_MOON
	wash.BackgroundTransparency = 0.35
	wash.BorderSizePixel = 0
	wash.Size = UDim2.fromScale(1, 1)
	local fadeEnds = Instance.new("UIGradient")
	fadeEnds.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	fadeEnds.Parent = wash
	wash.Parent = group
	local label = Instance.new("TextLabel")
	label.Name = "Line"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.86, 0.72)
	label.FontFace = LINE
	label.Text = string.upper(text)
	label.TextColor3 = if kind == "mode" then CANDLE else BONE
	label.TextScaled = true
	local size = Instance.new("UITextSizeConstraint")
	size.MinTextSize = 13 -- never under readable on a phone
	size.MaxTextSize = 30
	size.Parent = label
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 2
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = label
	label.Parent = group
	play(key, group, token, MapTitleView.hold(seconds), "slide")
end

-- A countdown numeral or GO! in the upper band: inked, popped, gone.
function MapTitle.count(text: string, seconds: number)
	local group, token = open("count", function()
		return layoutFor(MapTitleView.FALLBACK_ASPECT).count
	end)
	local label = Instance.new("TextLabel")
	label.Name = "Count"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = DISPLAY
	label.Text = text
	label.TextColor3 = if text == "GO!" then CANDLE else BONE
	label.TextScaled = true
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 4
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = label
	label.Parent = group
	-- A count lives exactly its beat (it is the clock), not the readable hold.
	play("count", group, token, math.max(0.1, seconds), "pop")
end

-- A one-off paper strip in the sign's place (the Yard's graduation line).
function MapTitle.banner(text: string, seconds: number)
	local group, token = open("sign", function()
		return layoutFor(MapTitleView.FALLBACK_ASPECT * 1.4).sign
	end)
	fallbackBanner(group, string.upper(text), PLUM)
	play("sign", group, token, math.max(seconds, MapTitleView.MIN_HOLD), "hang")
end

function MapTitle.fade(value: number, seconds: number)
	local _, fade = ensure()
	local target = 1 - math.clamp(value, 0, 1)
	if seconds <= 0 then
		fade.BackgroundTransparency = target
	else
		tween(fade, seconds, { BackgroundTransparency = target })
	end
end

-- Clears every title, line and count and lifts the fade (sequence end, cancel or failure).
function MapTitle.clear()
	for key in slots do
		drop(key)
	end
	if fadeFrame then
		fadeFrame.BackgroundTransparency = 1
	end
end

-- For the runtime validation record: the layers this module owns.
function MapTitle.layers(): { ScreenGui }
	local out = {}
	if fadeGui then
		table.insert(out, fadeGui)
	end
	if titleGui then
		table.insert(out, titleGui)
	end
	return out
end

return MapTitle
