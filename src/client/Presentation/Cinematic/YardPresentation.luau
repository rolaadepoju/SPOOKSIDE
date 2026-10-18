--!strict
-- THE YARD on the client (docs/architecture/THE_YARD.md): the Monster Hall's doors in THIS
-- player's own roster states, the CHOOSE prompt at a door on offer, the Keep Gate swinging as a
-- round goes through it, and this player's own graduation beat (the hero bell swings: Cinematic/
-- BellSwing; the path candles wake). It only reads what the server
-- publishes: the player's roster (PlayerGui.SpkData.Roster via Platform/RosterClient), the match
-- phase (ReplicatedStorage.MatchState) and the player's graduation view
-- (PlayerGui.SpkData.YardGraduation). Every other player sees their own doors on the same models;
-- nothing here is replicated or trusted. Reduced Motion snaps every move; Reduced Flash keeps the
-- light beats gentle. No per-frame work: tweens and change signals only.
--
-- The roster choice: a door on offer shows a CHOOSE prompt (keyboard E, the gamepad's X, a tap or
-- a click: the same keys as Grab). Triggering it calls RosterClient.choose(monsterId), which the
-- server validates (`roster.choose`); the door changes only when the republished roster says so.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local YardFolder = Shared:WaitForChild("Maps"):WaitForChild("Yard")
local DoorState = require(YardFolder:WaitForChild("DoorState"))
local Layout = require(YardFolder:WaitForChild("Layout"))
local YardGraduation = require(YardFolder:WaitForChild("YardGraduation"))
local Presentation = script.Parent.Parent
local PresentationSettings = require(Presentation:WaitForChild("PresentationSettings"))
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))
local BellSwing = require(script.Parent:WaitForChild("BellSwing"))
local MapTitle = require(script.Parent:WaitForChild("MapTitle"))
local Client = Presentation.Parent
local RosterClient = require(Client:WaitForChild("Platform"):WaitForChild("RosterClient"))
local Theme = require(Client:WaitForChild("UI"):WaitForChild("Theme"))

local YardPresentation = {}

-- Audio hooks: cues in Shared/Audio/SoundRegistry, played through Presentation/Audio/AudioPlayer.
YardPresentation.AUDIO_HOOKS = table.freeze({
	"Yard_Bell",
	"Yard_DoorWake",
	"Yard_DoorOpen",
	"Yard_Choose",
	"Yard_GateOpen",
})

local CANDLE = Color3.fromRGB(255, 186, 102)
local COLD = Color3.fromRGB(120, 130, 170)
local WINDOW_DARK = Color3.fromRGB(28, 22, 30)
local FLAME_DIM = Color3.fromRGB(150, 96, 54)
local DOOR_SECONDS = 0.9
local GATE_ANGLE = 100
local GATE_SECONDS = 1.3
local CANDLE_STEP = 0.18

local started = false
local graduating = false

local function reduced(): boolean
	return PresentationSettings.get().ReducedMotion == true
end

-- Each hook is a cue of the same name in Shared/Audio/SoundRegistry (silent until approved).
local function play(hook: string)
	AudioPlayer.play(hook)
	if RunService:IsStudio() then
		print("[Yard] audio hook " .. hook)
	end
end

-- StreamingEnabled: tagged pieces (persistent models) may arrive after the start.
local function eachTagged(tag: string, root: Instance, take: (Instance) -> ())
	local function consider(instance: Instance)
		if instance:IsDescendantOf(root) then
			take(instance)
		end
	end
	for _, instance in CollectionService:GetTagged(tag) do
		consider(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(consider)
end

-- Swinging leaves -----------------------------------------------------------------------------

type Leaf = { hinge: CFrame, sign: number, parts: { { part: BasePart, offset: CFrame } } }
type Swing = { leaves: { Leaf }, angle: number, value: NumberValue?, tween: Tween? }

-- A leaf (a part and everything under it) turning about `hinge`'s world position, in the rotation
-- of its model's pivot. `toward` is the local Z the leaf swings toward (+1 into the building).
local function leafOf(model: Model, leafName: string, hingeName: string, toward: number): Leaf?
	local leaf = model:FindFirstChild(leafName)
	local hinge = model:FindFirstChild(hingeName, true)
	if not (leaf and hinge and hinge:IsA("Attachment")) then
		return nil
	end
	local hingeCF = CFrame.new(hinge.WorldPosition) * model:GetPivot().Rotation
	local parts = {}
	local sum, count = Vector3.zero, 0
	local function add(part: Instance)
		if part:IsA("BasePart") then
			table.insert(parts, { part = part, offset = hingeCF:ToObjectSpace(part.CFrame) })
			sum += part.Position
			count += 1
		end
	end
	add(leaf)
	for _, descendant in leaf:GetDescendants() do
		add(descendant)
	end
	if count == 0 then
		return nil
	end
	local side = hingeCF:PointToObjectSpace(sum / count).X
	local extends = if side < 0 then -1 else 1
	return { hinge = hingeCF, sign = -extends * toward, parts = parts }
end

local function setAngle(swing: Swing, angle: number)
	swing.angle = angle
	for _, leaf in swing.leaves do
		local turn = leaf.hinge * CFrame.Angles(0, math.rad(angle * leaf.sign), 0)
		for _, entry in leaf.parts do
			entry.part.CFrame = turn * entry.offset
		end
	end
end

local function swingTo(swing: Swing, angle: number, seconds: number)
	if swing.tween then
		swing.tween:Cancel()
		swing.tween = nil
	end
	if reduced() or seconds <= 0 or math.abs(angle - swing.angle) < 0.01 then
		setAngle(swing, angle)
		return
	end
	local value = swing.value
	if not value then
		local made = Instance.new("NumberValue")
		made.Changed:Connect(function(current: number)
			setAngle(swing, current)
		end)
		swing.value = made
		value = made
	end
	local holder = value :: NumberValue
	holder.Value = swing.angle
	local tween = TweenService:Create(
		holder,
		TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Value = angle }
	)
	swing.tween = tween
	tween:Play()
