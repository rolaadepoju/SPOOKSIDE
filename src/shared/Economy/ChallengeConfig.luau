--!strict
-- Challenge difficulty classes (docs/architecture/ECONOMY.md §10). Every challenge in
-- Challenges/ChallengeCatalog belongs to one class; its period, reward and Battle Pass XP come
-- from the class, so difficulty and payout can never drift apart per challenge.
--
-- Each day a player gets one challenge of each daily class; each week WEEKLY_COUNT weekly ones.
-- Targets are set so that (in the simulations) a casual player usually finishes the easy daily in
-- one short session and the hard daily is a goal for a longer one. Monster-specific challenges are
-- picked with MONSTER_WEIGHT (others weigh 1), so a player is rarely asked to leave their monster.

local RewardLedger = require(script.Parent.Parent.Profile.RewardLedger)
local Tuning = require(script.Parent.Tuning)

export type ClassId = "easyDaily" | "normalDaily" | "hardDaily" | "weekly"

export type Class = {
	period: "daily" | "weekly",
	count: number, -- active per period
	rewards: RewardLedger.Rewards,
}

local CLASSES: { [string]: Class } = {
	easyDaily = { period = "daily", count = 1, rewards = { coins = 25, xp = 40 } },
	normalDaily = { period = "daily", count = 1, rewards = { coins = 40, xp = 60 } },
	hardDaily = { period = "daily", count = 1, rewards = { coins = 60, xp = 90 } },
	weekly = { period = "weekly", count = 3, rewards = { coins = 150, xp = 250 } },
}

return Tuning.deepFreeze({
	CLASSES = CLASSES,
	MONSTER_WEIGHT = 0.25,

	STATUS = {
		CLASSES = "BASELINE_CANDIDATE",
		MONSTER_WEIGHT = "BASELINE_CANDIDATE",
	},
})
