--!strict
-- Client-only presentation effects (carrier beacon/tether, INK SNAP, Hex Gust). Nothing here
-- touches gameplay state: every effect is started from server-authoritative replicated state
-- (holder, confirmed hits, authoritative attack times), never from animation markers, and gameplay
-- never waits on one. Proven in the character spike (spike Presentation.luau).
--
-- Effect language (art bible): plum ink, cream, restrained red signal, pumpkin orange; strong
-- silhouettes; no white flash, no strobe. Comfort settings (Presentation/PresentationSettings):
-- camera punches scale with CameraShake and stop under ReducedCameraMotion; the full-screen grade
-- and light pulse are skipped under ReducedFlash.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CameraConfig = require(Shared:WaitForChild("Input"):WaitForChild("CameraConfig"))
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local PumpkinVisual = require(Shared:WaitForChild("Pumpkin"):WaitForChild("PumpkinVisual"))
local PresentationSettings = require(script.Parent.PresentationSettings)
local PumpkinPresenter = require(script.Parent.Objective.PumpkinPresenter)

local Effects = {}

-- Palette (art bible: plum ink, cream, restrained red signal, pumpkin orange).
local PUMPKIN = Color3.fromRGB(255, 140, 0)
local INK = Color3.fromRGB(28, 14, 34)
local PLUM = Color3.fromRGB(176, 118, 196)
local CREAM = Color3.fromRGB(240, 222, 186)
local AMBER = Color3.fromRGB(255, 176, 72)
local SIGNAL_RED = Color3.fromRGB(196, 38, 46)
-- The claw slashes are seen THROUGH the plum ink grade (TintColor multiplies the frame), so their
-- core is counter-tinted: (255, 90, 52) x PLUM lands near (176, 41, 40), the Pounce signal red.
-- A cream core went pink/magenta under the grade, which reads as the Witch/Gust family.
local SLASH_CORE = Color3.fromRGB(255, 90, 52)

-- Carrier ------------------------------------------------------------------------------------

