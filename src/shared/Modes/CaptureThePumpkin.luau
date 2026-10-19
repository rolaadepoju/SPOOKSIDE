--!strict
-- Capture the Pumpkin contract (docs/modes/CAPTURE_DESIGN.md). Two teams, up to 8 per team: each
-- team has a Hearth with a home pumpkin; steal the enemy pumpkin and carry it to your Hearth.
-- This module is tunables and shared vocabulary only. Gameplay reuses the shared carry, throw,
-- drop, hit tiers and pumpkin object; the objective state machine is Modes/CaptureObjective.
-- Values are TUNABLE starting points (owner directive overrides the design proposals).
-- All times are seconds.

export type TeamId = number -- 1 or 2; 0 is free-for-all elsewhere

export type OvertimeConfig = {
	enabled: boolean,
	duration: number, -- seconds; next capture wins (home requirement relaxed); then a draw
}

export type LastStandConfig = {
	enabled: boolean,
	duration: number, -- seconds, hard bound
}

return table.freeze({
	TEAM_COUNT = 2,
	TEAM_SIZE = 8,
	MIN_PLAYERS = 4, -- 2v2; ModeCatalog.minPlayers mirrors it
	MATCH_DURATION = 480,
	CAPTURES_TO_WIN = 3,
	-- Own pumpkin must be HOME (rearming counts) for a regulation capture. Relaxed in overtime.
	REQUIRE_HOME_TO_CAPTURE = true,
	CAPTURE_RADIUS = 8, -- studs, the Hearth circle (runtime zone check)
	LIT_FUSE = false, -- Lit Fuse is off in Capture

	-- Pumpkin timers.
	LOOSE_RETURN = 12, -- a loose pumpkin nobody grabs goes home after this
	CANDLE_TIME = 60, -- per away-run, from the steal; 0 disables. Never reset inside a run.
	CANDLE_WARNING = 10, -- seconds left when CandleWarning fires (presentation only)
	RETURN_TRAVEL = 1.25, -- wisp travel home; counts as away
	HOME_REARM = 3, -- locked after a return; counts as home
	CAPTURE_REARM = 6, -- locked after the pumpkin was captured; counts as home
	PICKUP_PROTECTION = 0.8, -- after any steal/pickup/catch: hits neither drop nor Jostle

	-- Jostle / Fumble: FUMBLE_HITS enemy light hits within FUMBLE_WINDOW drop the carrier.
	FUMBLE_HITS = 2,
	FUMBLE_WINDOW = 3.0,

	-- Overtime ladder: regulation 480 + Last Stand 30 + overtime 120 = 630 s hard maximum.
	LAST_STAND = table.freeze({ enabled = true, duration = 30 } :: LastStandConfig),
	OVERTIME = table.freeze({ enabled = true, duration = 120 } :: OvertimeConfig),

	-- Credit gates (anti-repetition). See CaptureObjective for each gate.
	STEAL_CREDIT_DISTANCE = 20, -- studs from the stand before the steal is credited
	RETURN_CREDIT_DISTANCE = 15, -- studs from the stand for a credited return
	STEAL_CREDIT_COOLDOWN = 15, -- one credited steal per player per this window
	CAPTURE_CREDIT_MIN_RUN = 3, -- a capture on a run younger than this scores but earns no credit
	ASSIST_MIN_HOLD = 2, -- a non-stealer carrier needs this hold time for a capture assist
	ASSIST_MIN_DISTANCE = 20, -- ...or to have moved the pumpkin this far
	MAX_CAPTURE_ASSISTS = 3,
	SELF_RELEASE_WINDOW = 10, -- no return credit this soon after a self-drop or disconnect
	PAIR_WINDOW = 45, -- a (giver, taker) pair may earn at most PAIR_LIMIT credits per window
	PAIR_LIMIT = 2,

	-- LEGACY: read only by the pre-rewrite API still used by SeasonsTeams/TeamModes specs
	-- (CaptureObjective.new(teamCount) shim). The state machine ignores them.
	RETURN_RULE = "touch" :: "touch" | "carry",
	DROPPED_AUTO_RETURN = 20,
})
