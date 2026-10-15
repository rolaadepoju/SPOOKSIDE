--!strict
-- The First Knock's world presentation on the client (docs/tutorial/THE_FIRST_KNOCK.md): the lane's
-- lanterns waking in order, the crooked sign turning to show "NEW MONSTER? KNOCK.", the door
-- answering the knock (its eye slit lights) and swinging open, the gates' leaves, the display name
-- boards, the hero bell's swing (Cinematic/BellSwing) and the audio hooks (Shared/Tutorial/FirstKnockAudio). It only reads what the server publishes
-- on workspace.Map.FirstKnock (Tutorial/FirstKnockWorld); the server switches every collider, so a
-- late or skipped animation can never block or open a path. Reduced Motion snaps every move;
-- Reduced Flash keeps the light beats gentle.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local Tutorial = Shared:WaitForChild("Tutorial")
local FirstKnockAudio = require(Tutorial:WaitForChild("FirstKnockAudio"))
local FirstKnockView = require(Shared:WaitForChild("UX"):WaitForChild("FirstKnockView"))
local Layout = require(Tutorial:WaitForChild("FirstKnockLayout"))
local MapLayout = require(Shared:WaitForChild("Maps"):WaitForChild("MapLayout"))
local BellSwing = require(script.Parent:WaitForChild("BellSwing"))
local PresentationSettings = require(script.Parent.Parent:WaitForChild("PresentationSettings"))
local AudioPlayer = require(script.Parent.Parent:WaitForChild("Audio"):WaitForChild("AudioPlayer"))
local PumpkinPresenter =
	require(script.Parent.Parent:WaitForChild("Objective"):WaitForChild("PumpkinPresenter"))
local Theme = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("Theme"))

local FirstKnockPresentation = {}

local OPEN_ANGLE = 100 -- degrees a gate leaf swings away from the player
local GATE_SPEED = 120 -- degrees per second for an ordinary open
local LANTERN_STEP = 0.32
local SIGN_RANGE = 16
local SLIT_LIT = Color3.fromRGB(255, 186, 102)
local SLIT_DARK = Color3.fromRGB(28, 22, 30)

local state: Folder? = nil
local started = false

local function reduced(): boolean
	return PresentationSettings.get().ReducedMotion == true
end

-- Audio hooks: each is a cue of the same name in Shared/Audio/SoundRegistry, in the group
-- FirstKnockAudio assigns, played through AudioPlayer (silent until approved and uploaded).
function FirstKnockPresentation.play(hook: string)
	if not FirstKnockAudio.isHook(hook) then
		return
	end
	AudioPlayer.play(hook)
	if RunService:IsStudio() then
		print("[FirstKnock] audio hook " .. hook)
	end
end

local function attr(name: string): any
	local folder = state
	return if folder then folder:GetAttribute(name) else nil
end

-- Gates ------------------------------------------------------------------------------------------

type Leaf = { hinge: CFrame, dir: number, parts: { { part: BasePart, offset: CFrame } } }
type Gate = {
	id: string,
	leaves: { Leaf },
	angle: number,
	applied: number,
	occluding: boolean?,
}

-- Camera occlusion (Server/Maps/MapVisuals): a shut gate's leaves stop the shoulder camera the way
-- the kit buildings do (CanCollide and CanQuery in the occluder group, which never collides with
-- characters), so standing by a shut gate never puts the camera behind its planks (live
-- playtest). Client-local and only while shut: then the leaves stand on the server's own shut
-- collider, which alone blocks bodies; a swinging or open leaf is art only, and the server's
-- copies never move, so the server's pumpkin never meets a leaf.
local SHUT_ANGLE = 0.5 -- degrees: a leaf this close to closed counts as shut

local function setOccluding(gate: Gate, on: boolean)
	if gate.occluding == on then
		return
	end
	gate.occluding = on
	for _, leaf in gate.leaves do
		for _, entry in leaf.parts do
			local part = entry.part
			part.CollisionGroup = if on then MapLayout.OCCLUDER_GROUP else "Default"
			part.CanCollide = on
			part.CanQuery = on
		end
	end
end

local gates: { [string]: Gate } = {}

local function leafFrom(container: Instance, hinge: CFrame, dir: number): Leaf
	local parts = {}
	for _, part in container:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, { part = part, offset = hinge:ToObjectSpace(part.CFrame) })
		end
	end
	return { hinge = hinge, dir = dir, parts = parts }
