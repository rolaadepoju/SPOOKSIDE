--!strict
-- MARKETING CAPTURE ONLY (marketing/tiktok/ad01/source/capture.project.json). No production
-- project mounts this file.
--
-- A cinematic spectator camera for recording the TikTok ad from a live Studio Play session, plus
-- a clean frame: every ScreenGui, the Roblox top bar and chat hidden while `hud` is false.
--
-- The camera can roll 90 degrees (`camRoll`), so the landscape Studio viewport records a
-- portrait frame at full resolution; OBS rotates it back upright.
--
-- Settings are attributes on ReplicatedStorage.AdCapture (set by AdDirector or by hand):
--   camMode   "game" (the game's own camera) | "follow" | "fixed"
--   camTarget a model name in workspace ("Dummy9001", "Pumpkin"), or "holder"
--   follow:   camFwd, camSide, camUp     offset from the target in its heading frame (studs)
--             camHeading "move" (smoothed travel direction) | "world" (camYaw degrees)
--   fixed:    camPos (Vector3)          the camera stays put and pans with the target
--   camLookUp, camLookFwd               look-at offset from the target
--   camFov    horizontal field of view of the final portrait frame (degrees)
--   camFovTo, camFovTime                a slow push to camFovTo over camFovTime seconds
--   camSmooth position smoothing rate (higher is tighter)
--   camRoll   degrees (90 for portrait capture)
--   punch     incremented on each heavy hit: a small FOV punch and a two-frame nudge
--   camHitHold, camHitTarget   on a heavy hit, stop where the camera is and watch camHitTarget
--   camLockY  follow on the ground plane only (jumps and vaults read as arcs)
--   camSnapN  bump to cut straight to the current settings

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local player = Players.LocalPlayer
local capture = ReplicatedStorage:WaitForChild("AdCapture") :: Configuration
local camera = workspace.CurrentCamera

local function attr(name: string, default: any): any
	local value = capture:GetAttribute(name)
	if value == nil then
		return default
	end
	return value
end

-- Clean frame --------------------------------------------------------------------------------

local coreState: boolean? = nil

local function hideUi()
	local hud = attr("hud", false)
	local gui = player:FindFirstChild("PlayerGui")
	if gui then
		for _, child in gui:GetChildren() do
			if child:IsA("ScreenGui") and child.Name ~= "AdGuide" then
				if child.Enabled == hud then
					continue
				end
				if not hud then
					child:SetAttribute("AdWasEnabled", child.Enabled)
					child.Enabled = false
				elseif child:GetAttribute("AdWasEnabled") then
					child.Enabled = true
				end
			end
		end
	end
	if coreState ~= hud then
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, hud)
			StarterGui:SetCore("TopbarEnabled", hud)
		end)
		if ok then
			coreState = hud
		end
	end
	local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if window then
		window.Enabled = hud
	end
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	if bar then
		bar.Enabled = hud
	end
end

task.spawn(function()
	while true do
		hideUi()
		task.wait(0.1)
	end
end)

-- Camera -------------------------------------------------------------------------------------

local function findTarget(name: string): BasePart?
	if name == "holder" then
		name = attr("holder", "")
		if name == "" then
			name = "Pumpkin" -- nobody carries it: watch the pumpkin
		end
	end
	local inst = workspace:FindFirstChild(name)
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		local root = inst:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end
		return inst.PrimaryPart
	end
	return nil
end

local smoothPos: Vector3? = nil
local smoothLook: Vector3? = nil
local heading = Vector3.new(0, 0, -1)
local fovStart = 0
local fovStartTime = 0
local lastFovTo = -1
local punchCount = attr("punch", 0) :: number
local punchTime = -10
local holdPos: Vector3? = nil
local lockY: number? = nil
local lastSnapN = attr("camSnapN", 0)
local lastMode = ""
local lastTarget = ""

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Roblox's FieldOfView is vertical on screen; with a 90 degree roll the screen's vertical axis
-- becomes the portrait frame's horizontal one.
local function setFov(horizontal: number, roll: number)
	if math.abs(roll) > 45 then
		camera.FieldOfView = horizontal
	else
		local viewport = camera.ViewportSize
		local aspect = viewport.X / math.max(1, viewport.Y)
		local v = 2 * math.deg(math.atan(math.tan(math.rad(horizontal) / 2) / aspect))
		camera.FieldOfView = math.clamp(v, 1, 120)
	end
end

