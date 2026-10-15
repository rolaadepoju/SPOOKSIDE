--!strict
-- The Locker's Mastery page for one monster (docs/architecture/ECONOMY.md §6, docs/art/mastery/
-- mastery-shrine.md): the Candle Moon shrine (Ink/MasteryStage) with the monster's real skin on
-- its dais (the equipped skin when the loadout has one for this monster), its ten candles, and
-- only the words that support it: MASTERY and the name, "2 / 10 candles", the way to the next
-- candle, MASTERED. Each candle answers hover, tap and controller focus with a tooltip. Display
-- only, from the server's Hub view (query.hub `mastery`) through UX/MasteryView: no reward is
-- promised (none exists at launch), nothing here asks the server for anything. Without the
-- imported kit the stage falls back to the 2D candles.
--
-- Mounted by Screens/Hub/Books (one hook call in the Locker) into the book's scrolling body. The
-- page is focusable so a controller can move down to it and the book scrolls it into view; from
-- there the candles take focus left and right. Text keeps 13 pt on phones (UX/UiLayout.readablePx
-- over the canvas fit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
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

return MasteryPanel
