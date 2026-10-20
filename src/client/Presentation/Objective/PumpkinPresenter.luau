--!strict
-- The hero pumpkin on this client. ONE presenter for every objective part: the Keep the Pumpkin
-- pumpkin (Hub Casual, dedicated Match servers, The First Knock tutorial, which reveals it through
-- `reveal`) and the two Capture the Pumpkin team pumpkins (owner 1 and 2): every tagged body gets
-- its own visual, light, locator and cue state, so two pumpkins never share anything. The Lit Fuse
-- is presented here and nowhere else.
--
-- Capture adds the team identity IN THE WORLD (Objective/CaptureMarkers: marker, Candle, Jostle
-- crack, Hearth ring, body tags). It is loaded lazily, the first time a body with a team `owner`
-- appears, so Keep and the character harness never load it.
--
-- It follows the authoritative body (the physics ball tagged Simulation.OBJECTIVE_TAG) with a
-- visual model whose parts are anchored and invisible to physics and queries; nothing is welded to
-- the body, so the body's collision, mass, pickup range, throws and scoring are untouched. It
-- reads the body's replicated state only: `holder` (carried pose), `fuse` (the Lit Fuse looks),
-- `burstAt` (BURST) and `resetAt` (RESPAWN). Contract and numbers: Shared/Pumpkin/PumpkinVisual.
-- The cues are compared every frame rather than listened to: the objective is a predicted part
-- (Objective.track forces prediction), and Studio showed its attribute-changed signals don't fire
-- on the client while the values themselves do replicate.
--
-- Skin: the player's OWN equipped pumpkin skin (viewer-own rule, Shared/Pumpkin/PumpkinSkins). The
-- server publishes it on the local Player (SS_PumpkinSkin, only an owned, finished choice); this
-- presenter shows ReplicatedStorage.ObjectiveArt.<that template> in place of the hero pumpkin and
-- falls back to the hero pumpkin when it is unset, malformed or not imported. Skins share the hero
-- contract (Body, Stem, StemBase), so every cue and the Lit Fuse work unchanged; it never decides
-- ownership.
--
-- Art, in order (PumpkinVisual.chooseSource):
--   hero        ReplicatedStorage.ObjectiveArt.HeroPumpkin, once the Blender model is imported;
--   devPreview  Studio only: a dev place's local preview of the Blender export (useDevPreview);
--   temp        neither: the body's own orange ball stays visible with the Fuse light. A
--               placeholder, never final art (warned once in Studio).
-- Join-in-progress is safe: a new visual takes the body's current state without the respawn beat.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))
local PumpkinVisual = require(Shared:WaitForChild("Pumpkin"):WaitForChild("PumpkinVisual"))
local PumpkinSkins = require(Shared:WaitForChild("Pumpkin"):WaitForChild("PumpkinSkins"))
local PresentationSettings = require(script.Parent.Parent:WaitForChild("PresentationSettings"))

local PumpkinPresenter = {}

type Piece = { part: BasePart, offset: CFrame, size: Vector3 }

type Entry = {
	body: BasePart,
	source: PumpkinVisual.Source,
	model: Model?,
	pieces: { Piece },
	stem: Piece?,
	stemBase: Vector3,
	surface: SurfaceAppearance?,
	light: PointLight,
	locator: Highlight,
	locatorOn: boolean,
	pose: PumpkinVisual.Pose,
	held: boolean,
	carryLift: number,
	blendFrom: CFrame?,
	blendStart: number,
	-- The release handoff (PumpkinVisual.RELEASE_BLEND_SECONDS): the last drawn position, and the
	-- held point the visual blends away from after a throw, burst or forced drop.
	lastRoot: Vector3?,
	releaseFrom: Vector3?,
	releaseStart: number,
	burstStart: number?,
	spawnStart: number?,
	revealStart: number?,
	lastBurstAt: unknown,
	lastResetAt: unknown,
	connections: { RBXScriptConnection },
}

