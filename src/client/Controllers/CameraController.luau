--!strict
-- Owns the camera and the pointer on this client (CROSS_PLATFORM_REQUIREMENTS.md §3). Every frame
-- it gathers the facts, asks UX/CameraPolicy who owns the camera, and applies the answer:
--
--   shoulder   Camera/ShoulderCamera drives a Scriptable camera; on a mouse the cursor locks to
--              the centre and hides; the body faces the camera's yaw
--   standard   Roblox's own camera, the cursor free, everything restored as it was
--   cinematic  hands off: Presentation/Cinematic/CinematicCamera holds the camera
--
-- Facing goes through the engine's own Server Authority path: UserGameSettings.RotationType is
-- what the PlayerModule replicates as synced rotation input (CharacterContext.RotationAction or
-- its ControlState), and the simulation turns the body toward Player:GetCameraState on the client
-- and the server alike, so prediction and the server agree. Nothing here sets a body CFrame.
--
-- Shift Lock is never offered (StarterPlayer.EnableMouseLockOption is off in the production
-- project): it was bound to Left Shift, which is Dash. A mouse player frees the cursor by
-- holding Alt; menus, results and pointer screens free it by themselves.
--
-- Bound after Roblox's camera (RenderPriority.Camera + 1), so a frame where both run (a cinematic
-- handing the camera back) still ends on ours, and before the PlayerModule reads the camera for
-- the rotation input (RenderPriority.Last).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CameraConfig = require(Shared:WaitForChild("Input"):WaitForChild("CameraConfig"))
local UX = Shared:WaitForChild("UX")
local CameraPolicy = require(UX:WaitForChild("CameraPolicy"))
local InputGlyphs = require(UX:WaitForChild("InputGlyphs"))
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))

local Client = script.Parent.Parent
local ShoulderCamera = require(Client:WaitForChild("Camera"):WaitForChild("ShoulderCamera"))
local SpectateTarget = require(Client:WaitForChild("Camera"):WaitForChild("SpectateTarget"))
local CinematicCamera = require(
	Client:WaitForChild("Presentation"):WaitForChild("Cinematic"):WaitForChild("CinematicCamera")
)
local UI = Client:WaitForChild("UI")
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))

local UserGameSettings = UserSettings():GetService("UserGameSettings")

local CameraController = {}

CameraController.BIND_NAME = "SpooksideCamera"
-- An untagged body keeps the previous body's kind this long (the server tags a body just after
-- it spawns), so a respawn never flickers through the standard camera.
CameraController.BODY_GRACE = 3
-- A fresh body faces its spawn: the camera waits for the server's placement ("spawned"), then
-- starts behind it. A body that never reports one stops waiting after SETTLE_TIMEOUT.
CameraController.SETTLE_TIMEOUT = 2.5
CameraController.SETTLE_AFTER_SPAWN = 0.15
CameraController.FREE_CURSOR_KEYS = table.freeze({ Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt })

local player = Players.LocalPlayer

local facts: CameraPolicy.Facts = {
	actor = false,
	cinematic = false,
	route = nil,
	modal = false,
	pointer = false,
	systemMenu = false,
	device = "keyboard",
	knocked = false,
	settling = false,
	spectating = false,
}
local watchedId: number? = nil -- the spectated player the camera is seeded on
local last: CameraPolicy.Decision? = nil

local character: Model? = nil
local root: BasePart? = nil
local bodyActor = false
local untaggedSince: number? = nil
local settleUntil = 0
local spawnSeen = false
local needsSeed = true
local freeCursorHeld = false

local savedFov: number? = nil
local savedRotation: Enum.RotationType = UserGameSettings.RotationType

local function readDevice(): CameraPolicy.Device
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	local name = if ok and typeof(preferred) == "EnumItem" then preferred.Name else nil
	return InputGlyphs.mode(name, UserInputService:GetLastInputType().Name)
end

