--!strict
-- Account level curve (docs/architecture/ECONOMY.md §4). Read by Profile/Progression, which owns
-- level-ups; Match/Eligibility and Routing read the LOCKED milestones through it.
--
-- XP to go from level L to L+1 is LEVEL_TABLE[L] for the table's levels, then
-- TAIL_BASE + TAIL_STEP * (L - 1), capped at TAIL_CAP.

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	-- Levels 1-4 are the Beginner phase (Level 5 graduates); 5-9 lead to the Ranked target.
	LEVEL_TABLE = { 300, 375, 450, 525, 700, 800, 900, 1000, 1100 },
	TAIL_BASE = 475, -- Level 10 costs 1150, continuing the table
	TAIL_STEP = 75,
	TAIL_CAP = 2500,
	MAX_LEVEL = 200,
	GRADUATION_LEVEL = 5, -- Beginner graduation
	RANKED_LEVEL = 10, -- Ranked unlock target

	STATUS = {
		LEVEL_TABLE = "BASELINE_CANDIDATE",
		TAIL_BASE = "BASELINE_CANDIDATE",
		TAIL_STEP = "TUNABLE",
		TAIL_CAP = "TUNABLE",
		MAX_LEVEL = "TUNABLE",
		GRADUATION_LEVEL = "LOCKED",
		RANKED_LEVEL = "LOCKED",
	},
})
