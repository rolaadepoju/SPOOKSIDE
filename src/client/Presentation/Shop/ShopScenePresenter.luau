--!strict
-- The Curiosity Shop's 3D scene (docs/design/SHOP_PRESENTATION_V2.md, docs/ui/
-- SHOP_V2_RUNTIME.md): a lit room in a ViewportFrame with a WorldModel, the same pattern as the
-- Mastery shrine (Presentation/Mastery/MasteryShrinePresenter). The UI (Screens/Hub/ShopV2) owns
-- every word, tag, slip and ticket over it.
--
--   Kit      Presentation/Shop/ShopTempKit: ReplicatedStorage.ShopKit (the Blender kit) when it is
--            complete, else the marked TEMP greybox. The scene never knows which.
--   Hero     the selected Coin pack on HeroAnchor at its hero height; or the Vampire on the stage
--            (landing, dev gate only); or a "figure" on the stage (slices D and E): the monster
--            wearing a cosmetic skin template from ReplicatedStorage.MonsterSkins (else its default
--            skin: the UI then hangs "Preview soon"), or playing an emote clip (Presentation/
--            EmoteClips) on the cloned skin's Animator, once, a pause, again (once only under
--            Reduced Motion); or nothing (a coming-soon sign). The tray shows all five packs at
--            one uniform scale on the Slot anchors, the chosen one ringed in candle light.
--   Swap     selecting another pack changes the hero WITHOUT rebuilding the screen (about 0.45 s):
--            the old pack slides back to its tray slot, the new one lands with weight on the pad
--            (WOOD_HEAVY: rise, one knock, still), its spill coins settle with a short tween, one
--            CANDLE_FLARE, and a tiny camera adjust. Reduced Motion: the final state at once, the
--            camera does not move. The paper slip's PAPER_SETTLE belongs to the UI.
--   Confirm  after the server's receipt only: the hero pack hops twice (LIGHT_BOUNCE), a few
--            SHOP_Coin_Single coins jump a hand's width and land, one flare. No confetti.
--   Light    a ViewportFrame renders one directional light and ambient: the warmth is the light's
--            colour; candles are Neon flames with a soft halo, a slow flicker.
--   Motion   one-shot and looping TweenService tweens only; no per-frame callback. Everything is
--            cancelled by `destroy`, and by the viewport leaving the tree. Reduced Flash: no flare,
--            no flicker. Both settings are read at `new`; `setReduced` applies a later change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkinTemplates = require(Shared:WaitForChild("Catalog"):WaitForChild("SkinTemplates"))
local UX = Shared:WaitForChild("UX")
local ShopKitContract = require(UX:WaitForChild("ShopKitContract"))
local ShopSceneView = require(UX:WaitForChild("ShopSceneView"))
local Presentation = script.Parent.Parent
local EmoteClips = require(Presentation:WaitForChild("EmoteClips"))
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))
local CrateTempKit = require(Presentation:WaitForChild("Crate"):WaitForChild("CrateTempKit"))
local ShopSceneryPresenter = require(script.Parent:WaitForChild("ShopSceneryPresenter"))
local ShopTempKit = require(script.Parent:WaitForChild("ShopTempKit"))

local ShopScenePresenter = {}

local C = ShopTempKit.COLORS
local EMOTE_PAUSE = 1.4 -- seconds between two plays of the hero emote
local EMOTE_LEAD = 0.45 -- seconds after the monster lands before the first play
local FIGURE_TURN = 0.25 -- radians the stage figure turns from facing the camera square on
local CRATE_FIT_HEIGHT = 3.4 -- studs: a crate on the stage is no taller than a figure (the stage camera frames that)
local CRATE_FIT_WIDTH = 4.2 -- and no wider than the dais
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[ShopScene] " .. message)
	end
end

export type Options = {
	parent: GuiObject,
	zIndex: number?,
	phone: boolean,
	reduced: boolean,
	flash: boolean,
	hero: ShopSceneView.Hero,
}