end

-- Doors ----------------------------------------------------------------------------------------

type DoorRig = {
	monster: string,
	model: Model,
	swing: Swing,
	lockBar: BasePart?,
	interior: BasePart?,
	window: BasePart?,
	glow: PointLight?,
	innerGlow: PointLight?,
	label: TextLabel?,
	prompt: ProximityPrompt?,
	pulse: Tween?,
	state: string,
}

local doors: { [string]: DoorRig } = {}
local choosing = false

local function findLight(model: Model, name: string): PointLight?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("PointLight") then found else nil
end

local function findPart(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("BasePart") then found else nil
end

local function plaqueText(plaque: BasePart, monster: string): TextLabel
	local def = MonsterCatalog.get(monster)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Words"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 50
	surface.LightInfluence = 0.5
	surface.Parent = plaque
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(0.94, 0.58)
	name.Position = UDim2.fromScale(0.03, 0.04)
	name.FontFace = Theme.font.display
	name.TextScaled = true
	name.TextColor3 = Theme.palette.candleBright
	name.Text = if def then string.upper(def.displayName) else string.upper(monster)
	name.Parent = surface
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.Size = UDim2.fromScale(0.94, 0.32)
	line.Position = UDim2.fromScale(0.03, 0.64)
	line.FontFace = Theme.font.uiBold
	line.TextScaled = true
	line.TextColor3 = Theme.palette.bone
	line.Text = ""
	line.Parent = surface
	return line
end

local function choose(rig: DoorRig)
	if choosing then
		return
	end
	choosing = true
	play("Yard_Choose")
	AudioPlayer.monster(rig.monster, "Select") -- the chosen monster's own pick sting, layered
	task.spawn(function()
		local result = RosterClient.choose(rig.monster)
		if not result.ok then
			warn(string.format("[Yard] choose %s: %s", rig.monster, tostring(result.code)))
			local label = rig.label
			if label then
				label.Text = "NOT NOW"
			end
		end
		choosing = false
	end)
end

local function stopPulse(rig: DoorRig)
	if rig.pulse then
		rig.pulse:Cancel()
		rig.pulse = nil
	end
end

local function applyDoor(rig: DoorRig, door: DoorState.Door, animate: boolean)
	local look = DoorState.look(door.state)
	local before = rig.state
	rig.state = door.state
	stopPulse(rig)
	if rig.lockBar then
		rig.lockBar.Transparency = if look.lockBar then 0 else 1
	end
	if rig.interior then
		rig.interior.Transparency = if look.interior then 0.15 else 1
	end
	if rig.innerGlow then
		rig.innerGlow.Brightness = if look.interior then 1.4 else 0
	end
	local window = rig.window
	if window then
		window.Material = if look.glow > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		window.Color = if look.glow > 0 then CANDLE else WINDOW_DARK
	end
	local glow = rig.glow
	if glow then
		glow.Color = if look.warm then CANDLE else COLD
		local flash = PresentationSettings.allowsFlash()
		glow.Brightness = if flash then look.glow else math.min(look.glow, 1.2)
		if look.pulse and not reduced() then
			glow.Brightness = look.glow * 0.45
			local tween = TweenService:Create(
				glow,
				TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Brightness = if flash then look.glow * 1.25 else look.glow }
			)
			rig.pulse = tween
			tween:Play()
		end
	end
	if rig.label then
		rig.label.Text = DoorState.line(door)
	end
	local prompt = rig.prompt
	if prompt then
		prompt.Enabled = door.canChoose and not graduating
	end
	swingTo(rig.swing, look.leafAngle, if animate then DOOR_SECONDS else 0)
	if animate and before ~= door.state then
		if door.state == "available" then
			play("Yard_DoorWake")
		elseif door.state == "selected" then
			play("Yard_DoorOpen")
		end
	end
