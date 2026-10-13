--!strict
-- Third-person camera rules (CROSS_PLATFORM_REQUIREMENTS.md §3). Third person only: the minimum
-- zoom keeps the camera behind the character, and the maximum is the same on every platform so no
-- device gets a tactical view advantage. Values are TUNABLE; the rules are LOCKED.

return table.freeze({
	-- Zoom (studs from the character). MIN > 0 means first person is impossible.
	MIN_ZOOM = 8,
	DEFAULT_ZOOM = 14,
	MAX_ZOOM = 22,

	-- Framing: behind and above the character, slightly over the shoulder.
	PIVOT_HEIGHT = 3.5,
	SHOULDER_OFFSET = 1.25,
	FIELD_OF_VIEW = 70,
	-- Restrained Ink Snap punch; scaled by the player's Camera Shake setting, removed by Reduced
	-- Camera Motion.
	MAX_FOV_PUNCH = 4,

	-- Wall handling: the camera pulls in front of occluders instead of seeing through them.
	OCCLUSION_PADDING = 0.6,

	-- Default look sensitivity per input type (multiplied by the player's setting).
	SENSITIVITY = table.freeze({
		keyboard = 1.0, -- mouse
		gamepad = 1.0, -- right stick
		touch = 1.0, -- drag on free screen area
	}),
})
