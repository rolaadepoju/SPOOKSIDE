--!strict
-- The postmatch Top 3 stage on this client (PRESENTATION_ARCHITECTURE.md §5, TopThreeController;
-- docs/art/top3/top3-stage.md). During the Podium phase it builds the stage locally, puts each of
-- the server's top three monsters on its plinth in a result pose, frames it with the cinematic
-- camera, and hands the plinths' screen points to the Top 3 screen (UI/Screens/Match/Postmatch)
-- so the ribbons sit on the stage. Leaving Podium tears it down and gives the camera back.
--
--   Who stands where  Shared/UX/Top3StageView.cast over MatchState.Results (the server's frozen
--                     board): read only, never decided here. Fewer than three players leave
--                     plinths empty; equal scores share the winner's light.
--   The stage         ReplicatedStorage.Top3Kit.Top3Stage (the imported Blender stage: parts
--                     Floor, Backdrop, Plinth1-3, Arch, Lanterns, Candles; Attachments StageOrigin
--                     and Place1-3 on Floor). Missing or incomplete: a TEMP stand-in with the same
--                     names, every part marked `TempArt`.
--   Where             the map's `Top3StageMarker` (a part or attachment facing the audience),
--                     else SKY_OFFSET above the map: local to this client, nothing collides.
--   Figures           clones of the monster's skin template (ReplicatedStorage.MonsterSkins, the
--                     player's replicated skin when it is theirs), anchored on PlaceN. The pose is
--                     the profile's `victory` clip when one exists, else its `topKeepers` pose
--                     (authored for the six Coin monsters), else its `idle` clip (the launch four:
--                     CUSTOM_RESULT_ANIMATION_REQUIRED; add a clip to the profile's CLIPS and it
--                     is used here with no other change).
--   Reduced Motion    no rise, no glide, everyone at once, the pose held still; Reduced Flash
--                     sets the winner's light without the flare.
--
-- Never acknowledged and never waited on: a client that fails here only loses its stage (the
-- Top 3 screen falls back to its own TEMP plinths).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Top3StageView = require(Shared:WaitForChild("UX"):WaitForChild("Top3StageView"))
local Presentation = script.Parent.Parent
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local EmoteClips = require(Presentation:WaitForChild("EmoteClips"))
local MasteryArt = require(Shared:WaitForChild("Catalog"):WaitForChild("MasteryArt"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))
local PresentationSettings = require(Presentation:WaitForChild("PresentationSettings"))
local CinematicCamera = require(script.Parent:WaitForChild("CinematicCamera"))
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))

local Top3StagePresenter = {}

Top3StagePresenter.FOLDER = "Top3Stage" -- workspace.Top3Stage (local to this client)
Top3StagePresenter.MARKER = "Top3StageMarker"
-- first the profile has; `topKeepers` is the authored Top Keepers pose (the six Coin monsters)
Top3StagePresenter.RESULT_CLIPS = table.freeze({ "victory", "topKeepers", "idle" })

local TEMP_NOTE = "top3 stage: TEMP_ART, FINAL_BLENDER_ASSET_REQUIRED (ReplicatedStorage.Top3Kit."
	.. "Top3Stage, docs/art/top3/top3-stage.md)"
local CANDLE = Color3.fromRGB(255, 186, 102)
local WINNER = Color3.fromRGB(255, 214, 150)

export type Handle = {
	matchId: string,
	temp: boolean,
	cast: { Top3StageView.Cast },
	-- The plinth's medallion on screen (Camera:WorldToScreenPoint space), nil when off screen.
	anchor: (plinth: number) -> Vector2?,
}

type Live = {
	handle: Handle,
	folder: Folder,
	stage: CFrame,
	alive: boolean,
	connections: { RBXScriptConnection },
	tracks: { AnimationTrack },
}

local live: Live? = nil
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[Top3Stage] " .. message)
	end
end

local function settings(): (boolean, boolean)
	local s = PresentationSettings.get()
	return s.ReducedMotion == true, s.ReducedFlash == true
end

