--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local CameraConfig = require(ReplicatedStorage.Shared.Input.CameraConfig)
local ControlSettings = require(ReplicatedStorage.Shared.Input.ControlSettings)

return {
	["third person only, with one zoom ceiling for every platform"] = function()
		Expect.truthy(CameraConfig.MIN_ZOOM > 0.5, "first person must be impossible")
		Expect.truthy(CameraConfig.MIN_ZOOM <= CameraConfig.DEFAULT_ZOOM)
		Expect.truthy(CameraConfig.DEFAULT_ZOOM <= CameraConfig.MAX_ZOOM)
	end,

	["settings from a client are clamped, typed and filtered"] = function()
		local settings = ControlSettings.sanitize({
			MouseSensitivity = 50,
			GamepadDeadzone = -1,
			CameraZoom = 0, -- would be first person
			CameraShake = 0 / 0, -- NaN
			InvertY = "yes",
			MobileButtonSize = "huge",
			Teleport = true,
		})
		Expect.equal(settings.MouseSensitivity, 3)
		Expect.equal(settings.GamepadDeadzone, 0.05)
		Expect.equal(settings.CameraZoom, CameraConfig.MIN_ZOOM)
		Expect.equal(settings.CameraShake, 1)
		Expect.equal(settings.InvertY, false)
		Expect.equal(settings.MobileButtonSize, "default")
		Expect.equal((settings :: any).Teleport, nil)
	end,

	["reduced camera motion removes impulses; shake scales them"] = function()
		local settings = ControlSettings.sanitize({ CameraShake = 0.4 })
		Expect.near(ControlSettings.impulseScale(settings), 0.4, 1e-9)
		settings.ReducedCameraMotion = true
		Expect.equal(ControlSettings.impulseScale(settings), 0)
	end,

	["look sensitivity is per device"] = function()
		local settings =
			ControlSettings.sanitize({ GamepadSensitivity = 2, TouchSensitivity = 0.5 })
		Expect.equal(ControlSettings.lookSensitivity(settings, "gamepad"), 2)
		Expect.equal(ControlSettings.lookSensitivity(settings, "touch"), 0.5)
		Expect.equal(ControlSettings.lookSensitivity(settings, "keyboard"), 1)
	end,
}
