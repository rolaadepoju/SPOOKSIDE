--!strict
-- The authored reward artifacts (Midnight Paper & Ink): each reward kind is its own haunted prize
-- object, never the same white card with a different icon. Shared by the match results
-- (Screens/Match/Postmatch) and The First Knock welcome reward (Screens/TutorialScreens):
--   xp       the Account XP tally tag (a parchment tag on a string, the town seal in Moon Blue
--            ink and a tally of strokes), the amount on a paper chip under it
--   coins    the SPOOKSIDE Coin (crooked brass, teal patina field, the town mark embossed: a
--            crooked house whose chimney smoke rolls into the Curl; a punched crescent), the
--            amount on its paper tag on a string
--   mastery  a pocket Candle Moon: the monster's live portrait before the moon in an arched niche,
--            a crescent cradle with one lit candle, the amount on its paper plaque
--   passXp   a rosette with ribbon tails over a banner
-- The Coin and the XP tag are prints rendered from Blender models (tools/blender/ui/
-- build_reward_art.py) and served by Ink/Art. While their ids are 0 (pending upload) each keeps its
-- TEMP_ART stand-in drawn from UI primitives, in the same slot with the same amount chip, so the
-- results read the same before and after the upload. RewardArtifacts.board is the dark crooked
-- prize board they land on (the reward_board print, or a TEMP plank board).

local Ink = script.Parent
local UI = Ink.Parent
local Theme = require(UI.Theme)
local Art = require(Ink.Art)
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

