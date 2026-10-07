--!strict
-- Spike tuning values. Throwaway: these are starting points to tune in the greybox.

return table.freeze({
	SIM_FREQUENCY = Enum.StepFrequency.Hz60,

	-- Arena
	ARENA_ORIGIN = Vector3.new(1400, 60, 0),
	ARENA_SIZE = Vector3.new(120, 2, 120),
	OOB_DEPTH = 40, -- studs below the arena floor before a reset
	OOB_STUN = 0.8,

	-- Movement
	WALK_SPEED = 16,
	DASH_SPEED = 70,
	DASH_DURATION = 0.18,
	DASH_COOLDOWN = 1.2,

	-- Dash impacts (server-only detection)
	DASH_HIT_RADIUS = 4,
	DASH_HIT_MIN_FACING = 0.2,
	VICTIM_HIT_IMMUNITY = 0.5,
	DASH_HIT_RECOIL = 8,
	ATTACKER_STOPS_ON_HIT = false,
	-- Character bodies pass through each other; hits are logical (server spatial checks).
	CHARACTER_COLLISION = false,
	FORCE_OBJECTIVE_PREDICTION = true,
	HIT_STOP = 0.12, -- seconds between the server's hit decision and the knockback starting

	-- Knockback
	LIGHT_HORIZONTAL = 35,
	LIGHT_VERTICAL = 15,
	LIGHT_STUN = 0.3,
	LIGHT_PUSH_TIME = 0.15, -- forced push window; a single impulse is braked by the Humanoid
	HEAVY_HORIZONTAL = 70,
	HEAVY_VERTICAL = 45,
	RAGDOLL_DURATION = 0.75,
	ANTI_CHAIN = 0.6,
	CARRIER_KNOCK_MULT = 1.3,
	STUCK_GRACE = 1.0,

	-- Objective
	GRAB_RANGE = 7,
	GRAB_TIE_EPSILON = 0.05, -- studs; closer than this counts as an exact tie
	REGRAB_LOCKOUT = 0.6,
	PICKUP_PROTECTION = 0.8,
	THROW_SPEED_MIN = 60,
	THROW_SPEED_MAX = 110,
	THROW_ARC = 18,
	THROW_CHARGE_TIME = 0.8,
	THROWN_HIT_SPEED = 25,
	THROWN_HEAVY_CHARGE = 0.6,
	THROWN_HIT_RADIUS = 4,
	CARRY_OFFSET = Vector3.new(0, 4.5, 0),
})
