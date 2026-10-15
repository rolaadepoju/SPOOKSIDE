--!strict
-- SPOOKSIDE's gameplay camera (CROSS_PLATFORM_REQUIREMENTS.md §3): a deliberate over-the-shoulder
-- third-person view. It orbits a pivot at head height on the local gameplay body, sits
-- SHOULDER_OFFSET right of it and DISTANCE behind, and pulls in front of whatever the map marks
-- as an occluder. The math is Shared/Input/CameraRig, the numbers Shared/Input/CameraConfig;
-- Controllers/CameraController decides when it runs (UX/CameraPolicy).
--
-- Look input, only while the policy allows it:
--   mouse    UserInputService:GetMouseDelta (the cursor is locked to the centre)
--   gamepad  the right stick (Thumbstick2), with the player's deadzone and a response curve
--   touch    a drag on free screen area: a TouchDelta binding in a client InputContext at the
--            priority of Roblox's own camera context, below the touch thumbstick's sinking
--            context, so the movement thumb and the HUD buttons never turn the camera
--
-- Presentation only: this writes Camera.CFrame, Focus and FieldOfView, never the body. The body
-- faces the camera through the engine's synced rotation input (CameraController).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Input = Shared:WaitForChild("Input")
local CameraConfig = require(Input:WaitForChild("CameraConfig"))
local CameraRig = require(Input:WaitForChild("CameraRig"))
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))
local PresentationSettings =
	require(script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("PresentationSettings"))

local UserGameSettings = UserSettings():GetService("UserGameSettings")

local ShoulderCamera = {}

ShoulderCamera.TOUCH_CONTEXT = "SpooksideCameraLook"
-- Roblox's camera context runs at 100 and the touch thumbstick's sinking context at 300.
ShoulderCamera.TOUCH_PRIORITY = 100

local yaw = 0
local pitch = CameraRig.defaultPitch()
local side = CameraConfig.SHOULDER_OFFSET
local distance = CameraConfig.DISTANCE
local pivotY = 0
local lastPivot: Vector3? = nil
local stick = Vector2.zero
local skipMouse = 0
local touchContext: InputContext? = nil
local touchAction: InputAction? = nil

-- Collision filter: every character and the pumpkin body, rebuilt only when they change.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true -- the map's occluders keep collision (Maps/MapVisuals)
params.IgnoreWater = true
local excluded: { Instance } = {}
local filterDirty = true
local pierced = false
local EXCLUDED_TAGS = { Simulation.ACTOR_TAG, Simulation.SOCIAL_TAG, Simulation.OBJECTIVE_TAG }

local function refreshFilter()
	table.clear(excluded)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			table.insert(excluded, character)
		end
	end
	for _, tag in EXCLUDED_TAGS do
		for _, tagged in CollectionService:GetTagged(tag) do
			table.insert(excluded, tagged)
		end
	end
	params.FilterDescendantsInstances = excluded
	filterDirty = false
	pierced = false
end

local function markDirty()
	filterDirty = true
end

-- How far from `origin` along `direction` the camera may go: a sphere cast (the camera's own
-- size) and a ray (the sphere misses what it starts inside), passing through see-through parts.
local function reach(origin: Vector3, direction: Vector3): number
	local length = direction.Magnitude
	if length < 1e-3 then
		return 0
	end
	local radius = CameraConfig.OCCLUSION_PADDING
	local last = length
	for _ = 1, CameraConfig.MAX_PIERCE do
		local sphere = workspace:Spherecast(origin, radius, direction, params)
		local ray = workspace:Raycast(origin, direction, params)
		local hit: RaycastResult? = nil
		local hitDistance = length
		if sphere and sphere.Distance < hitDistance then
			hit, hitDistance = sphere, sphere.Distance
		end
		if ray and ray.Distance - radius < hitDistance then
			hit, hitDistance = ray, math.max(ray.Distance - radius, 0)
		end
		if not hit then
			return length
		end
		local part = hit.Instance
		if
			part:IsA("BasePart")
			and CameraRig.seeThrough(part.Transparency, part.LocalTransparencyModifier)
		then
			params:AddToFilter(part)
			pierced = true
			last = hitDistance
		else
			return hitDistance
		end
	end
	return last -- too many see-through layers: stop at the last one
end

local function systemSensitivity(device: CameraRig.Device): number
	local value = if device == "gamepad"
		then UserGameSettings.GamepadCameraSensitivity
		elseif device == "keyboard" then UserGameSettings.MouseSensitivity
		else 1
	return math.clamp(value, 0.1, 4)
