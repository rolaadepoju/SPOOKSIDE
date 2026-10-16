--!strict
-- The Mastery shrine, the Candle Moon, as a 3D scene in a ViewportFrame (docs/art/mastery/
-- mastery-shrine.md). Built locally on this client from the imported Blender kit; the UI
-- (UI/Ink/MasteryStage) owns every word and button over it.
--
--   Kit        ReplicatedStorage.MasteryKit: the MasteryShrine model (Mantle, Rear, MoonGlass,
--              Seal, Candle01-10) and the CandleWick and CandleFlame templates
--              (UX/MasteryShrineView contract). Missing or incomplete: `new` returns nil (one
--              warning) and the UI keeps the 2D candles (Ink/MasteryCandles). Never an error.
--   Layers     the moonlit rear and the moon behind; the monster's real skin (its equipped skin
--              when it is theirs) on the dais with its idle clip and a small personality touch;
--              the crescent and its ten candles in front.
--   Light      a ViewportFrame renders one directional light and ambient, no Light instances and
--              no particles: warmth is the light's colour (MasteryShrineView.lighting), the Neon
--              flames and soft halo shells around them.
--   Candles    unlit: cold wax, a dark wick. current: the wick's ember glows with its progress.
--              lit: warm wax, an amber flame with a bright core, a halo. All ten: the shrine wakes,
--              the moon warms, the wax seal shows on the plaque.
--   Motion     one-shot and looping tweens only, never a per-frame callback; every tween and
--              animation stops with the scene (destroy, or the holder leaving the tree). Reduced
--              Motion: no camera push or settle, no idle sway or flicker, the clip held still;
--              ignition, fades and light changes stay. Reduced Flash: no spark, no flare, no
--              flicker. Both are read once at `new`; `setReduced` applies a later change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local MasteryShrineView = require(UX:WaitForChild("MasteryShrineView"))
local Presentation = script.Parent.Parent
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))
local AudioPlayer = require(Presentation:WaitForChild("Audio"):WaitForChild("AudioPlayer"))

local MasteryShrinePresenter = {}

local G = MasteryShrineView.GEOMETRY
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[MasteryShrine] " .. message)
	end
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
end

-- The kit -------------------------------------------------------------------------------------

type Kit = { model: Model, wick: BasePart, flame: BasePart }

local function findKit(): Kit?
	local kit = ReplicatedStorage:FindFirstChild(MasteryShrineView.KIT)
	local model = kit and kit:FindFirstChild(MasteryShrineView.MODEL)
	if not (kit and model and model:IsA("Model")) then
		warnOnce(
			"kit",
			"ReplicatedStorage.MasteryKit.MasteryShrine not imported: the 2D candles stay"
		)
		return nil
	end
	local names: { [string]: boolean } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			names[child.Name] = true
		end
	end
	local function template(name: string): BasePart?
		local found = kit:FindFirstChild(name) or model:FindFirstChild(name)
		if found and found:IsA("BasePart") then
			names[name] = true
			return found
		end
		return nil
	end
	local wick = template("CandleWick")
	local flame = template("CandleFlame")
	local missing = MasteryShrineView.missing(names)
	if #missing > 0 or not (wick and flame) then
		warnOnce(
			"contract",
			"MasteryKit is missing " .. table.concat(missing, ", ") .. ": the 2D candles stay"
		)
		return nil
	end
	return { model = model, wick = wick :: BasePart, flame = flame :: BasePart }
end

-- Whether the 3D shrine can be built (the UI picks the 2D candles otherwise).
function MasteryShrinePresenter.available(): boolean
	return findKit() ~= nil
end

-- The scene -----------------------------------------------------------------------------------

type CandleParts = {
	index: number,
	wax: BasePart,
	wick: BasePart,
	flame: BasePart,
	core: BasePart,
	halo: BasePart,
	glow: BasePart,
	ember: BasePart,
	flameSize: Vector3,
	coreSize: Vector3,
	tip: Vector3,
	turn: CFrame, -- the wick tip, turned this candle's way
	scale: number, -- MILESTONE_FLAME or 1
	state: MasteryShrineView.CandleState,
}