-- Marks `carrier` as holding `pumpkin`: a soft pumpkin-coloured outline on the carrier (beacon)
-- and a short curl-shaped tether from the head socket up to the pumpkin's underside. The carry
-- point itself is gameplay and is not moved. Returns a cleanup function.
-- `anchor` overrides where the tether starts (e.g. a skin's own HatAttachment socket); by
-- default it starts on top of the gameplay Head.
-- The beacon and the pumpkin's FuseGlow are scaled by the monster's catalog `carrierGlow`
-- (PumpkinVisual.carrierLook), so a pale body (the Skeleton) is not blown out to a white shape.
local function carrierGlowOf(model: Model): number?
	local monsterId = model:GetAttribute("mon")
	local monster = if typeof(monsterId) == "string"
		then MonsterCatalog.get(monsterId) or MonsterCatalog.fromSimKey(monsterId)
		else nil
	return monster and monster.presentation.carrierGlow
end

function Effects.carrier(
	carrier: Model,
	pumpkin: BasePart,
	anchor: Attachment?,
	gameplayBody: Model?
): () -> ()
	local look = PumpkinVisual.carrierLook(carrierGlowOf(gameplayBody or carrier))
	PumpkinPresenter.setCarrierLight(pumpkin, carrier, look.lightScale)

	local highlight = Instance.new("Highlight")
	highlight.Name = "SS_CarrierBeacon"
	highlight.FillTransparency = 1
	highlight.OutlineColor = PUMPKIN
	highlight.OutlineTransparency = look.outlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = carrier
	highlight.Parent = carrier

	local from = Instance.new("Attachment")
	from.Name = "SS_TetherFrom"
	if anchor then
		from.CFrame = anchor.CFrame
		from.Parent = anchor.Parent
	else
		-- on top of the gameplay Head (the client skin's head rides that part)
		from.Position = Vector3.new(0, 0.7, -0.5)
		from.Parent = (gameplayBody or carrier):FindFirstChild("Head")
	end
	local to = Instance.new("Attachment")
	to.Name = "SS_TetherTo"
	to.Position = Vector3.new(0, -pumpkin.Size.Y / 2 + 0.15, 0)
	to.Parent = pumpkin
	local tether = Instance.new("Beam")
	tether.Name = "SS_CarrierTether"
	tether.Attachment0 = from
	tether.Attachment1 = to
	-- Opposite curve sizes give a single S-curl rather than a straight leash.
	tether.CurveSize0 = 1.6
	tether.CurveSize1 = -1.2
	tether.Segments = 24
	tether.Width0 = 0.22
	tether.Width1 = 0.08
	tether.FaceCamera = true
	tether.LightEmission = 0.6
	tether.LightInfluence = 0.2
	tether.Color = ColorSequence.new(AMBER, PUMPKIN)
	tether.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	tether.Parent = pumpkin

	return function()
		PumpkinPresenter.clearCarrierLight(pumpkin, carrier)
		highlight:Destroy()
		tether:Destroy()
		from:Destroy()
		to:Destroy()
	end
end

-- INK SNAP -----------------------------------------------------------------------------------

export type InkSnap = {
	attacker: Model,
	victim: Model,
	contact: Vector3,
	direction: Vector3, -- claw direction (attacker -> victim)
	camera: Camera?, -- the viewer's camera (rakes are slanted in its screen space)
	inkTarget: Instance?, -- the body mesh to ink (defaults to the whole attacker)
	accent: Color3?, -- a mastered Pounce's candle edge (MasteryVfx): outline and impact light only
}

-- Builds the INK frame state (the f16 `Impact` beat) and returns the instances so a caller can
-- hold it (review stills) or animate it out (`release`). Never a white flash: the brightest
-- element is the victim's cream fill at 0.55 transparency.
function Effects.inkFrame(snap: InkSnap): { [string]: any }
	local state = {}
	if PresentationSettings.allowsFlash() then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "SS_InkSnapGrade"
		grade.TintColor = PLUM
		grade.Brightness = 0.06
		grade.Contrast = 0.3
		grade.Saturation = -0.15
		grade.Parent = Lighting
		state.grade = grade
	end

	local ink = Instance.new("Highlight")
	ink.Name = "SS_InkAttacker"
	ink.FillColor = INK
	ink.FillTransparency = 0
	ink.OutlineColor = snap.accent or CREAM
	ink.OutlineTransparency = 0.2
	ink.DepthMode = Enum.HighlightDepthMode.Occluded
	-- the body only: the carved-light eyes (separate Neon parts) stay out of the ink and lit
	ink.Adornee = snap.inkTarget or snap.attacker
	ink.Parent = snap.attacker
	state.ink = ink

	local pale = Instance.new("Highlight")
	pale.Name = "SS_InkVictim"
	pale.FillColor = CREAM
	pale.FillTransparency = 0.55
	pale.OutlineColor = SIGNAL_RED -- the restrained red signal: a thin outline, never a fill
	pale.OutlineTransparency = 0.1
	pale.DepthMode = Enum.HighlightDepthMode.Occluded
	pale.Adornee = snap.victim
	pale.Parent = snap.victim
	state.pale = pale

	-- Claw rakes: three slashes on a camera-facing billboard at the contact, slanted along the
	-- claw direction as the viewer sees it; signal-red core with an ink edge, unlit.
	local holder = Instance.new("Part")
	holder.Name = "SS_InkRakes"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(snap.contact)
	holder.Parent = workspace
	state.holder = holder
	local camera = snap.camera or workspace.CurrentCamera
	local p0 = camera:WorldToViewportPoint(snap.contact)
	local p1 = camera:WorldToViewportPoint(snap.contact + snap.direction.Unit)
	local screenAngle = math.deg(math.atan2(p1.Y - p0.Y, p1.X - p0.X))
	local board = Instance.new("BillboardGui")
	board.Name = "Rakes"
	board.Size = UDim2.fromScale(5, 5)
	board.LightInfluence = 0
	-- Pulled toward the viewer so the bodies it describes do not hide it (still depth-tested,
	-- so it stays in the world rather than on the HUD layer).
	board.StudsOffset = Vector3.new(0, 0, 2.5)
	board.Brightness = 1.15
	board.Parent = holder
	state.rakes = {}
	for k = -1, 1 do
		local slash = Instance.new("Frame")
		slash.AnchorPoint = Vector2.new(0.5, 0.5)
		-- strokes cut across the travel direction, stacked along it, the middle one longest
		slash.Rotation = screenAngle + 90 - 25
		local along = Vector2.new(math.cos(math.rad(screenAngle)), math.sin(math.rad(screenAngle)))
			* k
			* 0.16
		slash.Position = UDim2.fromScale(0.5 + along.X, 0.5 + along.Y)
		slash.Size = UDim2.fromScale(if k == 0 then 0.9 else 0.7, 0.07)
		slash.BackgroundColor3 = SLASH_CORE
		slash.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = slash
		local edge = Instance.new("UIStroke")
		edge.Color = INK -- a dark ink edge keeps the red stroke crisp against the pale victim
		edge.Thickness = 3
		edge.Parent = slash
		slash.Parent = board
		table.insert(state.rakes, slash)
	end

	if PresentationSettings.allowsFlash() then
		local pulse = Instance.new("PointLight")
		pulse.Name = "SS_InkPulse"
		pulse.Color = snap.accent or AMBER
		pulse.Range = 6
		pulse.Brightness = 1.5
		pulse.Shadows = false
		pulse.Parent = holder
		state.pulse = pulse
	end
	return state
end

-- Plays the beat out: hold 2 frames, then the grade eases back over ~0.15 s, the silhouettes
-- clear, and the rakes stretch and fade over ~6 frames. Frame-rate independent (tweens). Every
-- instance is destroyed within ~0.35 s.
function Effects.release(state: { [string]: any })
	task.delay(2 / 30, function()
		local ease = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if state.grade then
			TweenService:Create(
				state.grade,
				ease,
				{ Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
			):Play()
		end
		TweenService:Create(state.ink, ease, { FillTransparency = 1, OutlineTransparency = 1 })
			:Play()
		TweenService:Create(state.pale, ease, { FillTransparency = 1, OutlineTransparency = 1 })
			:Play()
		if state.pulse then
			TweenService:Create(state.pulse, TweenInfo.new(4 / 30), { Brightness = 0 }):Play()
		end
		for _, slash in state.rakes do
			local grow = slash.Size + UDim2.fromScale(0.25, -0.05)
			TweenService
				:Create(slash, TweenInfo.new(6 / 30), { Size = grow, BackgroundTransparency = 1 })
				:Play()
			TweenService:Create(
				slash:FindFirstChildOfClass("UIStroke") :: UIStroke,
				TweenInfo.new(6 / 30),
				{ Transparency = 1 }
			):Play()
		end
		task.delay(0.25, function()
			for _, key in { "grade", "ink", "pale", "holder" } do
				if state[key] then
					state[key]:Destroy()
				end
			end
		end)
	end)
end

-- Camera beat for the local player: a CameraConfig.MAX_FOV_PUNCH (4 deg) FOV punch over ~150 ms
-- and a short decaying impulse of ~0.2 s, both scaled by the comfort settings (none under
-- ReducedCameraMotion). Overlapping punches always return to the camera's resting FOV. The
-- shoulder camera recomputes its frame from its own yaw and pitch, so the impulse never
-- accumulates. Returns immediately.
local restingFov: number? = nil
local activePunches = 0

function Effects.cameraPunch(camera: Camera, direction: Vector3)
	local scale = PresentationSettings.cameraMotionScale()
	if scale <= 0 then
		return
	end
	if activePunches == 0 then
		restingFov = camera.FieldOfView
	end
	activePunches += 1
	local base = restingFov :: number
	TweenService:Create(
		camera,
		TweenInfo.new(0.05),
		{ FieldOfView = base + CameraConfig.MAX_FOV_PUNCH * scale }
	):Play()
	task.delay(0.05, function()
		TweenService
			:Create(camera, TweenInfo.new(0.1, Enum.EasingStyle.Quad), { FieldOfView = base })
			:Play()
		task.delay(0.1, function()
			activePunches -= 1
		end)
	end)
	-- Impulse along the hit direction, applied after the camera controller each frame.
	local start = os.clock()
	local kick = if direction.Magnitude > 0 then direction.Unit * 0.35 * scale else Vector3.zero
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - start) / 0.2
		if t >= 1 then
			connection:Disconnect()
			return
		end
		camera.CFrame += kick * (1 - t) ^ 2 * math.sin(t * math.pi * 3)
	end)
end

-- HEX GUST -----------------------------------------------------------------------------------
-- Magenta is the Hex Gust gameplay signal (art bible), so it stays thin and short-lived: an
-- outline telegraph on the ground during the authoritative windup, then three curled ribbons
-- that unfurl from the casting hand across the authoritative cone. Beams only (no particles),
-- never brighter than LightEmission 0.5 (no white flash), gone within half a second.

local HEX = Color3.fromRGB(222, 48, 168)
local HEX_DEEP = Color3.fromRGB(112, 34, 118)

local function fxHost(name: string, at: Vector3): Part
	local host = Instance.new("Part")
	host.Name = name
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.one * 0.2
	host.CFrame = CFrame.new(at)
	host.Parent = workspace
	return host
end

local function point(host: Part, world: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Parent = host -- parent first: WorldPosition on an unparented attachment is local
	attachment.WorldPosition = world
	return attachment
end

local function ribbon(host: Part, a: Attachment, b: Attachment, width: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Segments = 20
	beam.Width0 = width
	beam.Width1 = width
	beam.FaceCamera = true
	beam.LightEmission = 0.4
	beam.LightInfluence = 0.3
	beam.Color = ColorSequence.new(HEX)
	beam.Parent = host
	return beam
end

local function flatUnit(v: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

-- Ground outline of the authoritative cone (`origin` is the gameplay root). Returns cleanup.
function Effects.hexTelegraph(
	origin: Vector3,
	direction: Vector3,
	range: number,
	halfAngle: number,
	duration: number
): () -> ()
	local ground = origin - Vector3.new(0, 3.1, 0)
	local host = fxHost("SS_HexTelegraph", ground)
	local dir = flatUnit(direction)
	local apex = point(host, ground + dir * 0.6)
	local arc: { Attachment } = {}
	for i = 0, 6 do
		local angle = math.rad(-halfAngle + 2 * halfAngle * i / 6)
		table.insert(
			arc,
			point(
				host,
				ground + CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(dir) * range
			)
		)
	end
	local beams = { ribbon(host, apex, arc[1], 0.3), ribbon(host, apex, arc[#arc], 0.3) }
	for i = 1, #arc - 1 do
		table.insert(beams, ribbon(host, arc[i], arc[i + 1], 0.36))
	end
	local start = os.clock()
	local connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - start) / math.max(duration, 1e-3), 0, 1)
		local alpha = 0.75 - 0.4 * t -- fades in across the windup
		for _, beam in beams do
			beam.Transparency = NumberSequence.new(alpha)
		end
	end)
	return function()
		connection:Disconnect()
		host:Destroy()
	end
end

-- The gust itself at the authoritative release, from the casting hand across the cone. `holdAt`
-- (review stills only) freezes it at that many seconds; the caller destroys "SS_HexGust".
function Effects.hexGust(
	source: Vector3,
	direction: Vector3,
	range: number,
	halfAngle: number,
	holdAt: number?,
	accent: Color3? -- a mastered Hex Gust's candle-gold tip (MasteryVfx); the core stays Hex magenta
)
	local host = fxHost("SS_HexGust", source)
	local dir = flatUnit(direction)
	local from = point(host, source)
	local curls: { { beam: Beam, tip: Attachment, goal: Vector3 } } = {}
	for i, k in { -0.6, 0, 0.6 } do
		local angle = math.rad(halfAngle * k)
		local goal = source
			+ CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(dir) * range * 0.85
			- Vector3.new(0, 1.2, 0)
		local tip = point(host, source)
		local beam = ribbon(host, from, tip, 0.9)
		local sign = if i % 2 == 0 then -1 else 1
		beam.CurveSize0 = 2.4 * sign -- opposite curve sizes: an S-curl, the curl language
		beam.CurveSize1 = -1.8 * sign
		beam.Width0 = 0.95
		beam.Width1 = 0.12
		beam.Color = ColorSequence.new(HEX, accent or HEX_DEEP)
		table.insert(curls, { beam = beam, tip = tip, goal = goal })
	end
	local start = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = if holdAt then holdAt else os.clock() - start
		local unfurl = math.clamp(t / 0.18, 0, 1)
		local fade = math.clamp((t - 0.18) / 0.3, 0, 1)
		for _, curl in curls do
			curl.tip.WorldPosition = source:Lerp(curl.goal, 1 - (1 - unfurl) ^ 3)
			curl.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2 + 0.8 * fade),
				NumberSequenceKeypoint.new(1, 0.55 + 0.45 * fade),
			})
		end
		if holdAt then
			connection:Disconnect()
		elseif fade >= 1 then
			connection:Disconnect()
			host:Destroy()
		end
	end)