-- Same rule as MapPresentation: on a Hub only players in the round see its presentation.
local function watchesMatch(): boolean
	local casual = Players.LocalPlayer:GetAttribute("CasualState")
	return casual == nil or casual == "playing" or casual == "postmatch"
end

local function results(state: Instance): { [string]: any }?
	local value = state:FindFirstChild("Results")
	if not (value and value:IsA("StringValue")) or value.Value == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(value.Value)
	end)
	return if ok and typeof(decoded) == "table" then decoded else nil
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

-- Stage ------------------------------------------------------------------------------------------

-- The imported kit when it meets the whole contract, else nil (and why, once).
local function fromKit(): Model?
	local kit = ReplicatedStorage:FindFirstChild(Top3StageView.KIT)
	local model = kit and kit:FindFirstChild(Top3StageView.MODEL)
	if not (model and model:IsA("Model")) then
		warnOnce("kit", "ReplicatedStorage.Top3Kit.Top3Stage not imported: using the TEMP stand-in")
		return nil
	end
	local parts: { [string]: boolean } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			parts[child.Name] = true
		end
	end
	local attachments: { [string]: boolean } = {}
	local floor = model:FindFirstChild(Top3StageView.PRIMARY)
	if floor then
		for _, child in floor:GetChildren() do
			if child:IsA("Attachment") then
				attachments[child.Name] = true
			end
		end
	end
	local missing = Top3StageView.missing(parts, attachments)
	if #missing > 0 then
		warnOnce(
			"contract",
			"Top3Kit.Top3Stage is missing "
				.. table.concat(missing, ", ")
				.. ": using the TEMP stand-in"
		)
		return nil
	end
	local clone = model:Clone()
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			quiet(d)
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy() -- art never carries code
		end
	end
	return clone
end

-- TEMP stand-in: the same part and attachment names on plain blocks, built around the stage pivot
-- (the origin). Every piece says what replaces it.
local function standIn(): Model
	local model = Instance.new("Model")
	model.Name = Top3StageView.MODEL
	local deck = Top3StageView.DECK_TOP
	local function block(
		name: string,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material?
	)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		quiet(part)
		part:SetAttribute("TempArt", TEMP_NOTE)
		part.Parent = model
		return part
	end
	local floor = block(
		"Floor",
		Vector3.new(28, deck, 13),
		CFrame.new(0, deck / 2, 0),
		Color3.fromRGB(70, 50, 48),
		Enum.Material.WoodPlanks
	)
	block(
		"Backdrop",
		Vector3.new(28, 15, 0.4),
		CFrame.new(0, deck + 7.5, 6.3),
		Color3.fromRGB(34, 26, 48)
	)
	local plinthColors = {
		Color3.fromRGB(110, 40, 58),
		Color3.fromRGB(86, 64, 108),
		Color3.fromRGB(50, 84, 92),
	}
	for plinth = 1, 3 do
		local place = Top3StageView.PLACES[plinth]
		local height = place.top[2] - deck
		block(
			"Plinth" .. plinth,
			Vector3.new(4.6, height, 4.0),
			CFrame.new(place.top[1], deck + height / 2, place.top[3])
				* CFrame.Angles(0, math.rad(place.yaw), 0),
			plinthColors[plinth]
		)
	end
	block("Arch", Vector3.new(30, 1.1, 1.1), CFrame.new(0, 16, -5.2), Color3.fromRGB(60, 42, 50))
	for _, x in { -14.6, 14.6 } do
		block(
			"ArchPost",
			Vector3.new(1.5, 15, 1.5),
			CFrame.new(x, deck + 7.5, -5.2),
			Color3.fromRGB(52, 38, 40)
		)
	end
	block(
		"Lanterns",
		Vector3.new(26, 0.15, 0.15),
		CFrame.new(0, 13.4, -6.5),
		Color3.fromRGB(30, 28, 36)
	)
	block(
		"Candles",
		Vector3.new(26, 0.5, 0.4),
		CFrame.new(0, deck + 0.25, -6.9),
		CANDLE,
		Enum.Material.Neon
	)
	local function attach(name: string, cframe: CFrame)
		local a = Instance.new("Attachment")
		a.Name = name
		a.CFrame = floor.CFrame:ToObjectSpace(cframe)
		a.Parent = floor
	end
	attach(Top3StageView.ORIGIN, CFrame.identity)
	for plinth = 1, 3 do
		local place = Top3StageView.PLACES[plinth]
		attach(
			"Place" .. plinth,
			CFrame.new(vec(place.top)) * CFrame.Angles(0, math.rad(place.yaw), 0)
		)
	end
	model.PrimaryPart = floor
	return model