export type Options = {
	parent: GuiObject,
	monster: string,
	skin: string?,
	framing: MasteryShrineView.FramingKind,
	size: Vector2, -- the viewport's expected pixel size (used until it is laid out)
	reduced: boolean, -- Reduced Motion
	flash: boolean, -- flashes allowed (not Reduced Flash)
	zIndex: number?,
}

export type Shrine = {
	viewport: ViewportFrame,
	camera: Camera,
	set: (track: MasteryView.Track) -> (),
	frameTo: (kind: MasteryShrineView.FramingKind, candle: number?, seconds: number?) -> (),
	cameraNow: () -> MasteryShrineView.Camera,
	aspect: () -> number,
	highlight: (index: number?) -> (),
	beat: (
		beat: MasteryShrineView.Beat,
		ignition: MasteryShrineView.Ignition,
		after: MasteryView.Track
	) -> (),
	-- Applies a changed Reduced Motion / Reduced Flash setting: re-runs the idle and the candles.
	setReduced: (reduced: boolean, flash: boolean) -> (),
	destroy: () -> (),
}

local function info(
	seconds: number,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	repeats: number?,
	reverses: boolean?
): TweenInfo
	return TweenInfo.new(
		seconds,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out,
		repeats or 0,
		reverses or false
	)
end