local function disc(
	parent: Instance,
	name: string,
	color: Color3,
	size: UDim2,
	position: UDim2,
	z: number
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = position
	f.ZIndex = z
	round(f, UDim.new(1, 0))
	f.Parent = parent
	return f
end

-- The Mastery prize: a pocket Candle Moon (the Locker shrine in miniature, docs/art/mastery/
-- mastery-shrine.md). An arched night niche with the moon behind the monster's live portrait, a
-- dark-wood crescent cradle holding one lit candle, and the amount on a paper plaque pinned to
-- the cradle's front. TEMP_ART: drawn from UI primitives (FINAL_ART_REQUIRED: the exported print).
local function masteryShrine(
	slot: Frame,
	label: string,
	monsterId: string?
): (GuiObject, TextLabel, (string) -> ())
	local P = Theme.palette
	local holder = Instance.new("Frame")
	holder.Name = "MasteryShrineCard"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.fromScale(0.5, 0)
	holder.Size = UDim2.fromOffset(176, 250)
	holder:SetAttribute("TempArt", "masteryShrineCard: FINAL_ART_REQUIRED")
	holder.Parent = slot
	local niche = Shapes.new({
		kind = "doorway",
		material = "nightRaised",
		parent = holder,
		size = UDim2.fromOffset(150, 196),
		position = UDim2.fromScale(0.5, 0),
		anchor = Vector2.new(0.5, 0),
		name = "Niche",
		plate = "m",
		tilt = -1.5,
	})
	-- The moon behind the monster's head, its teal night around it.
	disc(niche.content, "Moon", P.moonText, UDim2.fromOffset(104, 104), UDim2.new(0.5, 4, 0, 62), 3)
	-- No monster known: the moon alone, never another monster's face.
	if monsterId then
		local portrait = Pieces.portrait(niche.content, monsterId, UDim2.new(1, 0, 0, 170), 12)
		portrait.Position = UDim2.fromOffset(0, 8)
		portrait.ZIndex = 4
	end
	-- The crescent cradle: a dark-wood bowl, its horns up, a gold bead along it.
	local cradle = Instance.new("Frame")
	cradle.Name = "Cradle"
	cradle.BackgroundTransparency = 1
	cradle.AnchorPoint = Vector2.new(0.5, 0)
	cradle.Position = UDim2.new(0.5, 0, 0, 150)
	cradle.Size = UDim2.fromOffset(176, 60)
	cradle.ZIndex = 6
	cradle.Parent = holder
	local bowl =
		disc(cradle, "Bowl", P.plumDeep, UDim2.fromOffset(176, 120), UDim2.fromScale(0.5, 0), 6)
	inkEdge(bowl, 3)
	local bead =
		disc(cradle, "Bead", P.candleDeep, UDim2.fromOffset(150, 96), UDim2.new(0.5, 0, 0, -6), 7)
	bead.BackgroundTransparency = 1
	local beadEdge = Instance.new("UIStroke")
	beadEdge.Color = P.candleDeep
	beadEdge.Thickness = 2
	beadEdge.Parent = bead
	-- Only the lower half of the ellipse shows: a bowl whose horns rise at both ends.
	cradle.ClipsDescendants = true
	-- One lit candle on the cradle's right horn: bone wax, a drip, an amber flame and its halo.
	local candleHolder = Instance.new("Frame")
	candleHolder.Name = "Candle"
	candleHolder.BackgroundTransparency = 1
	candleHolder.AnchorPoint = Vector2.new(0.5, 1)
	candleHolder.Position = UDim2.new(0.5, 52, 0, 166)
	candleHolder.Size = UDim2.fromOffset(28, 64)
	candleHolder.Rotation = 3
	candleHolder.ZIndex = 8
	candleHolder.Parent = holder
	disc(
		candleHolder,
		"Halo",
		P.candleBright,
		UDim2.fromOffset(46, 46),
		UDim2.new(0.5, 0, 0, 12),
		8
	).BackgroundTransparency =
		0.78
	local wax = Instance.new("Frame")
	wax.Name = "Wax"
	wax.BorderSizePixel = 0
	wax.BackgroundColor3 = P.bone
	wax.AnchorPoint = Vector2.new(0.5, 1)
	wax.Position = UDim2.fromScale(0.5, 1)
	wax.Size = UDim2.fromOffset(16, 36)
	wax.ZIndex = 9
	round(wax, UDim.new(0, 4))
	inkEdge(wax, 2)
	wax.Parent = candleHolder
	disc(candleHolder, "Flame", P.candle, UDim2.fromOffset(13, 20), UDim2.new(0.5, 0, 0, 16), 10)
	disc(
		candleHolder,
		"Core",
		P.candleBright,
		UDim2.fromOffset(6, 10),
		UDim2.new(0.5, 0, 0, 19),
		11
	)
	-- The paper plaque on the cradle's front: the amount, and what it is.
	local plaque = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = holder,
		size = UDim2.fromOffset(132, 40),
		position = UDim2.new(0.5, 0, 0, 176),
		anchor = Vector2.new(0.5, 0),
		name = "MasteryPlaque",
		plate = "s",
		tilt = -2.5,
		zIndex = 12,
	})
	local amountSlot, set = printedAmount(
		plaque.content,
		26,
		UDim2.fromScale(1, 1),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5)
	)
	caption(holder, label, UDim2.new(0.5, 0, 0, 224), Theme.text.onNightSecondary)
	return holder, amountSlot, set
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
		-- The SPOOKSIDE Coin (the print once uploaded; a TEMP copper token until then), its amount
		-- on a paper tag hanging from a string under it, and the caption below.
		local token = Instance.new("Frame")
		token.Name = "CoinToken"
		token.BackgroundTransparency = 1
		token.AnchorPoint = Vector2.new(0.5, 0)
		token.Position = UDim2.new(0.5, 0, 0, 4)
		token.Size = UDim2.fromOffset(176, 244)
		token.Parent = slot
		local coinPrint = Art.label("reward_coin_hero", token)
		if coinPrint then
			coinPrint.Name = "CoinPrint"
			coinPrint.Size = UDim2.fromOffset(176, 176)
			coinPrint.ZIndex = 3
		else
			token:SetAttribute("TempArt", "coinToken: reward_coin_hero pending upload")
			local shadow = Instance.new("Frame")
			shadow.Name = "Plate"
			shadow.BorderSizePixel = 0
			shadow.BackgroundColor3 = Theme.palette.nightLine
			shadow.Size = UDim2.fromOffset(160, 160)
			shadow.Position = UDim2.fromOffset(12, 14)
			round(shadow, UDim.new(1, 0))
			shadow.Parent = token
			local rim = Instance.new("Frame")
			rim.Name = "Rim"
			rim.BorderSizePixel = 0
			rim.BackgroundColor3 = Theme.accent.coin
			rim.Size = UDim2.fromOffset(160, 160)
			rim.Position = UDim2.fromOffset(8, 8)
			round(rim, UDim.new(1, 0))
			inkEdge(rim, 3)
			rim.Parent = token
			local face = Instance.new("Frame")
			face.Name = "Face"
			face.BorderSizePixel = 0
			face.BackgroundColor3 = Theme.accent.coinFace
			face.AnchorPoint = Vector2.new(0.5, 0.5)
			face.Position = UDim2.fromScale(0.5, 0.5)
			face.Size = UDim2.fromOffset(120, 120)
			round(face, UDim.new(1, 0))
			inkEdge(face, 2)
			face.Parent = rim
			local mark = Icons.new("curl", 64, face, Theme.accent.coinDark)
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Position = UDim2.fromScale(0.5, 0.5)
		end
		-- The paper tag on its string carries the amount (ink on paper: legible on the dark board).
		local string_ = Instance.new("Frame")
		string_.Name = "String"
		string_.BorderSizePixel = 0
		string_.BackgroundColor3 = Theme.line.ink
		string_.Size = UDim2.fromOffset(2, 22)
		string_.Position = UDim2.fromOffset(87, 160)
		string_.Parent = token
		local tag = Shapes.new({
			kind = "tag",
			material = "paperRaised",
			parent = token,
			size = UDim2.fromOffset(128, 44),
			position = UDim2.fromOffset(24, 178),
			name = "CoinTag",
			plate = "s",
		})
		local amountSlot, set = printedAmount(
			tag.content,
			30,
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0.56, 0.5),
			Vector2.new(0.5, 0.5)
		)
		caption(token, label, UDim2.new(0.5, 0, 0, 226), Theme.text.onNightSecondary)
		return token, amountSlot, set
	elseif kind == "mastery" then
		return masteryShrine(slot, label, monsterId)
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
	if kind == "xp" then
		-- The Account XP tally tag print (pending upload: the TEMP receipt slip below stands in).
		local holder = Instance.new("Frame")
		holder.Name = "XpTag"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.fromScale(0.5, 0)
		holder.Size = UDim2.fromOffset(196, 248)
		local tagPrint = Art.label("reward_xp_hero", holder)
		if tagPrint then
			holder.Parent = slot
			tagPrint.Name = "XpPrint"
			tagPrint.Size = UDim2.fromOffset(176, 176)
			tagPrint.AnchorPoint = Vector2.new(0.5, 0)
			tagPrint.Position = UDim2.fromScale(0.5, 0)
			tagPrint.ZIndex = 3
			local chip = Shapes.new({
				kind = "slip",
				material = "paperRaised",
				parent = holder,
				size = UDim2.fromOffset(136, 46),
				position = UDim2.new(0.5, 0, 0, 176),
				anchor = Vector2.new(0.5, 0),
				name = "XpChip",
				plate = "s",
				zIndex = 4,
			})
			local amountSlot, set = printedAmount(
				chip.content,
				30,
				UDim2.fromScale(1, 1),
				UDim2.fromScale(0.5, 0.5),
				Vector2.new(0.5, 0.5)
			)
			caption(holder, label, UDim2.new(0.5, 0, 0, 228), Theme.text.onNightSecondary)
			return holder, amountSlot, set
		end
		holder:Destroy()
	end
	-- TEMP xp (pending upload) and anything new: a taped receipt slip with a torn perforation.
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
	slip.holder:SetAttribute("TempArt", "xpSlip: reward_xp_hero pending upload")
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

