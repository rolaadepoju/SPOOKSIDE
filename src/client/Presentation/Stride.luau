--!strict
-- How a run reads against the body's facing (pure; MonsterAnimBase applies it, SkinRig turns the
-- skin). Over the shoulder the gameplay body faces the camera's yaw, so players back up and strafe
-- while facing forward. Each monster has one forward run clip, so:
--   * backing up plays the run in reverse: a backpedal, never a moonwalk;
--   * strafes and diagonals turn the skin's hips toward the movement, up to a limit (a
--     presentation-only yaw on the skin; the gameplay body, its hitbox and the aim never turn).
-- Angles in radians about +Y, positive to the body's left, like CFrame.Angles(0, a, 0).

local Stride = {}

Stride.BACK_ENTER = math.rad(115) -- further from the facing than this, the run reverses
Stride.BACK_EXIT = math.rad(100) -- and stays reversed until it comes back inside this
Stride.MAX_HIP_FORWARD = math.rad(55) -- hips toward a strafe or forward diagonal
Stride.MAX_HIP_BACKWARD = math.rad(40) -- hips toward a backward diagonal (back leading)
Stride.HIP_RATE = 9 -- per second: the hips settle in about a tenth of a second
Stride.MIN_RATE = 0.7
Stride.MAX_RATE = 1.7

-- Signed angle from the facing (fx, fz) to the horizontal velocity (vx, vz).
function Stride.angle(fx: number, fz: number, vx: number, vz: number): number
	return math.atan2(fz * vx - fx * vz, fx * vx + fz * vz)
end

-- Whether the run is a backpedal, with hysteresis so a sideways run never flickers.
function Stride.backward(angle: number, wasBackward: boolean): boolean
	local away = math.abs(angle)
	return if wasBackward then away > Stride.BACK_EXIT else away > Stride.BACK_ENTER
end

-- The hip yaw for a run at `angle`: the chest toward the movement going forward, the back toward
-- it going backward, both limited.
function Stride.hipYaw(angle: number, backward: boolean): number
	if backward then
		local fromBack = angle - (if angle >= 0 then math.pi else -math.pi)
		return math.clamp(fromBack, -Stride.MAX_HIP_BACKWARD, Stride.MAX_HIP_BACKWARD)
	end
	return math.clamp(angle, -Stride.MAX_HIP_FORWARD, Stride.MAX_HIP_FORWARD)
end

-- The run clip's playback speed: matched to the ground speed, negative for a backpedal.
function Stride.rate(speed: number, reference: number, backward: boolean): number
	local rate = math.clamp(speed / reference, Stride.MIN_RATE, Stride.MAX_RATE)
	return if backward then -rate else rate
end

-- The hips after `dt` seconds of easing toward `target` (frame-rate independent).
function Stride.approach(current: number, target: number, dt: number): number
	return target + (current - target) * math.exp(-Stride.HIP_RATE * math.max(dt, 0))
end

return table.freeze(Stride)