export type Scene = {
	viewport: ViewportFrame,
	temp: boolean, -- the TEMP greybox is on screen (the authored kit is not imported)
	-- The anchors and cameras the UI projects the tray's hit targets from.
	frame: () -> ShopSceneView.KitFrame,
	-- Shows a hero. `animate` false (the first draw, Reduced Motion) lands on the final state.
	show: (hero: ShopSceneView.Hero, animate: boolean) -> (),
	setPhone: (phone: boolean) -> (),
	-- Whether this place holds the cosmetic skin's template (the stage can wear it), or has the
	-- emote's clip for that monster. False: the stage shows the default look and the UI says so.
	previewReady: (itemId: string, monsterId: string?) -> boolean,
	-- The receipt arrived: the pack reacts, a few coins jump, one flare.
	confirm: () -> (),
	-- A cancel or failure: one calm wood knock.
	knock: () -> (),
	setReduced: (reduced: boolean, flash: boolean) -> (),
	destroy: () -> (),
}

-- Rigs: a group of anchored parts that moves by translation only ------------------------------------

type Rig = {
	parts: { BasePart },
	rest: { CFrame },
	alpha: { number }, -- each part's own transparency
}

local function inside(part: Instance, group: Instance?): boolean
	return group ~= nil and (part == group or part:IsDescendantOf(group))
end

-- The parts of `model` that are not in `except` (a sub-part such as the spill).
local function capture(model: Instance, except: Instance?): Rig
	local rig: Rig = { parts = {}, rest = {}, alpha = {} }
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not inside(d, except) then
			table.insert(rig.parts, d)
			table.insert(rig.rest, d.CFrame)
			table.insert(rig.alpha, d.Transparency)
		end
	end
	return rig
end

-- Whether a part is a candle flame (the authored kit's `*_Flames`, the greybox's `*Flame`).
local function isFlame(part: BasePart): boolean
	return string.find(part.Name, "Flame", 1, true) ~= nil
end

-- The authored kit's plain parts carry no material (assets/shop/shop_kit.json "material"): the
-- flames and the moon glow, the moon glass is a pale pane.
local function tintPlain(part: MeshPart)
	if part:FindFirstChildOfClass("SurfaceAppearance") then
		return
	end
	if isFlame(part) then
		part.Material = Enum.Material.Neon
		part.Color = C.candle
	elseif string.sub(part.Name, -9) == "MoonGlass" then
		part.Material = Enum.Material.Glass
		part.Color = C.moonGlow
		part.Transparency = 0.55
	elseif string.sub(part.Name, -5) == "_Moon" then
		part.Material = Enum.Material.Neon
		part.Color = C.moonGlow
	end
end

