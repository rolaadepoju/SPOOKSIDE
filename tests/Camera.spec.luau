--!strict
-- The gameplay camera's pure rules: who owns the camera and the pointer (UX/CameraPolicy), the
-- shoulder rig's math (Input/CameraRig) and its tunables (Input/CameraConfig). The engine-driven
-- camera (Camera/ShoulderCamera, Controllers/CameraController) is verified in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local CameraConfig = require(ReplicatedStorage.Shared.Input.CameraConfig)
local CameraRig = require(ReplicatedStorage.Shared.Input.CameraRig)
local ControlSettings = require(ReplicatedStorage.Shared.Input.ControlSettings)
local CameraPolicy = require(ReplicatedStorage.Shared.UX.CameraPolicy)
local MenuInput = require(ReplicatedStorage.Shared.UX.MenuInput)
local UiRoute = require(ReplicatedStorage.Shared.UX.UiRoute)

type Facts = CameraPolicy.Facts

-- A local actor in live gameplay on a mouse, nothing open.
local function gameplay(overrides: { [string]: any }?): Facts
	local facts: { [string]: any } = {
		actor = true,
		cinematic = false,
		route = "hud",
		modal = false,
		pointer = false,
		systemMenu = false,
		device = "keyboard",
		knocked = false,
		settling = false,
	}
	for key, value in overrides or {} do
		facts[key] = value
	end
	return facts :: any
end

local function decide(overrides: { [string]: any }?): CameraPolicy.Decision
	return CameraPolicy.decide(gameplay(overrides))
end