local function num(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function rootOf(model: Model?): BasePart?
	if not model then
		return nil
	end
	local cached = root
	if cached and cached.Parent == model then
		return cached
	end
	local found = model:FindFirstChild("HumanoidRootPart")
	root = if found and found:IsA("BasePart") then found else nil
	return root
end

local function onCharacter(model: Model)
	character = model
	root = nil
	settleUntil = os.clock() + CameraController.SETTLE_TIMEOUT
	spawnSeen = false
	needsSeed = true
end

-- The body facts: actor or social (with the grace for a body the server has not tagged yet),
-- knocked, and still settling onto its spawn.
local function readBody(now: number)
	local model = character
	if model and model.Parent == nil then
		model = nil
	end
	if model and model:HasTag(Simulation.ACTOR_TAG) then
		bodyActor = true
		untaggedSince = nil
	elseif model and model:HasTag(Simulation.SOCIAL_TAG) then
		bodyActor = false
		untaggedSince = nil
	else
		local since = untaggedSince or now
		untaggedSince = since
		if now - since > CameraController.BODY_GRACE then
			bodyActor = false
		end
	end
	facts.actor = bodyActor
	if not model then
		facts.knocked = false
		facts.settling = false
		return
	end
	-- Read every frame: the local body's predicted attributes change without signals.
	facts.knocked = num(model, "ragEnd") > 0 or num(model, "hStart") > 0
	if not spawnSeen and model:GetAttribute("spawned") == true then
		spawnSeen = true
		settleUntil = math.min(settleUntil, now + CameraController.SETTLE_AFTER_SPAWN)
	end
	local settling = now < settleUntil
	if facts.settling and not settling then
		needsSeed = true -- the body stands on its spawn now: start behind its facing
	end
	facts.settling = settling
end

local function enterStandard(camera: Camera)
	if camera.CameraType == Enum.CameraType.Scriptable and not CinematicCamera.active() then
		camera.CameraType = Enum.CameraType.Custom
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	local fov = savedFov
	if fov then
		camera.FieldOfView = fov
		savedFov = nil
	end
	UserGameSettings.RotationType = savedRotation
end

local function apply(decision: CameraPolicy.Decision, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local previous = last
	local previousMode = if previous then previous.mode else "standard"
	if decision.mode ~= previousMode then
		if decision.mode == "standard" then
			enterStandard(camera)
		elseif previousMode == "standard" then
			savedRotation = UserGameSettings.RotationType
		end
		if decision.mode == "shoulder" or decision.mode == "spectate" then
			if savedFov == nil then
				savedFov = camera.FieldOfView
			end
			camera.FieldOfView = CameraConfig.FIELD_OF_VIEW
		end
	end
	if CameraPolicy.reseeds(previous, decision) then
		needsSeed = true
	end

	if decision.mode == "shoulder" or decision.mode == "spectate" then
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		local body: BasePart?
		if decision.mode == "spectate" then
			-- The followed player's body; a new one starts the rig behind it.
			body = SpectateTarget.root()
			local watching = SpectateTarget.current()
			if watching ~= watchedId then
				watchedId = watching
				needsSeed = true
			end
		else
			body = rootOf(character)
		end
		if body then
			if needsSeed then
				ShoulderCamera.seed(body)
				needsSeed = false
			end
			ShoulderCamera.step(camera, body, dt, decision.look, decision.mouseLock)
		end
	end
	ShoulderCamera.setTouchLook(
		(decision.mode == "shoulder" or decision.mode == "spectate") and decision.look
	)

	if decision.mouseLock then
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
		if UserInputService.MouseIconEnabled then
			UserInputService.MouseIconEnabled = false
		end
		if CameraPolicy.relocked(previous, decision) then
			ShoulderCamera.settleMouse(CameraConfig.RELOCK_SETTLE_FRAMES)
		end
	elseif previous and previous.mouseLock then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end

	if decision.mode ~= "standard" then
		local wanted = if decision.faceCamera
			then Enum.RotationType.CameraRelative
			else Enum.RotationType.MovementRelative
		if UserGameSettings.RotationType ~= wanted then
			UserGameSettings.RotationType = wanted
		end
	end
	last = decision
end

local function frame(dt: number)
	local now = os.clock()
	readBody(now)
	facts.cinematic = CinematicCamera.active()
	facts.modal = Kit.modalOpen()
	facts.pointer = Kit.pointerNeeded() or freeCursorHeld
	facts.systemMenu = GuiService.MenuIsOpen
	facts.spectating = SpectateTarget.active()
	apply(CameraPolicy.decide(facts), dt)
end

local function isFreeCursorKey(input: InputObject): boolean
	return table.find(CameraController.FREE_CURSOR_KEYS, input.KeyCode) ~= nil
end

function CameraController.start()
	-- Shift Lock is never offered: StarterPlayer.EnableMouseLockOption is off in the project (a
	-- client may not write Player.DevEnableMouseLock; it only logged a permissions warning).
	-- The standard camera (Hub plaza) never reaches first person and has the same ceiling.
	pcall(function()
		player.CameraMaxZoomDistance = CameraConfig.MAX_ZOOM
		player.CameraMinZoomDistance = CameraConfig.MIN_ZOOM
	end)

	ShoulderCamera.start()
	SpectateTarget.start()

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end

	facts.device = readDevice()
	pcall(function()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			facts.device = readDevice()
		end)
	end)
	UserInputService.LastInputTypeChanged:Connect(function()
		facts.device = readDevice()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject)
		if isFreeCursorKey(input) then
			freeCursorHeld = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isFreeCursorKey(input) then
			freeCursorHeld = false
		end
	end)
	-- Alt-Tab never leaves the cursor stuck free, and coming back never jolts the camera.
	UserInputService.WindowFocusReleased:Connect(function()
		freeCursorHeld = false
	end)
	UserInputService.WindowFocused:Connect(function()
		ShoulderCamera.settleMouse(CameraConfig.RELOCK_SETTLE_FRAMES)
	end)

	Router.watch(function(route)
		facts.route = route.match
	end)

	RunService:BindToRenderStep(
		CameraController.BIND_NAME,
		Enum.RenderPriority.Camera.Value + 1,
		frame
	)
end

return CameraController