local entries: { [BasePart]: Entry } = {}
-- The carrier's FuseGlow scale per pumpkin body (PumpkinVisual.carrierLook), set by the carrier
-- beacon (Effects.carrier). Keyed by body, not entry, so it survives a rebuild (weak keys: a destroyed body drops out); `owner` is the
-- carrier that set it, so a handoff's late cleanup never clears the new carrier's scale.
local carrierLight: { [BasePart]: { owner: Instance, scale: number } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any
local devPreview: (() -> Model?)? = nil
local warnedTemp = false
local lesson = false -- a First Knock pumpkin lesson is running (setLesson)

local GRAB_BLEND = 0.15 -- seconds to turn into (or out of) the carrier's facing
local REVEAL_RISE, REVEAL_FALL = 0.5, 1.6
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function rgb(c: PumpkinVisual.RGB): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function settings()
	local s = PresentationSettings.get()
	return s.ReducedFlash == true, s.ReducedMotion == true
end

-- A template in the art container that meets the contract (a Model with a Body part), else nil.
local function templateNamed(name: string): Model?
	local folder = ReplicatedStorage:FindFirstChild(PumpkinVisual.ART_FOLDER)
	local template = folder and folder:FindFirstChild(name)
	if template and template:IsA("Model") then
		local body = template:FindFirstChild(PumpkinVisual.BODY)
		if body and body:IsA("BasePart") then
			return template
		end
		warn("[PumpkinPresenter] ObjectiveArt." .. name .. " has no Body part; ignoring it")
	end
	return nil
end

local function heroTemplate(): Model?
	return templateNamed(PumpkinVisual.ART_NAME)
end

-- The viewer's own skin template (nil: wear the default). The server publishes the choice; a
-- missing or malformed one is the default pumpkin.
local function skinTemplate(): Model?
	local name = PumpkinSkins.choose(
		Players.LocalPlayer:GetAttribute(PumpkinSkins.ATTR),
		function(n)
			return templateNamed(n) ~= nil
		end
	)
	return if name then templateNamed(name) else nil
end

-- Prepares a visual model: every part anchored, out of physics and queries, measured against the
-- model's pivot (the ball centre).
local function adopt(entry: Entry, model: Model)
	model.Name = PumpkinVisual.VISUAL_NAME
	local pivot = model:GetPivot()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			for key, value in PumpkinVisual.PART_PHYSICS do
				(d :: any)[key] = value
			end
			d.CastShadow = true
			local piece = { part = d, offset = pivot:ToObjectSpace(d.CFrame), size = d.Size }
			if d.Name == PumpkinVisual.STEM then
				entry.stem = piece
				local base = d:FindFirstChild(PumpkinVisual.STEM_BASE)
				entry.stemBase = if base and base:IsA("Attachment")
					then pivot:PointToObjectSpace(base.WorldPosition)
					else piece.offset.Position
			else
				table.insert(entry.pieces, piece)
			end
			if d.Name == PumpkinVisual.BODY then
				local surface = d:FindFirstChildWhichIsA("SurfaceAppearance")
				if surface then
					surface.Color = rgb(PumpkinVisual.BODY_TINT)
				end
				entry.surface = surface
				entry.light.Parent = d
			end
		end
	end
end

local function buildVisual(entry: Entry)
	local template = skinTemplate() or heroTemplate()
	entry.source =
		PumpkinVisual.chooseSource(template ~= nil, devPreview ~= nil, RunService:IsStudio())
	local model: Model? = nil
	if entry.source == "hero" and template then
		model = template:Clone()
	elseif entry.source == "devPreview" and devPreview then
		local ok, built = pcall(devPreview)
		if ok and built then
			model = built
		else
			warn(
				"[PumpkinPresenter] DEV preview failed; using the placeholder: " .. tostring(built)
			)
			entry.source = "temp"
		end
	end
	if model then
		adopt(entry, model)
		model.Parent = workspace
		entry.model = model
		entry.body.LocalTransparencyModifier = 1
	else
		entry.light.Parent = entry.body
		if not warnedTemp and RunService:IsStudio() then
			warnedTemp = true
			warn(
				"[PumpkinPresenter] TEMP: the hero pumpkin art is not imported "
					.. "(ReplicatedStorage.ObjectiveArt.HeroPumpkin); showing the placeholder ball"
			)
		end
	end
end

-- The viewer equipped (or cleared) a pumpkin skin: rebuild every visual in the new coat. The state
-- (pose, cues, blends) lives on the entry, so nothing restarts.
local function rebuild(entry: Entry)
	entry.light.Parent = nil -- the light rides the Body: keep it out of the old model's teardown
	if entry.model then
		entry.model:Destroy()
		entry.model = nil
	end
	table.clear(entry.pieces)
	entry.stem = nil
	entry.surface = nil
	buildVisual(entry)
	entry.locator.Adornee = entry.model or entry.body
end

local function untrack(body: BasePart)
	local entry = entries[body]
	if not entry then
		return
	end
	entries[body] = nil
	for _, c in entry.connections do
		c:Disconnect()
	end
	if entry.model then
		entry.model:Destroy()
	end
	entry.light:Destroy()
	entry.locator:Destroy()
	if body.Parent then
		body.LocalTransparencyModifier = 0
	end
end

local function track(instance: Instance)
	if not instance:IsA("BasePart") or entries[instance] then
		return
	end
	local body = instance :: BasePart
	local light = Instance.new("PointLight")
	light.Name = PumpkinVisual.LIGHT_NAME
	light.Shadows = false
	light.Enabled = false
	-- The through-walls locator (PumpkinVisual.locatorVisible): one outline per pumpkin, toggled
	-- only when its rule changes.
	local locator = Instance.new("Highlight")
	locator.Name = PumpkinVisual.LOCATOR_NAME
	locator.FillTransparency = 1
	locator.OutlineColor = rgb(PumpkinVisual.LOOKS.burst.lightColor)
	locator.OutlineTransparency = PumpkinVisual.LOCATOR_TRANSPARENCY
	locator.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	locator.Enabled = false
	local _, yaw = body.CFrame:ToOrientation()
	local entry: Entry = {
		body = body,
		source = "temp",
		model = nil,
		pieces = {},
		stem = nil,
		stemBase = Vector3.zero,
		surface = nil,
		light = light,
		locator = locator,
		locatorOn = false,
		pose = PumpkinVisual.newPose(yaw),
		held = false,
		carryLift = 0,
		blendFrom = nil,
		blendStart = 0,
		lastRoot = nil,
		releaseFrom = nil,
		releaseStart = 0,
		burstStart = nil,
		spawnStart = nil,
		revealStart = nil,
		-- What the body already says when we first see it (join in progress): no beat for those.
		lastBurstAt = body:GetAttribute("burstAt"),
		lastResetAt = body:GetAttribute("resetAt"),
		connections = {},
	}
	entries[body] = entry
	buildVisual(entry)
	locator.Adornee = entry.model or body
	locator.Parent = body
	table.insert(
		entry.connections,
		body.Destroying:Connect(function()
			untrack(body)
		end)
	)
end

-- The visual's rotation this frame: the carrier's while held, else the visual-only pose.
local function rotationFor(entry: Entry, held: boolean, now: number): CFrame
	local pose = entry.pose
	local rotation = if held
		then entry.body.CFrame.Rotation
		else CFrame.Angles(0, pose.heading, 0)
			* CFrame.Angles(-pose.spin + pose.wobble, 0, 0)
			* CFrame.Angles(0, pose.yaw - pose.heading, 0)
	local from = entry.blendFrom
	if from then
		local k = (now - entry.blendStart) / GRAB_BLEND
		if k >= 1 then
			entry.blendFrom = nil
		else
			rotation = from:Lerp(rotation, k * k * (3 - 2 * k))
		end
	end
	return rotation
end

local function combine(a: PumpkinVisual.Frame, b: PumpkinVisual.Frame): PumpkinVisual.Frame
	return {
		seam = math.max(a.seam, b.seam),
		light = math.max(a.light, b.light),
		scaleXZ = a.scaleXZ * b.scaleXZ,
		scaleY = a.scaleY * b.scaleY,
		lift = a.lift + b.lift,
		stemFlick = a.stemFlick + b.stemFlick,
	}
end

-- The one-shot cues: a new burstAt starts BURST, a new resetAt the RESPAWN beat.
local function readCues(entry: Entry, now: number)
	local body = entry.body
	local burstAt = body:GetAttribute("burstAt")
	if burstAt ~= entry.lastBurstAt then
		entry.lastBurstAt = burstAt
		entry.burstStart = now
	end
	local resetAt = body:GetAttribute("resetAt")
	if resetAt ~= entry.lastResetAt then
		entry.lastResetAt = resetAt
		entry.spawnStart = now
		entry.burstStart = nil
		local _, y = body.CFrame:ToOrientation()
		entry.pose = PumpkinVisual.newPose(y)
	end
end

local function update(entry: Entry, now: number, dt: number)
	local body = entry.body
	local reducedFlash, reducedMotion = settings()
	readCues(entry, now)
	local holder = body:GetAttribute("holder")
	local held = type(holder) == "number" and holder ~= 0
	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local locate = PumpkinVisual.locatorVisible(
		matchState and matchState:GetAttribute("Phase"),
		Players.LocalPlayer:GetAttribute("CasualState"),
		holder,
		Players.LocalPlayer.UserId
	) or PumpkinVisual.lessonLocatorVisible(lesson, holder)
	if locate ~= entry.locatorOn then
		entry.locatorOn = locate
		entry.locator.Enabled = locate
	end

	-- The Lit Fuse look, then the one-shot beats layered on top.
	local bursting = entry.burstStart ~= nil
		and now - (entry.burstStart :: number) < PumpkinVisual.BURST_SECONDS
	local state = PumpkinVisual.stateFor(body:GetAttribute("fuse"), bursting)
	local frame = PumpkinVisual.frame(state, now, reducedFlash, reducedMotion)
	if bursting then
		frame = PumpkinVisual.burstFrame(
			now - (entry.burstStart :: number),
			reducedFlash,
			reducedMotion
		)
	end
	local spawnAt = entry.spawnStart
	if spawnAt then
		if now - spawnAt < PumpkinVisual.SPAWN_SECONDS then
			frame =
				combine(frame, PumpkinVisual.spawnFrame(now - spawnAt, reducedFlash, reducedMotion))
		else
			entry.spawnStart = nil
		end
	end
	local look = PumpkinVisual.LOOKS[state]
	local light = entry.light
	local brightness = frame.light
	local range = if look.range > 0 then look.range else 10
	local color = rgb(
		if bursting or state == "normal"
			then PumpkinVisual.LOOKS.burst.lightColor
			else look.lightColor
	)
	local revealAt = entry.revealStart
	if revealAt then
		local t = now - revealAt
		local peak = if reducedFlash then 1.2 else 3
		local glow = if t < REVEAL_RISE
			then peak * t / REVEAL_RISE
			else peak * math.max(0, 1 - (t - REVEAL_RISE) / REVEAL_FALL)
		if t >= REVEAL_RISE + REVEAL_FALL then
			entry.revealStart = nil
		elseif glow > brightness then
			brightness, range = glow, 16
		end
	end
	local carried = carrierLight[body]
	if carried and held then
		brightness *= carried.scale
	end
	light.Enabled = brightness > 0.01
	light.Brightness = brightness
	light.Range = range
	light.Color = color
	local surface = entry.surface
	if surface then
		surface.EmissiveStrength = frame.seam
		surface.EmissiveTint = rgb(look.tint)
	end

	local model = entry.model
	if not model then
		return -- TEMP: the body itself is the placeholder; only the light presents the fuse
	end
	if body.LocalTransparencyModifier < 1 then
		body.LocalTransparencyModifier = 1
	end

	-- Pose: the carrier's while held; tumbling, rolling and righting itself while loose.
	if held ~= entry.held then
		entry.blendFrom = rotationFor(entry, entry.held, now)
		entry.blendStart = now
		entry.held = held
		-- Released: ease the visual from where it was held onto the body (PumpkinVisual.release*).
		-- The body itself is untouched; a teleport (a round reset) takes no blend.
		local from = entry.lastRoot
		entry.releaseFrom = nil
		if not held and from then
			local target = body.Position + Vector3.new(0, frame.lift, 0)
			if PumpkinVisual.releaseBlends((from - target).Magnitude) then
				entry.releaseFrom = from
				entry.releaseStart = now
			end
		end
	end
	local grounded = false
	if not held then
		groundParams.FilterDescendantsInstances = { body, model }
		grounded = workspace:Raycast(
			body.Position,
			Vector3.new(0, -(body.Size.Y / 2 + 0.4), 0),
			groundParams
		) ~= nil
	end
	local velocity = body.AssemblyLinearVelocity
	local _, heldYaw = body.CFrame:ToOrientation()
	PumpkinVisual.stepPose(entry.pose, {
		held = held,
		grounded = grounded,
		vx = velocity.X,
		vz = velocity.Z,
		heldYaw = heldYaw,
	}, math.min(dt, 0.1))
	if reducedMotion and not held then
		-- No tumble under Reduced Motion: it slides upright.
		entry.pose.spin, entry.pose.spinRate, entry.pose.wobble = 0, 0, 0
	end

	local scale = PumpkinVisual.SCALE
	local sxz, sy = frame.scaleXZ * scale, frame.scaleY * scale
	local liftTarget = if held then PumpkinVisual.CARRY_LIFT else 0
	entry.carryLift += (liftTarget - entry.carryLift) * math.min(1, dt * 12)
	local rootPosition = body.Position + Vector3.new(0, frame.lift + entry.carryLift, 0)
	local handoff = entry.releaseFrom
	if handoff then
		local weight = PumpkinVisual.releaseWeight(now - entry.releaseStart, reducedMotion)
		if weight >= 1 then
			entry.releaseFrom = nil
		else
			rootPosition = handoff:Lerp(rootPosition, weight)
		end
	end
	entry.lastRoot = rootPosition
	local root = CFrame.new(rootPosition) * rotationFor(entry, held, now)
	local function place(piece: Piece, extra: CFrame?)
		local p = piece.offset.Position
		local offset = CFrame.new(p.X * sxz, p.Y * sy, p.Z * sxz) * piece.offset.Rotation
		piece.part.CFrame = if extra then root * extra * offset else root * offset
		piece.part.Size = Vector3.new(piece.size.X * sxz, piece.size.Y * sy, piece.size.Z * sxz)
	end
	for _, piece in entry.pieces do
		place(piece)
	end
	local stem = entry.stem
	if stem then
		local b = entry.stemBase
		local base = Vector3.new(b.X * sxz, b.Y * sy, b.Z * sxz)
		place(stem, CFrame.new(base) * CFrame.Angles(frame.stemFlick, 0, 0) * CFrame.new(-base))
	end
end

-- The First Knock's hero moment as the pumpkin is revealed past the dash gate: it settles in with
-- its stem flick and a warm swell of light (gentle under Reduced Flash). The same model and the
-- same presenter as every Keep match; only the beat is the tutorial's.
function PumpkinPresenter.reveal()
	local now = os.clock()
	for _, entry in entries do
		entry.revealStart = now
		entry.spawnStart = now
	end
end

-- The First Knock says whether one of its pumpkin lessons runs (FirstKnockLayout.pumpkinLesson):
-- the locator then outlines the loose pumpkin (PumpkinVisual.lessonLocatorVisible). Match and Hub
-- rules are untouched: nothing else ever sets this.
function PumpkinPresenter.setLesson(on: boolean)
	lesson = on
end

-- The carrier beacon scales the FuseGlow while `owner` carries `body` (Effects.carrier), so a pale
-- monster is not blown out by the light on its head. Ignored while the pumpkin is loose.
function PumpkinPresenter.setCarrierLight(body: BasePart, owner: Instance, scale: number)
	carrierLight[body] = { owner = owner, scale = scale }
end

function PumpkinPresenter.clearCarrierLight(body: BasePart, owner: Instance)
	local current = carrierLight[body]
	if current and current.owner == owner then
		carrierLight[body] = nil
	end
end

-- Studio only: a dev place registers a builder for a local preview of the Blender export (no asset
-- upload). Existing visuals are rebuilt with it. Ignored outside Studio.
function PumpkinPresenter.useDevPreview(build: () -> Model?)
	if not RunService:IsStudio() then
		return
	end
	devPreview = build
	local bodies = {}
	for body in entries do
		table.insert(bodies, body)
	end
	for _, body in bodies do
		untrack(body)
		track(body)
	end
end

-- For Studio verification and specs: what each tracked pumpkin is showing.
function PumpkinPresenter.debugState(): {
	{
		source: string,
		final: boolean,
		state: string,
		hasModel: boolean,
	}
}
	local out = {}
	for body, entry in entries do
		local bursting = entry.burstStart ~= nil
			and os.clock() - (entry.burstStart :: number) < PumpkinVisual.BURST_SECONDS
		table.insert(out, {
			source = entry.source,
			final = PumpkinVisual.isFinal(entry.source),
			state = PumpkinVisual.stateFor(body:GetAttribute("fuse"), bursting),
			hasModel = entry.model ~= nil,
		})
	end
	return out
end

-- Starts the Capture world markers once a team pumpkin (attribute `owner` 1 or 2) exists.
local markersRequested = false
local function requestMarkers(instance: Instance)
	if markersRequested then
		return
	end
	local owner = instance:GetAttribute("owner")
	if type(owner) ~= "number" or owner < 1 then
		return
	end
	markersRequested = true
	task.spawn(function()
		local ok, markers = pcall(function()
			return require(script.Parent:WaitForChild("CaptureMarkers"))
		end)
		if ok then
			markers.start()
		else
			warn("[PumpkinPresenter] Capture markers failed to load: " .. tostring(markers))
		end
	end)
end

local function trackBody(instance: Instance)
	track(instance)
	requestMarkers(instance)
	if instance:IsA("BasePart") and not markersRequested then
		instance:GetAttributeChangedSignal("owner"):Once(function()
			requestMarkers(instance)
		end)
	end
end

function PumpkinPresenter.start()
	Players.LocalPlayer:GetAttributeChangedSignal(PumpkinSkins.ATTR):Connect(function()
		for _, entry in entries do
			rebuild(entry)
		end
	end)
	CollectionService:GetInstanceAddedSignal(Simulation.OBJECTIVE_TAG):Connect(trackBody)
	CollectionService:GetInstanceRemovedSignal(Simulation.OBJECTIVE_TAG):Connect(function(instance)
		if instance:IsA("BasePart") then
			untrack(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		trackBody(instance)
	end
	local last = os.clock()
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dt = now - last
		last = now
		for _, entry in entries do
			update(entry, now, dt)
		end
	end)
end

return PumpkinPresenter