end

-- StreamingEnabled: tagged presentation pieces (persistent models on the server) may arrive after
-- this module starts; each one is taken up whenever it shows up.
local function eachTagged(tag: string, map: Instance, take: (Instance) -> ())
	local function consider(instance: Instance)
		if instance:IsDescendantOf(map) then
			take(instance)
		end
	end
	for _, instance in CollectionService:GetTagged(tag) do
		consider(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(consider)
end

local function apply(gate: Gate)
	setOccluding(gate, math.abs(gate.angle) < SHUT_ANGLE)
	if math.abs(gate.angle - gate.applied) < 0.01 then
		return
	end
	gate.applied = gate.angle
	for _, leaf in gate.leaves do
		local turn = leaf.hinge * CFrame.Angles(0, math.rad(gate.angle * leaf.dir), 0)
		for _, entry in leaf.parts do
			entry.part.CFrame = turn * entry.offset
		end
	end
end

-- Where each gate's leaves should be now, and how fast they get there.
local function gateTarget(id: string): (number, number)
	if id == "Dash" then
		local phase = attr("Dash")
		if phase == "closing" then
			local closesAt = attr("DashClosesAt")
			local left = if typeof(closesAt) == "number"
				then math.max(0.05, closesAt - workspace:GetServerTimeNow())
				else 0.3
			return 0, OPEN_ANGLE / left
		elseif phase == "shut" then
			return 0, 600
		end
		return OPEN_ANGLE, OPEN_ANGLE / 0.6
	end
	return if attr(id) == "open" then OPEN_ANGLE else 0, GATE_SPEED
end

local function takeGate(model: Instance)
	local id = model:GetAttribute("GateId")
	if typeof(id) ~= "string" then
		return
	end
	local leaves: { Leaf } = {}
	local doorLeaf = model:FindFirstChild("Leaf")
	local doorHinge = doorLeaf and doorLeaf:GetAttribute("Hinge")
	if typeof(doorHinge) == "CFrame" then
		table.insert(leaves, leafFrom(model, doorHinge, 1))
	end
	for _, child in model:GetChildren() do
		local hinge = child:GetAttribute("Hinge")
		local side = child:GetAttribute("Side")
		if child:IsA("Model") and typeof(hinge) == "CFrame" and typeof(side) == "number" then
			table.insert(leaves, leafFrom(child, hinge, -side))
		end
	end
	-- A fresh copy arrives closed; it takes the state it should be in at once.
	local gate: Gate = { id = id, leaves = leaves, angle = 0, applied = 0, occluding = nil }
	gates[id] = gate
	gate.angle = (gateTarget(id))
	apply(gate)
end

local function stepGates(dt: number)
	local snap = reduced()
	for id, gate in gates do
		local target, speed = gateTarget(id)
		if snap then
			gate.angle = target
		else
			local delta = target - gate.angle
			local stepSize = speed * dt
			gate.angle = if math.abs(delta) <= stepSize
				then target
				else gate.angle + math.sign(delta) * stepSize
		end
		apply(gate)
	end
end

-- The door's eye slit (the Blender PeepSlit or its TEMP stand-in) and its light, lit or dark.
local function lightSlit(lit: boolean)
	local map = workspace:FindFirstChild("Map")
	local slit = map and map:FindFirstChild("PeepSlit", true)
	if not (slit and slit:IsA("BasePart")) then
		return
	end
	local glow = slit:FindFirstChild("SlitGlow")
	if not lit then
		slit.Material = Enum.Material.SmoothPlastic
		slit.Color = SLIT_DARK
		if glow and glow:IsA("PointLight") then
			glow.Brightness = 0
		end
		return
	end
	slit.Material = Enum.Material.Neon
	TweenService:Create(slit, TweenInfo.new(0.35), { Color = SLIT_LIT }):Play()
	if glow and glow:IsA("PointLight") then
		local brightness = if PresentationSettings.allowsFlash() then 2.6 else 1.2
		TweenService:Create(glow, TweenInfo.new(0.35), { Brightness = brightness }):Play()
	end
end

-- The door's answer: the peep slit lights, the door rattles three times, then it opens.
local function doorAnswer()
	local gate = gates.Door
	FirstKnockPresentation.play("Tutorial_Knock")
	lightSlit(true)
	if not gate or reduced() then
		return
	end
	task.spawn(function()
		for knock = 1, 3 do
			gate.angle = if knock % 2 == 0 then -1.2 else 1.6
			apply(gate)
			task.wait(0.09)
			gate.angle = 0
			apply(gate)
			task.wait(0.28)
		end
	end)
end

-- Lanterns ---------------------------------------------------------------------------------------

local lanterns: { { order: number, lights: { Light } } } = {}
local lit = false

local function takeLantern(holder: Instance)
	local order = holder:GetAttribute("IgniteOrder")
	if typeof(order) ~= "number" or order <= 0 then
		return
	end
	local lights = {}
	for _, light in holder:GetDescendants() do
		if light:IsA("Light") then
			light.Enabled = lit -- a lantern arriving after the lane woke is already lit
			table.insert(lights, light)
		end
	end
	table.insert(lanterns, { order = order, lights = lights })
	table.sort(lanterns, function(a, b)
		return a.order < b.order
	end)
end

-- Wakes the lane's lanterns in order (all at once under Reduced Motion). Safe to call again.
function FirstKnockPresentation.igniteLanterns()
	if lit then
		return
	end
	lit = true
	FirstKnockPresentation.play("Tutorial_Bell")
	local step = if reduced() then 0 else LANTERN_STEP
	task.spawn(function()
		for _, lantern in lanterns do
			for _, light in lantern.lights do
				light.Enabled = true
			end
			if step > 0 then
				task.wait(step)
			end
		end
	end)
end

-- The crooked sign ------------------------------------------------------------------------------

local signFlipped = false
local signParts: { { part: BasePart, offset: CFrame } } = {}
local signPivot: CFrame? = nil

local function surfaceText(part: BasePart, lines: { { text: string, font: Font, color: Color3 } })
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Words"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 60
	surface.LightInfluence = 0.55
	surface.Parent = part
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = surface
	for index, line in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size =
			UDim2.fromScale(0.92, if #lines == 1 then 0.8 else (index == 1 and 0.55 or 0.3))
		label.FontFace = line.font
		label.TextScaled = true
		label.TextColor3 = line.color
		label.Text = line.text
		label.LayoutOrder = index
		label.Parent = surface
	end
end

local function turnSign(degrees: number)
	local pivot = signPivot
	if not pivot then
		return
	end
	local turn = pivot * CFrame.Angles(0, math.rad(degrees), 0)
	for _, entry in signParts do
		entry.part.CFrame = turn * entry.offset
	end
end

local function takeSign(board: Instance)
	if not board:IsA("Model") then
		return
	end
	local notice = nil
	for _, part in board:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("Notice") == true then
			notice = part
		end
	end
	if notice and not notice:FindFirstChild("Words") then
		surfaceText(notice, {
			{ text = FirstKnockView.SIGN, font = Theme.font.display, color = Theme.text.onPaper },
		})
	end
	local center = board:GetBoundingBox()
	local pivot = CFrame.new(center.Position)
	signPivot = pivot
	table.clear(signParts)
	for _, part in board:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(signParts, { part = part, offset = pivot:ToObjectSpace(part.CFrame) })
		end
	end
	if signFlipped then
		turnSign(180) -- arrived after the flip: shown turned
	end
end

local function flipSign()
	if signFlipped then
		return
	end
	signFlipped = true
	if reduced() then
		turnSign(180)
		return
	end
	local value = Instance.new("NumberValue")
	value.Changed:Connect(turnSign)
	local tween = TweenService:Create(
		value,
		TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Value = 180 }
	)
	tween.Completed:Once(function()
		value:Destroy()
	end)
	tween:Play()
end

-- Display name boards and the bell --------------------------------------------------------------

local function labelDisplay(board: Instance)
	local monster = board:GetAttribute("Monster")
	local def = if typeof(monster) == "string" then MonsterCatalog.get(monster) else nil
	if board:IsA("BasePart") and def and not board:FindFirstChild("Words") then
		surfaceText(board, {
			{
				text = string.upper(def.displayName),
				font = Theme.font.display,
				color = Theme.palette.candleBright,
			},
			{ text = def.title, font = Theme.font.uiBold, color = Theme.palette.bone },
		})
	end
end

local function ringBell(map: Instance)
	FirstKnockPresentation.play("Tutorial_FinalBell")
	local top = map:FindFirstChild("BellTop", true)
	local glow = top and top:FindFirstChild("BellGlow")
	if glow and glow:IsA("PointLight") then
		local peak = if PresentationSettings.allowsFlash() then 6 else 2
		glow.Brightness = peak
		TweenService:Create(glow, TweenInfo.new(1.4), { Brightness = 0 }):Play()
	end
	for _, bell in CollectionService:GetTagged("FirstKnockBell") do
		if bell:IsA("Model") and bell:IsDescendantOf(map) then
			BellSwing.ring(bell, reduced())
		end
	end
end

-- The pumpkin's reveal past the gate: the hero pumpkin's own reveal beat (the shared presenter
-- every Keep match uses: it settles in, flicks its stem and swells warm) plus the audio hook.
local function revealPumpkin()
	FirstKnockPresentation.play("Tutorial_PumpkinReveal")
	PumpkinPresenter.reveal()
end

local function watchDisplays(map: Instance)
	local function watch(model: Instance)
		if model:IsA("Model") and model:GetAttribute("FirstKnockDisplay") ~= nil then
			model:GetAttributeChangedSignal("abAt"):Connect(function()
				FirstKnockPresentation.play("Tutorial_MonsterPreview")
			end)
		end
	end
	for _, tagged in CollectionService:GetTagged("SpikeActor") do
		watch(tagged)
	end
	CollectionService:GetInstanceAddedSignal("SpikeActor"):Connect(watch)
	local _ = map
end

-- Start ------------------------------------------------------------------------------------------

function FirstKnockPresentation.start()
	if started then
		return
	end
	started = true
	local map = workspace:WaitForChild("Map", 60)
	local folder = map and map:WaitForChild("FirstKnock", 30)
	if not (map and folder and folder:IsA("Folder")) then
		warn("[FirstKnock] no tutorial world on this place")
		return
	end
	state = folder
	eachTagged("FirstKnockGate", map, takeGate)
	eachTagged("FirstKnockLantern", map, takeLantern)
	eachTagged("FirstKnockSign", map, takeSign)
	eachTagged("FirstKnockDisplay", map, labelDisplay)
	watchDisplays(map)
	if attr("Stage") ~= "ARRIVAL" then
		FirstKnockPresentation.igniteLanterns() -- a respawn or late attach: the lane is already lit
		flipSign()
	end
	if attr("Door") == "answering" or attr("Door") == "open" then
		lightSlit(true) -- the door already answered
	end
	folder:GetAttributeChangedSignal("Door"):Connect(function()
		local door = attr("Door")
		if door == "answering" then
			doorAnswer()
		elseif door == "open" then
			FirstKnockPresentation.play("Tutorial_DoorOpen")
		end
	end)
	folder:GetAttributeChangedSignal("Dash"):Connect(function()
		if attr("Dash") == "closing" then
			FirstKnockPresentation.play("Tutorial_DashGate")
		end
	end)
	folder:GetAttributeChangedSignal("Exit"):Connect(function()
		if attr("Exit") == "open" then
			FirstKnockPresentation.play("Tutorial_GateOpen")
		end
	end)
	folder:GetAttributeChangedSignal("BellAt"):Connect(function()
		-- 0 is the reset value (it also arrives with the folder's first replication): no ring.
		local at = attr("BellAt")
		if type(at) == "number" and at > 0 then
			ringBell(map)
		end
	end)
	PumpkinPresenter.setLesson(Layout.pumpkinLesson(attr("Stage")))
	folder:GetAttributeChangedSignal("Stage"):Connect(function()
		local stage = attr("Stage")
		PumpkinPresenter.setLesson(Layout.pumpkinLesson(stage))
		if stage == "GRAB" then
			revealPumpkin()
		elseif stage == "LIT_FUSE" then
			FirstKnockPresentation.play("Tutorial_LitFuseLesson")
		elseif stage == "ARRIVAL" then
			-- A restart (the runner left and someone else took the server): the lane sleeps again.
			lightSlit(false)
			lit = false
			for _, lantern in lanterns do
				for _, light in lantern.lights do
					light.Enabled = false
				end
			end
		end
	end)
	local signSpot = Vector3.new(Layout.SIGN.x, Layout.SIGN.y, Layout.SIGN.z)
	RunService.Heartbeat:Connect(function(dt)
		stepGates(dt)
		if not signFlipped and lit then
			local body = Players.LocalPlayer.Character
			local root = body and body:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				if (root.Position - signSpot).Magnitude <= SIGN_RANGE then
					flipSign()
				end
			end
		end
	end)
end

return FirstKnockPresentation