end

-- GROUND RINGS ----------------------------------------------------------------------------------
-- The launch kits' telegraphs (Static Slam rings, the Crow Scatter zone, the Stone Drop landing
-- ring, Sludge Slide puddles): a flat outline of the AUTHORITATIVE radius on the ground under
-- `centre` (a gameplay root position; the ground sits ROOT_TO_GROUND below it). Beams between
-- attachments, like the Hex Gust telegraph: no asset, no particle, LightEmission at most 0.4 (no
-- white flash). With `life` the ring fades out over that many seconds and removes itself;
-- without it the ring stays until the returned cleanup runs. `move` re-centres a live ring
-- (the Stone Drop landing ring tracks the Gargoyle's steering).

local ROOT_TO_GROUND = 3.1
local RING_SEGMENTS = 16

Effects.SLAM_AMBER = AMBER
Effects.CREAM = CREAM
Effects.PLUM = PLUM
Effects.SIGNAL_RED = SIGNAL_RED

export type GroundRing = { move: (centre: Vector3) -> (), cleanup: () -> () }

function Effects.groundRing(
	centre: Vector3,
	radius: number,
	color: Color3,
	width: number,
	life: number?
): GroundRing
	local ground = centre - Vector3.new(0, ROOT_TO_GROUND, 0)
	local host = fxHost("SS_GroundRing", ground)
	local points: { Attachment } = {}
	for i = 0, RING_SEGMENTS - 1 do
		local angle = 2 * math.pi * i / RING_SEGMENTS
		table.insert(
			points,
			point(host, ground + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius)
		)
	end
	local beams: { Beam } = {}
	for i = 1, RING_SEGMENTS do
		local beam = ribbon(host, points[i], points[i % RING_SEGMENTS + 1], width)
		beam.FaceCamera = false
		beam.Segments = 1
		beam.Color = ColorSequence.new(color)
		beam.Transparency = NumberSequence.new(0.35)
		table.insert(beams, beam)
	end
	local alive = true
	local connection: RBXScriptConnection? = nil
	local function cleanup()
		if not alive then
			return
		end
		alive = false
		if connection then
			connection:Disconnect()
		end
		host:Destroy()
	end
	if life then
		local start = os.clock()
		connection = RunService.RenderStepped:Connect(function()
			local t = math.clamp((os.clock() - start) / math.max(life, 1e-3), 0, 1)
			for _, beam in beams do
				beam.Transparency = NumberSequence.new(0.35 + 0.65 * t)
			end
			if t >= 1 then
				cleanup()
			end
		end)
	end
	local function move(to: Vector3)
		if alive then
			host.CFrame = CFrame.new(to - Vector3.new(0, ROOT_TO_GROUND, 0))
		end
	end
	return { move = move, cleanup = cleanup }
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- The root-height point above the ground under `from` (what groundRing takes as its centre), or
-- nil when nothing is below within `depth` studs. `ignore` is excluded (the caster's own body).
function Effects.groundBelow(from: Vector3, ignore: { Instance }, depth: number): Vector3?
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(from, Vector3.new(0, -depth, 0), groundParams)
	return if hit then hit.Position + Vector3.new(0, ROOT_TO_GROUND, 0) else nil
end

return Effects
