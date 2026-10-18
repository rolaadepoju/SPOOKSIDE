--!strict
-- Monster Select's subtle Mastery indicator: ten tiny candles at the hero's feet, a flame on each
-- one lit for the monster shown (Ink/MasteryCandles.pips), and a one-line caption above them
-- ("Mastery · 3 of 10 candles lit"). Read from the player's own published snapshot
-- (SpkData.Mastery, Meta/MonsterMastery.snapshot) through UX/MasteryView; hidden until it has
-- arrived, never guessed. No XP numbers, no rewards, no attack choice: the detailed view is the
-- Locker's Mastery page. Mounted by Screens/Match/MonsterSelect (two hook calls).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MasteryView =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("MasteryView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local MasteryCandles = require(Ink:WaitForChild("MasteryCandles"))
local Type = require(Ink:WaitForChild("Type"))

local MasterySelectPips = {}

MasterySelectPips.WIDTH = 220 -- canvas px (about 130 × 18 pt on a phone's 0.6 fit)
MasterySelectPips.HEIGHT = 30
MasterySelectPips.CAPTION_HEIGHT = 20

export type Mounted = { show: (monsterId: string) -> (), holder: GuiObject }

-- The pips row along the bottom of `hero` (the hero frame Kit places from UX/UiLayout), with the
-- caption right above it.
function MasterySelectPips.mount(hero: Frame): Mounted
	local pips = MasteryCandles.pips(hero, MasterySelectPips.WIDTH, MasterySelectPips.HEIGHT)
	pips.holder.AnchorPoint = Vector2.new(0.5, 1)
	pips.holder.Position = UDim2.new(0.5, 0, 1, -2)
	pips.holder.ZIndex = 6
	local caption = Type.label({
		parent = hero,
		text = "",
		role = Theme.type.caption,
		size = 13,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, MasterySelectPips.CAPTION_HEIGHT),
		position = UDim2.new(
			0,
			0,
			1,
			-(MasterySelectPips.HEIGHT + MasterySelectPips.CAPTION_HEIGHT)
		),
		name = "MasteryCaption",
		shadow = true,
		zIndex = 6,
	})
	return {
		holder = pips.holder,
		show = function(monsterId: string)
			local shown = MasteryView.pips(Session.data(MasteryView.DATA_NAME), monsterId)
			pips.set(shown)
			caption.Text = if shown then "Mastery · " .. shown.label else ""
		end,
	}
end

return MasterySelectPips
