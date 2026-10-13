--!strict
-- The local player's comfort and accessibility settings as presentation reads them. Not a second
-- settings system: the values are Shared/Input/ControlSettings (same keys, same ranges,
-- `sanitize`), cached on the client. Defaults until the settings UI (or a server push) calls
-- `set`; the server still validates and stores them through the UpdateSettings remote.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ControlSettings = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Input"):WaitForChild("ControlSettings")
)

local PresentationSettings = {}

local current: ControlSettings.Settings = ControlSettings.defaults()

function PresentationSettings.get(): ControlSettings.Settings
	return current
end

function PresentationSettings.set(input: unknown)
	current = ControlSettings.sanitize(input)
end

-- Camera punches and impulses: none under reduced camera motion, else scaled by CameraShake.
function PresentationSettings.cameraMotionScale(): number
	if current.ReducedCameraMotion then
		return 0
	end
	return current.CameraShake
end

-- Full-screen grades and light pulses are skipped under reduced flash.
function PresentationSettings.allowsFlash(): boolean
	return not current.ReducedFlash
end

return PresentationSettings