end

-- Upright, facing where `cf` faces (a marker tilted by accident never tilts the stage).
local function upright(cf: CFrame): CFrame
	local look = cf.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 1e-3 then
		return CFrame.new(cf.Position)
	end
	return CFrame.lookAt(cf.Position, cf.Position + look.Unit)
end

local function stageCFrame(): CFrame
	local map = workspace:FindFirstChild("Map")
	local marker = map and map:FindFirstChild(Top3StagePresenter.MARKER, true)
	if marker and marker:IsA("BasePart") then
		return upright(marker.CFrame)
	elseif marker and marker:IsA("Attachment") then
		return upright(marker.WorldCFrame)
	end
	local base = if map and map:IsA("Model")
		then map:GetPivot().Position
		elseif map and map:IsA("BasePart") then map.Position
		else Vector3.zero
	return CFrame.new(base + Vector3.new(0, Top3StageView.SKY_OFFSET, 0))
end

local function floorOf(model: Model): BasePart
	return model:FindFirstChild(Top3StageView.PRIMARY) :: BasePart
end

-- Moves the model so its StageOrigin lands on `stage`.
local function place(model: Model, stage: CFrame)
	local origin = floorOf(model):FindFirstChild(Top3StageView.ORIGIN) :: Attachment
	model:PivotTo(stage * origin.WorldCFrame:Inverse() * model:GetPivot())
end

-- Lights (code owns light; the meshes carry the emissive candle swatches) -------------------------

local function light(model: Model, name: string, at: CFrame, make: () -> Light): Light
	local floor = floorOf(model)
	local origin = floor:FindFirstChild(Top3StageView.ORIGIN) :: Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	-- Parent first: an unparented attachment's WorldCFrame becomes relative to the part once it is
	-- parented, which put every stage light ~600 studs above the stage (the podium was never lit).
	a.Parent = floor
	a.WorldCFrame = origin.WorldCFrame * at
	local l = make()
	l.Parent = a
	return l
end

local function addAmbientLights(model: Model)
	light(model, "Top3Light_Lanterns", CFrame.new(0, 12, -6.5), function()
		local p = Instance.new("PointLight")
		p.Color = CANDLE
		p.Range = 26
		p.Brightness = 1.3
		return p
	end)
	-- A soft front fill on the plinths: under the night grade the posed monsters read as dark
	-- silhouettes (live Hub review: the Witch on plinth 1).
	light(model, "Top3Light_Fill", CFrame.new(0, 6, -11), function()
		local p = Instance.new("PointLight")
		p.Color = CANDLE
		p.Range = 18
		p.Brightness = 0.9
		p.Shadows = false
		return p
	end)
	light(model, "Top3Light_Candles", CFrame.new(0, 2.4, -7.5), function()
		local p = Instance.new("PointLight")
		p.Color = CANDLE
		p.Range = 14
		p.Brightness = 0.9
		p.Shadows = false
		return p
	end)
end

-- One warm key per placed figure, dark until it is revealed. A winner's (shared rank 1) flares to
-- WINNER_PEAK and settles at WINNER_KEY; the others come up at PLACED_KEY.
-- (2.4 / 5 blew a bone-white Skeleton out to a glowing yellow shape on an iPhone review; the Witch
-- and Werewolf still read warm at these values.)
local WINNER_KEY, WINNER_PEAK, PLACED_KEY = 2.0, 3.2, 1.5
local function keyLight(model: Model, plinth: number): SpotLight
	local top = vec(Top3StageView.PLACES[plinth].top)
	local from = top + Vector3.new(0, 9, -9)
	return light(
			model,
			"Top3Light_Key" .. plinth,
			CFrame.lookAt(from, top),
			function()
				local s = Instance.new("SpotLight")
				s.Color = WINNER
				s.Range = 24
				s.Angle = 34
				s.Brightness = 0
				s.Face = Enum.NormalId.Front
				return s
			end
		) :: SpotLight
