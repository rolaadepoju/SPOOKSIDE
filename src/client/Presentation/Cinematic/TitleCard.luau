--!strict
-- TEMPORARY title, countdown and fade cards for timing review (TitleCardController in
-- PRESENTATION_ARCHITECTURE.md §2). Not production UI: final typography, layout and motion come
-- from Figma (art-bible §8, Midnight Paper & Ink). Kept deliberately plain; named TEMP_ so it is
-- never mistaken for the final screens. Text lands with a short Ink Snap-style scale settle on a
-- plum ink bar; no white flash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- The display face from the one shared definition (TEMP_FONT until SPOOKSIDE Display exists).
local Typography =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("Typography"))
local DISPLAY_FONT =
	Font.new(Typography.DISPLAY.family, (Enum.FontWeight :: any)[Typography.DISPLAY.weight])

local TitleCard = {}

local INK = Color3.fromRGB(28, 14, 34)
local CREAM = Color3.fromRGB(240, 222, 186)
local PLATE = Color3.fromRGB(10, 6, 14)

local gui: ScreenGui? = nil
local fadeFrame: Frame? = nil
local stack: Frame? = nil

local function ensure(): (ScreenGui, Frame, Frame)
	local existing = gui
	if existing and existing.Parent and fadeFrame and stack then
		return existing, fadeFrame :: Frame, stack :: Frame
	end
	local player = Players.LocalPlayer
	local screen = Instance.new("ScreenGui")
	screen.Name = "TEMP_MapPresentation"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 50
	local fade = Instance.new("Frame")
	fade.Name = "Fade"
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = INK
	fade.BackgroundTransparency = 1
	fade.BorderSizePixel = 0
	fade.Parent = screen
	local list = Instance.new("Frame")
	list.Name = "Cards"
	list.AnchorPoint = Vector2.new(0.5, 0.5)
	list.Position = UDim2.fromScale(0.5, 0.42)
	list.Size = UDim2.fromScale(0.8, 0.4)
	list.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = screen
	screen.Parent = player:WaitForChild("PlayerGui")
	gui, fadeFrame, stack = screen, fade, list
	return screen, fade, list
end

local order = 0

-- One rounded slab of the card: the ink face or the darker offset plate under it.
local function slab(bar: Frame, name: string, color: Color3, offset: Vector2, radius: number): Frame
	local piece = Instance.new("Frame")
	piece.Name = name
	piece.BackgroundColor3 = color
	piece.BackgroundTransparency = 0.2
	piece.BorderSizePixel = 0
	piece.Position = UDim2.fromOffset(offset.X, offset.Y)
	piece.Size = UDim2.fromScale(1, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = piece
	piece.Parent = bar
	return piece
end

-- Shows `text` for `seconds`. `big` cards are the map title; others are mode/objective lines.
-- Each card is a soft, chunky ink slab on an offset plate, set by hand at a slight alternating
-- tilt (the shape language of the runtime UI; this module stays self-contained because the
-- character harness mounts Presentation without UI/Ink). The 3-2-1 numerals are cards too.
function TitleCard.show(text: string, seconds: number, big: boolean?)
	local _, _, list = ensure()
	order += 1
	local bar = Instance.new("Frame")
	bar.Name = "Card"
	bar.LayoutOrder = order
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.Size = UDim2.fromOffset(0, if big then 64 else 40)
	bar.BackgroundTransparency = 1
	-- A list layout ignores its children's Rotation, so the tilt goes on the slabs and the text.
	local tilt = if order % 2 == 0 then -1.2 else 1
	local radius = if big then 18 else 13
	local plate = slab(bar, "Plate", PLATE, Vector2.new(4, 5), radius)
	local face = slab(bar, "Face", INK, Vector2.zero, radius)
	plate.Rotation = tilt
	face.Rotation = tilt
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.FontFace = DISPLAY_FONT
	label.Text = text
	label.TextColor3 = CREAM
	label.TextScaled = false
	label.TextSize = if big then 44 else 26
	label.Rotation = tilt
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 24)
	padding.PaddingRight = UDim.new(0, 24)
	padding.Parent = label
	label.Parent = bar
	local scale = Instance.new("UIScale")
	scale.Scale = 1.25
	scale.Parent = bar
	bar.Parent = list
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(math.max(0.1, seconds), function()
		if bar.Parent then
			local out = TweenInfo.new(0.2)
			TweenService:Create(plate, out, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(face, out, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, out, { TextTransparency = 1 }):Play()
			task.delay(0.22, function()
				bar:Destroy()
			end)
		end
	end)
end

function TitleCard.fade(value: number, seconds: number)
	local _, fade = ensure()
	local target = 1 - math.clamp(value, 0, 1)
	if seconds <= 0 then
		fade.BackgroundTransparency = target
	else
		TweenService:Create(fade, TweenInfo.new(seconds), { BackgroundTransparency = target })
			:Play()
	end
end

-- Clears every card and the fade (sequence end, cancel or failure).
function TitleCard.clear()
	local list = stack
	if list then
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end
	if fadeFrame then
		fadeFrame.BackgroundTransparency = 1
	end
end

return TitleCard
