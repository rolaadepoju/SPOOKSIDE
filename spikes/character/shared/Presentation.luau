--!strict
-- Character-framework spike: carrier and INK SNAP presentation prototypes. Throwaway.
--
-- Client-only presentation (nothing here touches gameplay state). In production these run from
-- server-authoritative events: carrier changes, and the Pounce impact event, never animation
-- markers. Both work with or without a skin.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Presentation = {}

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
function Presentation.carrier(
	carrier: Model,
	pumpkin: BasePart,
	anchor: Attachment?,
	gameplayBody: Model?
): () -> ()
	local highlight = Instance.new("Highlight")
	highlight.Name = "SS_CarrierBeacon"
	highlight.FillTransparency = 1
	highlight.OutlineColor = PUMPKIN
	highlight.OutlineTransparency = 0.25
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
	inkTarget: Instance?, -- the body mesh to ink (defaults to SkinMesh, else the whole model)
}

-- Builds the INK frame state (the f16 `Impact` beat) and returns the instances so a caller can
-- hold it (review stills) or animate it out (`release`). Never a white flash: the brightest
-- element is the victim's cream fill at 0.55 transparency.
function Presentation.inkFrame(snap: InkSnap): { [string]: any }
	local state = {}
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "SS_InkSnapGrade"
	grade.TintColor = PLUM
	grade.Brightness = 0.06
	grade.Contrast = 0.3
	grade.Saturation = -0.15
	grade.Parent = Lighting
	state.grade = grade

	local ink = Instance.new("Highlight")
	ink.Name = "SS_InkAttacker"
	ink.FillColor = INK
	ink.FillTransparency = 0
	ink.OutlineColor = CREAM
	ink.OutlineTransparency = 0.2
	ink.DepthMode = Enum.HighlightDepthMode.Occluded
	-- the body only: the carved-light eyes stay out of the ink
	ink.Adornee = snap.inkTarget or snap.attacker:FindFirstChild("SkinMesh") or snap.attacker
	ink.Parent = snap.attacker
	state.ink = ink
	-- The carved-light eyes (separate Neon parts) are left out of the ink, so they stay lit.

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

	local pulse = Instance.new("PointLight")
	pulse.Name = "SS_InkPulse"
	pulse.Color = AMBER
	pulse.Range = 6
	pulse.Brightness = 1.5
	pulse.Shadows = false
	pulse.Parent = holder
	state.pulse = pulse
	return state
end

-- Plays the beat out: hold 2 frames, then the grade eases back over ~0.15 s, the silhouettes
-- clear, and the rakes stretch and fade over ~6 frames. Frame-rate independent (tweens).
function Presentation.release(state: { [string]: any })
	task.delay(2 / 30, function()
		local ease = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(
			state.grade,
			ease,
			{ Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
		):Play()
		TweenService:Create(state.ink, ease, { FillTransparency = 1, OutlineTransparency = 1 })
			:Play()
		TweenService:Create(state.pale, ease, { FillTransparency = 1, OutlineTransparency = 1 })
			:Play()
		TweenService:Create(state.pulse, TweenInfo.new(4 / 30), { Brightness = 0 }):Play()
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

-- Camera beat (local player only; skipped under a reduced-motion setting): +5 deg FOV punch
-- over ~150 ms and a short decaying impulse of ~0.2 s. Returns immediately.
function Presentation.cameraPunch(camera: Camera, direction: Vector3, reducedMotion: boolean)
	if reducedMotion then
		return
	end
	local base = camera.FieldOfView
	TweenService:Create(camera, TweenInfo.new(0.05), { FieldOfView = base + 5 }):Play()
	task.delay(0.05, function()
		TweenService
			:Create(camera, TweenInfo.new(0.1, Enum.EasingStyle.Quad), { FieldOfView = base })
			:Play()
	end)
	-- Impulse along the hit direction, applied after the camera controller each frame.
	local start = os.clock()
	local kick = direction.Magnitude > 0 and direction.Unit * 0.35 or Vector3.zero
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

return Presentation