-- The dark crooked prize board the haul lands on (UX/RewardSceneView sizes it around the row; its
-- candles stand above the planks). The reward_board print as a 9-slice once uploaded; until then a
-- TEMP plank board from frames with two candle stubs. The caller places and sizes the holder.
function RewardArtifacts.board(parent: Instance): Frame
	local holder = Instance.new("Frame")
	holder.Name = "PrizeBoard"
	holder.BackgroundTransparency = 1
	holder.Rotation = -0.6 -- hung a little crooked
	holder.Parent = parent
	if Art.label("reward_board", holder) then
		return holder
	end
	holder:SetAttribute("TempArt", "prizeBoard: reward_board pending upload")
	local planks = Instance.new("Frame")
	planks.Name = "Planks"
	planks.BorderSizePixel = 0
	planks.BackgroundColor3 = Theme.palette.plumDeep
	planks.Position = UDim2.fromOffset(0, 36)
	planks.Size = UDim2.new(1, 0, 1, -36)
	round(planks, UDim.new(0, 6))
	inkEdge(planks, 3)
	planks.Parent = holder
	for index = 1, 4 do
		local seam = Instance.new("Frame")
		seam.Name = "Seam"
		seam.BorderSizePixel = 0
		seam.BackgroundColor3 = Theme.line.ink
		seam.BackgroundTransparency = 0.25
		seam.Position = UDim2.new(0, 6, index / 5, 0)
		seam.Size = UDim2.new(1, -12, 0, 2)
		seam.Rotation = if index % 2 == 0 then 0.4 else -0.3
		seam.Parent = planks
	end
	for _, side in { 0, 1 } do
		local stub = Instance.new("Frame")
		stub.Name = "CandleStub"
		stub.BorderSizePixel = 0
		stub.BackgroundColor3 = Theme.palette.bone
		stub.AnchorPoint = Vector2.new(side, 0)
		stub.Position = UDim2.new(side, if side == 0 then 22 else -22, 0, 12)
		stub.Size = UDim2.fromOffset(12, 26)
		inkEdge(stub, 2)
		stub.Parent = holder
		local flame = Instance.new("Frame")
		flame.Name = "Flame"
		flame.BorderSizePixel = 0
		flame.BackgroundColor3 = Theme.palette.candle
		flame.AnchorPoint = Vector2.new(0.5, 1)
		flame.Position = UDim2.new(0.5, 0, 0, -2)
		flame.Size = UDim2.fromOffset(8, 12)
		round(flame, UDim.new(1, 0))
		flame.Parent = stub
	end
	return holder
end

return table.freeze(RewardArtifacts)
