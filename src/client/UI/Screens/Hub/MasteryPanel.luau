--!strict
-- The Locker's Mastery page for one monster (docs/architecture/ECONOMY.md §6, docs/art/mastery/
-- mastery-shrine.md): the Candle Moon shrine (Ink/MasteryStage) with the monster's real skin on
-- its dais (the equipped skin when the loadout has one for this monster), its ten candles, and
-- only the words that support it: MASTERY and the name, "2 / 10 candles", the way to the next
-- candle and what it grants, MASTERED. Each candle answers hover, tap and controller focus with a
-- tooltip naming its reward. Display only, from the server's Hub view (query.hub `mastery`) through
-- UX/MasteryView: the server claims lit candles' rewards itself (Meta/LaunchStore.claimLitMastery),
-- nothing here asks the server for anything. Without the imported kit the stage falls back to the
-- 2D candles.
--
-- Mounted by Screens/Hub/Books (one hook call in the Locker, and the MASTERY tab's own book via
-- MasteryPanel.fillBook: all ten monsters' candles and the chosen one's shrine) into the book's
-- scrolling body. The
-- page is focusable so a controller can move down to it and the book scrolls it into view; from
-- there the candles take focus left and right. Text keeps 13 pt on phones (UX/UiLayout.readablePx
-- over the canvas fit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local MasteryStage = require(Ink.MasteryStage)

local MasteryPanel = {}

MasteryPanel.PAD = 12
MasteryPanel.ASPECT = 16 / 9 -- the stage's shape (the portrait framing keeps the shrine in view at any)
MasteryPanel.MIN_H = 230
MasteryPanel.MAX_H = 420

-- The equipped skin for `monsterId`, when the saved loadout has one for it.
local function skinFor(state: { [string]: any }?, monsterId: string): string?
	local locker = state and state.locker
	local loadout = typeof(locker) == "table" and locker.loadout or nil
	if
		typeof(loadout) == "table"
		and loadout.Monster == monsterId
		and typeof(loadout.Skin) == "string"
	then
		return loadout.Skin
	end
	return nil
end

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
	local stageW = width - 2 * pad
	local stageH =
		math.clamp(math.floor(stageW / MasteryPanel.ASPECT), MasteryPanel.MIN_H, MasteryPanel.MAX_H)
	local height = stageH + 2 * pad

	local page = Shapes.new({
		kind = "panel",
		material = "nightRaised",
		parent = parent,
		size = UDim2.fromOffset(width, height),
		name = "MasteryPage",
		plate = "night",
		order = order,
	})
	local stage = MasteryStage.new({
		parent = page.content,
		width = stageW,
		height = stageH,
		position = UDim2.fromOffset(pad, pad),
		monster = monsterId,
		skin = skinFor(state, monsterId),
		framing = "portrait",
		labels = true,
		interactive = true,
		name = "Shrine",
		zIndex = 4,
		px = px,
		scale = s,
	})
	stage.set(track)

	-- A controller can move down to the page; the book scrolls it into view. From the page, the
	-- candles take focus.
	local focus = Instance.new("Frame")
	focus.Name = "Focus"
	focus.BackgroundTransparency = 1
	focus.Size = UDim2.fromScale(1, 1)
	focus.ZIndex = 2
	focus.Parent = page.holder
	Focus.prepare(focus)
	if stage.focusTarget then
		focus.NextSelectionDown = stage.focusTarget
		focus.NextSelectionRight = stage.focusTarget
	end
	return page.holder
end

export type BookOptions = {
	state: { [string]: any }?,
	root: GuiObject, -- the Hub root (canvas scale)
	monster: string?, -- the monster shown first (default: the one you wear)
}

-- The monster the Locker has equipped, else the first playable one.
local function startMonster(state: { [string]: any }?): string
	local locker = state and state.locker
	local roster = typeof(locker) == "table" and locker.roster or nil
	local loadout = typeof(locker) == "table" and locker.loadout or nil
	local equipped = if typeof(roster) == "table" and typeof(roster.equipped) == "string"
		then roster.equipped
		elseif
			typeof(loadout) == "table" and typeof(loadout.Monster) == "string"
		then loadout.Monster
		else nil
	if equipped and MonsterSelectView.hero(equipped) then
		return equipped
	end
	local first = MonsterCatalog.playable()[1]
	return if first then first.id else ""
end

-- The Mastery book (the Hub's MASTERY tab): every playable monster's candles at a glance (one chip
-- each, "Werewolf 3/10"), and under them the chosen monster's shrine with its ten candles and the
-- way to the next one. Pick a chip (tap, click, or the controller) to see another monster. Display
-- only, from query.hub through UX/MasteryView; no reward is promised until one exists. `body` is
-- the sheet's scrolling body, `close` its close seal (Screens/Hub/Books owns both).
function MasteryPanel.fillBook(body: ScrollingFrame, close: TextButton, o: BookOptions)
	local summary = MasteryView.summary(o.state)
	Pieces.list(body, 12, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local total = Type.label({
		parent = body,
		text = summary.text,
		role = Theme.type.body,
		color = Theme.text.onNight,
		box = UDim2.new(1, -8, 0, 26),
		order = 1,
		name = "Total",
	})
	total.FontFace = Theme.font.uiBold

	local chips = Instance.new("Frame")
	chips.Name = "Monsters"
	chips.BackgroundTransparency = 1
	chips.Size = UDim2.new(1, -8, 0, 0)
	chips.AutomaticSize = Enum.AutomaticSize.Y
	chips.LayoutOrder = 2
	chips.Parent = body
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(222, 46)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = chips

	local chosen = o.monster or startMonster(o.state)
	local page: Frame? = nil
	local buttons: { [string]: Controls.Button } = {}
	local function show(monsterId: string)
		chosen = monsterId
		for id, button in buttons do
			button.setStyle(if id == monsterId then "candle" else "paper")
		end
		if page then
			page:Destroy()
			page = nil
		end
		page = MasteryPanel.mount(body, monsterId, o.state, 3, o.root)
	end

	local focusTarget: GuiObject? = nil
	for index, row in summary.rows do
		local id = row.monster
		local button = Controls.button({
			parent = chips,
			text = string.format("%s  %d/%d", row.name, row.lit, MasteryView.CANDLES),
			style = if id == chosen then "candle" else "paper",
			small = true,
			name = "Chip_" .. id,
			order = index,
			onClick = function()
				show(id)
			end,
		})
		buttons[id] = button
		if id == chosen or not focusTarget then
			focusTarget = button.button
		end
	end
	show(chosen)

	local start = Focus.apply("HUB-PANEL", { close = close, content = chips })
	local target = focusTarget or start
	if target then
		Focus.start(target)
	end
end

return MasteryPanel
