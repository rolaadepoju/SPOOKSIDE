--!strict
-- The Curiosity Shop's dressing mirror (docs/architecture/STORE_PROTOTYPE.md): one monster look,
-- large, in a ViewportFrame. The real imported skin (ReplicatedStorage.MonsterSkins, the template
-- PresentationRegistry names for the monster and skin) with its own idle clip, turned by the UI
-- (drag, the turn seals, LB / RB). The UI (Screens/Hub/CuriosityShop) owns every word, frame and
-- button around it; this module only stages the model.
--
--   Light    a ViewportFrame renders one directional light and ambient: a warm candle key from
--            above the camera's shoulder over a cool moonlit ambient.
--   Motion   the idle clip loops; a turn eases over a short tween. Reduced Motion: the clip is
--            held still and a turn snaps. Never a per-frame callback.
--   Missing  no template for the look: `show` returns false and the UI keeps its caption. Never
--            an error.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Presentation = script.Parent.Parent
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))

local StoreMirrorPresenter = {}

StoreMirrorPresenter.TURN_SECONDS = 0.35
StoreMirrorPresenter.REST_YAW = -18 -- degrees: a three-quarter view at rest
StoreMirrorPresenter.FOV = 30

export type Options = {
	parent: Instance,
	zIndex: number?,
	reduced: boolean, -- Reduced Motion
	fill: number?, -- the share of the view's height the figure takes (default 0.78)
	name: string?,
}

export type Mirror = {
	viewport: ViewportFrame,
	-- Stages `skinId` on `monsterId` (the default look when the skin is not the monster's). False
	-- when no template is loaded.
	show: (monsterId: string, skinId: string?) -> boolean,
	-- Turns the figure by `degrees` (eased unless Reduced Motion or `instant`).
	turn: (degrees: number, instant: boolean?) -> (),
	resetTurn: () -> (),
	setReduced: (reduced: boolean) -> (),
	destroy: () -> (),
}

local function sanitize(figure: Model): BasePart?
	local root = figure:FindFirstChild("RootPart")
	for _, d in figure:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			-- Only the root is anchored, so turning it carries the welded skin; a skin without a
			-- root is anchored whole.
			d.Anchored = root == nil or d == root
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	if root and root:IsA("BasePart") then
		root.Transparency = 1
		return root
	end
	return nil
end

local function idleTrack(figure: Model, monsterId: string, reduced: boolean): AnimationTrack?
	MonsterPresentation.registerAll()
	local key = PresentationRegistry.keyFor(monsterId)
	local controller = key and MonsterPresentation.controller(key)
	local clips = controller and controller.profile.clips
	local id = clips and clips.idle
	local animationController = figure:FindFirstChildOfClass("AnimationController")
	if not (id and animationController) then
		return nil
	end
	local animator = animationController:FindFirstChildOfClass("Animator")
		or Instance.new("Animator")
	animator.Parent = animationController
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, loaded = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not (ok and loaded) then
		return nil
	end
	loaded.Looped = true
	loaded:Play(0)
	if reduced then
		loaded:AdjustSpeed(0)
	end
	return loaded
end

function StoreMirrorPresenter.new(o: Options): Mirror
	local reduced = o.reduced
	local alive = true

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = o.name or "Mirror"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = o.zIndex or 2
	viewport.Ambient = Color3.fromRGB(118, 124, 158)
	viewport.LightColor = Color3.fromRGB(255, 226, 170)
	-- Candle key from above the camera's shoulder (the camera sits on the figure's front, -Z).
	viewport.LightDirection = Vector3.new(-0.55, -1, 0.65)
	viewport.Parent = o.parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = StoreMirrorPresenter.FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local figure: Model? = nil
	local track: AnimationTrack? = nil
	local stand = CFrame.identity -- the figure's turn axis (its footprint centre on the floor)
	local relative = CFrame.identity -- the figure's pivot in the stand's space at yaw 0
	local yaw = StoreMirrorPresenter.REST_YAW
	local turner = Instance.new("NumberValue")
	turner.Value = yaw
	local turnTween: Tween? = nil

	local function place(degrees: number)
		local current = figure
		if current and current.Parent then
			current:PivotTo(stand * CFrame.Angles(0, math.rad(degrees), 0) * relative)
		end
	end
	turner.Changed:Connect(place)

	local function clear()
		if turnTween then
			turnTween:Cancel()
			turnTween = nil
		end
		if track then
			track:Stop(0)
			track = nil
		end
		if figure then
			figure:Destroy()
			figure = nil
		end
	end

	local function show(monsterId: string, skinId: string?): boolean
		if not alive then
			return false
		end
		clear()
		local name = PresentationRegistry.templateFor(monsterId, skinId)
		local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
		local template = name and templates and templates:FindFirstChild(name)
		if not (template and template:IsA("Model")) then
			return false
		end
		local made = template:Clone()
		sanitize(made)
		made.Parent = world
		-- Stand the figure on the origin, facing the camera (-Z), then frame it.
		local boxCFrame, boxSize = made:GetBoundingBox()
		local foot = boxCFrame.Position - Vector3.new(0, boxSize.Y / 2, 0)
		stand = CFrame.new(Vector3.zero)
		relative = CFrame.new(-foot) * made:GetPivot()
		figure = made
		place(yaw)
		local height = boxSize.Y
		local fill = o.fill or 0.78
		local half = math.rad(StoreMirrorPresenter.FOV / 2)
		local distance = (height / fill / 2) / math.tan(half)
		-- Wide figures (a hat brim, a cloak) also fit the narrower axis of a portrait mirror.
		local widest = math.max(boxSize.X, boxSize.Z)
		local aspect = viewport.AbsoluteSize.X / math.max(viewport.AbsoluteSize.Y, 1)
		if aspect > 0 and aspect < 1 then
			distance = math.max(distance, (widest / fill / 2) / (math.tan(half) * aspect))
		end
		local focus = Vector3.new(0, height * 0.5, 0)
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, height * 0.08, -distance), focus)
		track = idleTrack(made, monsterId, reduced)
		return true
	end

	local function turn(degrees: number, instant: boolean?)
		if not alive then
			return
		end
		yaw = (yaw + degrees) % 360
		if turnTween then
			turnTween:Cancel()
			turnTween = nil
		end
		if reduced or instant then
			turner.Value = yaw
			place(yaw)
			return
		end
		-- The shortest way round from where the figure stands now.
		local from = turner.Value % 360
		local delta = ((yaw - from + 540) % 360) - 180
		turner.Value = from
		local tween = TweenService:Create(
			turner,
			TweenInfo.new(
				StoreMirrorPresenter.TURN_SECONDS,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			),
			{ Value = from + delta }
		)
		turnTween = tween
		tween:Play()
	end

	local function destroy()
		if not alive then
			return
		end
		alive = false
		clear()
		turner:Destroy()
		viewport:Destroy()
	end
	viewport.Destroying:Once(function()
		if alive then
			alive = false
			clear()
			turner:Destroy()
		end
	end)

	return {
		viewport = viewport,
		show = show,
		turn = turn,
		resetTurn = function()
			turn(StoreMirrorPresenter.REST_YAW - yaw)
		end,
		setReduced = function(now: boolean)
			reduced = now
			if track then
				track:AdjustSpeed(if reduced then 0 else 1)
			end
		end,
		destroy = destroy,
	}
end

return table.freeze(StoreMirrorPresenter)
