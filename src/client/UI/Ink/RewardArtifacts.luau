--!strict
-- The authored reward artifacts (Midnight Paper & Ink): each reward kind is its own haunted prize
-- object, never the same white card with a different icon. Shared by the match results
-- (Screens/Match/Postmatch) and The First Knock welcome reward (Screens/TutorialScreens):
--   xp       a taped receipt slip with a torn perforation, the lantern printed on it
--   coins    a copper token with a patina face and a paper tag on a string
--   mastery  a doorway card with the monster's live portrait and a candle tag across it
--   passXp   a rosette with ribbon tails over a banner
-- TEMP_ART: drawn from UI primitives; FINAL_ART_REQUIRED for the exported prints.

local Ink = script.Parent
local UI = Ink.Parent
local Theme = require(UI.Theme)
local Shapes = require(Ink.Shapes)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)

local RewardArtifacts = {}

local function round(target: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = target
end

local function inkEdge(target: GuiObject, thickness: number)
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.line.ink
	edge.Thickness = thickness
	edge.Parent = target
end

-- An amount printed as ink over a candle misprint (offset 3,2), on its own invisible slot so the
-- ink always draws above the misprint. Returns the slot and the text setter.
local function printedAmount(
	parent: Instance,
	size: number,
	box: UDim2,
	position: UDim2,
	anchor: Vector2?
): (TextLabel, (string) -> ())
	local slot = Type.label({
		parent = parent,
		text = "+0",
		role = Theme.type.score,
		size = size,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = box,
		position = position,
		anchor = anchor,
		name = "Amount",
	})
	slot.TextTransparency = 1
	slot.ZIndex = 6
	local misprint = slot:Clone()
	misprint.Name = "Misprint"
	misprint.TextTransparency = 0
	misprint.TextColor3 = Theme.state.focus
	misprint.AnchorPoint = Vector2.zero
	misprint.Position = UDim2.fromOffset(3, 2)
	misprint.Size = UDim2.fromScale(1, 1)
	misprint.ZIndex = 7
	misprint.Parent = slot
	local ink = misprint:Clone()
	ink.Name = "Ink"
	ink.TextColor3 = Theme.text.onPaper
	ink.Position = UDim2.new()
	ink.ZIndex = 8
	ink.Parent = slot
	return slot, function(text: string)
		misprint.Text = text
		ink.Text = text
	end
end

local function caption(parent: Instance, text: string, position: UDim2, color: Color3?)
	local label = Type.label({
		parent = parent,
		text = text,
		role = Theme.type.hudLabel,
		color = color or Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 18),
		position = position,
		anchor = Vector2.new(0.5, 0),
	})
	label.ZIndex = 6
	return label
end

local function tape(parent: Instance, position: UDim2, rotation: number)
	local strip = Instance.new("Frame")
	strip.Name = "Tape"
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = Theme.surface.paperShade
	strip.BackgroundTransparency = 0.12
	strip.Size = UDim2.fromOffset(62, 22)
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = position
	strip.Rotation = rotation
	strip.ZIndex = 9
	strip:SetAttribute("TempArt", "tape")
	strip.Parent = parent
end

