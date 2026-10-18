--!strict
-- The monster roster as one continuous set of doorway cards (Monster Select and the Locker): a 5 + 5
-- grid when the room allows, or a single strip that scrolls sideways with a finger drag (a
-- ScrollingFrame with no scrollbar to aim at). NEVER pages: every card exists and is reachable.
-- Geometry comes from UX/MonsterSelectView.rosterLayout (pure, tested); controller focus links come
-- from MonsterSelectView.neighbor, so left and right run through all ten and wrap row to row, up
-- and down move a row and hand over to the screen's own controls at the edges.
--
-- The strip owns the cards and nothing else: what a hover, a focus or a click MEANS (preview,
-- select) belongs to the caller through `onInput`. Cards are built once per layout and updated in
-- place (`update`), so a selection never rebuilds ten portraits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterSelectView = require(Shared:WaitForChild("UX"):WaitForChild("MonsterSelectView"))
local RosterView = require(Shared.UX:WaitForChild("RosterView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink.Controls)
local Feel = require(Ink.Feel)
local Focus = require(Ink.Focus)
local Pieces = require(Ink.Pieces)

local RosterStrip = {}

local TILT = { -1.2, 0.8, -0.6, 1 }
local EDGE_PAD = 12 -- room around the cards for the focus mat (a strip clips to its box)

export type Input = "hover" | "leave" | "focus" | "blur" | "click"

-- What a card wears besides its doorway: the stamp over its corner (PICKED, READY, EQUIPPED).
export type StampSpec = { text: string, tone: "candle" | "success" | "ink", icon: string? }

export type Options = {
	parent: GuiObject,
	name: string?,
	entries: { MonsterSelectView.RailEntry },
	layout: MonsterSelectView.Roster,
	-- Where the cards sit: the room the caller reserved (canvas pixels).
	size: Vector2,
	onInput: (kind: Input, id: string) -> (),
	-- The stamp for an entry (nil: none). Called on every update.
	stamp: ((MonsterSelectView.RailEntry) -> StampSpec?)?,
	-- Whether an entry wears the selected edge (default: entry.selected).
	marked: ((MonsterSelectView.RailEntry) -> boolean)?,
}

export type Card = {
	id: string,
	holder: Frame,
	hit: TextButton,
	update: (MonsterSelectView.RailEntry) -> (),
}

export type Strip = {
	container: GuiObject,
	cards: { [string]: Card },
	-- The hit button of a monster (for focus and for tests).
	hit: (id: string) -> TextButton?,
	update: (entries: { MonsterSelectView.RailEntry }) -> (),
	-- Re-lays the cards for another geometry (a resize, a rotation). Keeps controller focus.
	relayout: (layout: MonsterSelectView.Roster, size: Vector2) -> (),
	-- Controller focus past the first and last row: what is above and below the roster.
	link: (edgeUp: GuiObject?, edgeDown: GuiObject?) -> (),
	-- Scrolls a card into view (a strip) and returns its hit button.
	reveal: (id: string) -> TextButton?,
	destroy: () -> (),
}

local function makeCard(
	parent: Instance,
	entry: MonsterSelectView.RailEntry,
	rect: { x: number, y: number, w: number, h: number },
	o: Options
): Card
	local shape = Pieces.doorway({
		parent = parent,
		monsterId = entry.id,
		name = entry.name,
		size = UDim2.fromOffset(rect.w, rect.h),
		position = UDim2.fromOffset(rect.x, rect.y),
		order = entry.index,
		tilt = TILT[(entry.index - 1) % #TILT + 1],
	})
	local holder = shape.holder
	-- The face's stock edge, to give back when the card is no longer marked.
	local stroke = shape.face:FindFirstChildOfClass("UIStroke")
	local rest = if stroke
		then { color = stroke.Color, thickness = stroke.Thickness, alpha = stroke.Transparency }
		else nil

	local mark = Instance.new("Frame")
	mark.Name = "ShownMark"
	mark.BorderSizePixel = 0
	mark.BackgroundColor3 = Theme.state.focus
	mark.AnchorPoint = Vector2.new(0.5, 0)
	mark.Position = UDim2.new(0.5, 0, 1, 4)
	mark.Size = UDim2.new(0.6, 0, 0, 4)
	mark.Visible = false
	mark:SetAttribute("TempArt", "previewMark")
	mark.Parent = holder

	local hit = Instance.new("TextButton")
	hit.Name = "Pick"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 10
	hit.Parent = holder
	Focus.prepare(hit)
	Feel.wire({ hit = hit, holder = holder, shape = shape, straighten = true })
	local id = entry.id
	hit.MouseEnter:Connect(function()
		o.onInput("hover", id)
	end)
	hit.MouseLeave:Connect(function()
		o.onInput("leave", id)
	end)
	hit.SelectionGained:Connect(function()
		o.onInput("focus", id)
	end)
	hit.SelectionLost:Connect(function()
		o.onInput("blur", id)
	end)
	Controls.onActivated(hit, function()
		o.onInput("click", id)
	end)

	local veil: Frame? = nil
	local veilLine: string? = nil
	local stamped: string? = nil
	local stampFrame: Frame? = nil

	local function update(now: MonsterSelectView.RailEntry)
		-- Locked: the night veil with the lock and its line ("600 Coins", "Unlocks at Level 2").
		if now.owned then
			if veil then
				veil:Destroy()
				veil = nil
				veilLine = nil
			end
		else
			local line = now.lockLine or RosterView.LOCKED
			if veil and veilLine ~= line then
				veil:Destroy()
				veil = nil
			end
			if not veil then
				veil = Pieces.lockVeil(holder, line, rect.w)
				veilLine = line
			end
		end
		-- The edge: the marked card (picked / equipped) wears the selected edge.
		local marked = if o.marked then o.marked(now) else now.selected
		if marked then
			shape.setEdge(Theme.state.selected, 3)
		elseif stroke and rest then
			stroke.Color = rest.color
			stroke.Thickness = rest.thickness
			stroke.Transparency = rest.alpha
		else
			shape.setEdge(nil)
		end
		mark.Visible = now.shown
		-- The stamp, re-landed only when its words change.
		local spec = if now.owned and o.stamp then o.stamp(now) else nil
		local key = if spec then spec.text .. "|" .. spec.tone else nil
		if key ~= stamped then
			if stampFrame then
				stampFrame:Destroy()
				stampFrame = nil
			end
			stamped = key
			if spec then
				local made = Pieces.stamp({
					parent = holder,
					text = spec.text,
					tone = spec.tone :: any,
					size = math.max(12, math.floor(rect.w * 0.11)),
					icon = spec.icon :: any,
					position = UDim2.fromOffset(8, 4),
					lettering = true,
				})
				made.ZIndex = 9 -- over the doorway's face and window
				stampFrame = made
			end
		end
	end
	update(entry)
	return { id = id, holder = holder, hit = hit, update = update }
end

function RosterStrip.mount(o: Options): Strip
	local layout = o.layout
	local entries = o.entries
	local cards: { [string]: Card } = {}
	local edgeUp: GuiObject? = nil
	local edgeDown: GuiObject? = nil
	local alive = true

	local container: GuiObject? = nil
	local scroller: ScrollingFrame? = nil
	local content: GuiObject = o.parent

	local function build()
		if container then
			container:Destroy()
		end
		table.clear(cards)
		local size = o.size
		if layout.mode == "strip" then
			local frame = Instance.new("ScrollingFrame")
			frame.Name = o.name or "Roster"
			frame.BackgroundTransparency = 1
			frame.BorderSizePixel = 0
			frame.ScrollBarThickness = 0 -- a finger drag scrolls; nothing tiny to aim at
			frame.ScrollingDirection = Enum.ScrollingDirection.X
			frame.ScrollingEnabled = layout.scroll
			frame.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
			frame.AutomaticCanvasSize = Enum.AutomaticSize.None
			frame.CanvasSize = UDim2.fromOffset(layout.width + 2 * EDGE_PAD, 0)
			frame.Size = UDim2.fromOffset(size.X + 2 * EDGE_PAD, layout.height + 2 * EDGE_PAD)
			frame.Position = UDim2.fromOffset(-EDGE_PAD, -EDGE_PAD)
			frame.Selectable = false
			frame.Parent = o.parent
			scroller = frame
			local inner = Instance.new("Frame")
			inner.Name = "Cards"
			inner.BackgroundTransparency = 1
			inner.Position = UDim2.fromOffset(EDGE_PAD, EDGE_PAD)
			inner.Size = UDim2.fromOffset(layout.width, layout.height)
			inner.Parent = frame
			container = frame
			content = inner
		else
			local frame = Instance.new("Frame")
			frame.Name = o.name or "Roster"
			frame.BackgroundTransparency = 1
			frame.Size = UDim2.fromOffset(layout.width, layout.height)
			frame.Parent = o.parent
			scroller = nil
			container = frame
			content = frame
		end
		local made = container :: GuiObject
		made.SelectionGroup = true
		for _, entry in entries do
			local rect = layout.rects[entry.index]
			if rect then
				cards[entry.id] = makeCard(content, entry, rect, o)
			end
		end
	end

	local function link()
		local ids = MonsterSelectView.order()
		for _, id in ids do
			local card = cards[id]
			if not card then
				continue
			end
			local function target(direction: MonsterSelectView.Direction): GuiObject?
				local nextId = MonsterSelectView.neighbor(id, direction, layout.columns)
				local nextCard = if nextId then cards[nextId] else nil
				return if nextCard then nextCard.hit else nil
			end
			local hit = card.hit :: any
			hit.NextSelectionLeft = target("left")
			hit.NextSelectionRight = target("right")
			hit.NextSelectionUp = target("up") or edgeUp
			hit.NextSelectionDown = target("down") or edgeDown
		end
	end

	local function focused(): string?
		local selected = GuiService.SelectedObject
		for id, card in cards do
			if selected == card.hit then
				return id
			end
		end
		return nil
	end

	build()
	link()

	local function reveal(id: string): TextButton?
		local card = cards[id]
		local frame = scroller
		if card and frame then
			local left = card.holder.Position.X.Offset
			local width = card.holder.Size.X.Offset
			local view = frame.AbsoluteSize.X
			local at = frame.CanvasPosition.X
			if left - EDGE_PAD < at then
				frame.CanvasPosition = Vector2.new(math.max(0, left - EDGE_PAD), 0)
			elseif left + width + 3 * EDGE_PAD > at + view then
				frame.CanvasPosition = Vector2.new(left + width + 3 * EDGE_PAD - view, 0)
			end
		end
		return if card then card.hit else nil
	end

	local strip: Strip
	strip = {
		container = container :: GuiObject,
		cards = cards,
		hit = function(id: string)
			local card = cards[id]
			return if card then card.hit else nil
		end,
		update = function(next: { MonsterSelectView.RailEntry })
			entries = next
			for _, entry in next do
				local card = cards[entry.id]
				if card then
					card.update(entry)
				end
			end
		end,
		relayout = function(nextLayout: MonsterSelectView.Roster, size: Vector2)
			if not alive then
				return
			end
			local keep = focused()
			layout = nextLayout
			o.size = size
			build()
			strip.container = container :: GuiObject
			link()
			if keep and cards[keep] then
				Focus.start(cards[keep].hit)
			end
		end,
		link = function(up: GuiObject?, down: GuiObject?)
			edgeUp, edgeDown = up, down
			link()
		end,
		reveal = reveal,
		destroy = function()
			alive = false
			local gone = container
			if gone then
				gone:Destroy()
			end
		end,
	}
	return strip
end

return RosterStrip