local function ball(
	name: string,
	size: number,
	color: Color3,
	transparency: number,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(size, size, size)
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	quiet(part)
	part.Parent = parent
	return part
end

-- The monster's skin on the dais. Returns the model, its anchored root and the idle track.
local function monsterFigure(
	world: WorldModel,
	monster: string,
	skin: string?,
	reduced: boolean
): (Model?, BasePart?, AnimationTrack?)
	local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
	local name = PresentationRegistry.templateFor(monster, skin, templates)
	local template = name and templates and templates:FindFirstChild(name)
	if not (template and template:IsA("Model")) then
		warnOnce(
			"skin:" .. tostring(name),
			"no skin template for " .. monster .. ": the dais stays empty"
		)
		return nil, nil, nil
	end
	local figure = template:Clone()
	local root = figure:FindFirstChild("RootPart")
	for _, d in figure:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			-- Only the root is anchored, so moving it carries the welded skin with it; a skin
			-- without a root is anchored whole and only plays its clip.
			d.Anchored = root == nil or d == root
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	figure.Parent = world
	local boxCFrame, boxSize = figure:GetBoundingBox()
	local stand = vec(G.stand)
	local bottom = boxCFrame.Position - Vector3.new(0, boxSize.Y / 2, 0)
	figure:PivotTo(CFrame.new(stand - bottom) * figure:GetPivot())
	if root and root:IsA("BasePart") then
		root.Transparency = 1
	end
	-- Its own idle clip (the profile's, never a copy of gameplay logic), held still under Reduced
	-- Motion.
	MonsterPresentation.registerAll()
	local key = PresentationRegistry.keyFor(monster)
	local controller = key and MonsterPresentation.controller(key)
	local clips = controller and controller.profile.clips
	local id = clips and clips.idle
	local animationController = figure:FindFirstChildOfClass("AnimationController")
	local track: AnimationTrack? = nil
	if id and animationController then
		local animator = animationController:FindFirstChildOfClass("Animator")
			or Instance.new("Animator")
		animator.Parent = animationController
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if ok and loaded then
			loaded.Looped = true
			loaded:Play(0)
			if reduced then
				loaded:AdjustSpeed(0)
			end
			track = loaded
		end
	end
	return figure, (if root and root:IsA("BasePart") then root else nil), track
end

local function build(o: Options, kit: Kit, made: { viewport: ViewportFrame? }): Shrine
	local alive = true
	local reduced, flash = o.reduced, o.flash
	local tweens: { Tween } = {}
	local loops: { [Instance]: Tween } = {}
	local connections: { RBXScriptConnection } = {}

	local function play(instance: Instance, ti: TweenInfo, goal: { [string]: any }): Tween?
		if not alive then
			return nil
		end
		local tween = TweenService:Create(instance, ti, goal)
		table.insert(tweens, tween)
		tween.Completed:Once(function()
			local at = table.find(tweens, tween)
			if at then
				table.remove(tweens, at)
			end
		end)
		tween:Play()
		return tween
	end

	local function loop(instance: Instance, ti: TweenInfo, goal: { [string]: any })
		local old = loops[instance]
		if old then
			old:Cancel()
		end
		if not alive or reduced then
			return
		end
		local tween = TweenService:Create(instance, ti, goal)
		loops[instance] = tween
		tween:Play()
	end

	local function stopLoop(instance: Instance)
		local old = loops[instance]
		if old then
			old:Cancel()
			loops[instance] = nil
		end
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "MasteryShrine"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = o.zIndex or 2
	made.viewport = viewport
	viewport.Parent = o.parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	-- The shrine, moved so its pivot (the monster's stand point) is the world origin.
	local model = kit.model:Clone()
	-- A kit that keeps its wick and flame templates inside the shrine model would otherwise show
	-- them at their authored spot in every scene: the scene places its own clones.
	for _, name in MasteryShrineView.TEMPLATES do
		local stray = model:FindFirstChild(name)
		while stray do
			stray:Destroy()
			stray = model:FindFirstChild(name)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			quiet(d)
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local mantle = model:FindFirstChild(MasteryShrineView.PRIMARY) :: BasePart
	-- The importer centres a MeshPart on its bounds (whatever rotation it gives the part), so the
	-- shared pivot is the Mantle's position less its bounds centre, on world axes. Move by that
	-- translation only.
	local origin = mantle.Position - vec(G.mantleCentre)
	model:PivotTo(CFrame.new(-origin) * model:GetPivot())
	model.Parent = world
	local moon = model:FindFirstChild("MoonGlass") :: BasePart
	moon.Material = Enum.Material.Neon
	local seal = model:FindFirstChild("Seal") :: BasePart
	local sealHome = seal.CFrame
	seal.Transparency = 1

	local candles: { CandleParts } = {}
	for _, geometry in G.candles do
		local wax = model:FindFirstChild(MasteryShrineView.partName(geometry.index)) :: BasePart
		local sa = wax:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			sa:Destroy() -- the wax is coloured by state (contract: no SurfaceAppearance on candles)
		end
		wax.Material = Enum.Material.SmoothPlastic
		local up = vec(geometry.wickUp).Unit
		local right = up:Cross(Vector3.zAxis).Unit
		local base = CFrame.fromMatrix(vec(geometry.wickBase), right, up)
		local wick = kit.wick:Clone()
		quiet(wick)
		-- Keep the template's own import rotation (its mesh is authored upright in that frame).
		wick.CFrame = base * CFrame.new(vec(G.wickCentre)) * kit.wick.CFrame.Rotation
		wick.Parent = model
		local tip = vec(geometry.wickTip)
		local scale = if geometry.milestone then MasteryShrineView.MILESTONE_FLAME else 1
		-- Each flame turned its own way, so ten flames never curl in lockstep.
		local turn = CFrame.new(tip)
			* CFrame.Angles(0, math.rad((geometry.index * 47) % 120 - 60), 0)
		local flame = kit.flame:Clone()
		quiet(flame)
		for _, d in flame:GetChildren() do
			if d:IsA("SurfaceAppearance") then
				d:Destroy()
			end
		end
		local flameSize = kit.flame.Size * scale
		flame.Size = flameSize
		flame.CFrame = turn
			* CFrame.new(vec(MasteryShrineView.flameOffset(scale, 1)))
			* kit.flame.CFrame.Rotation
		flame.Material = Enum.Material.Neon
		flame.Color = rgb(MasteryShrineView.FLAME.outer)
		flame.Transparency = 1
		flame.Name = "Flame"
		flame.Parent = model
		local core = flame:Clone()
		-- Uniformly smaller (the template's local axes may not be world-up), set a touch forward.
		local coreSize = flameSize * MasteryShrineView.CORE
		core.Size = coreSize
		core.CFrame = turn
			* CFrame.new(vec(MasteryShrineView.flameOffset(scale, 1, true)))
			* kit.flame.CFrame.Rotation
		core.Color = rgb(MasteryShrineView.FLAME.core)
		core.Name = "FlameCore"
		core.Parent = model
		local haloAt = tip + Vector3.new(0, 0.24 * scale, 0)
		local halo = ball("Halo", 0.95 * scale, rgb(MasteryShrineView.FLAME.halo), 1, model)
		halo.Position = haloAt
		local glow = ball("Glow", 1.7 * scale, rgb(MasteryShrineView.FLAME.halo), 1, model)
		glow.Position = haloAt
		local ember = ball("Ember", 0.11, rgb(MasteryShrineView.FLAME.ember), 1, model)
		ember.Position = tip
		candles[geometry.index] = {
			index = geometry.index,
			wax = wax,
			wick = wick,
			flame = flame,
			core = core,
			halo = halo,
			glow = glow,
			ember = ember,
			flameSize = flameSize,
			coreSize = coreSize,
			tip = tip,
			turn = turn,
			scale = scale,
			state = "unlit",
		}
	end
	local flameRotation = kit.flame.CFrame.Rotation
	-- The flame's and core's CFrames at `grow` times their size, base on the wick tip.
	local function flameAt(c: CandleParts, grow: number): (CFrame, CFrame)
		return c.turn
			* CFrame.new(vec(MasteryShrineView.flameOffset(c.scale, grow)))
			* flameRotation,
			c.turn
				* CFrame.new(vec(MasteryShrineView.flameOffset(c.scale, grow, true)))
				* flameRotation
	end

	local figure, root, track = monsterFigure(world, o.monster, o.skin, reduced)
	local rootHome = root and root.CFrame

	-- Idle personality (MasteryShrineView.idle): looping tweens on the root, none when reduced.
	local function idle()
		if root and rootHome then
			stopLoop(root)
			root.CFrame = rootHome
		end
		if not (root and rootHome) or reduced then
			return
		end
		local motion = MasteryShrineView.idle(o.monster)
		local home = rootHome :: CFrame
		local leg =
			info(motion.seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		if motion.kind == "breathe" then
			-- Heavy and hunched: the chest sinks and tips forward a touch.
			root.CFrame = home
			loop(root, leg, {
				CFrame = home
					* CFrame.new(0, -motion.amplitude, 0)
					* CFrame.Angles(math.rad(-1.4), 0, 0),
			})
		elseif motion.kind == "sway" then
			root.CFrame = home * CFrame.Angles(0, 0, math.rad(-motion.amplitude))
			loop(root, leg, { CFrame = home * CFrame.Angles(0, 0, math.rad(motion.amplitude)) })
		elseif motion.kind == "float" then
			root.CFrame = home
			loop(root, leg, {
				CFrame = home
					* CFrame.new(0, motion.amplitude, 0)
					* CFrame.Angles(0, 0, math.rad(1.5)),
			})
		elseif motion.kind == "rattle" then
			-- Still, then a quick double knock, then still again (chained legs, no frame loop).
			local function knock()
				if not alive or not root then
					return
				end
				local shake = TweenService:Create(
					root,
					TweenInfo.new(
						0.05,
						Enum.EasingStyle.Linear,
						Enum.EasingDirection.InOut,
						3,
						true,
						motion.seconds
					),
					{
						CFrame = home
							* CFrame.new(motion.amplitude, 0, 0)
							* CFrame.Angles(0, 0, math.rad(2)),
					}
				)
				loops[root] = shake
				shake.Completed:Once(function(state)
					if state == Enum.PlaybackState.Completed and loops[root] == shake then
						knock()
					end
				end)
				shake:Play()
			end
			knock()
		end
	end
	idle()

	-- Framing ---------------------------------------------------------------------------------
	local framing: MasteryShrineView.FramingKind = o.framing
	local focusCandle: number? = nil
	local function aspect(): number
		local size = viewport.AbsoluteSize
		if size.X > 4 and size.Y > 4 then
			return size.X / size.Y
		end
		return if o.size.Y > 0 then o.size.X / o.size.Y else 16 / 9
	end
	local function cameraFor(
		kind: MasteryShrineView.FramingKind,
		c: number?
	): MasteryShrineView.Camera
		return MasteryShrineView.camera(kind, aspect(), c)
	end
	local function apply(view: MasteryShrineView.Camera, seconds: number?)
		local goal = CFrame.lookAt(vec(view.eye), vec(view.target))
		if seconds and seconds > 0 and not reduced then
			play(camera, info(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
				CFrame = goal,
				FieldOfView = view.fov,
			})
		else
			camera.CFrame = goal
			camera.FieldOfView = view.fov
		end
	end
	apply(cameraFor(framing, nil))
	table.insert(
		connections,
		viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			apply(cameraFor(framing, focusCandle))
		end)
	)

	-- States ----------------------------------------------------------------------------------
	local current = MasteryShrineView.lighting(0, false)
	local function light(view: MasteryShrineView.Lighting, seconds: number?)
		current = view
		local goal = {
			Ambient = rgb(view.ambient),
			LightColor = rgb(view.light),
		}
		viewport.LightDirection = vec(view.direction)
		if seconds and seconds > 0 then
			play(viewport, info(seconds, Enum.EasingStyle.Sine), goal)
			play(moon, info(seconds, Enum.EasingStyle.Sine), { Color = rgb(view.moon) })
		else
			viewport.Ambient = goal.Ambient
			viewport.LightColor = goal.LightColor
			moon.Color = rgb(view.moon)
		end
	end

	local function flicker(c: CandleParts)
		-- A slow, uneven breath in the flame (never under Reduced Motion or Reduced Flash).
		if not flash then
			stopLoop(c.flame)
			return
		end
		local seconds = 0.55 + (c.index % 4) * 0.13
		loop(
			c.flame,
			info(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Transparency = 0.22 }
		)
	end

	local function setCandle(c: CandleParts, view: MasteryShrineView.CandleView)
		c.state = view.state
		c.wax.Color = rgb(MasteryShrineView.waxFor(view))
		local lit = view.state == "lit"
		c.flame.Size = c.flameSize
		c.core.Size = c.coreSize
		c.flame.CFrame, c.core.CFrame = flameAt(c, 1)
		c.flame.Transparency = if lit then 0.05 else 1
		c.core.Transparency = if lit then 0 else 1
		c.halo.Transparency = if lit then 0.8 else 1
		c.glow.Transparency = if lit then 0.9 else 1
		stopLoop(c.flame)
		stopLoop(c.ember)
		if lit then
			flicker(c)
		end
		if view.state == "current" then
			c.ember.Transparency = 0.6 - 0.55 * view.ember
			loop(c.ember, info(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
				Transparency = math.min(0.92, 0.85 - 0.5 * view.ember),
			})
		else
			c.ember.Transparency = 1
		end
	end

	local lastTrack: MasteryView.Track? = nil
	local function set(trackView: MasteryView.Track)
		lastTrack = trackView
		local state = MasteryShrineView.state(trackView)
		for _, view in state.candles do
			setCandle(candles[view.index], view)
		end
		seal.CFrame = sealHome
		seal.Transparency = if state.awake then 0 else 1
		light(MasteryShrineView.lighting(state.lit, state.awake))
	end

	local highlighted: number? = nil
	local function highlight(index: number?)
		if highlighted and candles[highlighted] and lastTrack then
			local track_ = lastTrack :: MasteryView.Track
			local view = MasteryShrineView.state(track_).candles[highlighted]
			candles[highlighted].wax.Color = rgb(MasteryShrineView.waxFor(view))
			if view.state ~= "lit" then
				candles[highlighted].glow.Transparency = 1
			end
		end
		highlighted = index
		local c = index and candles[index]
		if c then
			-- A restrained answer: the wax brightens a touch and a faint glow rises behind it.
			c.wax.Color = c.wax.Color:Lerp(Color3.new(1, 1, 1), 0.18)
			if c.state ~= "lit" then
				c.glow.Transparency = 0.94
			end
		end
	end

	-- Ignition beats (MasteryShrineView.ignition) -----------------------------------------------
	local function catchFlame(c: CandleParts, quick: boolean)
		c.state = "lit"
		c.ember.Transparency = 1
		stopLoop(c.ember)
		c.wax.Color = rgb(MasteryShrineView.WAX.lit)
		if reduced or quick then
			c.flame.Transparency = 1
			c.core.Transparency = 1
			play(c.flame, info(0.25), { Transparency = 0.05 })
			play(c.core, info(0.25), { Transparency = 0 })
		else
			-- Grows from the wick: size and centre together, so the base never leaves the tip.
			local flameFrom, coreFrom = flameAt(c, 0.2)
			local flameTo, coreTo = flameAt(c, 1)
			c.flame.Size = c.flameSize * 0.2
			c.core.Size = c.coreSize * 0.2
			c.flame.CFrame = flameFrom
			c.core.CFrame = coreFrom
			c.flame.Transparency = 0.05
			c.core.Transparency = 0
			local grow = info(0.32, Enum.EasingStyle.Back)
			play(c.flame, grow, { Size = c.flameSize, CFrame = flameTo })
			play(c.core, grow, { Size = c.coreSize, CFrame = coreTo })
		end
		task.delay(0.35, function()
			if alive and c.state == "lit" then
				flicker(c)
			end
		end)
	end

	local function warmHalo(c: CandleParts, seconds: number)
		c.halo.Transparency = 1
		c.glow.Transparency = 1
		play(c.halo, info(seconds, Enum.EasingStyle.Sine), { Transparency = 0.8 })
		play(c.glow, info(seconds, Enum.EasingStyle.Sine), { Transparency = 0.9 })
	end

	local function react()
		if not (root and rootHome) or reduced then
			return
		end
		local home = rootHome :: CFrame
		stopLoop(root)
		local motion = MasteryShrineView.idle(o.monster)
		local goal = if motion.kind == "breathe"
			then home * CFrame.new(0, 0.35, 0) * CFrame.Angles(math.rad(4), 0, 0) -- a heavy rear-up
			elseif motion.kind == "sway" then home * CFrame.Angles(
				0,
				math.rad(10),
				math.rad(5)
			) -- the hat turns to it
			elseif motion.kind == "float" then home * CFrame.new(0, 0.6, 0) * CFrame.Angles(
				0,
				0,
				math.rad(-4)
			) -- drifts up
			else home * CFrame.new(0.08, 0.12, 0) * CFrame.Angles(0, 0, math.rad(3)) -- a rattle
		root.CFrame = home
		local up = play(
			root,
			info(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
			{ CFrame = goal }
		)
		if up then
			up.Completed:Once(function()
				if alive and root then
					root.CFrame = home
					idle()
				end
			end)
		end
	end

	local function beat(
		b: MasteryShrineView.Beat,
		_ignition: MasteryShrineView.Ignition,
		after: MasteryView.Track
	)
		if not alive then
			return
		end
		local c = b.candle and candles[b.candle]
		local T = MasteryShrineView.IGNITION
		if b.kind == "chain" and c then
			AudioPlayer.play("Mastery_CandleLit")
			catchFlame(c, true)
			warmHalo(c, 0.4)
		elseif b.kind == "focus" and c then
			focusCandle = c.index
			framing = "focus"
			apply(cameraFor("focus", c.index), T.focus)
		elseif b.kind == "wick" and c then
			stopLoop(c.ember)
			c.ember.Transparency = 0.7
			play(c.ember, info(0.35, Enum.EasingStyle.Sine), { Transparency = 0.05 })
		elseif b.kind == "spark" and c and flash then
			local spark = ball("Spark", 0.06, rgb(MasteryShrineView.FLAME.core), 0, model)
			spark.Position = c.tip + Vector3.new(0, 0.05, 0)
			local pop =
				play(spark, info(0.24), { Size = Vector3.new(0.42, 0.42, 0.42), Transparency = 1 })
			if pop then
				pop.Completed:Once(function()
					spark:Destroy()
				end)
			else
				spark:Destroy()
			end
		elseif b.kind == "flame" and c then
			AudioPlayer.play(
				if c.index >= MasteryShrineView.CANDLES
					then "Mastery_CandleTen"
					else "Mastery_CandleLit"
			)
			catchFlame(c, false)
		elseif b.kind == "light" and c then
			warmHalo(c, 0.6)
			local litNow = 0
			for _, each in candles do
				if each.state == "lit" then
					litNow += 1
				end
			end
			light(MasteryShrineView.lighting(litNow, false), 0.8)
		elseif b.kind == "react" then
			react()
		elseif b.kind == "wake" then
			for i, each in candles do
				if each.state == "lit" then
					task.delay((i - 1) * T.wakeStep, function()
						if alive then
							local flared = flameAt(each, 1.35)
							local rest = flameAt(each, 1)
							each.flame.Size = each.flameSize * 1.35
							each.flame.CFrame = flared
							play(
								each.flame,
								info(0.35, Enum.EasingStyle.Sine),
								{ Size = each.flameSize, CFrame = rest }
							)
						end
					end)
				end
			end
		elseif b.kind == "seal" then
			light(MasteryShrineView.lighting(MasteryShrineView.CANDLES, true), 0.6)
			seal.Transparency = 1
			if reduced then
				seal.CFrame = sealHome
				play(seal, info(0.3), { Transparency = 0 })
			else
				seal.CFrame = sealHome * CFrame.new(0, 0.6, -0.3)
				play(
					seal,
					info(0.3, Enum.EasingStyle.Back),
					{ CFrame = sealHome, Transparency = 0 }
				)
			end
		elseif b.kind == "settle" then
			focusCandle = nil
			framing = o.framing
			apply(cameraFor(o.framing, nil), T.settleCamera)
		elseif b.kind == "continue" then
			-- Settle on the final state, whatever a late frame skipped: every lit flame up, the
			-- next candle's ember, the seal when all ten are lit.
			set(after)
		end
	end

	local function destroy()
		if not alive then
			return
		end
		alive = false
		for _, connection in connections do
			connection:Disconnect()
		end
		for _, tween in tweens do
			tween:Cancel()
		end
		for _, tween in loops do
			tween:Cancel()
		end
		table.clear(loops)
		if track then
			track:Stop(0)
			track:Destroy()
		end
		if figure then
			figure:Destroy()
		end
		viewport:Destroy()
	end
	-- Closed means gone: nothing keeps running once the viewport leaves the tree.
	table.insert(
		connections,
		viewport.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				destroy()
			end
		end)
	)
	light(current)

	return {
		viewport = viewport,
		camera = camera,
		set = set,
		frameTo = function(kind: MasteryShrineView.FramingKind, c: number?, seconds: number?)
			framing = kind
			focusCandle = c
			apply(cameraFor(kind, c), seconds)
		end,
		cameraNow = function(): MasteryShrineView.Camera
			return cameraFor(framing, focusCandle)
		end,
		aspect = aspect,
		highlight = highlight,
		beat = beat,
		setReduced = function(nowReduced: boolean, nowFlash: boolean)
			if not alive or (nowReduced == reduced and nowFlash == flash) then
				return
			end
			reduced, flash = nowReduced, nowFlash
			if track then
				track:AdjustSpeed(if reduced then 0 else 1)
			end
			idle()
			if lastTrack then
				set(lastTrack :: MasteryView.Track)
			end
			apply(cameraFor(framing, focusCandle))
		end,
		destroy = destroy,
	}
end

-- Builds the shrine scene, or returns nil (the UI keeps the 2D candles): the kit is missing or
-- incomplete, or the build failed part way (a partial scene is removed, one warning). Never throws.
function MasteryShrinePresenter.new(o: Options): Shrine?
	local kit = findKit()
	if not kit then
		return nil
	end
	local made: { viewport: ViewportFrame? } = { viewport = nil }
	local ok, result = pcall(build, o, kit, made)
	if ok then
		return result
	end
	if made.viewport then
		made.viewport:Destroy()
	end
	warnOnce(
		"build",
		"the shrine scene failed to build (" .. tostring(result) .. "): the 2D candles stay"
	)
	return nil
end

return table.freeze(MasteryShrinePresenter)
