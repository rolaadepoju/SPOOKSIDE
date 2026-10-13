--!strict
-- Authored camera control for map sequences (PRESENTATION_ARCHITECTURE.md §2,
-- CinematicCameraController). Takes the camera, moves it between marker frames, and always gives
-- it back exactly as it was (type, subject, FOV). Under Reduced Camera Motion every move becomes a
-- cut to its end frame. Never touches gameplay or input.

local PresentationSettings = require(script.Parent.Parent.PresentationSettings)

local CinematicCamera = {}

type Saved = { cameraType: Enum.CameraType, subject: Instance?, fov: number }

local saved: Saved? = nil
local move: {
	from: CFrame,
	to: CFrame,
	fromFov: number,
	toFov: number,
	start: number,
	seconds: number,
}? =
	nil

local function camera(): Camera?
	return workspace.CurrentCamera
end

function CinematicCamera.active(): boolean
	return saved ~= nil
end

function CinematicCamera.take()
	local cam = camera()
	if not cam or saved then
		return
	end
	saved = { cameraType = cam.CameraType, subject = cam.CameraSubject, fov = cam.FieldOfView }
	cam.CameraType = Enum.CameraType.Scriptable
end

-- Cut (seconds = 0) or glide to `to`. A glide starts from where the camera is now.
function CinematicCamera.go(to: CFrame, fov: number, seconds: number, now: number)
	local cam = camera()
	if not cam or not saved then
		return
	end
	if seconds <= 0 or PresentationSettings.cameraMotionScale() <= 0 then
		move = nil
		cam.CFrame = to
		cam.FieldOfView = fov
		return
	end
	move = {
		from = cam.CFrame,
		to = to,
		fromFov = cam.FieldOfView,
		toFov = fov,
		start = now,
		seconds = seconds,
	}
end

-- Per frame while a sequence plays.
function CinematicCamera.update(now: number)
	local cam = camera()
	local m = move
	if not cam or not m then
		return
	end
	local t = math.clamp((now - m.start) / m.seconds, 0, 1)
	local eased = t * t * (3 - 2 * t) -- smoothstep: settles instead of stopping dead
	cam.CFrame = m.from:Lerp(m.to, eased)
	cam.FieldOfView = m.fromFov + (m.toFov - m.fromFov) * eased
	if t >= 1 then
		move = nil
	end
end

function CinematicCamera.restore()
	local cam = camera()
	local s = saved
	move = nil
	saved = nil
	if not cam or not s then
		return
	end
	cam.CameraType = if s.cameraType == Enum.CameraType.Scriptable
		then Enum.CameraType.Custom
		else s.cameraType
	cam.CameraSubject = s.subject
	cam.FieldOfView = s.fov
end

return CinematicCamera
