--!strict
-- Capture the Pumpkin contract (docs/architecture/MODES_AND_MATCH_FLOW.md §4). 16 players, 8v8:
-- each team has a base with a home pumpkin; steal the enemy pumpkin and carry it to your base.
-- This module is tunables and shared vocabulary only. Gameplay reuses the shared carry, throw,
-- drop, hit tiers and pumpkin object; the objective state machine is Modes/CaptureObjective.
-- Values are TUNABLE starting points; rules marked UNRESOLVED stay switchable here.

export type TeamId = number -- 1 or 2; 0 is free-for-all elsewhere

export type OvertimeConfig = {
	enabled: boolean,
	duration: number, -- seconds; next capture wins
}

return table.freeze({
	TEAM_COUNT = 2,
	TEAM_SIZE = 8,
	MATCH_DURATION = 600,
	CAPTURES_TO_WIN = 3,
	-- UNRESOLVED (MODES_AND_MATCH_FLOW.md §4): own pumpkin must be home to score. Likely yes.
	REQUIRE_HOME_TO_CAPTURE = true,
	-- UNRESOLVED: "touch" returns a dropped home pumpkin instantly; "carry" needs it carried home.
	RETURN_RULE = "touch" :: "touch" | "carry",
	DROPPED_AUTO_RETURN = 20, -- seconds a dropped pumpkin waits before returning home
	CAPTURE_RADIUS = 8,
	-- UNRESOLVED whether Lit Fuse applies to carried flags.
	LIT_FUSE = false,
	OVERTIME = table.freeze({ enabled = true, duration = 120 } :: OvertimeConfig),
})
