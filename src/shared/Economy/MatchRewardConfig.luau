--!strict
-- The official match reward formula's numbers (docs/architecture/ECONOMY.md §5). Read by
-- Match/MatchRewards:
--
--   XP    = (BASE_XP x time x engagement + placement + objective) x (Ranked ? RANKED_XP_MULT : 1)
--   Coins =  ROUND_COMPLETE_COINS x time + BASE_COINS x time x engagement + placement coins
--            + WIN_BONUS_COINS (1st place) + objective XP x OBJECTIVE_COINS_PER_XP
--
-- ROUND_COMPLETE_COINS is the completion floor: a flat, skill-blind amount for finishing a round
-- as an ACTIVE participant, scaled only by the share of the match played. Idle / AFK players never
-- reach this formula (Match/Eligibility pays nothing unless participation == "active"), and
-- the floor never rises or falls with performance (no rubber-banding by skill).
--
-- Raw attack counts are never an input; every objective term is capped.

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	BASE_XP = 60,
	ROUND_COMPLETE_COINS = 12,
	BASE_COINS = 10,
	-- 1: participation scales with the share of the match played (join-in-progress, leavers).
	TIME_SCALED = 1,
	-- Engagement: FLOOR..1 from distinct actions (each counted up to its cap); FULL points is full.
	-- Possession counts one point per POSSESSION_PER_POINT seconds. Hits count at most once, so
	-- attack spam alone never reaches full engagement.
	ENGAGEMENT = {
		FLOOR = 0.25,
		FULL = 3,
		POSSESSION_PER_POINT = 5,
		CAPS = {
			grabs = 2,
			steals = 2,
			forcedDrops = 2,
			recoveries = 2,
			chargedThrows = 2,
			possession = 2,
			impacts = 1,
		},
	},
	-- Placement on the 16-slot curve (smaller lobbies map by relative position).
	PLACEMENT_XP = { 60, 45, 36, 29, 23, 18, 14, 11, 8, 6, 4, 2, 0, 0, 0, 0 },
	PLACEMENT_COINS = { 18, 14, 11, 9, 8, 7, 5, 4, 3, 2, 1, 0, 0, 0, 0, 0 },
	WIN_BONUS_COINS = 6, -- modest extra for 1st place on top of the placement curve
	-- Objective: possession seconds, steals, recoveries and forced drops, capped per match.
	XP_PER_POSSESSION_SECOND = 1,
	XP_PER_STEAL = 6,
	XP_PER_RECOVERY = 3,
	XP_PER_FORCED_DROP = 4,
	-- Capture the Pumpkin credit (already filtered by the rules' anti-farm gates).
	XP_PER_CAPTURE = 10,
	XP_PER_ASSIST = 3,
	OBJECTIVE_XP_CAP = 80,
	OBJECTIVE_COINS_PER_XP = 0.2,
	RANKED_XP_MULT = 1.15, -- Ranked plays a little longer and harder (never Premium)

	STATUS = {
		BASE_XP = "BASELINE_CANDIDATE",
		-- PROPOSED: completion floor added with the locked launch economy (600-Coin monsters).
		ROUND_COMPLETE_COINS = "PROPOSED",
		BASE_COINS = "PROPOSED", -- was 20 (BASELINE_CANDIDATE); engagement share moved into the floor
		TIME_SCALED = "BASELINE_CANDIDATE",
		ENGAGEMENT = "BASELINE_CANDIDATE",
		PLACEMENT_XP = "BASELINE_CANDIDATE",
		PLACEMENT_COINS = "PROPOSED", -- was 25,18,14,11,9,7,5,4,3,2,1,0...
		WIN_BONUS_COINS = "PROPOSED",
		XP_PER_POSSESSION_SECOND = "BASELINE_CANDIDATE",
		XP_PER_STEAL = "BASELINE_CANDIDATE",
		XP_PER_RECOVERY = "BASELINE_CANDIDATE",
		XP_PER_FORCED_DROP = "BASELINE_CANDIDATE",
		XP_PER_CAPTURE = "PROPOSED",
		XP_PER_ASSIST = "PROPOSED",
		OBJECTIVE_XP_CAP = "BASELINE_CANDIDATE",
		OBJECTIVE_COINS_PER_XP = "BASELINE_CANDIDATE",
		RANKED_XP_MULT = "TUNABLE",
	},
})