-- The artifact for one reward line inside its 220×250 slot. Returns the object that settles and
-- the setter its count-up drives.
function RewardArtifacts.new(
	slot: Frame,
	kind: string,
	label: string,
	monsterId: string?
): (GuiObject, TextLabel, (string) -> ())
	if kind == "coins" then
		-- A copper token: rim, patina face, the amount stamped in the middle, a paper tag below.
		local token = Instance.new("Frame")
		token.Name = "CoinToken"
		token.BackgroundTransparency = 1
		token.AnchorPoint = Vector2.new(0.5, 0)
		token.Position = UDim2.new(0.5, 0, 0, 18)
		token.Size = UDim2.fromOffset(176, 226)
		token:SetAttribute("TempArt", "coinToken: FINAL_ART_REQUIRED")
		token.Parent = slot
		local shadow = Instance.new("Frame")
		shadow.Name = "Plate"
		shadow.BorderSizePixel = 0
		shadow.BackgroundColor3 = Theme.palette.nightLine
		shadow.Size = UDim2.fromOffset(170, 170)
		shadow.Position = UDim2.fromOffset(7, 9)
		round(shadow, UDim.new(1, 0))
		shadow.Parent = token
		local rim = Instance.new("Frame")
		rim.Name = "Rim"
		rim.BorderSizePixel = 0
		rim.BackgroundColor3 = Theme.palette.candleDeep
		rim.Size = UDim2.fromOffset(170, 170)
		rim.Position = UDim2.fromOffset(3, 3)
		round(rim, UDim.new(1, 0))
		inkEdge(rim, 3)
		rim.Parent = token
		local face = Instance.new("Frame")
		face.Name = "Face"
		face.BorderSizePixel = 0
		face.BackgroundColor3 = Theme.palette.teal
		face.AnchorPoint = Vector2.new(0.5, 0.5)
		face.Position = UDim2.fromScale(0.5, 0.5)
		face.Size = UDim2.fromOffset(128, 128)
		round(face, UDim.new(1, 0))
		inkEdge(face, 2)
		face.Parent = rim
		local amountSlot, set = printedAmount(
			face,
			40,
			UDim2.fromScale(1, 0.5),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		-- The paper tag on its string.
		local string_ = Instance.new("Frame")
		string_.Name = "String"
		string_.BorderSizePixel = 0
		string_.BackgroundColor3 = Theme.line.ink
		string_.Size = UDim2.fromOffset(2, 22)
		string_.Position = UDim2.fromOffset(87, 168)
		string_.Parent = token
		local tag = Shapes.new({
			kind = "tag",
			material = "paperRaised",
			parent = token,
			size = UDim2.fromOffset(112, 34),
			position = UDim2.fromOffset(32, 188),
			name = "CoinTag",
			plate = "s",
		})
		caption(tag.content, label, UDim2.new(0.56, 0, 0.5, -9))
		return token, amountSlot, set
	elseif kind == "mastery" then
		-- A doorway card: the monster in its arch, a candle tag pinned across the bottom.
		local holder = Instance.new("Frame")
		holder.Name = "MasteryDoor"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.fromScale(0.5, 0)
		holder.Size = UDim2.fromOffset(170, 250)
		holder:SetAttribute("TempArt", "masteryDoor: FINAL_ART_REQUIRED")
		holder.Parent = slot
		Pieces.doorway({
			parent = holder,
			monsterId = monsterId or "werewolf",
			name = label,
			size = UDim2.fromOffset(160, 236),
			position = UDim2.fromOffset(5, 0),
		})
		local tag = Shapes.new({
			kind = "ticket",
			material = "candle",
			parent = holder,
			size = UDim2.fromOffset(150, 46),
			position = UDim2.new(0.5, 0, 0, 120),
			anchor = Vector2.new(0.5, 0),
			name = "MasteryTag",
			plate = "s",
			zIndex = 6,
		})
		local amountSlot, set = printedAmount(
			tag.content,
			30,
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		return holder, amountSlot, set
	elseif kind == "passXp" then
		-- A rosette over a banner with forked tails.
		local holder = Instance.new("Frame")
		holder.Name = "PassRosette"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.new(0.5, 0, 0, 10)
		holder.Size = UDim2.fromOffset(206, 230)
		holder:SetAttribute("TempArt", "passRosette: FINAL_ART_REQUIRED")
		holder.Parent = slot
		for _, side in { -1, 1 } do
			local tail = Instance.new("Frame")
			tail.Name = "RosetteTail"
			tail.BorderSizePixel = 0
			tail.BackgroundColor3 = Theme.palette.blueInk
			tail.AnchorPoint = Vector2.new(0.5, 0)
			tail.Position = UDim2.new(0.5, side * 22, 0, 70)
			tail.Size = UDim2.fromOffset(30, 92)
			tail.Rotation = side * 14
			inkEdge(tail, 2)
			tail.Parent = holder
		end
		local rosette = Instance.new("Frame")
		rosette.Name = "Rosette"
		rosette.BorderSizePixel = 0
		rosette.BackgroundColor3 = Theme.palette.blue
		rosette.AnchorPoint = Vector2.new(0.5, 0)
		rosette.Position = UDim2.fromScale(0.5, 0)
		rosette.Size = UDim2.fromOffset(112, 112)
		round(rosette, UDim.new(1, 0))
		inkEdge(rosette, 3)
		rosette.ZIndex = 2
		rosette.Parent = holder
		local inner = Instance.new("Frame")
		inner.BorderSizePixel = 0
		inner.BackgroundColor3 = Theme.surface.paperRaised
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.Size = UDim2.fromOffset(74, 74)
		round(inner, UDim.new(1, 0))
		inkEdge(inner, 2)
		inner.ZIndex = 3
		inner.Parent = rosette
		local mark = Icons.new("rewards", 44, inner, Theme.text.onPaper)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5, 0.5)
		local banner = Shapes.new({
			kind = "ribbon",
			material = "paperRaised",
			parent = holder,
			size = UDim2.fromOffset(176, 56),
			position = UDim2.new(0.5, 0, 0, 132),
			anchor = Vector2.new(0.5, 0),
			name = "PassBanner",
			plate = "s",
			zIndex = 4,
		})
		local amountSlot, set = printedAmount(
			banner.content,
			32,
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		caption(holder, label, UDim2.new(0.5, 0, 0, 196), Theme.text.onNightSecondary)
		return holder, amountSlot, set
	end
	-- xp (and anything new): a taped receipt slip with a torn perforation along its top.
	local slip = Shapes.new({
		kind = "slip",
		material = "paper",
		parent = slot,
		size = UDim2.fromOffset(190, 240),
		position = UDim2.new(0.5, 0, 0, 6),
		anchor = Vector2.new(0.5, 0),
		name = "XpSlip",
		plate = "m",
		padding = 14,
	})
	slip.holder:SetAttribute("TempArt", "xpSlip: FINAL_ART_REQUIRED")
	for index = 1, 9 do
		local hole = Instance.new("Frame")
		hole.Name = "Tear"
		hole.BorderSizePixel = 0
		hole.BackgroundColor3 = Theme.palette.nightLine
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.new((index - 0.5) / 9, 0, 0, 16)
		hole.Size = UDim2.fromOffset(7, 7)
		hole.ZIndex = 5
		round(hole, UDim.new(1, 0))
		hole.Parent = slip.holder
	end
	tape(slip.holder, UDim2.fromOffset(8, 6), -32)
	local icon =
		Icons.new(if kind == "xp" then "xp" else "rewards", 78, slip.content, Theme.text.onPaper)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 26)
	local amountSlot, set = printedAmount(
		slip.content,
		38,
		UDim2.new(1, 0, 0, 46),
		UDim2.new(0.5, 0, 0, 118),
		Vector2.new(0.5, 0)
	)
	caption(slip.content, label, UDim2.new(0.5, 0, 0, 170))
	return slip.holder, amountSlot, set
end

return table.freeze(RewardArtifacts)
