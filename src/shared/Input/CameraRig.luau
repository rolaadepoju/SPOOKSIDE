--!strict
-- The shoulder camera's math, pure and in plain numbers (the client camera, Camera/ShoulderCamera,
-- turns it into CFrames): look input to yaw and pitch, the stick deadzone and curve, the pitch
-- limits, the camera's basis, and how the collision distance pulls in and relaxes. Tunables come
-- from CameraConfig; specs check the rules headless (tests/Camera.spec.luau).
--
-- Conventions match CFrame.fromEulerAnglesYXZ(pitch, yaw, 0): yaw in radians about +Y, 0 looking
-- down -Z, positive turning left; pitch positive looking up.

local CameraConfig = require(script.Parent.CameraConfig)
local ControlSettings = require(script.Parent.ControlSettings)

local CameraRig = {}

export type Device = "keyboard" | "gamepad" | "touch"

local MIN_PITCH = math.rad(CameraConfig.MIN_PITCH)
local MAX_PITCH = math.rad(CameraConfig.MAX_PITCH)

-- The yaw that looks along the horizontal direction (x, z). A vertical or zero direction keeps
-- `fallback`.
function CameraRig.yawOf(x: number, z: number, fallback: number?): number
	if x * x + z * z < 1e-8 then
		return fallback or 0
	end
	return math.atan2(-x, -z)
end

function CameraRig.defaultPitch(): number
	return math.rad(CameraConfig.DEFAULT_PITCH)
end

function CameraRig.clampPitch(pitch: number): number
	return math.clamp(pitch, MIN_PITCH, MAX_PITCH)
end

-- Keeps yaw in (-pi, pi] so it never grows without bound over a long match.
function CameraRig.wrapYaw(yaw: number): number
	return yaw - 2 * math.pi * math.floor((yaw + math.pi) / (2 * math.pi))
end

-- The camera's look vector (lx, ly, lz) and its horizontal right vector (rx, rz).
function CameraRig.basis(yaw: number, pitch: number): (number, number, number, number, number)
	local cp = math.cos(pitch)
	return -math.sin(yaw) * cp, math.sin(pitch), -math.cos(yaw) * cp, math.cos(yaw), -math.sin(yaw)
end

-- Radial deadzone, then the response curve: a stick position (-1..1 per axis) to a turn rate of
-- the same direction and 0..1 strength. Nothing inside the deadzone, full rate at the rim.
function CameraRig.stick(x: number, y: number, deadzone: number): (number, number)
	local magnitude = math.sqrt(x * x + y * y)
	if magnitude <= deadzone or magnitude < 1e-6 then
		return 0, 0
	end
	local strength = math.clamp((magnitude - deadzone) / (1 - deadzone), 0, 1)
		^ CameraConfig.STICK_CURVE
	return x / magnitude * strength, y / magnitude * strength
end

-- How far one frame of look input turns the camera: (yaw, pitch) radians to add.
--   keyboard  (x, y) pixels the locked mouse moved this frame (y down)
--   gamepad   (x, y) the right stick's position (y up)
--   touch     (x, y) the drag's rate in pixels per second (y down), as the engine reports it
-- `system` is Roblox's own camera sensitivity for that device (1 when there is none).
function CameraRig.turn(
	device: Device,
	x: number,
	y: number,
	dt: number,
	settings: ControlSettings.Settings,
	system: number
): (number, number)
	local scale = ControlSettings.lookSensitivity(settings, device) * system
	local invert = if settings.InvertY then -1 else 1
	if device == "gamepad" then
		local sx, sy = CameraRig.stick(x, y, settings.GamepadDeadzone)
		return -sx * CameraConfig.STICK_YAW_SPEED * scale * dt,
			sy * CameraConfig.STICK_PITCH_SPEED * scale * dt * invert
	end
	local perPixel = if device == "touch"
		then CameraConfig.TOUCH_RADIANS_PER_PIXEL * dt
		else CameraConfig.MOUSE_RADIANS_PER_PIXEL
	return -x * perPixel * scale, -y * perPixel * CameraConfig.PITCH_SCALE * scale * invert
end

-- The collision distance this frame: in at once to what the casts allow (never through a wall),
-- back out at RELAX_SPEED so a passing post or trunk never makes the camera pop.
function CameraRig.relax(current: number, allowed: number, dt: number): number
	if allowed <= current then
		return math.max(allowed, 0)
	end
	return math.min(allowed, current + CameraConfig.RELAX_SPEED * dt)
end

-- The pivot's height after `dt`: eases toward the body (jumps and landings), exact on a cut.
function CameraRig.follow(current: number, target: number, dt: number): number
	local keep = math.exp(-dt / CameraConfig.PIVOT_Y_SMOOTH)
	return target + (current - target) * keep
end

-- Whether the pivot moved so far in one frame (spawn, out-of-bounds return) that the camera cuts
-- instead of following.
function CameraRig.cuts(dx: number, dy: number, dz: number): boolean
	return dx * dx + dy * dy + dz * dz > CameraConfig.SNAP_DISTANCE * CameraConfig.SNAP_DISTANCE
end

-- Whether a collidable part is see-through for the camera (an invisible layout collider).
function CameraRig.seeThrough(transparency: number, localModifier: number): boolean
	return 1 - (1 - transparency) * (1 - localModifier) >= CameraConfig.SEE_THROUGH
end

return table.freeze(CameraRig)