local function update(dt: number)
	local mode = attr("camMode", "game")
	if mode == "game" then
		smoothPos = nil
		lastMode = mode
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local targetName = attr("camTarget", "Pumpkin")
	local now = os.clock()
	-- camSnapN: the server bumps it to cut the camera to a new setup (a counter, because a client
	-- write to a server attribute would never replicate back).
	local snapN = attr("camSnapN", 0)
	local snap = mode ~= lastMode or targetName ~= lastTarget or snapN ~= lastSnapN
	lastSnapN = snapN
	lastMode = mode
	lastTarget = targetName
	if snap then
		holdPos = nil
	end

	-- Impact: the punch, and (camHitHold) the camera stops where it is and watches the loose
	-- pumpkin, then whoever grabs it (camHitTarget, default "holder").
	local punches = attr("punch", 0)
	if punches ~= punchCount then
		punchCount = punches
		if attr("camPunch", true) then
			punchTime = now
		end
		if attr("camHitHold", false) and smoothPos and not holdPos then
			holdPos = smoothPos
		end
	end
	if holdPos then
		targetName = attr("camHitTarget", "holder")
	end
	local target = findTarget(targetName)

	local focus = if target then target.Position else (smoothLook or camera.Focus.Position)
	-- camLockY: follow on the ground plane only, so jumps and vaults read as arcs in frame.
	if snap or not lockY then
		lockY = focus.Y
	end
	if attr("camLockY", false) then
		focus = Vector3.new(focus.X, lockY :: number, focus.Z)
	end

	-- Heading: the target's smoothed travel direction (stable through turns and ragdolls).
	if target then
		local velocity = flat(target.AssemblyLinearVelocity)
		if velocity.Magnitude > 4 then
			local alpha = 1 - math.exp(-dt * attr("camTurn", 3))
			heading = heading:Lerp(velocity.Unit, alpha)
			if heading.Magnitude > 1e-3 then
				heading = heading.Unit
			end
		end
	end
	if attr("camHeading", "move") == "world" or snap and not target then
		local yaw = math.rad(attr("camYaw", 0))
		heading = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	end
	local right = heading:Cross(Vector3.yAxis)

	local desiredPos: Vector3
	if holdPos then
		desiredPos = holdPos
	elseif mode == "fixed" then
		desiredPos = attr("camPos", Vector3.new(0, 10, 0))
	else
		desiredPos = focus
			+ heading * attr("camFwd", 10)
			+ right * attr("camSide", 0)
			+ Vector3.yAxis * attr("camUp", 3)
	end
	local desiredLook = focus
		+ Vector3.yAxis * attr("camLookUp", 2)
		+ heading * attr("camLookFwd", 0)

	local rate = attr("camSmooth", 6)
	local alpha = 1 - math.exp(-dt * rate)
	local lookAlpha = 1 - math.exp(-dt * attr("camLookSmooth", rate * 1.6))
	if snap or not smoothPos or not smoothLook then
		smoothPos = desiredPos
		smoothLook = desiredLook
	else
		smoothPos = (smoothPos :: Vector3):Lerp(desiredPos, alpha)
		smoothLook = (smoothLook :: Vector3):Lerp(desiredLook, lookAlpha)
	end

	-- Field of view: a base value, an optional slow push, and the impact punch.
	local fovTo = attr("camFovTo", -1)
	local fov = attr("camFov", 50)
	if fovTo ~= lastFovTo or snap then
		lastFovTo = fovTo
		fovStart = fov
		fovStartTime = now
	end
	if fovTo > 0 then
		local t = math.clamp((now - fovStartTime) / math.max(0.05, attr("camFovTime", 2)), 0, 1)
		t = t * t * (3 - 2 * t)
		fov = fovStart + (fovTo - fovStart) * t
	end
	local since = now - punchTime
	local nudge = Vector3.zero
	if since < 0.35 then
		-- In fast (0.05 s), out slow: a restrained push, never a flash.
		local k = if since < 0.05 then since / 0.05 else 1 - (since - 0.05) / 0.3
		k = math.clamp(k, 0, 1)
		fov -= attr("camPunchFov", 4) * k
		if since < 0.07 then
			nudge = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 0.25
		end
	end

	local roll = attr("camRoll", 90)
	local cf = CFrame.lookAt(smoothPos :: Vector3, smoothLook :: Vector3)
	cf *= CFrame.new(nudge)
	cf *= CFrame.Angles(0, 0, math.rad(roll))
	camera.CFrame = cf
	camera.Focus = CFrame.new(smoothLook :: Vector3)
	setFov(fov, roll)
end

pcall(function()
	RunService:UnbindFromRenderStep("AdCamera") -- an older copy (hot reload)
end)
RunService:BindToRenderStep("AdCamera", Enum.RenderPriority.Last.Value + 10, update)
print("[AdCamera] ready")