end

-- Figures ----------------------------------------------------------------------------------------

local function skinOf(userId: number): string?
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	local skin = character and character:GetAttribute("skn")
	return if typeof(skin) == "string" then skin else nil
end

local function figure(entry: Top3StageView.Cast, parent: Instance): (Model?, BasePart?)
	local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
	local name = PresentationRegistry.templateFor(entry.monster, skinOf(entry.userId), templates)
	local template = name and templates and templates:FindFirstChild(name)
	if not (template and template:IsA("Model")) then
		warnOnce(
			"skin:" .. tostring(name),
			"no skin template for " .. entry.monster .. ": plinth left empty"
		)
		return nil, nil
	end
	local skin = template:Clone()
	local root = skin:FindFirstChild("RootPart")
	if not (root and root:IsA("BasePart")) then
		skin:Destroy()
		return nil, nil
	end
	for _, d in skin:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			d.Anchored = d == root
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	root.Transparency = 1
	skin.Name = "Top3Figure" .. entry.plinth
	skin:SetAttribute("Top3Plinth", entry.plinth)
	skin:SetAttribute("Monster", entry.monster)
	skin.Parent = parent
	return skin, root
end

-- The result pose: the first of RESULT_CLIPS the profile has (victory, the Top Keepers pose, idle).
-- Held still under Reduced Motion.
local function pose(skin: Model, entry: Top3StageView.Cast, reduced: boolean): AnimationTrack?
	MonsterPresentation.registerAll()
	local key = PresentationRegistry.keyFor(entry.monster)
	local controller = key and MonsterPresentation.controller(key)
	local clips = controller and controller.profile.clips
	local id: string? = nil
	-- The placed player's equipped result pose (server-verified Player attribute, a Mastery rung or a pass piece) wins when its
	-- clip is registered for this monster's rig.
	local owner = Players:GetPlayerByUserId(entry.userId)
	local equipped = if owner
		then EmoteClips.roleClip(
			owner:GetAttribute(MasteryArt.CLIP_ATTRIBUTES.resultPose),
			entry.monster,
			"result"
		)
		else nil
	id = if equipped then equipped.id else nil
	for _, clip in Top3StagePresenter.RESULT_CLIPS do
		id = id or (clips and clips[clip])
	end
	local animationController = skin:FindFirstChildOfClass("AnimationController")
	if not (id and animationController) then
		return nil
	end
	local animator = animationController:FindFirstChildOfClass("Animator")
		or Instance.new("Animator")
	animator.Parent = animationController
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0)
	if reduced then
		track:AdjustSpeed(0)
	end
	return track
end

-- Camera -----------------------------------------------------------------------------------------

local function frameCamera(stage: CFrame)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	local framing = Top3StageView.camera(if viewport.Y > 0 then viewport.X / viewport.Y else 0)
	local eye = (stage * CFrame.new(0, framing.height, -framing.distance)).Position
	local target = (stage * CFrame.new(0, framing.lookHeight, 0)).Position
	CinematicCamera.take()
	-- Always a cut: the ribbons are placed on the final frame (and Reduced Camera Motion cuts).
	CinematicCamera.go(CFrame.lookAt(eye, target), framing.fov, 0, os.clock())
end

-- Reveal -----------------------------------------------------------------------------------------

