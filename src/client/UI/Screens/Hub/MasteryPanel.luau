--!strict
-- The Locker's Mastery page for one monster (docs/architecture/ECONOMY.md §6): its hero portrait,
-- name and epithet, its one attack, the ten-candle shrine (Ink/MasteryCandles), how far the
-- glowing candle has to go and the total Mastery XP. Display only, from the server's Hub view
-- (query.hub `mastery`) through UX/MasteryView: no reward is promised (none exists at launch), no
-- attack choice is offered (launch has one attack per monster), nothing here asks the server for
-- anything.
--
-- Mounted by Screens/Hub/Books (one hook call in the Locker) into the book's scrolling body. The
-- page is focusable so a controller can move down to it and the book scrolls it into view. Text
-- keeps 13 pt on phones (UX/UiLayout.readablePx over the canvas fit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local MasteryCandles = require(Ink.MasteryCandles)

local MasteryPanel = {}

MasteryPanel.HERO_W = 150
MasteryPanel.SHRINE_H = 140
MasteryPanel.PAD = 16

-- Builds the page for `monsterId` inside `parent` (a list layout child at `order`). `root` is the
-- screen root, for the canvas scale. Returns the page frame.
function MasteryPanel.mount(
	parent: Instance,
	monsterId: string,
	state: { [string]: any }?,
	order: number,
	root: GuiObject
): Frame?
	local hero = MonsterSelectView.hero(monsterId)
	if not hero then
		return nil
	end
	local track = MasteryView.fromHub(state, monsterId)
	local canvas = Kit.canvas(root)
	local s = canvas.s
	local function px(size: number): number
		return UiLayout.readablePx(size, s)
	end
	local parentW = if parent:IsA("GuiObject") then parent.AbsoluteSize.X / math.max(s, 0.01) else 0
	local width = math.floor(if parentW > 200 then parentW - 12 else 700)
	local pad = MasteryPanel.PAD
	local columnX = MasteryPanel.HERO_W + 2 * pad
	local columnW = width - columnX - pad

	-- The right column's rows, top to bottom (canvas px).
	local kickerPx, namePx, attackPx, linePx = px(14), px(34), px(16), px(17)
	local rows = {
		kicker = math.ceil(kickerPx * 1.3),
		name = math.ceil(namePx * 1.2),
		attack = math.ceil(attackPx * 1.35),
		shrine = MasteryPanel.SHRINE_H,
		lit = math.ceil(linePx * 1.4),
		next = if track.nextText then math.ceil(linePx * 1.35) else 0,
		total = math.ceil(linePx * 1.35),
	}
	local columnH = rows.kicker
		+ rows.name
		+ rows.attack
		+ 8
		+ rows.shrine
		+ 8
		+ rows.lit
		+ rows.next
		+ rows.total
	local height = math.max(columnH, 200) + 2 * pad

	local page = Shapes.new({
		kind = "panel",
		material = "nightRaised",
		parent = parent,
		size = UDim2.fromOffset(width, height),
		name = "MasteryPage",
		plate = "night",
		order = order,
	})
	local content = page.content

	-- Hero: the monster's live portrait standing in its own candle pool.
	local heroBox = Instance.new("Frame")
	heroBox.Name = "Hero"
	heroBox.BackgroundTransparency = 1
	heroBox.Position = UDim2.fromOffset(pad, pad)
	heroBox.Size = UDim2.fromOffset(MasteryPanel.HERO_W, height - 2 * pad)
	heroBox.ZIndex = 4
	heroBox.Parent = content
	local pool = Instance.new("Frame")
	pool.Name = "CandlePool"
	pool.BorderSizePixel = 0
	pool.BackgroundColor3 = Theme.palette.candleDeep
	pool.AnchorPoint = Vector2.new(0.5, 0.5)
	pool.Position = UDim2.fromScale(0.5, 0.9)
	pool.Size = UDim2.fromScale(0.9, 0.08)
	pool:SetAttribute("TempArt", "heroStage")
	local poolRound = Instance.new("UICorner")
	poolRound.CornerRadius = UDim.new(1, 0)
	poolRound.Parent = pool
	local falloff = Instance.new("UIGradient")
	falloff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	falloff.Parent = pool
	pool.Parent = heroBox
	local portrait = Pieces.portrait(heroBox, monsterId, UDim2.fromScale(1, 0.94), 20)
	portrait.ZIndex = 5

	-- Column: MASTERY · name · attack · the shrine · candles lit · the way to the next one.
	local y = pad
	local function row(height_: number): UDim2
		local at = UDim2.fromOffset(columnX, y)
		y += height_
		return at
	end
	Type.label({
		parent = content,
		text = "Mastery",
		role = Theme.type.kicker,
		size = kickerPx,
		color = Theme.state.focus,
		box = UDim2.fromOffset(columnW, rows.kicker),
		position = row(rows.kicker),
		name = "Kicker",
		zIndex = 4,
	})
	Type.label({
		parent = content,
		text = hero.name,
		role = Theme.type.title,
		size = namePx,
		color = Theme.text.onNight,
		box = UDim2.fromOffset(columnW, rows.name),
		position = row(rows.name),
		scaled = true,
		name = "MonsterName",
		zIndex = 4,
	})
	local attack = hero.attack
	Type.label({
		parent = content,
		text = if attack then hero.epithet .. "  ·  " .. attack.name else hero.epithet,
		role = Theme.type.caption,
		size = attackPx,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromOffset(columnW, rows.attack),
		position = row(rows.attack),
		name = "Attack",
		zIndex = 4,
	})
	y += 8
	local shrine = MasteryCandles.shrine({
		parent = content,
		width = columnW,
		height = rows.shrine,
		position = row(rows.shrine),
		name = "Shrine",
		lineSize = px(18),
	})
	shrine.holder.ZIndex = 4
	shrine.set(track)
	y += 8
	Type.label({
		parent = content,
		text = track.litText,
		role = Theme.type.body,
		size = linePx,
		color = if track.mastered then Theme.state.focus else Theme.text.onNight,
		box = UDim2.fromOffset(columnW, rows.lit),
		position = row(rows.lit),
		name = "CandlesLit",
		zIndex = 4,
	}).FontFace =
		Theme.font.uiBold
	if track.nextText then
		Type.label({
			parent = content,
			text = track.nextText,
			role = Theme.type.compact,
			size = linePx,
			color = Theme.text.onNightSecondary,
			box = UDim2.fromOffset(columnW, rows.next),
			position = row(rows.next),
			name = "NextCandle",
			zIndex = 4,
		})
	end
	Type.label({
		parent = content,
		text = track.totalText,
		role = Theme.type.compact,
		size = linePx,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromOffset(columnW, rows.total),
		position = row(rows.total),
		name = "TotalMastery",
		zIndex = 4,
	})

	-- A controller can move down to the page; the book scrolls it into view.
	local focus = Instance.new("Frame")
	focus.Name = "Focus"
	focus.BackgroundTransparency = 1
	focus.Size = UDim2.fromScale(1, 1)
	focus.ZIndex = 2
	focus.Parent = page.holder
	Focus.prepare(focus)
	return page.holder
end

return MasteryPanel
