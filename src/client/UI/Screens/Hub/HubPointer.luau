--!strict
-- The Hub first-visit pointer (UX/HubPointerView, rules Onboarding/HubPointer). After the
-- graduation welcome, one small paper card at a time points at PLAY, the Locker and Shop, and
-- Rewards, with a candle ring round the thing it means. Next / Got it walks the three; Skip (or B
-- on a controller) ends it at once. Either way the end is reported once (hub.pointerSeen) and the
-- server records it, so it is never offered again. Display only: the client decides nothing.
--
-- It is never modal: no scrim, nothing registered as a modal, and PLAY, the tabs and the seals
-- stay live under and beside it. It steps aside (hidden, not finished) whenever a book, the shop,
-- the mode card or Settings is open, and while the route is not the Hub (a round). Touch: buttons
-- are the standard Ink button size. Controller: focus goes to Next on each step and back to PLAY
-- when it ends. Reduced Motion: Ink/Motion enters the card without travel; the ring never pulses.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HubPointerView = require(Shared:WaitForChild("UX"):WaitForChild("HubPointerView"))
local UiLayout = require(Shared:WaitForChild("UX"):WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Motion = require(Ink.Motion)

local HubPointer = {}

local CARD_NAME = "HubPointerCard"
local RING_NAME = "HubPointerRing"
local RING_PAD = 8
local SKIP_ACTION = "SpooksideHubPointerSkip"

export type Hooks = {
	root: Frame,
	-- The control a target stands for (nil while it is not built or not on screen).
	target: (HubPointerView.TargetId) -> GuiObject?,
	-- Whether the Hub chrome is the route (false in a round) and whether anything modal is open.
	hubChrome: () -> boolean,
	modalOpen: () -> boolean,
	-- Where controller focus returns when the sequence ends.
	home: () -> GuiObject?,
}

local hooks: Hooks? = nil
local offered = false
local finished = false -- ended this session (the server write may still be in flight)
local state = HubPointerView.start()
local card: Frame? = nil
local ring: Frame? = nil
local nextButton: Controls.Button? = nil
local pieces: { [string]: TextLabel } = {}
local lastAvoid: { UiLayout.Rect } = {}
local lastCanvas: UiLayout.Canvas? = nil
local bound = false

local function bindSkip(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		ContextActionService:BindAction(SKIP_ACTION, function(_, inputState: Enum.UserInputState)
			if inputState == Enum.UserInputState.Begin and not finished then
				HubPointer.skip()
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction(SKIP_ACTION)
	end
end

local function destroy()
	bindSkip(false)
	if card then
		card:Destroy()
		card = nil
	end
	if ring then
		ring:Destroy()
		ring = nil
	end
	nextButton = nil
	pieces = {}
end

-- The candle ring round the current step's targets (their union), or hidden if none is on screen.
local function placeRing()
	local api = hooks
	if not api or not ring then
		return
	end
	local step = HubPointerView.step(state)
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, id in step.targets do
		local object = api.target(id)
		if object and object.Parent and object.AbsoluteSize.X > 0 then
			local origin = object.AbsolutePosition - api.root.AbsolutePosition
			minX = math.min(minX, origin.X)
			minY = math.min(minY, origin.Y)
			maxX = math.max(maxX, origin.X + object.AbsoluteSize.X)
			maxY = math.max(maxY, origin.Y + object.AbsoluteSize.Y)
		end
	end
	if minX == math.huge then
		ring.Visible = false
		return
	end
	ring.Visible = true
	ring.Position = UDim2.fromOffset(minX - RING_PAD, minY - RING_PAD)
	ring.Size = UDim2.fromOffset(maxX - minX + RING_PAD * 2, maxY - minY + RING_PAD * 2)
end

local function placeCard()
	local frame = card
	local canvas = lastCanvas
	if not frame or not canvas then
		return
	end
	local rect = HubPointerView.cardRect(canvas, lastAvoid)
	frame.AnchorPoint = Vector2.zero
	frame.Position = UDim2.fromOffset(rect.x, rect.y)
	frame.Size = UDim2.fromOffset(rect.w, rect.h)
end

local function render()
	local step = HubPointerView.step(state)
	if pieces.title then
		pieces.title.Text = step.title
		pieces.line.Text = step.line
		pieces.progress.Text = HubPointerView.progressLabel(state)
	end
	if nextButton then
		nextButton.setText(HubPointerView.buttonLabel(state))
	end
	placeRing()
end

local function report()
	task.spawn(function()
		for attempt = 1, 2 do
			local result = Session.request("hub.pointerSeen", {})
			-- Recorded, or the server says there is nothing to record (already seen): done.
			if result.ok or result.code == "NOT_AVAILABLE_HERE" or attempt == 2 then
				return
			end
			task.wait(3)
		end
	end)
end

local function finish(outcome: HubPointerView.Outcome)
	if finished then
		return
	end
	finished = true
	state = if outcome == "skipped" then HubPointerView.skip(state) else state
	local home = if hooks then hooks.home() else nil
	local hadFocus = nextButton ~= nil and GuiService.SelectedObject == nextButton.button
	destroy()
	if hadFocus and home then
		Focus.select(home)
	end
	report()
end

function HubPointer.skip()
	if finished then
		return
	end
	state = HubPointerView.skip(state)
	finish("skipped")
end

local function advance()
	if finished then
		return
	end
	state = HubPointerView.advance(state)
	if state.finished then
		finish(state.finished)
		return
	end
	render()
	if nextButton and Focus.directional() then
		Focus.select(nextButton.button)
	end
end

local function build()
	local api = hooks
	if not api or card then
		return
	end
	local shape = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = api.root,
		size = UDim2.fromOffset(HubPointerView.CARD_MAX_W, HubPointerView.CARD_H),
		name = CARD_NAME,
		plate = "s",
		padding = 12,
		zIndex = 30,
	})
	card = shape.holder
	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, 0, 1, -50)
	text.Parent = shape.content
	Pieces.list(text, 2, false).VerticalAlignment = Enum.VerticalAlignment.Top
	pieces.progress = Type.label({
		parent = text,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onPaperSecondary,
		name = "Progress",
		order = 1,
	})
	pieces.title = Type.label({
		parent = text,
		text = "",
		role = Theme.type.compact,
		color = Theme.text.onPaper,
		scaled = true,
		box = UDim2.new(1, 0, 0, 24),
		name = "Title",
		order = 2,
	})
	pieces.line = Type.label({
		parent = text,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onPaperSecondary,
		wrap = true,
		name = "Line",
		order = 3,
	})
	local nextControl = Controls.button({
		parent = shape.content,
		text = HubPointerView.NEXT,
		style = "candle",
		small = true,
		size = UDim2.fromOffset(140, 44),
		position = UDim2.fromScale(0, 1),
		anchor = Vector2.new(0, 1),
		name = "Next",
		onClick = advance,
	})
	local skip = Controls.button({
		parent = shape.content,
		text = HubPointerView.SKIP,
		style = "paper",
		small = true,
		size = UDim2.fromOffset(110, 44),
		position = UDim2.new(0, 152, 1, 0),
		anchor = Vector2.new(0, 1),
		name = "Skip",
		onClick = HubPointer.skip,
	})
	nextControl.button.NextSelectionRight = skip.button
	skip.button.NextSelectionLeft = nextControl.button
	nextButton = nextControl
	-- A calm ring round what the card means. TEMP: a plain candle outline until the authored mat
	-- (Ink/Focus.mat's art) is uploaded.
	local mark = Instance.new("Frame")
	mark.Name = RING_NAME
	mark.BackgroundTransparency = 1
	mark.ZIndex = 29
	mark.Active = false
	mark:SetAttribute("TempArt", "pointerRing")
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.state.focus
	edge.Thickness = 3
	edge.Parent = mark
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = mark
	mark.Parent = api.root
	ring = mark
	Motion.enter(shape.holder, Vector2.new(0, 16), Theme.motion.toastIn)
	placeCard()
	render()
	bindSkip(true)
	if Focus.directional() then
		Focus.select(nextControl.button)
	end
end

function HubPointer.init(api: Hooks)
	hooks = api
end

-- Offered and not yet finished or skipped: What's New waits for it.
function HubPointer.pending(): boolean
	return offered and not finished
end

-- Called on every Hub refresh with query.hub's `arrival.hubPointer` (nil on the Yard).
function HubPointer.sync(offer: any)
	offered = typeof(offer) == "table" and offer.show == true
	HubPointer.update()
end

-- Shows or hides the card for the current facts. Cheap and idempotent: called on refresh, when
-- the route or a book changes, and on the Hub's one-second tick.
function HubPointer.update()
	local api = hooks
	if not api then
		return
	end
	local show = HubPointerView.visible({
		offered = offered,
		finished = finished,
		hubChrome = api.hubChrome(),
		modalOpen = api.modalOpen(),
	})
	if show then
		build()
		if ring then
			placeRing() -- the targets may have moved (a layout pass, a rotated tab)
		end
	elseif card then
		destroy() -- stepping aside: the step is kept, nothing is reported
	end
end

-- From the Hub's layout pass: the HUD rects the card must not cover.
function HubPointer.place(canvas: UiLayout.Canvas, avoid: { UiLayout.Rect })
	lastCanvas = canvas
	lastAvoid = avoid
	placeCard()
	placeRing()
end

return HubPointer
