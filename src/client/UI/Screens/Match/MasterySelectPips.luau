--!strict
-- Monster Select's subtle Mastery indicator: ten tiny candles at the hero's feet, a flame on each
-- one lit for the monster shown (Ink/MasteryCandles.pips). Read from the player's own published
-- snapshot (SpkData.Mastery, Meta/MonsterMastery.snapshot) through UX/MasteryView; hidden until
-- it has arrived, never guessed. No numbers, no rewards, no attack choice: the detailed view is the
-- Locker's Mastery page. Mounted by Screens/Match/MonsterSelect (two hook calls).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MasteryView =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("MasteryView"))

local UI = script.Parent.Parent.Parent
local Session = require(UI.Session)
local MasteryCandles = require(UI:WaitForChild("Ink"):WaitForChild("MasteryCandles"))

local MasterySelectPips = {}

MasterySelectPips.WIDTH = 220 -- canvas px (about 130 × 18 pt on a phone's 0.6 fit)
MasterySelectPips.HEIGHT = 30

export type Mounted = { show: (monsterId: string) -> () }

-- The pips row along the bottom of `hero` (the hero frame Kit places from UX/UiLayout).
function MasterySelectPips.mount(hero: Frame): Mounted
	local pips = MasteryCandles.pips(hero, MasterySelectPips.WIDTH, MasterySelectPips.HEIGHT)
	pips.holder.AnchorPoint = Vector2.new(0.5, 1)
	pips.holder.Position = UDim2.new(0.5, 0, 1, -2)
	pips.holder.ZIndex = 6
	return {
		show = function(monsterId: string)
			pips.set(MasteryView.pips(Session.data(MasteryView.DATA_NAME), monsterId))
		end,
	}
end

return MasterySelectPips
