--!strict
-- FAST_TEST: a deliberately fast economy for development servers and smoke tests (simulation
-- only; never production). Levels and Mastery come quickly so late systems can be reached.
return {
	AccountProgression = { LEVEL_TABLE = { 60, 60, 60, 60, 120, 120, 120, 120, 120 } },
	MasteryConfig = { LEVEL_XP = { 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4200 } },
	PassConfig = { XP_PER_TIER = 100 },
}