return {
	["gameplay on a mouse: shoulder camera, cursor locked, mouse look, body faces the camera"] = function()
		local decision = decide()
		Expect.equal(decision.mode, "shoulder")
		Expect.truthy(decision.mouseLock, "the cursor locks to the centre")
		Expect.truthy(decision.look, "the mouse turns the camera")
		Expect.truthy(decision.faceCamera, "the body faces the camera's yaw")
	end,

	["every gameplay place locks: First Knock, Yard, Casual (Match and Hub round), Ranked, Custom"] = function()
		-- The policy keys on the body, not the place: each of these runs the simulation with the
		-- local body as an actor, on the HUD or in the tutorial's own screens (no match route).
		for _, route in { "hud", "none", "waiting", "ending", "cinematic" } do
			local decision = decide({ route = route })
			Expect.equal(decision.mode, "shoulder", route)
			Expect.truthy(decision.mouseLock, route)
		end
		local facts = gameplay()
		facts.route = nil
		Expect.truthy(CameraPolicy.decide(facts).mouseLock, "The First Knock has no match route")
	end,

	["only a mouse ever locks: a gamepad keeps its right stick, touch is never locked"] = function()
		local pad = decide({ device = "gamepad" })
		Expect.equal(pad.mode, "shoulder")
		Expect.falsy(pad.mouseLock, "gamepad")
		Expect.truthy(pad.look, "the right stick turns the camera")
		Expect.truthy(pad.faceCamera)
		local touch = decide({ device = "touch" })
		Expect.equal(touch.mode, "shoulder")
		Expect.falsy(touch.mouseLock, "touch is never mouse-locked")
		Expect.truthy(touch.look, "a drag on free screen area turns the camera")
		for _, overrides in
			{ { modal = true }, { pointer = true }, { systemMenu = true }, { route = "rewards" } }
		do
			overrides.device = "touch"
			Expect.falsy(decide(overrides).mouseLock, "touch never locks")
		end
	end,

	["a menu frees the cursor and freezes look; closing it restores the same camera"] = function()
		local playing = decide()
		local open = decide({ modal = true })
		Expect.equal(open.mode, "shoulder", "the framing stays")
		Expect.falsy(open.mouseLock, "cursor free over the menu")
		Expect.falsy(open.look, "the camera does not turn behind the menu")
		Expect.truthy(open.faceCamera, "the body keeps its facing")
		Expect.equal(open.reason, "menu")
		local closed = decide({ modal = false })
		Expect.equal(closed.mode, playing.mode)
		Expect.equal(closed.mouseLock, playing.mouseLock)
		Expect.equal(closed.look, playing.look)
		Expect.truthy(CameraPolicy.relocked(open, closed), "the first deltas are dropped")
		Expect.falsy(CameraPolicy.relocked(playing, closed), "no drop while it stayed locked")
		Expect.falsy(CameraPolicy.reseeds(open, closed), "the camera keeps its direction")
	end,

	["a gamepad's right stick waits behind a menu and comes back after"] = function()
		Expect.falsy(decide({ device = "gamepad", modal = true }).look)
		Expect.truthy(decide({ device = "gamepad", modal = false }).look)
	end,

	["results, monster select and pointer screens free the cursor even without a modal"] = function()
		for view in CameraPolicy.POINTER_VIEWS do
			local decision = decide({ route = view })
			Expect.falsy(decision.mouseLock, view)
			Expect.equal(decision.reason, "results", view)
		end
		local choose = decide({ pointer = true })
		Expect.falsy(choose.mouseLock, "The First Knock's CHOOSE (or Alt held)")
		Expect.falsy(choose.look)
		Expect.equal(choose.reason, "pointer")
		local roblox = decide({ systemMenu = true })
		Expect.falsy(roblox.mouseLock, "the Roblox menu")
		Expect.equal(roblox.reason, "systemMenu")
	end,

	["every results route the router can produce is a pointer view"] = function()
		for _, phase in { "Podium", "Scoreboard", "Rewards", "Closed", "Loadout" } do
			local route = UiRoute.route({ role = "Match", phase = phase, quickLoadout = false })
			Expect.truthy(CameraPolicy.POINTER_VIEWS[route.match], phase .. " → " .. route.match)
		end
		local quick = UiRoute.route({ role = "Match", phase = "Live", quickLoadout = true })
		Expect.truthy(CameraPolicy.POINTER_VIEWS[quick.match], "join in progress pick")
		local live = UiRoute.route({ role = "Match", phase = "Live", quickLoadout = false })
		Expect.falsy(CameraPolicy.POINTER_VIEWS[live.match], "the HUD keeps the lock")
	end,

	["a cinematic holds the camera: hands off, cursor free, no facing, restore reseeds"] = function()
		local cinematic = decide({ cinematic = true, route = "cinematic" })
		Expect.equal(cinematic.mode, "cinematic")
		Expect.falsy(cinematic.mouseLock)
		Expect.falsy(cinematic.look)
		Expect.falsy(cinematic.faceCamera, "the body never turns toward an authored shot")
		local after = decide({ route = "cinematic" })
		Expect.equal(after.mode, "shoulder")
		Expect.truthy(CameraPolicy.reseeds(cinematic, after), "starts behind the body again")
		Expect.truthy(CameraPolicy.relocked(cinematic, after))
	end,

	["the Hub plaza keeps Roblox's own camera and a free cursor"] = function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local plaza = decide({ actor = false, route = "none", device = device })
			Expect.equal(plaza.mode, "standard", device)
			Expect.falsy(plaza.mouseLock, device)
			Expect.falsy(plaza.faceCamera, device)
		end
		local entering = decide()
		Expect.truthy(
			CameraPolicy.reseeds(decide({ actor = false }), entering),
			"plaza → round starts behind the new body"
		)
		Expect.truthy(CameraPolicy.relocked(decide({ actor = false }), entering))
	end,

	["physics owns the facing while knocked or settling onto a spawn, the camera stays"] = function()
		for _, overrides in { { knocked = true }, { settling = true } } do
			local decision = decide(overrides)
			Expect.equal(decision.mode, "shoulder")
			Expect.truthy(decision.mouseLock)
			Expect.truthy(decision.look)
			Expect.falsy(decision.faceCamera)
		end
	end,

	["camera tunables: third person only, one ceiling, restrained FOV"] = function()
		Expect.truthy(CameraConfig.MIN_ZOOM > 0.5, "first person must be impossible")
		Expect.truthy(
			CameraConfig.DISTANCE >= CameraConfig.MIN_ZOOM,
			"the shoulder camera sits no closer than the standard camera's minimum"
		)
		Expect.truthy(CameraConfig.DISTANCE <= CameraConfig.MAX_ZOOM)
		Expect.truthy(CameraConfig.SHOULDER_OFFSET > 0 and CameraConfig.SHOULDER_OFFSET < 3)
		Expect.truthy(CameraConfig.FIELD_OF_VIEW >= 60 and CameraConfig.FIELD_OF_VIEW <= 90)
		Expect.truthy(CameraConfig.MAX_FOV_PUNCH > 0 and CameraConfig.MAX_FOV_PUNCH <= 5)
		Expect.truthy(CameraConfig.MIN_PITCH < CameraConfig.DEFAULT_PITCH)
		Expect.truthy(CameraConfig.DEFAULT_PITCH < CameraConfig.MAX_PITCH)
		Expect.truthy(CameraConfig.MAX_PITCH < 90 and CameraConfig.MIN_PITCH > -90)
		Expect.truthy(CameraConfig.RELOCK_SETTLE_FRAMES >= 1)
	end,

	["the basis matches CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)"] = function()
		local lx, ly, lz, rx, rz = CameraRig.basis(0, 0)
		Expect.near(lx, 0, 1e-9)
		Expect.near(ly, 0, 1e-9)
		Expect.near(lz, -1, 1e-9, "yaw 0 looks down -Z")
		Expect.near(rx, 1, 1e-9)
		Expect.near(rz, 0, 1e-9)
		lx, ly, lz = CameraRig.basis(math.pi / 2, 0)
		Expect.near(lx, -1, 1e-9, "positive yaw turns left")
		Expect.near(lz, 0, 1e-9)
		_, ly = CameraRig.basis(0, math.rad(30))
		Expect.near(ly, 0.5, 1e-9, "positive pitch looks up")
		for _, yaw in { -2.5, -1, 0.3, 1.9, 3 } do
			local x, _, z = CameraRig.basis(yaw, 0.2)
			Expect.near(CameraRig.yawOf(x, z), yaw, 1e-9, "yawOf inverts the basis")
		end
		Expect.equal(CameraRig.yawOf(0, 0, 1.25), 1.25, "no horizontal direction keeps the yaw")
	end,

	["mouse right turns right, mouse down looks down, invert flips only pitch"] = function()
		local settings = ControlSettings.defaults()
		local dYaw, dPitch = CameraRig.turn("keyboard", 10, 0, 1 / 60, settings, 1)
		Expect.truthy(dYaw < 0, "right is negative yaw")
		Expect.near(dPitch, 0, 1e-12)
		Expect.near(-dYaw, 10 * CameraConfig.MOUSE_RADIANS_PER_PIXEL, 1e-12, "per pixel")
		local _, down = CameraRig.turn("keyboard", 0, 10, 1 / 60, settings, 1)
		Expect.truthy(down < 0, "looks down")
		local inverted = ControlSettings.sanitize({ InvertY = true })
		local _, flipped = CameraRig.turn("keyboard", 0, 10, 1 / 60, inverted, 1)
		Expect.near(flipped, -down, 1e-12)
		-- The mouse turn per pixel never depends on the frame rate.
		local slow = CameraRig.turn("keyboard", 10, 0, 1 / 30, settings, 1)
		Expect.near(slow, dYaw, 1e-12)
	end,

	["sensitivity scales every device: the player's setting times Roblox's own"] = function()
		local base = ControlSettings.defaults()
		local fast = ControlSettings.sanitize({
			MouseSensitivity = 2,
			GamepadSensitivity = 2,
			TouchSensitivity = 2,
		})
		for _, device in { "keyboard", "gamepad", "touch" } do
			local x, y = if device == "gamepad" then 1 else 120, 0
			local one = CameraRig.turn(device :: any, x, y, 1 / 60, base, 1)
			local two = CameraRig.turn(device :: any, x, y, 1 / 60, fast, 1)
			local system = CameraRig.turn(device :: any, x, y, 1 / 60, base, 2)
			Expect.near(two, one * 2, 1e-12, device .. " setting")
			Expect.near(system, one * 2, 1e-12, device .. " Roblox sensitivity")
		end
	end,

	["the right stick: deadzone, curve, full rate at the rim, up looks up"] = function()
		local settings = ControlSettings.defaults()
		local dz = settings.GamepadDeadzone
		local x, y = CameraRig.stick(dz * 0.9, 0, dz)
		Expect.equal(x, 0, "inside the deadzone")
		Expect.equal(y, 0)
		x = CameraRig.stick(1, 0, dz)
		Expect.near(x, 1, 1e-9, "full deflection is full rate")
		local half = CameraRig.stick(0.5 + dz / 2, 0, dz)
		Expect.truthy(half < 0.5, "the curve gives fine control near the centre")
		local dYaw = CameraRig.turn("gamepad", 1, 0, 0.5, settings, 1)
		Expect.near(-dYaw, CameraConfig.STICK_YAW_SPEED * 0.5, 1e-9, "radians per second")
		local _, up = CameraRig.turn("gamepad", 0, 1, 0.1, settings, 1)
		Expect.truthy(up > 0, "stick up looks up")
	end,

	["pitch stays inside its limits and yaw wraps"] = function()
		Expect.near(CameraRig.clampPitch(10), math.rad(CameraConfig.MAX_PITCH), 1e-9)
		Expect.near(CameraRig.clampPitch(-10), math.rad(CameraConfig.MIN_PITCH), 1e-9)
		Expect.near(CameraRig.clampPitch(0.1), 0.1, 1e-12)
		Expect.near(CameraRig.wrapYaw(3 * math.pi + 0.25), -math.pi + 0.25, 1e-9)
		Expect.near(CameraRig.wrapYaw(-0.5), -0.5, 1e-12)
	end,

	["collision pulls in at once and relaxes out; teleports cut"] = function()
		Expect.equal(CameraRig.relax(10, 3, 1 / 60), 3, "never through a wall")
		local out = CameraRig.relax(3, 10, 0.1)
		Expect.near(out, 3 + CameraConfig.RELAX_SPEED * 0.1, 1e-9, "eases back out")
		Expect.equal(CameraRig.relax(9.9, 10, 1), 10, "never past what is allowed")
		Expect.equal(CameraRig.relax(5, -1, 1 / 60), 0)
		Expect.truthy(CameraRig.cuts(CameraConfig.SNAP_DISTANCE + 1, 0, 0), "spawn or OOB cuts")
		Expect.falsy(CameraRig.cuts(1, 0.5, 1), "running follows")
		local y = CameraRig.follow(0, 1, 1 / 60)
		Expect.truthy(y > 0 and y < 1, "jumps ease vertically")
	end,

	["menus take gameplay actions, but never cut a held press (a charge throws on release)"] = function()
		Expect.truthy(MenuInput.actionEnabled(false, false), "no menu: live")
		Expect.falsy(MenuInput.actionEnabled(true, false), "menu: off (B never dashes)")
		Expect.truthy(MenuInput.actionEnabled(true, true), "held as the menu opened: live")
		-- Let go under the menu: the sync runs again with held = false and the menu takes it.
		Expect.falsy(MenuInput.actionEnabled(true, false))
		Expect.truthy(MenuInput.actionEnabled(false, false), "back with the last menu")
	end,

	["the Hub plaza keeps gameplay actions off; the round and other places keep them"] = function()
		for _, state in { "social", "queued", "loadout", "ready" } do
			Expect.falsy(MenuInput.contextEnabled(state), state)
		end
		for _, state in { "playing", "postmatch" } do
			Expect.truthy(MenuInput.contextEnabled(state), state)
		end
		Expect.truthy(MenuInput.contextEnabled(nil), "places without CasualState")
		Expect.truthy(MenuInput.contextEnabled(42), "junk is not a plaza state")
	end,

	["see-through collidable parts never block: invisible colliders, faded parts"] = function()
		Expect.truthy(CameraRig.seeThrough(1, 0), "an invisible layout collider")
		Expect.truthy(CameraRig.seeThrough(0, 1), "a locally hidden part")
		Expect.truthy(CameraRig.seeThrough(0.3, 0), "glassy")
		Expect.falsy(CameraRig.seeThrough(0, 0), "an opaque occluder blocks")
		Expect.falsy(CameraRig.seeThrough(0.1, 0.1), "nearly opaque still blocks")
	end,
}
