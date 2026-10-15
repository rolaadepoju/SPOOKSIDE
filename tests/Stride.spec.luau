--!strict
-- How a run reads against the facing over the shoulder (Presentation/Stride): backing up reverses
-- the run clip (no moonwalk), strafes and diagonals lead with the skin's hips, forward runs stay
-- as authored. The skin turn itself (SkinRig) is verified in Studio.
local Presentation = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Presentation
local Expect = require(script.Parent.Expect)
local Stride = require(Presentation.Stride)

-- Facing down -Z (the shoulder camera's yaw 0); velocities in world space.
local FX, FZ = 0, -1

local function angleTo(vx: number, vz: number): number
	return Stride.angle(FX, FZ, vx, vz)
end

return {
	["the signed angle: ahead 0, left positive, right negative, behind pi"] = function()
		Expect.near(angleTo(0, -1), 0, 1e-9, "forward")
		Expect.near(angleTo(-1, 0), math.pi / 2, 1e-9, "strafe left")
		Expect.near(angleTo(1, 0), -math.pi / 2, 1e-9, "strafe right")
		Expect.near(math.abs(angleTo(0, 1)), math.pi, 1e-9, "backward")
	end,

	["forward runs play as authored: no reversal, no hip turn"] = function()
		local angle = angleTo(0, -16)
		local backward = Stride.backward(angle, false)
		Expect.falsy(backward)
		Expect.near(Stride.hipYaw(angle, backward), 0, 1e-9)
		Expect.near(Stride.rate(16, 16, backward), 1, 1e-9)
	end,

	["backing up reverses the run: a backpedal, never a moonwalk"] = function()
		local angle = angleTo(0, 16)
		local backward = Stride.backward(angle, false)
		Expect.truthy(backward)
		Expect.truthy(Stride.rate(16, 16, backward) < 0, "the clip plays backwards")
		Expect.near(Stride.hipYaw(angle, backward), 0, 1e-9, "straight back: no hip turn")
	end,

	["strafes and diagonals lead with the hips, limited"] = function()
		local left = angleTo(-16, 0)
		Expect.falsy(Stride.backward(left, false), "a strafe runs forward")
		Expect.near(Stride.hipYaw(left, false), Stride.MAX_HIP_FORWARD, 1e-9, "turned left")
		local right = angleTo(16, 0)
		Expect.near(Stride.hipYaw(right, false), -Stride.MAX_HIP_FORWARD, 1e-9, "turned right")
		local diagonal = angleTo(10, -10) -- forward right
		Expect.near(Stride.hipYaw(diagonal, false), -math.pi / 4, 1e-9, "into the diagonal")
		local backLeft = angleTo(-10, 10)
		Expect.truthy(Stride.backward(backLeft, false))
		local hips = Stride.hipYaw(backLeft, true)
		Expect.truthy(hips < 0, "the back leads a backward diagonal (body turns right)")
		Expect.near(hips, math.max(-math.pi / 4, -Stride.MAX_HIP_BACKWARD), 1e-9, "limited")
	end,

	["the backpedal switch has hysteresis, so a sideways run never flickers"] = function()
		local edge = (Stride.BACK_ENTER + Stride.BACK_EXIT) / 2
		Expect.falsy(Stride.backward(edge, false), "not yet backward")
		Expect.truthy(Stride.backward(edge, true), "still backward")
		Expect.truthy(Stride.BACK_EXIT < Stride.BACK_ENTER)
		Expect.truthy(Stride.BACK_EXIT > math.pi / 2, "a pure strafe always runs forward")
	end,

	["playback matches ground speed inside its limits"] = function()
		Expect.near(Stride.rate(4, 16, false), Stride.MIN_RATE, 1e-9)
		Expect.near(Stride.rate(70, 16, false), Stride.MAX_RATE, 1e-9, "a dash")
		Expect.near(Stride.rate(70, 16, true), -Stride.MAX_RATE, 1e-9)
	end,

	["the hips ease toward their target at any frame rate"] = function()
		local fine = 0
		for _ = 1, 12 do
			fine = Stride.approach(fine, 1, 1 / 120)
		end
		local coarse = 0
		for _ = 1, 3 do
			coarse = Stride.approach(coarse, 1, 1 / 30)
		end
		Expect.near(fine, coarse, 1e-9, "same time, same hips")
		Expect.truthy(fine > 0 and fine < 1)
		Expect.near(Stride.approach(0.4, 0, 0), 0.4, 1e-12, "no time, no change")
	end,
}
