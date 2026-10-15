--!strict
-- SLOW_PROGRESSION: levels, Mastery and the Battle Pass about 30% slower than the baseline
-- candidate (simulation only), to show the cost of a slower economy for casual players.
return {
	AccountProgression = {
		LEVEL_TABLE = { 390, 490, 585, 680, 910, 1040, 1170, 1300, 1430 },
		TAIL_BASE = 820,
		TAIL_CAP = 3250,
	},
	MasteryConfig = { LEVEL_XP = { 650, 1625, 2925, 4550, 6500, 9750, 13650, 18850, 26000, 36400 } },
	PassConfig = { XP_PER_TIER = 2350 },
}
