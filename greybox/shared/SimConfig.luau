--!strict
-- Greybox tuning values. Throwaway: every number here is a starting point to tune in playtests,
-- not a locked design constant.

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
	DASH_HIT_RADIUS = 3.5, -- spike measured ~3.9 effective reach at 4.0; tightened
	DASH_HIT_MIN_FACING = 0.2,
	VICTIM_HIT_IMMUNITY = 0.5,
	DASH_HIT_RECOIL = 8,
	ATTACKER_STOPS_ON_HIT = false,
	-- Character bodies pass through each other; hits are logical (server spatial checks).
	CHARACTER_COLLISION = false,
	FORCE_OBJECTIVE_PREDICTION = true,
	HIT_STOP = 0.12, -- seconds between the server's hit decision and the knockback starting

	-- Knockback
	LIGHT_HORIZONTAL = 45, -- spike's 35 gave a ~5 stud shove; felt subtle
	LIGHT_VERTICAL = 15,
	LIGHT_STUN = 0.3,
	LIGHT_PUSH_TIME = 0.15, -- forced push window; a single impulse is braked by the Humanoid
	HEAVY_HORIZONTAL = 55, -- spike's 70 launched ~49 studs; too far for the arena
	HEAVY_VERTICAL = 40,
	RAGDOLL_DURATION = 0.75,
	-- Humanoid state held during a ragdoll. The Server Authority default Animate module has no
	-- branch for Physics and warned "Unhandled humanoid state" on every ragdoll (server, plus
	-- the owning client on each resimulation). FallingDown is handled there (it stops the
	-- locomotion animations) and measured the same ragdoll behaviour as Physics.
	RAGDOLL_STATE = Enum.HumanoidStateType.FallingDown,
	ANTI_CHAIN = 0.6,
	CARRIER_KNOCK_MULT = 1.3,
	STUCK_GRACE = 1.0,

	-- Objective
	GRAB_RANGE = 7,
	GRAB_TIE_EPSILON = 0.05, -- studs; closer than this counts as an exact tie
	REGRAB_LOCKOUT = 0.6,
	PICKUP_PROTECTION = 0.8,
	THROW_SPEED_MIN = 45, -- spike's 60-110 threw the pumpkin off the arena
	THROW_SPEED_MAX = 80,
	THROW_ARC = 18,
	THROW_CHARGE_TIME = 0.8,
	THROWN_HIT_SPEED = 25,
	THROWN_HEAVY_CHARGE = 0.6,
	THROWN_HIT_RADIUS = 4,
	CARRY_OFFSET = Vector3.new(0, 4.5, 0),
	PUMPKIN_GROUND_DAMPING = 4, -- per second; a loose ball otherwise rolls off the map
	LOOSE_RESPAWN_TIME = 10, -- seconds a loose, untouched pumpkin may sit before respawning at home

	-- Keep the Pumpkin (minimum mode logic)
	FUSE_TIME = 9, -- seconds of holding to reach maximum heat
	FUSE_PERSIST = 3, -- seconds a released carrier keeps their heat for a self re-grab
	BURST_POP_UP = 45,
	BURST_POP_BACK = 12,
	BURST_NO_GRAB = 0.5, -- nobody can grab the pumpkin right after a burst
	BURST_LOCKOUT = 2.0, -- the carrier who burst waits longer to re-grab
	BURST_HEAVY = true, -- greybox question: is a heavy (ragdoll) burst better than a light one?
	SCORE_TARGET = 45, -- logged when reached; there's no round flow in the greybox
	CONTRIBUTION_WINDOW = 1.5, -- an ability used this recently "assisted" a possession gain

	-- Monster abilities (the four launch monsters). The Sim reads attacks from the production
	-- AttackCatalog (src/shared/Catalog); this mirror only feeds greybox client visuals and the test
	-- monster keys. tests/Greybox.spec.luau keeps it equal to the catalog.
	MONSTERS = { "wolf", "ghost", "witch", "skel" },
	ABILITIES = {
		wolf = { -- Pounce: hunter / initiator
			COOLDOWN = 7,
			WINDUP = 0.15,
			SPEED = 75,
			LIFT = 30,
			DURATION = 0.35,
			CARRIER_SPEED = 40,
			CARRIER_LIFT = 0,
			CARRIER_DURATION = 0.2,
			HIT_RADIUS = 4.5,
			HEAVY = true,
			CARRIER_HEAVY = false,
		},
		ghost = { -- Phase Glide: evasive thief / repositioner
			COOLDOWN = 6,
			DURATION = 0.6,
			SPEED = 35,
			HEAT_MULT = 2, -- fuse heats this much faster while a phased Ghost carries
		},
		witch = { -- Hex Gust: controller / space-maker
			COOLDOWN = 6,
			WINDUP = 0.2,
			RANGE = 12,
			HALF_ANGLE = 30, -- degrees, so a 60 degree cone
			PUMPKIN_NUDGE = 40,
			PUMPKIN_NUDGE_UP = 12,
		},
		skel = { -- Rattle Apart: scramble brawler / stubborn defender
			COOLDOWN = 8,
			DURATION = 0.5,
			RADIUS = 8,
		},
	},
})
