--!strict
-- Camera tunables (CROSS_PLATFORM_REQUIREMENTS.md §3), the one place they live. Third person only:
-- the gameplay shoulder camera has no zoom, and the standard camera (Roblox's own, in the Hub
-- plaza) is held between MIN_ZOOM and MAX_ZOOM on every platform, so no device gets a tactical
-- view and nobody slips into first person. Values are TUNABLE; the rules are LOCKED.
--
-- Read by the shoulder camera (client Camera/ShoulderCamera through Shared/Input/CameraRig), the
-- camera controller (Controllers/CameraController), the comfort settings' ranges
-- (ControlSettings) and the presentation's FOV punch (Presentation/Effects). Studs, degrees and
-- seconds unless a name says otherwise.

return table.freeze({
	-- Standard camera zoom limits (and the CameraZoom setting's range). MIN > 0: no first person.
	MIN_ZOOM = 8,
	DEFAULT_ZOOM = 14,
	MAX_ZOOM = 22,

	-- Shoulder camera framing: behind and slightly right of the gameplay body, the body clearly
	-- visible left of centre, the crosshair line parallel to the camera's look (the aim every
	-- throw and aimed attack reads through Player:GetCameraState).
	FIELD_OF_VIEW = 72,
	PIVOT_HEIGHT = 1.9, -- above the HumanoidRootPart centre: head height on the frozen body
	SHOULDER_OFFSET = 1.75, -- right of the pivot, in camera space (Roblox's shift-lock offset)
	DISTANCE = 10.5, -- behind the shoulder point in open space
	DEFAULT_PITCH = -10, -- degrees; negative looks down. Where a fresh body's camera starts
	MIN_PITCH = -65, -- furthest the camera looks down
	MAX_PITCH = 40, -- furthest it looks up (the ground pulls it in before it goes under)
	PIVOT_Y_SMOOTH = 0.06, -- seconds; jumps and landings ease vertically, horizontal stays exact
	SNAP_DISTANCE = 24, -- the pivot jumping further in one frame (spawn, out of bounds) cuts

	-- Collision. The camera mirrors the rules the maps are authored against (Maps/MapVisuals):
	-- opaque collidable parts (kit occluders, terrain) stop it; characters, the pumpkin and
	-- see-through parts (invisible layout colliders) never do; nothing without collision does.
	OCCLUSION_PADDING = 0.6, -- radius of the camera's collision sphere
	SEE_THROUGH = 0.25, -- total transparency from which a collidable part never blocks
	MAX_PIERCE = 6, -- see-through parts one cast passes before it stops anyway
	RELAX_SPEED = 16, -- studs per second the camera eases back out (it pulls in at once)

	-- Look input before the player's settings (ControlSettings.lookSensitivity) and Roblox's own
	-- camera sensitivity (UserGameSettings). Mouse and touch in radians per pixel moved, the stick
	-- in radians per second at full deflection; pitch is a little slower than yaw on every device.
	MOUSE_RADIANS_PER_PIXEL = 0.0065,
	TOUCH_RADIANS_PER_PIXEL = 0.012,
	STICK_YAW_SPEED = 3.6,
	STICK_PITCH_SPEED = 2.4,
	STICK_CURVE = 2, -- response exponent after the deadzone: fine control near centre
	PITCH_SCALE = 0.8, -- mouse and touch vertical turn relative to horizontal
	RELOCK_SETTLE_FRAMES = 2, -- mouse deltas dropped after the cursor locks again (no jolt)

	-- Restrained Ink Snap punch; scaled by the player's Camera Shake setting, removed by Reduced
	-- Camera Motion.
	MAX_FOV_PUNCH = 4,

	-- Default look sensitivity per input type (multiplied by the player's setting).
	SENSITIVITY = table.freeze({
		keyboard = 1.0, -- mouse
		gamepad = 1.0, -- right stick
		touch = 1.0, -- drag on free screen area
	}),
})
