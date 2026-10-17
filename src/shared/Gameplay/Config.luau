--!strict
-- Gameplay tunables shared by every mode: movement, Dash, hit tiers, knockback, ragdoll and the
-- carried-objective transform. Values start from the proven greybox tuning
-- (greybox/shared/SimConfig.luau, kept equal by tests/Greybox.spec.luau) and stay TUNABLE.
-- Mode-specific pumpkin rules (grab range, throws, Lit Fuse, scoring) live in the mode config
-- (src/shared/Modes). Map-specific values (floor, out-of-bounds, spawns) come from the World the
-- simulation is started with. Replicated to clients, so nothing here is secret.

return table.freeze({
	SIM_FREQUENCY = Enum.StepFrequency.Hz60,

	-- Movement
	WALK_SPEED = 16,
	DASH_SPEED = 70,
	DASH_DURATION = 0.18,
	DASH_COOLDOWN = 1.2,

	-- Dash impacts (server-only detection)
	DASH_HIT_RADIUS = 3.5,
	DASH_HIT_MIN_FACING = 0.2,
	VICTIM_HIT_IMMUNITY = 0.5,
	DASH_HIT_RECOIL = 8,
	ATTACKER_STOPS_ON_HIT = false,
	-- Character bodies pass through each other; hits are logical (server spatial checks).
	CHARACTER_COLLISION = false,
	FORCE_OBJECTIVE_PREDICTION = true,
	HIT_STOP = 0.12, -- seconds between the server's hit decision and the knockback starting

	-- Knockback
	LIGHT_HORIZONTAL = 45,
	LIGHT_VERTICAL = 15,
	LIGHT_STUN = 0.3,
	LIGHT_PUSH_TIME = 0.15,
	HEAVY_HORIZONTAL = 55,
	HEAVY_VERTICAL = 40,
	RAGDOLL_DURATION = 0.75,
	-- FallingDown is handled by the Server Authority Animate module and measured the same ragdoll
	-- behaviour as Physics (which warned "Unhandled humanoid state").
	RAGDOLL_STATE = Enum.HumanoidStateType.FallingDown,
	ANTI_CHAIN = 0.6,
	STUCK_GRACE = 1.0,

	-- Carried objective. CARRY_OFFSET is the SpikeCarry attachment in HumanoidRootPart space; the
	-- presenter lifts the held pumpkin by PumpkinVisual.CARRY_LIFT (0.22), so the VISIBLE centre is
	-- the rig contract carry point (0, 5.5, -1.5) that every monster's art is validated against
	-- (docs/art/rig-contract.md §7; reconciled 2026-10-17, docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).
	-- The old greybox value (0, 4.5, 0) put it 0.78 lower and over the head, clipping tall heads.
	CARRY_OFFSET = Vector3.new(0, 5.28, -1.5),
	-- Where a released pumpkin starts (burst respawn; the throw origin uses 0.7 of it). Kept at the
	-- pre-reconcile value so throw and burst gameplay are unchanged.
	RELEASE_OFFSET = Vector3.new(0, 4.5, 0),
	CARRY_ATTACHMENT = "SpikeCarry", -- attachment on the root the carried pumpkin locks to

	-- Frozen gameplay body (rig contract): HumanoidDescription.new() values, the ones every
	-- greybox measurement used. Never built from a player avatar.
	TEMPLATE_SCALES = table.freeze({
		HeightScale = 1,
		WidthScale = 1,
		DepthScale = 1,
		HeadScale = 1,
		BodyTypeScale = 0.3,
		ProportionScale = 1,
	}),
})