end

local function monsters(): { string }
	local list = {}
	for _, door in Layout.DOORS do
		table.insert(list, door.monster)
	end
	return list
end

local function refreshDoors(animate: boolean)
	-- DoorState reads a structural subset of the roster (its own RosterView), so the exact View type
	-- is widened here.
	local view: any = RosterClient.view()
	local derived = DoorState.derive(view, monsters())
	if graduating then
		derived = DoorState.graduation(derived)
	end
	for monster, rig in doors do
		local door = derived[monster]
		if door then
			applyDoor(rig, door, animate)
		end
	end
end

local function takeDoor(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local monster = instance:GetAttribute("Monster")
	if typeof(monster) ~= "string" or doors[monster] then
		return
	end
	local leaf = leafOf(instance, "Leaf", "Hinge", 1)
	local plaque = nil
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("Plaque") == true then
			plaque = descendant
		end
	end
	local rig: DoorRig = {
		monster = monster,
		model = instance,
		swing = { leaves = if leaf then { leaf } else {}, angle = 0 },
		lockBar = findPart(instance, "LockBar"),
		interior = findPart(instance, "Interior"),
		window = nil,
		glow = findLight(instance, "Glow"),
		innerGlow = findLight(instance, "InteriorGlow"),
		label = if plaque then plaqueText(plaque, monster) else nil,
		prompt = nil,
		pulse = nil,
		state = "",
	}
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("Window") == true then
			rig.window = descendant
		end
	end
	local frame = instance:FindFirstChild("Frame")
	if frame and frame:IsA("BasePart") then
		local def = MonsterCatalog.get(monster)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ChoosePrompt"
		prompt.ActionText = "CHOOSE"
		prompt.ObjectText = if def then string.upper(def.displayName) else string.upper(monster)
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.MaxActivationDistance = Layout.DOOR_PROMPT_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.ClickablePrompt = true
		prompt.Enabled = false
		prompt.Triggered:Connect(function()
			choose(rig)
		end)
		prompt.Parent = frame
		rig.prompt = prompt
	end
	doors[monster] = rig
	refreshDoors(false)
end

-- Gates ----------------------------------------------------------------------------------------

local gates: { [string]: Swing } = {}

local function phase(): string?
	local folder = ReplicatedStorage:FindFirstChild("MatchState")
	local value = folder and folder:GetAttribute("Phase")
	return if typeof(value) == "string" then value else nil
end

local function updateKeepGate()
	local gate = gates.Keep
	if gate then
		swingTo(gate, if Layout.keepGateOpen(phase()) then GATE_ANGLE else 0, GATE_SECONDS)
	end
end

local function takeGate(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local id = instance:GetAttribute("GateId")
	local toward = instance:GetAttribute("OpenToward")
	if typeof(id) ~= "string" or gates[id] then
		return
	end
	local dir = if typeof(toward) == "number" then toward else 1
	local leaves = {}
	for _, pair in { { "LeafL", "HingeL" }, { "LeafR", "HingeR" } } do
		local leaf = leafOf(instance, pair[1], pair[2], dir)
		if leaf then
			table.insert(leaves, leaf)
		end
	end
	gates[id] = { leaves = leaves, angle = 0 }
	if id == "Keep" then
		updateKeepGate()
	end
end

-- The graduation beat (this player only) ------------------------------------------------------

-- A candle: its light, and (the Blender YARD_Candle) its untextured FlameCup, dim or awake.
type Candle = { order: number, light: PointLight, cup: BasePart? }
local candles: { Candle } = {}

local function wake(candle: Candle, awake: boolean)
	candle.light.Brightness = if awake then 1.6 else 0.35
	candle.light.Range = if awake then 10 else 7
	local cup = candle.cup
	if cup then
		cup.Color = if awake then CANDLE else FLAME_DIM
	end
end

local function takeCandle(instance: Instance)
	local order = instance:GetAttribute("IgniteOrder")
	local flame = instance:FindFirstChild("Flame", true)
	local light = flame and flame:FindFirstChildOfClass("PointLight")
	if typeof(order) == "number" and light then
		local cup = instance:FindFirstChild("FlameCup", true)
		local candle: Candle = {
			order = order,
			light = light,
			cup = if cup and cup:IsA("BasePart") then cup else nil,
		}
		table.insert(candles, candle)
		table.sort(candles, function(a, b)
			return a.order < b.order
		end)
		if graduating then
			wake(candle, true)
		end
	end
end

local function setCandles(awake: boolean)
	local step = if awake and not reduced() then CANDLE_STEP else 0
	task.spawn(function()
		local lastOrder = nil
		for _, candle in candles do
			if step > 0 and lastOrder ~= nil and candle.order ~= lastOrder then
				task.wait(step)
			end
			lastOrder = candle.order
			wake(candle, awake)
		end
	end)
end

local function ringBell(yard: Instance)
	play("Yard_Bell")
	local glow = yard:FindFirstChild("BellGlow", true)
	if glow and glow:IsA("PointLight") then
		glow.Brightness = if PresentationSettings.allowsFlash() then 5 else 2
		TweenService:Create(glow, TweenInfo.new(1.6), { Brightness = 0 }):Play()
	end
	for _, bell in CollectionService:GetTagged("YardBell") do
		if bell:IsA("Model") and bell:IsDescendantOf(yard) then
			BellSwing.ring(bell, reduced())
		end
	end
end

local function gradCollider(yard: Instance): BasePart?
	local found = yard:FindFirstChild("Collider_GradGate", true)
	return if found and found:IsA("BasePart") then found else nil
end

local gradOpen = false

local function setGradGate(yard: Instance, open: boolean)
	if gradOpen == open then
		return
	end
	gradOpen = open
	local gate = gates.Grad
	if gate then
		swingTo(gate, if open then GATE_ANGLE else 0, GATE_SECONDS)
	end
	for _, name in { "GateLampL", "GateLampR" } do
		local lamp = yard:FindFirstChild(name, true)
		local glow = lamp and lamp:FindFirstChildOfClass("PointLight")
		if glow then
			glow.Brightness = if open then 2 else 0
		end
	end
	-- Only this client's character simulates against this local switch; the server checks the
	-- threshold itself and times the beat out anyway.
	local collider = gradCollider(yard)
	if collider then
		collider.CanCollide = not open
	end
	if open then
		play("Yard_GateOpen")
	end
end

local beatStartedAt: number? = nil

local function onGraduation(yard: Instance, raw: string)
	local ok, view = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	local stage = if ok and typeof(view) == "table" then view.stage else "none"
	if stage == nil or stage == "none" then
		if graduating then
			graduating = false
			beatStartedAt = nil
			setCandles(false)
			setGradGate(yard, false)
			refreshDoors(true)
		end
		return
	end
	local startedAt = if typeof(view.startedAt) == "number" then view.startedAt else 0
	if beatStartedAt ~= startedAt then
		-- A new beat: the bell, every door, the candles toward the exit, the line, then the gate.
		beatStartedAt = startedAt
		graduating = true
		ringBell(yard)
		refreshDoors(true)
		setCandles(true)
		MapTitle.banner(
			if typeof(view.line) == "string" then view.line else YardGraduation.LINE,
			3.2
		)
		local openAt = if typeof(view.openAt) == "number" then view.openAt else 0
		task.delay(math.max(0, openAt - workspace:GetServerTimeNow()), function()
			if graduating and beatStartedAt == startedAt then
				setGradGate(yard, true)
			end
		end)
	end
	if stage == "open" or stage == "leaving" then
		setGradGate(yard, true)
	end
end

local function watchGraduation(yard: Instance)
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local holder = playerGui:WaitForChild("SpkData", math.huge)
		local value = holder:WaitForChild("YardGraduation", math.huge)
		if not value:IsA("StringValue") then
			return
		end
		value.Changed:Connect(function()
			onGraduation(yard, value.Value)
		end)
		onGraduation(yard, value.Value)
	end)
end

-- Start ----------------------------------------------------------------------------------------

function YardPresentation.start()
	if started then
		return
	end
	started = true
	local yard = workspace:WaitForChild("Yard", 60)
	if not yard then
		warn("[Yard] no Yard on this place")
		return
	end
	eachTagged("YardGate", yard, takeGate)
	eachTagged("YardDoor", yard, takeDoor)
	eachTagged("YardCandle", yard, takeCandle)
	RosterClient.onChanged(function()
		refreshDoors(true)
	end)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("MatchState", math.huge)
		folder:GetAttributeChangedSignal("Phase"):Connect(updateKeepGate)
		updateKeepGate()
	end)
	watchGraduation(yard)
end

return YardPresentation