local function dress(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d:IsA("MeshPart") then
				tintPlain(d)
			end
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
end

local function quad(
	seconds: number,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): TweenInfo
	return TweenInfo.new(
		seconds,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out
	)
end

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

-- The scene -----------------------------------------------------------------------------------------------

local function build(o: Options, made: { viewport: ViewportFrame? }): Scene
	local alive = true
	local reduced, flash = o.reduced, o.flash
	local phone = o.phone
	local generation = 0
	local kit = ShopTempKit.load()

	local cfTweens: { [Instance]: Tween } = {}
	local fadeTweens: { [Instance]: Tween } = {}
	local loops: { [Instance]: Tween } = {}
	local oneShots: { Tween } = {}
	local connections: { RBXScriptConnection } = {}

	local function later(seconds: number, fn: () -> ())
		local ticket = generation
		task.delay(seconds, function()
			if alive and ticket == generation then
				fn()
			end
		end)
	end

	local function play(instance: Instance, ti: TweenInfo, goal: { [string]: any }): Tween?
		if not alive then
			return nil
		end
		local tween = TweenService:Create(instance, ti, goal)
		table.insert(oneShots, tween)
		tween.Completed:Once(function()
			local at = table.find(oneShots, tween)
			if at then
				table.remove(oneShots, at)
			end
		end)
		tween:Play()
		return tween
	end

	-- Viewport, world, camera and light -----------------------------------------------------------
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "ShopScene"
	viewport.BackgroundColor3 = C.moon
	viewport.BackgroundTransparency = 0
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = o.zIndex or 1
	viewport.Ambient = Color3.fromRGB(96, 98, 140)
	viewport.LightColor = Color3.fromRGB(255, 205, 140)
	viewport.LightDirection = Vector3.new(-0.45, -0.8, -0.55)
	made.viewport = viewport
	viewport.Parent = o.parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local warm = viewport.LightColor
	local hot = mix(warm, C.candleBright, 0.55)

	-- The set: room, counter, tray and its five minis, the stage (all clones; the kit's templates
	-- stay detached and are destroyed with the scene).
	local room = kit.room:Clone()
	room.Parent = world
	local counter = kit.counter:Clone()
	counter.Parent = world
	local trayModel = kit.tray:Clone()
	dress(room)
	dress(counter)
	dress(trayModel)
	-- The room's modular scenery (data: UX/ShopMerchView.SCENERY), static; it goes with the viewport.
	local sceneryOk, sceneryError = pcall(ShopSceneryPresenter.build, world, kit.temp)
	if not sceneryOk then
		warnOnce("scenery", "the room scenery failed to build (" .. tostring(sceneryError) .. ")")
	end
	local heroAt = kit.anchors.HeroAnchor
	local stageModel = kit.stage:Clone()
	dress(stageModel)
	-- The greybox stage is put on the HeroAnchor; the authored one stays on its own dais.
	local standAt: Vector3
	if kit.stageStand then
		standAt = kit.stageStand
	else
		stageModel:PivotTo(CFrame.new(heroAt))
		local _, stageSize = stageModel:GetBoundingBox()
		standAt = Vector3.new(heroAt.X, heroAt.Y + stageSize.Y, heroAt.Z)
	end

	-- A pack's hero scale (so its height is the contract's), measured once per pack.
	local heroScale: { [string]: number } = {}
	for id, template in kit.packs do
		local _, size = template:GetBoundingBox()
		local height = ShopKitContract.TEMP_LAYOUT.heroHeight[id] or 2
		heroScale[id] = if size.Y > 0 then height / size.Y else 1
	end

	local function packAt(id: string, at: Vector3, scale: number): Model
		local model = kit.packs[id]:Clone()
		dress(model)
		model:ScaleTo(model:GetScale() * scale)
		model:PivotTo(CFrame.new(at))
		return model
	end

	local minis: { [string]: Model } = {}
	local slotAt: { [string]: Vector3 } = {}
	for index, id in ShopKitContract.PACK_ORDER do
		local at = kit.anchors[ShopKitContract.slotName(index)]
		slotAt[id] = at
		minis[id] = packAt(id, at, heroScale[id] * ShopKitContract.TRAY_SCALE)
	end

	-- The candle ring that marks the chosen slot.
	local ring = ShopTempKit.ring()
	local RING_TURN = CFrame.Angles(0, 0, math.rad(90))

	-- Candle flames flicker slowly and flare once on a swap.
	local flames: { BasePart } = {}
	local flameSize: { [BasePart]: Vector3 } = {}
	for _, d in room:GetDescendants() do
		if d:IsA("BasePart") and isFlame(d) then
			table.insert(flames, d)
		end
	end
	for _, d in counter:GetDescendants() do
		if d:IsA("BasePart") and isFlame(d) then
			table.insert(flames, d)
		end
	end
	for _, f in flames do
		flameSize[f] = f.Size
	end
	-- The authored kit merges a row of flames into one mesh: scaling it would slide the outer
	-- flames, so a strip breathes in colour instead of size.
	local function isStrip(f: BasePart): boolean
		local size = flameSize[f]
		return math.max(size.X, size.Y, size.Z) > 1
	end

	local function stopFlicker()
		for instance, tween in loops do
			tween:Cancel()
			loops[instance] = nil
		end
	end

	local function startFlicker()
		stopFlicker()
		if not alive or reduced or not flash then
			return
		end
		for index, f in flames do
			local base = flameSize[f]
			local tween = TweenService:Create(
				f,
				TweenInfo.new(
					0.55 + 0.17 * (index % 4),
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				if isStrip(f) then { Color = C.candleBright } else { Size = base * 1.1 }
			)
			loops[f] = tween
			tween:Play()
		end
	end

	-- CANDLE_FLARE: grows bright for a moment and breathes back (never a flash, never a loop).
	local function flare()
		if reduced or not flash or not alive then
			return
		end
		stopFlicker()
		for _, f in flames do
			local base = flameSize[f]
			if isStrip(f) then
				f.Color = C.candle
				play(f, quad(0.16), { Color = C.candleBright })
			else
				f.Size = base * 0.4
				play(f, quad(0.16), { Size = base * 1.5 })
			end
		end
		play(viewport, quad(0.16), { LightColor = hot })
		later(0.16, function()
			for _, f in flames do
				play(
					f,
					quad(0.42, Enum.EasingStyle.Sine),
					if isStrip(f) then { Color = C.candle } else { Size = flameSize[f] }
				)
			end
			play(viewport, quad(0.42, Enum.EasingStyle.Sine), { LightColor = warm })
		end)
		later(0.7, startFlicker)
	end

	-- Moving rigs (translation only) --------------------------------------------------------------
	local function stop(instance: Instance, set: { [Instance]: Tween })
		local old = set[instance]
		if old then
			old:Cancel()
			set[instance] = nil
		end
	end

	local function placeRig(rig: Rig, offset: Vector3)
		for i, part in rig.parts do
			stop(part, cfTweens)
			part.CFrame = rig.rest[i] + offset
		end
	end

	local function moveRig(rig: Rig, offset: Vector3, ti: TweenInfo)
		if not alive then
			return
		end
		for i, part in rig.parts do
			stop(part, cfTweens)
			local tween = TweenService:Create(part, ti, { CFrame = rig.rest[i] + offset })
			cfTweens[part] = tween
			tween:Play()
		end
	end

	local function fadeRig(rig: Rig, from: number, ti: TweenInfo?)
		for i, part in rig.parts do
			stop(part, fadeTweens)
			local own = rig.alpha[i]
			part.Transparency = own + (1 - own) * from
			if ti then
				local tween = TweenService:Create(part, ti, { Transparency = own })
				fadeTweens[part] = tween
				tween:Play()
			else
				part.Transparency = own
			end
		end
	end

	local function fadeOut(rig: Rig, ti: TweenInfo)
		for _, part in rig.parts do
			stop(part, fadeTweens)
			local tween = TweenService:Create(part, ti, { Transparency = 1 })
			fadeTweens[part] = tween
			tween:Play()
		end
	end

	-- Camera --------------------------------------------------------------------------------------
	local currentHero: ShopSceneView.Hero = o.hero
	local cameraTween: Tween? = nil

	local function cameraGoal(hero: ShopSceneView.Hero): CFrame
		local spec = ShopSceneView.cameraForComposition(phone, hero, kit.frame.cameras)
		local pos = Vector3.new(spec.pos[1], spec.pos[2], spec.pos[3])
		local forward = Vector3.new(spec.forward[1], spec.forward[2], spec.forward[3])
		camera.FieldOfView = spec.fov
		return CFrame.lookAt(pos, pos + forward)
	end

	local function frameCamera(hero: ShopSceneView.Hero, seconds: number?)
		local goal = cameraGoal(hero)
		if cameraTween then
			cameraTween:Cancel()
			cameraTween = nil
		end
		-- Reduced Motion: the camera does not move, it is simply there.
		if reduced or not seconds or seconds <= 0 then
			camera.CFrame = goal
			return
		end
		local tween =
			TweenService:Create(camera, quad(seconds, Enum.EasingStyle.Sine), { CFrame = goal })
		cameraTween = tween
		tween:Play()
	end

	-- Hero -----------------------------------------------------------------------------------------
	type Stand = { model: Model, body: Rig, spill: Rig?, id: string? }
	local hero: Stand? = nil
	local figure: Model? = nil
	local figureKey: string? = nil
	local track: AnimationTrack? = nil
	local emoteTrack: AnimationTrack? = nil
	local emoteTicket = 0
	local emoteConnections: { RBXScriptConnection } = {}
	local retiring: { Model } = {}
	local drops: { Model } = {} -- confirmation coins in the air

	local function dropRetiring()
		for _, model in retiring do
			model:Destroy()
		end
		table.clear(retiring)
	end

	local function removeFigure()
		emoteTicket += 1 -- a pending replay of the old emote does nothing
		for _, connection in emoteConnections do
			connection:Disconnect()
		end
		table.clear(emoteConnections)
		if emoteTrack then
			emoteTrack:Stop(0)
			emoteTrack:Destroy()
			emoteTrack = nil
		end
		figureKey = nil
		if track then
			track:Stop(0)
			track:Destroy()
			track = nil
		end
		if figure then
			figure:Destroy()
			figure = nil
		end
		stageModel.Parent = nil
	end

	local function setRing(id: string?, animate: boolean)
		if not id or not slotAt[id] then
			ring.Parent = nil
			return
		end
		local at = slotAt[id] + Vector3.new(0, 0.07, 0)
		ring.Parent = world
		local goal = CFrame.new(at) * RING_TURN
		stop(ring, cfTweens)
		if animate and not reduced then
			-- WOOD_HEAVY at small scale: the step knocks under the new pack.
			ring.CFrame = goal + Vector3.new(0, 0.12, 0)
			local tween =
				TweenService:Create(ring, quad(0.2, Enum.EasingStyle.Quart), { CFrame = goal })
			cfTweens[ring] = tween
			tween:Play()
		else
			ring.CFrame = goal
		end
	end

	local function setTray(on: boolean, heroId: string?, hidden: { [string]: boolean }?)
		trayModel.Parent = if on then world else nil
		for id, mini in minis do
			-- The hero pack stands on the pad; its mini returns to the tray when it leaves. A pack not
			-- for sale in this universe (ShopSceneView.hiddenPacks) is not on the tray at all.
			local forSale = not (hidden and hidden[id] == true)
			mini.Parent = if on and forSale and id ~= heroId then world else nil
		end
		if not on then
			ring.Parent = nil
		end
	end

	local function retire(old: Stand, toId: string?, animate: boolean)
		if animate and not reduced and old.id and slotAt[old.id] and toId ~= nil then
			-- The old pack slides back to its tray slot.
			local away = (slotAt[old.id] - heroAt) * 0.5 + Vector3.new(0, 0.3, 0)
			moveRig(old.body, away, quad(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
			if old.spill then
				moveRig(old.spill, away, quad(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
			end
			fadeOut(old.body, quad(0.2))
			table.insert(retiring, old.model)
			task.delay(0.25, function()
				local at = table.find(retiring, old.model)
				if at then
					table.remove(retiring, at)
					old.model:Destroy()
				end
			end)
		else
			old.model:Destroy()
		end
	end

	local function land(id: string, animate: boolean)
		local model = packAt(id, heroAt, heroScale[id])
		local spillPart =
			model:FindFirstChild(ShopKitContract.subPartName(model.Name, "Spill"), true)
		local rig = capture(model, spillPart)
		local spill = if spillPart then capture(spillPart, nil) else nil
		model.Parent = world
		hero = { model = model, body = rig, spill = spill, id = id }
		if animate and not reduced then
			-- WOOD_HEAVY: it comes down onto the pad, knocks once and is still.
			local start = Vector3.new(0, 0.9, 0)
			placeRig(rig, start)
			fadeRig(rig, 1, quad(0.12))
			if spill then
				placeRig(spill, start)
				fadeRig(spill, 1, quad(0.12))
			end
			local knock = Vector3.new(0, -0.05, 0)
			moveRig(rig, knock, quad(0.2, Enum.EasingStyle.Quart))
			if spill then
				moveRig(spill, knock, quad(0.2, Enum.EasingStyle.Quart))
			end
			later(0.2, function()
				moveRig(
					rig,
					Vector3.zero,
					quad(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				)
				if spill then
					moveRig(
						spill,
						Vector3.zero,
						quad(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					)
				end
			end)
			-- The coins on the pad take secondary motion: a short settle, once.
			later(0.3, function()
				if spill then
					moveRig(spill, Vector3.new(0, 0.12, 0), quad(0.08))
					later(0.08, function()
						moveRig(spill, Vector3.zero, quad(0.18, Enum.EasingStyle.Bounce))
					end)
				end
			end)
			later(0.12, flare)
		else
			placeRig(rig, Vector3.zero)
			fadeRig(rig, 0)
			if spill then
				placeRig(spill, Vector3.zero)
				fadeRig(spill, 0)
			end
		end
	end

	-- A monster on the stage with its idle clip: today's featured monster, or the monster of a skin
	-- / emote on the FEATURED, SKINS and EMOTES shelves.
	local function keyOf(h: ShopSceneView.Hero): string
		return (h.monsterId or "vampire")
			.. "|"
			.. (h.skinItem or "")
			.. "|"
			.. (h.emoteItem or "")
			.. "|"
			.. (h.clipItem or "")
			.. "|"
			.. (h.crateType or "")
	end

	local function isFigure(h: ShopSceneView.Hero): boolean
		return h.kind == "figure" or h.kind == "crate"
	end

	-- The emote loops: one play, a pause, again. Reduced Motion plays it once. Everything is a
	-- one-shot tween-style event or a delayed call; nothing runs per frame.
	local function startEmote(animator: Animator, clip: EmoteClips.Clip)
		local animation = Instance.new("Animation")
		animation.AnimationId = clip.id
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not (ok and loaded) then
			return
		end
		loaded.Priority = Enum.AnimationPriority.Action
		loaded.Looped = false
		emoteTrack = loaded
		local ticket = emoteTicket
		local function again(seconds: number)
			task.delay(seconds, function()
				if alive and ticket == emoteTicket and emoteTrack == loaded then
					loaded:Play(0.15)
				end
			end)
		end
		if not reduced then
			table.insert(
				emoteConnections,
				loaded.Ended:Connect(function()
					if alive and ticket == emoteTicket then
						again(EMOTE_PAUSE)
					end
				end)
			)
		end
		again(EMOTE_LEAD)
	end

	-- A crate of the lineup on the stage (the CRATES counter): its imported Model from CrateKit (else
	-- the wardrobe trunk, else the TEMP greybox: CrateTempKit.load), closed and still, turned toward
	-- the camera and scaled to the stage's picture. The glow pieces stay hidden (a closed crate).
	-- No per-frame work and no tween: the room's candle flicker is the only motion.
	local function showCrate(target: ShopSceneView.Hero)
		removeFigure()
		stageModel.Parent = world
		local loaded = CrateTempKit.load(target.crateType)
		local copy = loaded.trunk
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
			elseif d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		for _, role in { "glow", "seamGlow" } do
			local name = loaded.crate.parts[role]
			local found = if name then copy:FindFirstChild(name) else nil
			if found then
				for _, d in found:GetDescendants() do
					if d:IsA("BasePart") then
						d.Transparency = 1
					end
				end
				if found:IsA("BasePart") then
					found.Transparency = 1
				end
			end
		end
		copy.Parent = world
		-- Fit the stage's picture: no taller than a figure, no wider than the dais.
		local _, size = copy:GetBoundingBox()
		local fit = math.min(
			1,
			CRATE_FIT_HEIGHT / math.max(size.Y, 0.01),
			CRATE_FIT_WIDTH / math.max(size.X, size.Z, 0.01)
		)
		if fit < 1 then
			copy:ScaleTo(copy:GetScale() * fit)
		end
		local stand = standAt
		local box = copy:GetBoundingBox()
		copy:PivotTo(
			CFrame.new(Vector3.new(stand.X - box.Position.X, 0, stand.Z - box.Position.Z))
				* copy:GetPivot()
		)
		-- Its front (the pivot's LookVector) toward this hero's camera, a little turned.
		local eye = cameraGoal(target).Position
		local toEye = Vector3.new(eye.X - stand.X, 0, eye.Z - stand.Z)
		if toEye.Magnitude > 1e-3 then
			local look = copy:GetPivot().LookVector
			local current = math.atan2(-look.X, -look.Z)
			local wanted = math.atan2(-toEye.X, -toEye.Z) - FIGURE_TURN
			local turn = CFrame.new(stand)
				* CFrame.Angles(0, wanted - current, 0)
				* CFrame.new(-stand)
			copy:PivotTo(turn * copy:GetPivot())
		end
		-- Base on the stand: the lowest part sits on it.
		local lowest = math.huge
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				lowest = math.min(lowest, d.Position.Y - d.Size.Y / 2)
			end
		end
		if lowest < math.huge then
			copy:PivotTo(CFrame.new(0, stand.Y - lowest, 0) * copy:GetPivot())
		end
		figure = copy
		figureKey = keyOf(target)
	end

	local function showFigure(target: ShopSceneView.Hero)
		if target.kind == "crate" then
			showCrate(target)
			return
		end
		removeFigure()
		local monsterId = target.monsterId or "vampire"
		stageModel.Parent = world
		local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
		local name = PresentationRegistry.templateFor(monsterId, target.skinItem, templates)
		local template = name and templates and templates:FindFirstChild(name)
		if not (template and template:IsA("Model")) then
			warnOnce(
				"skin:" .. monsterId,
				"no " .. monsterId .. " skin template in this place: the stage stays empty"
			)
			return
		end
		local copy = template:Clone()
		local root = copy:FindFirstChild("RootPart")
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.Massless = true
				d.CastShadow = false
				-- Only the root is anchored, so moving it carries the welded skin with it.
				d.Anchored = root == nil or d == root
			elseif d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		copy.Parent = world
		local stand = standAt
		-- Over the stand point first (the box centre), then faces this hero's camera, a little
		-- turned: the skin's front is its pivot's LookVector.
		local box = copy:GetBoundingBox()
		copy:PivotTo(
			CFrame.new(Vector3.new(stand.X - box.Position.X, 0, stand.Z - box.Position.Z))
				* copy:GetPivot()
		)
		local eye = cameraGoal(target).Position
		local toEye = Vector3.new(eye.X - stand.X, 0, eye.Z - stand.Z)
		if toEye.Magnitude > 1e-3 then
			local look = copy:GetPivot().LookVector
			local current = math.atan2(-look.X, -look.Z)
			local wanted = math.atan2(-toEye.X, -toEye.Z) - FIGURE_TURN
			local turn = CFrame.new(stand)
				* CFrame.Angles(0, wanted - current, 0)
				* CFrame.new(-stand)
			copy:PivotTo(turn * copy:GetPivot())
		end
		-- Feet on the stand: the lowest visible part (the hidden RootPart hangs below the feet).
		local lowest = math.huge
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") and d ~= root then
				lowest = math.min(lowest, d.Position.Y - d.Size.Y / 2)
			end
		end
		if lowest < math.huge then
			copy:PivotTo(CFrame.new(0, stand.Y - lowest, 0) * copy:GetPivot())
		end
		if root and root:IsA("BasePart") then
			root.Transparency = 1
		end
		figure = copy
		figureKey = keyOf(target)
		MonsterPresentation.registerAll()
		local key = PresentationRegistry.keyFor(monsterId)
		local controller = key and MonsterPresentation.controller(key)
		local clips = controller and controller.profile.clips
		local id = clips and clips.idle
		-- A READY animation, result pose or social idle under preview loops in place of the idle.
		local role = target.clipRole
		local previewed = if target.clipItem and role
			then EmoteClips.roleClip(target.clipItem, monsterId, role :: any)
			else nil
		if previewed then
			id = previewed.id
		end
		local animationController = copy:FindFirstChildOfClass("AnimationController")
		local animator: Animator? = nil
		if animationController then
			local found = animationController:FindFirstChildOfClass("Animator")
			local ready = found or Instance.new("Animator")
			ready.Parent = animationController
			animator = ready
		end
		if id and animator then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local playOn = animator
			local ok, loaded = pcall(function()
				return playOn:LoadAnimation(animation)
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
		local clip = if target.emoteItem then EmoteClips.get(target.emoteItem, monsterId) else nil
		if clip and animator then
			startEmote(animator, clip)
		end
	end

	local function show(next: ShopSceneView.Hero, animate: boolean)
		if not alive then
			return
		end
		generation += 1
		dropRetiring()
		currentHero = next
		local moving = animate and not reduced
		frameCamera(next, if moving then 0.45 else nil)
		local sameFigure = isFigure(next) and figure ~= nil and figureKey == keyOf(next)
		if not isFigure(next) then
			removeFigure()
		end
		setTray(next.tray, if next.kind == "pack" then next.packId else nil, next.hidden)
		local old = hero
		if next.kind == "pack" and next.packId then
			if old and old.id == next.packId then
				setRing(if next.tray then next.packId else nil, false)
				return
			end
			hero = nil
			if old then
				retire(old, next.packId, animate)
			end
			setRing(if next.tray then next.packId else nil, animate)
			land(next.packId, animate)
		else
			hero = nil
			if old then
				retire(old, nil, false)
			end
			if isFigure(next) and not sameFigure then
				showFigure(next)
			end
		end
	end

	-- Confirmation and knock -----------------------------------------------------------------------
	local function confirm()
		if not alive then
			return
		end
		local current = hero
		if current and not reduced then
			generation += 1
			-- LIGHT_BOUNCE: the pack hops twice, small, and settles.
			local up = Vector3.new(0, 0.14, 0)
			moveRig(current.body, up, quad(0.09))
			later(0.09, function()
				moveRig(
					current.body,
					Vector3.zero,
					quad(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				)
			end)
			later(0.2, function()
				moveRig(current.body, up * 0.6, quad(0.07))
			end)
			later(0.27, function()
				moveRig(
					current.body,
					Vector3.zero,
					quad(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				)
			end)
			-- A few coins jump a hand's width and land (grouped, never a payout roll).
			for i = 1, 4 do
				local coin = kit.single:Clone()
				dress(coin)
				local a = (i / 4) * math.pi * 2 + 0.5
				coin:PivotTo(
					CFrame.new(heroAt + Vector3.new(math.cos(a) * 1.0, 0.04, math.sin(a) * 0.55))
				)
				coin.Parent = world
				table.insert(drops, coin)
				local rig = capture(coin, nil)
				later(0.06 * i, function()
					moveRig(rig, Vector3.new(0, 0.32, 0), quad(0.16))
					later(0.16, function()
						moveRig(
							rig,
							Vector3.zero,
							quad(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
						)
					end)
				end)
			end
			task.delay(0.95, function()
				-- Leave the air whatever the player did meanwhile.
				if not alive then
					return
				end
				for _, coin in drops do
					coin:Destroy()
				end
				table.clear(drops)
			end)
		end
		flare()
	end

	local function knockOnce()
		local current = hero
		if not current or reduced or not alive then
			return
		end
		generation += 1
		moveRig(
			current.body,
			Vector3.new(0, -0.05, 0),
			quad(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		)
		later(0.07, function()
			moveRig(current.body, Vector3.zero, quad(0.1))
		end)
	end

	-- Teardown ---------------------------------------------------------------------------------------
	local function destroy()
		if not alive then
			return
		end
		alive = false
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if cameraTween then
			cameraTween:Cancel()
		end
		for _, set in { cfTweens, fadeTweens, loops } do
			for _, tween in set do
				tween:Cancel()
			end
			table.clear(set)
		end
		for _, tween in oneShots do
			tween:Cancel()
		end
		table.clear(oneShots)
		emoteTicket += 1
		for _, connection in emoteConnections do
			connection:Disconnect()
		end
		table.clear(emoteConnections)
		if emoteTrack then
			emoteTrack:Stop(0)
			emoteTrack:Destroy()
			emoteTrack = nil
		end
		if track then
			track:Stop(0)
			track:Destroy()
			track = nil
		end
		-- Models first (detached from the world), then the viewport takes the rest with it.
		dropRetiring()
		for _, coin in drops do
			coin:Destroy()
		end
		table.clear(drops)
		for _, mini in minis do
			mini:Destroy()
		end
		table.clear(minis)
		if hero then
			hero.model:Destroy()
			hero = nil
		end
		if figure then
			figure:Destroy()
			figure = nil
		end
		stageModel:Destroy()
		trayModel:Destroy()
		ring:Destroy()
		ShopTempKit.destroy(kit)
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

	-- First draw: the final state, no motion.
	frameCamera(o.hero, nil)
	show(o.hero, false)
	startFlicker()

	return {
		viewport = viewport,
		temp = kit.temp,
		previewReady = function(itemId: string, monsterId: string?): boolean
			local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
			if EmoteClips.CLIPS[itemId] ~= nil then
				return monsterId ~= nil and EmoteClips.get(itemId, monsterId) ~= nil
			end
			if monsterId ~= nil then
				for _, role in { "ready", "result", "idle" } do
					if EmoteClips.roleClip(itemId, monsterId, role :: any) ~= nil then
						return true -- a registered READY / result pose / social idle clip
					end
				end
			end
			return templates ~= nil
				and templates:FindFirstChild(SkinTemplates.templateName(itemId)) ~= nil
		end,
		frame = function(): ShopSceneView.KitFrame
			return kit.frame
		end,
		show = show,
		setPhone = function(nowPhone: boolean)
			if nowPhone == phone or not alive then
				return
			end
			phone = nowPhone
			frameCamera(currentHero, nil)
		end,
		confirm = confirm,
		knock = knockOnce,
		setReduced = function(nowReduced: boolean, nowFlash: boolean)
			if not alive or (nowReduced == reduced and nowFlash == flash) then
				return
			end
			reduced, flash = nowReduced, nowFlash
			if track then
				track:AdjustSpeed(if reduced then 0 else 1)
			end
			startFlicker()
			if reduced then
				frameCamera(currentHero, nil)
			end
		end,
		destroy = destroy,
	}
end

-- Builds the scene, or returns nil (the UI keeps a plain night backdrop): the build failed part way
-- (a partial scene is removed, one warning). Never throws.
function ShopScenePresenter.new(o: Options): Scene?
	local made: { viewport: ViewportFrame? } = { viewport = nil }
	local ok, result = pcall(build, o, made)
	if ok then
		return result
	end
	if made.viewport then
		made.viewport:Destroy()
	end
	warnOnce(
		"build",
		"the shop scene failed to build (" .. tostring(result) .. "): the plain backdrop stays"
	)
	return nil
end

return table.freeze(ShopScenePresenter)
