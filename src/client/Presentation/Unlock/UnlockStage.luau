--!strict
-- The 3D room of a monster unlock reveal, in a ViewportFrame (Presentation/Unlock/
-- MonsterUnlockReveal runs it from UX/MonsterUnlockView's profile and owns every word and button).
--
--   Layers     BACKGROUND: the night sky, the moon, the dark wall the door is set in and the bats
--              hanging over the lintel. MIDGROUND: the door (the Blender YardKit door when
--              ReplicatedStorage.UnlockKit has it), its lock bar and bolts, the candles on the
--              step, the light that leaks out. FOREGROUND: dark posts near the lens that slide
--              across the frame as the camera pushes in (real parallax, not a flat card).
--   Movers     independent physical pieces, each on its own tween: the lock bar, the bolts, the
--              five candle flames, the door leaf (hinge swing), the light spill and haze, the
--              bats, the dust in the beam, the camera, and the monster's figure.
--   Light      a ViewportFrame renders one directional light and an ambient colour and no Light
--              instances, so the lighting buildup is those two values: dark ambient plus the Neon
--              glow behind the door makes the figure a backlit silhouette; ramping the ambient
--              and light colour up lights it (and the door and the room) properly.
--   Art        the door, candles, lock bar and interior come from the Blender YardKit (the server
--              publishes them into ReplicatedStorage.UnlockKit, Systems/UnlockKitSystem). Anything
--              the kit lacks, and the wall, posts, sky and bats, are TEMP greybox pieces marked
--              with a TempArt attribute (docs/art/vampire/vampire-production.md: the reveal's art
--              gaps). A Vampire-specific door is one of them.
--   Motion     tween-driven only (NumberValue + Changed for the swings), never a per-frame
--              callback. Reduced Motion: `final()` puts everything in its end state at once, the
--              clip is held still, nothing drifts. Reduced Flash: no flame flicker. Everything
--              stops and is destroyed with `destroy`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local MonsterUnlockView = require(Shared:WaitForChild("UX"):WaitForChild("MonsterUnlockView"))
local Presentation = script.Parent.Parent
local MonsterPresentation = require(Presentation:WaitForChild("MonsterPresentation"))
local PresentationRegistry = require(Presentation:WaitForChild("PresentationRegistry"))

local UnlockStage = {}

UnlockStage.KIT = "UnlockKit" -- ReplicatedStorage folder the server fills from the YardKit

local OPENING_W, OPENING_H = 4.6, 7.0 -- assets/yard/doors.json
local WALL_Z = 0.25
local FIGURE_Z = 1.3

export type Options = {
	parent: GuiObject,
	profile: MonsterUnlockView.Profile,
	reduced: boolean, -- Reduced Motion: no travel
	flash: boolean, -- flashes allowed (not Reduced Flash)
	cameraMotion: boolean, -- the camera may travel (not Reduced Motion / reduced camera motion)
	zIndex: number?,
}

export type Stage = {
	viewport: ViewportFrame,
	releaseLock: (seconds: number) -> (),
	wakeCandle: (index: number, seconds: number) -> (),
	openDoor: (seconds: number) -> (),
	leak: (seconds: number) -> (),
	enterFigure: (seconds: number) -> (),
	lightUp: (seconds: number) -> (),
	pushCamera: (seconds: number) -> (),
	flourish: () -> (),
	batsStir: (seconds: number) -> (),
	candlesLean: (seconds: number) -> (),
	final: () -> (),
	hasFigure: () -> boolean,
	destroy: () -> (),
}

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[UnlockStage] " .. message)
	end
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
end

local function temp(instance: Instance, replacement: string)
	instance:SetAttribute("TempArt", "unlock stage: " .. replacement)
end

local function block(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	replacement: string?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	quiet(part)
	if replacement then
		temp(part, replacement)
	end
	part.Parent = parent
	return part
end

local function ball(name: string, size: number, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(size, size, size)
	part.Material = Enum.Material.Neon
	part.Color = color
	quiet(part)
	part.Parent = parent
	return part
end

local function lerpVec(a: Vector3, b: Vector3, t: number): Vector3
	return a:Lerp(b, t)
end

-- The kit ---------------------------------------------------------------------------------------

local function kitModel(name: string): Model?
	local kit = ReplicatedStorage:FindFirstChild(UnlockStage.KIT)
	local found = kit and kit:FindFirstChild(name)
	if found and found:IsA("Model") then
		return found:Clone()
	end
	return nil
end

-- The scene -------------------------------------------------------------------------------------

type Swing = {
	hinge: CFrame,
	sign: number,
	parts: { { part: BasePart, offset: CFrame } },
}

-- A leaf (a part and everything under it) turning about the model's `Hinge` attachment, as the
-- Yard does it (Cinematic/YardPresentation): +angle swings it toward +Z, into the room.
local function swingOf(model: Model): Swing?
	local leaf = model:FindFirstChild("Leaf")
	local hinge = model:FindFirstChild("Hinge", true)
	if not (leaf and leaf:IsA("BasePart") and hinge and hinge:IsA("Attachment")) then
		return nil
	end
	local hingeCF = CFrame.new(hinge.WorldPosition) * model:GetPivot().Rotation
	local parts = {}
	local sum, count = Vector3.zero, 0
	local function add(instance: Instance)
		if instance:IsA("BasePart") then
			table.insert(
				parts,
				{ part = instance, offset = hingeCF:ToObjectSpace(instance.CFrame) }
			)
			sum += instance.Position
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
	return { hinge = hingeCF, sign = -extends, parts = parts }
end

local function setSwing(swing: Swing, degrees: number)
	local turn = swing.hinge * CFrame.Angles(0, math.rad(degrees * swing.sign), 0)
	for _, entry in swing.parts do
		entry.part.CFrame = turn * entry.offset
	end
end

-- A TEMP door (frame, leaf with its hinge, bands) for a kit without one.
local function tempDoor(profile: MonsterUnlockView.Profile, parent: Instance): Model
	local replacement = "monster door: YardKit." .. profile.door.asset .. " (Blender)"
	local model = Instance.new("Model")
	model.Name = "Door"
	local wood = Color3.fromRGB(70, 52, 44)
	local tint = profile.door.leafTint
	local leafColor = if tint then rgb(tint) else wood
	block(
		"Frame",
		Vector3.new(OPENING_W + 2.2, 1.2, 1.4),
		CFrame.new(0, OPENING_H + 0.6, 0),
		wood,
		Enum.Material.Wood,
		model,
		replacement
	)
	for _, side in { -1, 1 } do
		block(
			"Post",
			Vector3.new(1.1, OPENING_H + 1.2, 1.3),
			CFrame.new(side * (OPENING_W / 2 + 0.55), (OPENING_H + 1.2) / 2, 0),
			wood,
			Enum.Material.Wood,
			model,
			replacement
		)
	end
	local hingeCF = CFrame.new(OPENING_W / 2, 0, -0.15)
	local leaf = block(
		"Leaf",
		Vector3.new(OPENING_W, OPENING_H, 0.45),
		hingeCF * CFrame.new(-OPENING_W / 2, OPENING_H / 2, 0),
		leafColor,
		Enum.Material.Wood,
		model,
		replacement
	)
	for b = 1, 2 do
		block(
			"Band",
			Vector3.new(OPENING_W - 0.3, 0.3, 0.55),
			hingeCF * CFrame.new(-OPENING_W / 2, OPENING_H * (b / 3), 0),
			Color3.fromRGB(46, 44, 52),
			Enum.Material.Metal,
			leaf,
			replacement
		)
	end
	local hinge = Instance.new("Attachment")
	hinge.Name = "Hinge"
	hinge.Parent = leaf
	hinge.WorldCFrame = hingeCF
	model.WorldPivot = CFrame.new()
	model.Parent = parent
	return model
end

local function build(o: Options, made: { viewport: ViewportFrame? }): Stage
	local profile = o.profile
	local alive = true
	local reduced = o.reduced
	local tweens: { Tween } = {}
	local loops: { Tween } = {}
	local values: { NumberValue } = {}
	local tracks: { AnimationTrack } = {}

	local function drive(
		seconds: number,
		style: Enum.EasingStyle?,
		direction: Enum.EasingDirection?,
		step: (alpha: number) -> (),
		done: (() -> ())?
	)
		if not alive then
			return
		end
		if reduced or seconds <= 0 then
			step(1)
			if done then
				done()
			end
			return
		end
		local value = Instance.new("NumberValue")
		table.insert(values, value)
		value.Changed:Connect(function(alpha: number)
			if alive then
				step(alpha)
			end
		end)
		local tween = TweenService:Create(
			value,
			TweenInfo.new(
				seconds,
				style or Enum.EasingStyle.Quad,
				direction or Enum.EasingDirection.Out
			),
			{ Value = 1 }
		)
		table.insert(tweens, tween)
		tween.Completed:Once(function()
			local at = table.find(tweens, tween)
			if at then
				table.remove(tweens, at)
			end
			if alive then
				step(1)
				if done then
					done()
				end
			end
		end)
		tween:Play()
	end

	local function play(
		instance: Instance,
		seconds: number,
		goal: { [string]: any },
		style: Enum.EasingStyle?
	)
		if not alive then
			return
		end
		if reduced or seconds <= 0 then
			for key, value in goal do
				(instance :: any)[key] = value
			end
			return
		end
		local tween = TweenService:Create(
			instance,
			TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			goal
		)
		table.insert(tweens, tween)
		tween.Completed:Once(function()
			local at = table.find(tweens, tween)
			if at then
				table.remove(tweens, at)
			end
		end)
		tween:Play()
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "UnlockStage"
	viewport.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	viewport.BackgroundTransparency = 0
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = o.zIndex or 2
	viewport.Ambient = rgb(profile.light.ambientDark)
	viewport.LightColor = rgb(profile.light.silhouette)
	viewport.LightDirection = Vector3.new(0.35, -0.5, 0.85) -- from the camera's side, low
	made.viewport = viewport
	viewport.Parent = o.parent
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local root = Instance.new("Model")
	root.Name = "Room"
	root.Parent = world

	-- Camera: a wide pose and the push-in pose, blended by one number ----------------------------
	local wide, push = profile.camera.wide, profile.camera.push
	local function pose(alpha: number)
		local pos = lerpVec(vec(wide.pos), vec(push.pos), alpha)
		local look = lerpVec(vec(wide.look), vec(push.look), alpha)
		camera.CFrame = CFrame.lookAt(pos, look)
		camera.FieldOfView = wide.fov + (push.fov - wide.fov) * alpha
	end
	pose(0)

	-- BACKGROUND ---------------------------------------------------------------------------------
	local background = Instance.new("Folder")
	background.Name = "Background"
	background.Parent = root
	local night = Color3.fromRGB(20, 18, 34)
	local stone = Color3.fromRGB(34, 30, 40)
	block(
		"Sky",
		Vector3.new(120, 70, 1),
		CFrame.new(0, 24, 46),
		night,
		Enum.Material.SmoothPlastic,
		background,
		"night sky backdrop"
	)
	local moon = ball("Moon", 7, Color3.fromRGB(196, 202, 226), background)
	moon.Position = Vector3.new(-14, 17, 44)
	temp(moon, "moon")
	-- The wall the door is set in: left and right of the opening, and over it.
	local half = OPENING_W / 2 + 1.1
	for _, side in { -1, 1 } do
		block(
			"Wall",
			Vector3.new(30, 12, 1.2),
			CFrame.new(side * (half + 15), 6, WALL_Z),
			stone,
			Enum.Material.Slate,
			background,
			"stone wall (Blender house kit)"
		)
	end
	block(
		"WallTop",
		Vector3.new(half * 2, 12 - (OPENING_H + 1.2), 1.2),
		CFrame.new(0, OPENING_H + 1.2 + (12 - (OPENING_H + 1.2)) / 2, WALL_Z),
		stone,
		Enum.Material.Slate,
		background,
		"stone wall (Blender house kit)"
	)
	block(
		"Ground",
		Vector3.new(60, 0.4, 40),
		CFrame.new(0, -0.2, -14),
		Color3.fromRGB(24, 22, 30),
		Enum.Material.Slate,
		background,
		"ground"
	)

	-- MIDGROUND: the door ------------------------------------------------------------------------
	local midground = Instance.new("Folder")
	midground.Name = "Midground"
	midground.Parent = root
	local door = kitModel(profile.door.asset)
	local swing: Swing? = nil
	if door and door:FindFirstChild("Frame") and door:FindFirstChild("Leaf") then
		door.Name = "Door"
		door:PivotTo(CFrame.new())
		for _, d in door:GetDescendants() do
			if d:IsA("BasePart") then
				quiet(d)
			elseif d:IsA("LuaSourceContainer") or d:IsA("Light") then
				d:Destroy()
			end
		end
		door.Parent = midground
		swing = swingOf(door)
	else
		if door then
			door:Destroy()
		end
		warnOnce("door", "UnlockKit door missing: a TEMP door stands in")
		swing = swingOf(tempDoor(profile, midground))
	end
	local function setLeaf(degrees: number)
		local current = swing
		if current then
			setSwing(current, degrees)
		end
	end

	-- The glow behind the door (the Interior card), the vestibule if the kit has it. It sits deeper
	-- than the Yard's so the figure stands between it and the doorway.
	local interior: BasePart? = nil
	local kitInterior = kitModel("YARD_DoorInterior")
	if kitInterior then
		for _, d in kitInterior:GetDescendants() do
			if d:IsA("BasePart") then
				quiet(d)
			elseif d:IsA("LuaSourceContainer") or d:IsA("Light") then
				d:Destroy()
			end
		end
		kitInterior:PivotTo(CFrame.new(0, 0, 3.6))
		kitInterior.Parent = midground
		local found = kitInterior:FindFirstChild("Interior", true)
		if found and found:IsA("BasePart") then
			interior = found
		end
	end
	if not interior then
		interior = block(
			"Interior",
			Vector3.new(OPENING_W + 3, OPENING_H + 1, 0.2),
			CFrame.new(0, (OPENING_H + 1) / 2, 5.4),
			Color3.fromRGB(255, 168, 92),
			Enum.Material.Neon,
			midground,
			"door interior: YardKit.YARD_DoorInterior (Blender)"
		)
	end
	local glow = interior :: BasePart
	glow.Material = Enum.Material.Neon
	glow.Color = rgb(profile.door.spill)
	glow.Transparency = 1
	-- A darker room around the figure so the glow has something to be bright against.
	block(
		"RoomFloor",
		Vector3.new(OPENING_W + 5, 0.2, 7),
		CFrame.new(0, 0.05, 3),
		Color3.fromRGB(26, 22, 28),
		Enum.Material.Slate,
		midground,
		"room floor"
	)
	local haze = block(
		"Haze",
		Vector3.new(OPENING_W - 0.2, OPENING_H, 0.1),
		CFrame.new(0, OPENING_H / 2, 0.6),
		rgb(profile.door.spill),
		Enum.Material.Neon,
		midground,
		"door haze"
	)
	haze.Transparency = 1
	-- The light that leaks out across the ground toward the lens.
	local spill = block(
		"Spill",
		Vector3.new(OPENING_W + 1.5, 0.06, 15),
		CFrame.new(0, 0.1, -7.6),
		rgb(profile.door.spill),
		Enum.Material.Neon,
		midground,
		"light spill"
	)
	spill.Transparency = 1

	-- The lock: a bar across the door and two bolts. -------------------------------------------
	local barRest = CFrame.new(0, OPENING_H * 0.52, -0.75) * CFrame.Angles(0, 0, math.rad(-4))
	local bar: BasePart
	local kitBar = kitModel("YARD_LockBar")
	local kitBarPart = kitBar and kitBar:FindFirstChild("LockBar", true)
	if kitBar and kitBarPart and kitBarPart:IsA("BasePart") then
		bar = kitBarPart
		bar.Parent = midground
		kitBar:Destroy()
		quiet(bar)
		bar.CFrame = barRest
	else
		if kitBar then
			kitBar:Destroy()
		end
		bar = block(
			"LockBar",
			Vector3.new(OPENING_W + 1.8, 0.5, 0.5),
			barRest,
			Color3.fromRGB(46, 44, 52),
			Enum.Material.Metal,
			midground,
			"door lock bar: YardKit.YARD_LockBar (Blender)"
		)
	end
	bar.Transparency = 0
	local bolts: { { part: BasePart, rest: CFrame } } = {}
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * (OPENING_W / 2 + 0.2), OPENING_H * 0.52, -0.55)
		local bolt = block(
			"Bolt",
			Vector3.new(0.35, 0.35, 0.9),
			at,
			Color3.fromRGB(70, 66, 76),
			Enum.Material.Metal,
			midground,
			"lock bolts"
		)
		table.insert(bolts, { part = bolt, rest = at })
	end
	local function setLock(alpha: number)
		-- Bolts draw back first (first 35%), then the bar swings off its right end and falls.
		local boltAlpha = math.clamp(alpha / 0.35, 0, 1)
		for index, bolt in bolts do
			local dir = if index == 1 then -1 else 1
			bolt.part.CFrame = bolt.rest * CFrame.new(dir * 0.9 * boltAlpha, 0, 0.1 * boltAlpha)
		end
		local barAlpha = math.clamp((alpha - 0.3) / 0.7, 0, 1)
		local fall = barAlpha * barAlpha -- gravity: slow start, quick end
		local pivotAt = Vector3.new(OPENING_W / 2 + 0.9, OPENING_H * 0.52, -0.75)
		local swingCF = CFrame.new(pivotAt)
			* CFrame.Angles(0, 0, math.rad(-4 - 78 * fall))
			* CFrame.new(-pivotAt)
		local drop = CFrame.new(1.2 * fall, -(OPENING_H * 0.52 - 0.45) * fall, -0.6 * fall)
		bar.CFrame = drop * swingCF * barRest
	end
	setLock(0)

	-- Candles on the step, woken one by one ------------------------------------------------------
	type Candle = {
		flame: BasePart,
		halo: BasePart,
		base: Vector3,
		flameSize: Vector3,
		lit: boolean,
		lean: number,
	}
	local candles: { Candle } = {}
	local slots = {
		Vector3.new(-3.4, 0, -1.7),
		Vector3.new(3.4, 0, -1.7),
		Vector3.new(-5.0, 0, -2.6),
		Vector3.new(5.0, 0, -2.6),
		Vector3.new(0, OPENING_H + 1.35, -1.0),
	}
	local FLAME = Color3.fromRGB(255, 190, 90)
	for index = 1, profile.candles.count do
		local slot = slots[((index - 1) % #slots) + 1]
		local holder: Model? = kitModel("YARD_Candle")
		local top: Vector3
		if holder then
			for _, d in holder:GetDescendants() do
				if d:IsA("BasePart") then
					quiet(d)
					if d.Name == "Flame" then
						d.Transparency = 1 -- the stage draws its own flame
					end
				elseif d:IsA("LuaSourceContainer") or d:IsA("Light") then
					d:Destroy()
				end
			end
			holder:PivotTo(CFrame.new(slot))
			holder.Parent = midground
			local boxCF, boxSize = holder:GetBoundingBox()
			top = boxCF.Position + Vector3.new(0, boxSize.Y / 2, 0)
		else
			warnOnce("candle", "UnlockKit candle missing: TEMP candles stand in")
			local wax = block(
				"Candle",
				Vector3.new(0.5, 1.5, 0.5),
				CFrame.new(slot + Vector3.new(0, 0.75, 0)),
				Color3.fromRGB(226, 214, 190),
				Enum.Material.SmoothPlastic,
				midground,
				"candles: YardKit.YARD_Candle (Blender)"
			)
			top = wax.Position + Vector3.new(0, 0.75, 0)
		end
		local flameSize = Vector3.new(0.34, 0.62, 0.34)
		local flame = ball("Flame", 0.34, FLAME, midground)
		flame.Size = flameSize
		flame.Position = top + Vector3.new(0, flameSize.Y / 2, 0)
		flame.Transparency = 1
		local halo = ball("Halo", 1.5, Color3.fromRGB(255, 160, 70), midground)
		halo.Position = flame.Position
		halo.Transparency = 1
		temp(flame, "candle flame")
		temp(halo, "candle glow")
		candles[index] = {
			flame = flame,
			halo = halo,
			base = flame.Position,
			flameSize = flameSize,
			lit = false,
			lean = 0,
		}
	end
	local function setCandle(candle: Candle, alpha: number, lean: number)
		candle.flame.Transparency = 1 - alpha
		candle.halo.Transparency = 1 - 0.28 * alpha
		local grow = 0.5 + 0.5 * alpha
		candle.flame.Size = candle.flameSize * Vector3.new(grow, grow * (1 - 0.3 * lean), grow)
		candle.flame.Position = candle.base
			+ Vector3.new(0.18 * lean * (if candle.base.X > 0 then -1 else 1), 0, 0)
		candle.halo.Position = candle.flame.Position
	end

	-- FOREGROUND: dark posts near the lens, so the push-in slides them across the frame ------------
	local foreground = Instance.new("Folder")
	foreground.Name = "Foreground"
	foreground.Parent = root
	for _, side in { -1, 1 } do
		block(
			"Post",
			Vector3.new(0.9, 9, 0.9),
			CFrame.new(side * 7.2, 4.5, -11) * CFrame.Angles(0, 0, math.rad(side * 2)),
			Color3.fromRGB(10, 9, 14),
			Enum.Material.Wood,
			foreground,
			"foreground porch posts (Blender)"
		)
		block(
			"Rail",
			Vector3.new(6, 0.4, 0.4),
			CFrame.new(side * 9.5, 2.2, -11),
			Color3.fromRGB(10, 9, 14),
			Enum.Material.Wood,
			foreground,
			"foreground rail (Blender)"
		)
	end

	-- Bats hanging over the lintel (the Vampire's room answers it) -------------------------------
	type Bat = { body: BasePart, left: BasePart, right: BasePart, rest: Vector3, heading: number }
	local bats: { Bat } = {}
	for index = 1, profile.personality.bats.count do
		local rest =
			Vector3.new(-1.6 + index * 1.1, OPENING_H + 2.5 + (index % 2) * 0.5, WALL_Z - 0.9)
		local dark = Color3.fromRGB(18, 14, 24)
		local body = block(
			"BatBody",
			Vector3.new(0.3, 0.5, 0.3),
			CFrame.new(rest),
			dark,
			Enum.Material.SmoothPlastic,
			background,
			"bats (Blender)"
		)
		local left = block(
			"BatWingL",
			Vector3.new(0.9, 0.05, 0.5),
			CFrame.new(rest),
			dark,
			Enum.Material.SmoothPlastic,
			background,
			"bats (Blender)"
		)
		local right = block(
			"BatWingR",
			Vector3.new(0.9, 0.05, 0.5),
			CFrame.new(rest),
			dark,
			Enum.Material.SmoothPlastic,
			background,
			"bats (Blender)"
		)
		table.insert(
			bats,
			{ body = body, left = left, right = right, rest = rest, heading = index % 2 }
		)
	end
	local function setBat(bat: Bat, alpha: number)
		local rise = profile.personality.bats.rise
		local dir = if bat.heading == 0 then -1 else 1
		local at = bat.rest
			+ Vector3.new(dir * 4.5 * alpha, rise * alpha + 0.2 * math.sin(alpha * 9), 1.5 * alpha)
		-- Folded (hanging) at 0; wings beat while it flies, then it is gone off the top.
		local flap = if alpha <= 0 then 0 else math.sin(alpha * math.pi * 14) * 0.7
		local base = CFrame.new(at)
		bat.body.CFrame = base
		bat.left.CFrame = base * CFrame.new(-0.55, 0, 0) * CFrame.Angles(0, 0, -flap)
		bat.right.CFrame = base * CFrame.new(0.55, 0, 0) * CFrame.Angles(0, 0, flap)
		local gone = alpha >= 1
		bat.body.Transparency = if gone then 1 else 0
		bat.left.Transparency = if gone then 1 else 0
		bat.right.Transparency = if gone then 1 else 0
	end
	for _, bat in bats do
		setBat(bat, 0)
	end

	-- Dust drifting in the beam (not under Reduced Motion) ---------------------------------------
	local dust: { Part } = {}
	if not reduced then
		for index = 1, 12 do
			local mote = ball("Dust", 0.07, rgb(profile.door.spill), root)
			mote.Position = Vector3.new(
				-1.8 + (index * 0.37) % 3.6,
				1 + (index * 0.71) % 5,
				-1.2 - (index * 1.13) % 7
			)
			mote.Transparency = 1
			temp(mote, "dust motes")
			table.insert(dust, mote)
		end
	end
	local function startDust()
		if reduced or not alive then
			return
		end
		for index, mote in dust do
			mote.Transparency = 0.55
			local tween = TweenService:Create(
				mote,
				TweenInfo.new(
					3.5 + (index % 4),
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				{
					Position = mote.Position
						+ Vector3.new(0.6 * (if index % 2 == 0 then 1 else -1), 0.9, 0.5),
				}
			)
			table.insert(loops, tween)
			tween:Play()
		end
	end

	-- The monster's figure -----------------------------------------------------------------------
	local figure: Model? = nil
	local figureRoot: BasePart? = nil
	local baseRootCF = CFrame.new()
	local foot = Vector3.new(0, 0, FIGURE_Z)
	local holdTrack: AnimationTrack? = nil
	local flourishTrack: AnimationTrack? = nil
	do
		local def = MonsterCatalog.get(profile.monsterId)
		local name = PresentationRegistry.templateFor(
			profile.monsterId,
			if def then def.defaultSkin else nil
		)
		local templates = ReplicatedStorage:FindFirstChild("MonsterSkins")
		local template = name and templates and templates:FindFirstChild(name)
		if template and template:IsA("Model") then
			local clone = template:Clone()
			local rootPart = clone:FindFirstChild("RootPart")
			for _, d in clone:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
					d.Massless = true
					d.Anchored = rootPart == nil or d == rootPart
				elseif d:IsA("LuaSourceContainer") then
					d:Destroy()
				end
			end
			clone.Parent = world
			local boxCF, boxSize = clone:GetBoundingBox()
			local bottom = boxCF.Position - Vector3.new(0, boxSize.Y / 2, 0)
			clone:PivotTo(CFrame.new(foot - bottom) * clone:GetPivot())
			if rootPart and rootPart:IsA("BasePart") then
				rootPart.Transparency = 1
				figureRoot = rootPart
				baseRootCF = rootPart.CFrame
			end
			figure = clone
			-- Its own clips (the presentation profile's), never gameplay logic.
			MonsterPresentation.registerAll()
			local key = PresentationRegistry.keyFor(profile.monsterId)
			local controller = key and MonsterPresentation.controller(key)
			local clips: { [string]: string } = if controller then controller.profile.clips else {}
			local animationController = clone:FindFirstChildOfClass("AnimationController")
			local animator = animationController
				and (
					animationController:FindFirstChildOfClass("Animator")
					or Instance.new("Animator")
				)
			if animationController and animator then
				animator.Parent = animationController
				local function load(role: string?, fallback: string?): AnimationTrack?
					local id = (role and clips[role]) or (fallback and clips[fallback])
					if not id or id == "" then
						return nil
					end
					local animation = Instance.new("Animation")
					animation.AnimationId = id
					local ok, loaded = pcall(function()
						return animator:LoadAnimation(animation)
					end)
					if ok and loaded then
						table.insert(tracks, loaded)
						return loaded
					end
					return nil
				end
				-- A dedicated Reveal clip, when it exists, replaces the hold + flourish.
				local reveal = load(profile.clips.reveal, nil)
				holdTrack = reveal or load(profile.clips.hold, profile.clips.fallbackHold)
				if not reveal then
					flourishTrack = load(profile.clips.flourish, profile.clips.fallbackFlourish)
				end
				local hold = holdTrack
				if hold then
					hold.Looped = reveal == nil
					hold.Priority = Enum.AnimationPriority.Core
				end
				local flourishNow = flourishTrack
				if flourishNow then
					flourishNow.Looped = false
					flourishNow.Priority = Enum.AnimationPriority.Action
				end
			end
		else
			warnOnce("skin:" .. tostring(name), "no skin template for " .. profile.monsterId)
		end
	end
	local entrance = profile.personality.entrance
	local function placeFigure(alpha: number, twist: number?)
		local rootPart = figureRoot
		if not rootPart then
			return
		end
		-- Alpha 0: stooped and low (the sleepy start); 1: the standing pose of its clip.
		local lean = entrance.leanDegrees * (1 - alpha)
		local drop = entrance.dropStuds * (1 - alpha)
		local delta = CFrame.Angles(-math.rad(lean), math.rad(twist or 0), 0)
			* CFrame.new(0, -drop, 0)
		local at = CFrame.new(foot)
		rootPart.CFrame = at * delta * at:Inverse() * baseRootCF
	end
	placeFigure(0)
	-- Hidden until the door opens (it is behind the leaf anyway); startup poses must not show.
	local function setFigureVisible(visible: boolean)
		local model = figure
		if not model then
			return
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d ~= figureRoot then
				d.LocalTransparencyModifier = if visible then 0 else 1
			end
		end
	end
	setFigureVisible(false)

	-- Controls -----------------------------------------------------------------------------------
	local stage = {} :: Stage
	stage.viewport = viewport

	function stage.releaseLock(seconds: number)
		drive(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In, setLock, nil)
	end

	function stage.wakeCandle(index: number, seconds: number)
		local candle = candles[index]
		if not candle then
			return
		end
		candle.lit = true
		drive(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out, function(alpha: number)
			setCandle(candle, math.clamp(alpha, 0, 1), candle.lean)
		end, function()
			-- A small living flicker (not under Reduced Motion or Reduced Flash).
			if reduced or not o.flash or not alive then
				return
			end
			local tween = TweenService:Create(
				candle.flame,
				TweenInfo.new(
					0.5 + (index % 3) * 0.17,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				{ Size = candle.flameSize * Vector3.new(0.92, 1.1, 0.92) }
			)
			table.insert(loops, tween)
			tween:Play()
		end)
	end

	function stage.openDoor(seconds: number)
		local degrees = profile.door.swingDegrees
		-- WOOD_HEAVY: it starts slow, takes its weight, and settles with a small knock back.
		drive(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut, function(alpha: number)
			local knock = if alpha > 0.85
				then math.sin((alpha - 0.85) / 0.15 * math.pi) * 1.5
				else 0
			setLeaf(degrees * alpha - knock)
		end, nil)
	end

	function stage.leak(seconds: number)
		play(glow, seconds, { Transparency = 0.1 }, Enum.EasingStyle.Sine)
		play(haze, seconds, { Transparency = 0.82 }, Enum.EasingStyle.Sine)
		play(spill, seconds * 1.2, { Transparency = 0.8 }, Enum.EasingStyle.Sine)
		startDust()
	end

	function stage.enterFigure(seconds: number)
		setFigureVisible(true)
		local hold = holdTrack
		if hold then
			hold:Play(0.3)
			if reduced then
				hold:AdjustSpeed(0)
			end
		end
		drive(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, function(alpha: number)
			placeFigure(alpha, nil)
		end, nil)
	end

	function stage.lightUp(seconds: number)
		play(viewport, seconds, {
			Ambient = rgb(profile.light.ambientLit),
			LightColor = rgb(profile.light.lit),
		}, Enum.EasingStyle.Sine)
	end

	function stage.pushCamera(seconds: number)
		if reduced or not o.cameraMotion then
			pose(1)
			return
		end
		drive(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, pose, nil)
	end

	function stage.flourish()
		local track = flourishTrack
		if track and not reduced then
			track:Play(0.25)
		end
		local twist = profile.personality.flick.twistDegrees
		-- The capelet flick: one small, deliberate sweep of the whole figure and back.
		drive(
			profile.personality.flick.seconds,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			function(alpha: number)
				placeFigure(1, math.sin(alpha * math.pi) * twist)
			end,
			nil
		)
	end

	function stage.batsStir(seconds: number)
		if #bats == 0 then
			return
		end
		drive(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.In, function(alpha: number)
			for _, bat in bats do
				setBat(bat, alpha)
			end
		end, nil)
	end

	function stage.candlesLean(seconds: number)
		local dip = profile.personality.candleLean.dip
		drive(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, function(alpha: number)
			local lean = math.sin(alpha * math.pi) * (1 - dip) * 2
			for _, candle in candles do
				if candle.lit then
					candle.lean = lean
					setCandle(candle, 1, lean)
				end
			end
		end, nil)
	end

	function stage.final()
		for _, tween in table.clone(tweens) do
			tween:Cancel()
		end
		table.clear(tweens)
		setLock(1)
		for _, candle in candles do
			candle.lit = true
			candle.lean = 0
			setCandle(candle, 1, 0)
		end
		setLeaf(profile.door.swingDegrees)
		glow.Transparency = 0.1
		haze.Transparency = 0.82
		spill.Transparency = 0.8
		viewport.Ambient = rgb(profile.light.ambientLit)
		viewport.LightColor = rgb(profile.light.lit)
		pose(1)
		placeFigure(1, nil)
		setFigureVisible(true)
		for _, bat in bats do
			setBat(bat, 1)
		end
		local hold = holdTrack
		if hold and not hold.IsPlaying then
			hold:Play(0)
		end
		if hold and reduced then
			hold:AdjustSpeed(0)
		end
		startDust()
	end

	function stage.hasFigure(): boolean
		return figure ~= nil
	end

	function stage.destroy()
		if not alive then
			return
		end
		alive = false
		for _, tween in tweens do
			tween:Cancel()
		end
		for _, tween in loops do
			tween:Cancel()
		end
		for _, track in tracks do
			pcall(function()
				track:Stop(0)
				track:Destroy()
			end)
		end
		for _, value in values do
			value:Destroy()
		end
		table.clear(tweens)
		table.clear(loops)
		table.clear(values)
		table.clear(tracks)
		viewport:Destroy()
	end

	return stage
end

-- Builds the room inside `o.parent`. Returns nil (after one warning) if it cannot be built, and
-- the caller then shows the end state without a 3D stage.
function UnlockStage.new(o: Options): Stage?
	local made: { viewport: ViewportFrame? } = { viewport = nil }
	local ok, result = pcall(build, o, made)
	if ok then
		return result
	end
	warnOnce("build", "the room could not be built: " .. tostring(result))
	local viewport = made.viewport
	if viewport then
		viewport:Destroy()
	end
	return nil
end

return UnlockStage
