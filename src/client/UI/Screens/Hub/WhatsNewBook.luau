--!strict
-- What's New (Books id "whatsnew"): the launch panel on THE YARD and the Hub. Every word is
-- UX/WhatsNewView over query.hub; whether it opens by itself is Onboarding/WhatsNew (the server).
-- Midnight Paper & Ink: the Books night sheet holding taped paper cards, the Season 1 card first
-- and largest on candle paper, then one short card per feature with its inked icon. A card's
-- button opens an existing book through Books (which still applies its own rules); PLAY at the
-- bottom closes the panel and presses the Hub's own PLAY. Closing it any way (the seal, B, PLAY,
-- a card's button) is the dismissal the server records once. Built per open: no per-frame work.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local WhatsNewView = require(UX:WaitForChild("WhatsNewView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)

local WhatsNewBook = {}

export type Hooks = {
	state: { [string]: any }?,
	variant: "hub" | "yard",
	go: (target: string) -> (), -- opens a book (Books.open): a WhatsNewView.Target
	play: (() -> ())?, -- the Hub's PLAY press
	close: () -> (),
}

local HERO_HEIGHT = 214
local CARD_HEIGHT = 118
local ICON = 40
local BUTTON_WIDTH = 150

local function card(parent: Instance, c: WhatsNewView.Card, order: number, hooks: Hooks)
	local hero = c.hero == true
	local shape = Shapes.new({
		kind = "slip",
		material = if hero then "candle" else "paperRaised",
		parent = parent,
		size = UDim2.new(1, -8, 0, if hero then HERO_HEIGHT else CARD_HEIGHT),
		name = "Card_" .. c.id,
		plate = if hero then "m" else "s",
		padding = if hero then 16 else 12,
		order = order,
	})
	local icon =
		Icons.new(c.icon :: any, if hero then 52 else ICON, shape.content, Theme.text.onPaper)
	icon.Position = UDim2.fromOffset(0, 2)
	local buttonRoom = if c.button then BUTTON_WIDTH + 12 else 0
	local column = Instance.new("Frame")
	column.Name = "Text"
	column.BackgroundTransparency = 1
	local left = (if hero then 52 else ICON) + 14
	column.Position = UDim2.fromOffset(left, 0)
	column.Size = UDim2.new(1, -(left + buttonRoom), 1, 0)
	column.Parent = shape.content
	Pieces.list(column, 2, false).VerticalAlignment = Enum.VerticalAlignment.Top
	Type.label({
		parent = column,
		text = c.kicker,
		role = Theme.type.kicker,
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, 0, 0, 18),
		order = 1,
	})
	Type.label({
		parent = column,
		text = c.title,
		role = if hero then Theme.type.title else Theme.type.section,
		color = Theme.text.onPaper,
		scaled = true,
		box = UDim2.new(1, 0, 0, if hero then 40 else 26),
		order = 2,
	})
	Type.label({
		parent = column,
		text = c.line,
		role = Theme.type.caption,
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, 0, 0, 18),
		order = 3,
	})
	if c.extra then
		Type.label({
			parent = column,
			text = c.extra,
			role = Theme.type.compact,
			color = Theme.text.onPaper,
			scaled = true,
			box = UDim2.new(1, 0, 0, 24),
			order = 4,
			name = "Extra",
		})
	end
	local button = c.button
	if not button then
		return
	end
	local target = button.target
	Controls.button({
		parent = shape.content,
		text = button.label,
		style = if hero then "candle" else "paper",
		small = true,
		size = UDim2.fromOffset(BUTTON_WIDTH, 48),
		position = UDim2.fromScale(1, 0.5),
		anchor = Vector2.new(1, 0.5),
		name = "Go_" .. c.id,
		onClick = function()
			hooks.close()
			hooks.go(target)
		end,
	})
end

-- Fills the Books sheet `body`. Returns PLAY, where controller focus starts (the cards' buttons
-- are above it).
function WhatsNewBook.fill(body: ScrollingFrame, hooks: Hooks): GuiObject
	local view = WhatsNewView.build(hooks.state, Session.serverNow(), hooks.variant)
	Pieces.list(body, 12, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = body
	for index, c in view.cards do
		card(body, c, index, hooks)
	end
	local play = hooks.play
	local primary = Controls.button({
		parent = body,
		text = view.primary,
		style = "candle",
		size = UDim2.fromOffset(260, 60),
		order = #view.cards + 1,
		name = "Play",
		onClick = function()
			hooks.close()
			if play then
				play()
			end
		end,
	})
	return primary.button
end

return WhatsNewBook