local function reveal(state: Live, model: Model, entry: Top3StageView.Cast, spot: SpotLight?)
	if not state.alive then
		return
	end
	local reduced, noFlash = settings()
	-- The monster's result pose sting as it takes its plinth (Reduced Motion reveals everyone at
	-- once, so only the winners' sound then).
	if not reduced or entry.winner then
		AudioPlayer.monster(entry.monster, "ResultPose")
	end
	local placeAttachment = floorOf(model):FindFirstChild("Place" .. entry.plinth) :: Attachment
	local skin, root = figure(entry, state.folder)
	if skin and root then
		local target = placeAttachment.WorldCFrame
		if reduced then
			root.CFrame = target
		else
			-- A Ghost glides on from the wing; everyone else rises onto the plinth.
			local from = if entry.monster == "ghost"
				then target * CFrame.new(3, 0.6, 0)
				else target * CFrame.new(0, -Top3StageView.RISE_STUDS, 0)
			root.CFrame = from
			TweenService:Create(
				root,
				TweenInfo.new(
					Top3StageView.RISE_SECONDS,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out
				),
				{ CFrame = target }
			):Play()
		end
		local track = pose(skin, entry, reduced)
		if track then
			table.insert(state.tracks, track)
		end
	end
	if spot and not entry.winner then
		spot.Brightness = PLACED_KEY
	elseif spot then
		if reduced or noFlash then
			spot.Brightness = WINNER_KEY
		else
			spot.Brightness = WINNER_PEAK
			TweenService
				:Create(
					spot,
					TweenInfo.new(0.6, Enum.EasingStyle.Sine),
					{ Brightness = WINNER_KEY }
				)
				:Play()
		end
	end
end

-- API --------------------------------------------------------------------------------------------

-- The stage handle while the Podium phase is up (built on the first call for this match; later
-- calls re-assert the camera). Nil outside Podium or when this client is not in the round.
function Top3StagePresenter.ensure(): Handle?
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	if not (state and state:GetAttribute("Phase") == "Podium" and watchesMatch()) then
		return nil
	end
	local matchId = tostring(state:GetAttribute("MatchId") or "")
	local current = live
	if current and current.handle.matchId == matchId and current.alive then
		frameCamera(current.stage)
		return current.handle
	end
	Top3StagePresenter.clear()
	local board = results(state)
	local cast = Top3StageView.cast(board)
	if #cast == 0 then
		return nil
	end
	local kit = fromKit()
	local model = kit or standIn()
	local stage = stageCFrame()
	place(model, stage)
	local folder = Instance.new("Folder")
	folder.Name = Top3StagePresenter.FOLDER
	model.Parent = folder
	addAmbientLights(model)
	local camera = workspace.CurrentCamera
	local handle: Handle = {
		matchId = matchId,
		temp = kit == nil,
		cast = cast,
		anchor = function(plinth: number): Vector2?
			local spot = Top3StageView.PLACES[plinth]
			local cam = workspace.CurrentCamera
			if not (spot and cam) then
				return nil
			end
			local point = stage * vec(spot.medallion)
			local screen = cam:WorldToScreenPoint(point)
			if screen.Z <= 0 then
				return nil
			end
			return Vector2.new(screen.X, screen.Y)
		end,
	}
	local state2: Live = {
		handle = handle,
		folder = folder,
		stage = stage,
		alive = true,
		connections = {},
		tracks = {},
	}
	live = state2
	folder.Parent = workspace
	frameCamera(stage)
	if camera then
		table.insert(
			state2.connections,
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				if state2.alive then
					frameCamera(stage)
				end
			end)
		)
	end
	local reduced = settings()
	for _, entry in cast do
		local spot = keyLight(model, entry.plinth)
		local delay = Top3StageView.revealDelay(entry, reduced)
		if delay <= 0 then
			reveal(state2, model, entry, spot)
		else
			task.delay(delay, reveal, state2, model, entry, spot)
		end
	end
	return handle
end

function Top3StagePresenter.current(): Handle?
	local current = live
	return if current and current.alive then current.handle else nil
end

-- Tears the stage down and gives the camera back (leaving Podium, a new match, a cancel).
function Top3StagePresenter.clear()
	local current = live
	live = nil
	if not current then
		return
	end
	current.alive = false
	for _, connection in current.connections do
		connection:Disconnect()
	end
	for _, track in current.tracks do
		track:Stop(0)
		track:Destroy()
	end
	current.folder:Destroy()
	CinematicCamera.restore()
end

return Top3StagePresenter
