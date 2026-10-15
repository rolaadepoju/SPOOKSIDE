--!strict
-- Keep the Pumpkin tunables (docs/architecture/MODES_AND_MATCH_FLOW.md §3). Mechanics live in
-- the shared pumpkin modules; this table only holds numbers.
--
-- Every value starts from the proven greybox tuning (greybox/shared/SimConfig.luau) or is a new
-- TUNABLE starting point marked below. The greybox was tuned for small lobbies; nothing here is
-- final 16-player balance.

return table.freeze({
	-- Match (new, TUNABLE). Timer-based (decision 2026-10-14): hold the pumpkin to earn points;
	-- when time runs out the highest score wins. There is no score cap: no score ends the round.
	MATCH_DURATION = 240, -- seconds

	-- Grab and carry (greybox)
	GRAB_RANGE = 7,
	GRAB_TIE_EPSILON = 0.05,
	REGRAB_LOCKOUT = 0.6,
	PICKUP_PROTECTION = 0.8,
	CARRIER_KNOCK_MULT = 1.3,

	-- Throw (greybox)
	THROW_SPEED_MIN = 45,
	THROW_SPEED_MAX = 80,
	THROW_ARC = 18,
	THROW_CHARGE_TIME = 0.8,
	THROWN_HIT_SPEED = 25,
	THROWN_HEAVY_CHARGE = 0.6, -- charge at which a thrown pumpkin hits heavy
	THROWN_HIT_RADIUS = 4,

	-- Loose pumpkin (greybox)
	PUMPKIN_GROUND_DAMPING = 4,
	LOOSE_RESPAWN_TIME = 10,

	-- Lit Fuse (greybox)
	FUSE_TIME = 9,
	FUSE_PERSIST = 3,
	BURST_POP_UP = 45,
	BURST_POP_BACK = 12,
	BURST_NO_GRAB = 0.5,
	BURST_LOCKOUT = 2.0,
	BURST_HEAVY = true,

	-- Out of bounds (greybox)
	OOB_STUN = 0.8,

	-- Objective stats (new, TUNABLE; see Pumpkin/PossessionTracker)
	STEAL_WINDOW = 3,
	RECOVERY_IDLE = 4,
	CHARGED_THROW = 0.6,
	CONTRIBUTION_WINDOW = 1.5, -- greybox: an ability this recent "assisted" a possession gain
})