end

local function turn(device: CameraRig.Device, x: number, y: number, dt: number)
	if x == 0 and y == 0 then
		return
	end
	local dYaw, dPitch =
		CameraRig.turn(device, x, y, dt, PresentationSettings.get(), systemSensitivity(device))
	yaw = CameraRig.wrapYaw(yaw + dYaw)
	pitch = CameraRig.clampPitch(pitch + dPitch)
end

-- Look input for this frame.
local function readLook(dt: number, mouseLocked: boolean)
	if mouseLocked then
		local delta = UserInputService:GetMouseDelta()
		if skipMouse > 0 then
			skipMouse -= 1
		else
			turn("keyboard", delta.X, delta.Y, dt)
		end
	end
	turn("gamepad", stick.X, stick.Y, dt)
	local action = touchAction
	if action then
		local rate = action:GetState()
		if typeof(rate) == "Vector2" then
			turn("touch", rate.X, rate.Y, dt)
		end
	end
end

-- Starts behind the body, at the default pitch, at full distance (a fresh body, the end of a
-- cinematic, the camera taking over from the standard one).
function ShoulderCamera.seed(root: BasePart)
	local look = root.CFrame.LookVector
	yaw = CameraRig.yawOf(look.X, look.Z, yaw)
	pitch = CameraRig.defaultPitch()
	side = CameraConfig.SHOULDER_OFFSET
	distance = CameraConfig.DISTANCE
	lastPivot = nil
end

-- Drops the next mouse deltas (the cursor just locked again).
function ShoulderCamera.settleMouse(frames: number)
	skipMouse = math.max(skipMouse, frames)
end

-- The touch drag binding only listens while the camera takes look input.
function ShoulderCamera.setTouchLook(on: boolean)
	local context = touchContext
	if context and context.Enabled ~= on then
		context.Enabled = on
	end
end

-- One frame: look input, then the framing and collision, then the camera.
function ShoulderCamera.step(
	camera: Camera,
	root: BasePart,
	dt: number,
	look: boolean,
	mouseLocked: boolean
)
	if look then
		readLook(dt, mouseLocked)
	end
	local position = root.Position
	local target = Vector3.new(position.X, position.Y + CameraConfig.PIVOT_HEIGHT, position.Z)
	local previous = lastPivot
	local cut = previous == nil
		or CameraRig.cuts(target.X - previous.X, target.Y - previous.Y, target.Z - previous.Z)
	pivotY = if cut then target.Y else CameraRig.follow(pivotY, target.Y, dt)
	lastPivot = target
	local pivot = Vector3.new(target.X, pivotY, target.Z)

	if filterDirty then
		refreshFilter()
	end
	local lx, ly, lz, rx, rz = CameraRig.basis(yaw, pitch)
	local right = Vector3.new(rx, 0, rz)
	local back = Vector3.new(-lx, -ly, -lz)
	side = if cut
		then reach(pivot, right * CameraConfig.SHOULDER_OFFSET)
		else CameraRig.relax(side, reach(pivot, right * CameraConfig.SHOULDER_OFFSET), dt)
	local shoulder = pivot + right * side
	local allowed = reach(shoulder, back * CameraConfig.DISTANCE)
	distance = if cut then allowed else CameraRig.relax(distance, allowed, dt)
	if pierced then
		params.FilterDescendantsInstances = excluded
		pierced = false
	end

	camera.CFrame = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0) + (shoulder + back * distance)
	camera.Focus = CFrame.new(pivot)
end

function ShoulderCamera.start()
	local function watchPlayer(player: Player)
		player.CharacterAdded:Connect(markDirty)
		player.CharacterRemoving:Connect(markDirty)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		watchPlayer(player)
		markDirty()
	end)
	Players.PlayerRemoving:Connect(markDirty)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	for _, tag in EXCLUDED_TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(markDirty)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(markDirty)
	end

	-- The right stick, from any gamepad.
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.zero
		end
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		stick = Vector2.zero
	end)

	-- Touch drags on free screen area.
	local context = Instance.new("InputContext")
	context.Name = ShoulderCamera.TOUCH_CONTEXT
	context.Priority = ShoulderCamera.TOUCH_PRIORITY
	context.Sink = false
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "TouchLook"
	action.Type = Enum.InputActionType.Direction2D
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.TouchDelta
	binding.Parent = action
	action.Parent = context
	context.Parent = Players.LocalPlayer:WaitForChild("PlayerScripts")
	touchContext = context
	touchAction = action
end

return ShoulderCamera
