--!strict
-- Builds THE YARD (docs/architecture/THE_YARD.md) into workspace.Yard from Shared/Maps/Yard/Layout:
-- the Beginner place's crooked monster training yard, just south of the Beginner Keep arena (the
-- real Crooked Suburb map, built separately at the origin by Maps/MapLoader as workspace.Map).
-- Collision and art stay separate (Maps/MapVisuals): every bound and gate is an invisible
-- collider; the look is the Crooked Suburb Blender kit (Maps/KitPlacer) plus the Yard's own hero
-- doors from ServerStorage.YardKit, with TEMP stand-ins (a `TempArt` attribute says what replaces
-- them) wherever an asset is missing:
--
--   YARD_Door_<Monster>   ServerStorage.YardKit model: `Frame` and `Leaf` parts, an Attachment
--                         `Hinge` on the Leaf at the hinge edge, WorldPivot at the doorway's ground
--                         centre facing -Z. TEMP: the same names and structure in parts.
--   YARD_GradGate         ServerStorage.YardKit model: `Frame`, leaves `LeafL` and `LeafR` with
--                         Attachments `HingeL` / `HingeR`. TEMP: the same in parts.
--   LockBar, Interior     per door, code-made state dressing (unless the art model carries them)
--   TEMP_Plaque_*         the name plaques over the doors (text drawn by the client)
--   TEMP_Candle_*         the graduation path candles
--   TEMP_GateLeaves_Keep  the Keep Gate's iron leaves in the kit's iron arch
--
-- Every piece the client animates (doors, gates, candles, the bell) is a Persistent model, so
-- StreamingEnabled never withholds it. Per-player door states and the graduation beat are
-- presented by the client (Presentation/Cinematic/YardPresentation); the server only switches
-- colliders it owns for everyone (none: the Graduation Gate's collider is opened locally by the
-- graduating player's client, and the server checks the threshold itself).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Maps.Yard.Layout)
local MapContent = require(Shared.Maps.MapContent)
local Maps = script.Parent.Parent.Maps
local KitPlacer = require(Maps.KitPlacer)
local MapEnvironment = require(Maps.MapEnvironment)
local MapVisuals = require(Maps.MapVisuals)

local YardWorld = {}

YardWorld.NAME = "Yard"
YardWorld.KIT = "YardKit" -- ServerStorage.YardKit (Blender doors and gate)
YardWorld.DOOR_TAG = "YardDoor"
YardWorld.GATE_TAG = "YardGate"
YardWorld.CANDLE_TAG = "YardCandle"
YardWorld.GRAD_COLLIDER = "Collider_GradGate"

export type World = {
	model: Model,
	displays: { [string]: CFrame }, -- monster id -> where its display monster stands
	gradCollider: BasePart,
	tempCount: number,
}

local P = Layout.FLOOR_Y
local IRON = Color3.fromRGB(38, 34, 50)
local WOOD = Color3.fromRGB(70, 50, 46)
local STONE = Color3.fromRGB(84, 80, 96)
local CANDLE = Color3.fromRGB(255, 186, 102)
local WAX = Color3.fromRGB(226, 214, 188)
local MOON = Color3.fromRGB(150, 168, 228)
local DOOR_LEAF: { [string]: Color3 } = {
	werewolf = Color3.fromRGB(78, 56, 44), -- raked dark wood
	witch = Color3.fromRGB(72, 46, 86), -- plum
	ghost = Color3.fromRGB(150, 156, 170), -- pale
	skeleton = Color3.fromRGB(88, 82, 72), -- bone-grey slats
}

local function v(point: Layout.Point, lift: number?): Vector3
	return Vector3.new(point.x, point.y + (lift or 0), point.z)
end

-- A TempArt tag: string attributes stop at 50 characters (SetAttribute errors beyond that).
local function tempTag(replacement: string): string
	return string.sub(replacement, 1, 50)
end

local function yawAt(x: number, z: number, degrees: number): CFrame
	return CFrame.new(x, P, z) * CFrame.Angles(0, math.rad(degrees), 0)
end

-- Where a body stands in the Yard: spawn `index` (wrapping), facing out from the bell.
function YardWorld.spawnFrame(index: number): CFrame
	local spots = Layout.SPAWNS
	local spot = spots[(index - 1) % #spots + 1]
	local at = Vector3.new(spot.x, P + 3, spot.z)
	local out = Vector3.new(spot.x - Layout.CENTER.x, 0, spot.z - Layout.CENTER.z)
	return CFrame.lookAt(at, at + (if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis))
end

function YardWorld.build(): World
	local existing = workspace:FindFirstChild(YardWorld.NAME)
	if existing then
		existing:Destroy()
	end
	MapVisuals.registerGroups()
	local content = MapContent.get("crooked_suburb")
	local environment = content and content.environment
	local lanternSpec = environment and (environment :: any).lantern

	local model = Instance.new("Model")
	model.Name = YardWorld.NAME
	model:SetAttribute("FloorY", Layout.FLOOR_Y)

	local function folder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = model
		return f
	end
	local colliders = folder("Colliders")
	local art = folder("Art")
	local temp = folder("Temp")
	local markers = folder("Markers")
	local lamps = folder("Lamps")
	local doorsFolder = folder("Doors")
	local gatesFolder = folder("Gates")
	local lightFolder = folder("Light")

	local tempCount = 0

	local function part(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cframe
		p.Material = Enum.Material.SmoothPlastic
		p.Color = STONE
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	local function invisible(p: BasePart): BasePart
		p.Transparency = 1
		p.CastShadow = false
		return p
	end

	local function marker(p: BasePart): BasePart
		invisible(p)
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		return p
	end

	-- A visible TEMP piece: no Blender asset exists for it yet.
	local function tempPart(
		name: string,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material,
		parent: Instance,
		replacement: string
	): Part
		local p = part(name, size, cframe, parent)
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p:SetAttribute("TempArt", tempTag(replacement))
		tempCount += 1
		return p
	end

	local function light(
		parent: Instance,
		color: Color3,
		range: number,
		brightness: number,
		name: string?
	): PointLight
		local l = Instance.new("PointLight")
		l.Name = name or "Light"
		l.Color = color
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		l.Parent = parent
		return l
	end

	-- An invisible wall from (x1, z1) to (x2, z2), Layout.WALL_HEIGHT tall.
	local wallCount = 0
	local function wall(x1: number, z1: number, x2: number, z2: number)
		local dx, dz = x2 - x1, z2 - z1
		local length = math.sqrt(dx * dx + dz * dz)
		if length < 0.05 then
			return
		end
		wallCount += 1
		local height = Layout.WALL_HEIGHT
		local center = Vector3.new((x1 + x2) / 2, P + height / 2, (z1 + z2) / 2)
		local w = part(
			"Wall_" .. wallCount,
			Vector3.new(1, height, length + 1),
			CFrame.lookAt(center, center + Vector3.new(dx, 0, dz)),
			colliders
		)
		invisible(w)
		w.CanQuery = false
		w.CanTouch = false
	end

	-- Kit art (skipped with a warning when the kits are missing: the Yard still works) -----------
	local kits = KitPlacer.kits()
	if not kits then
		warn(
			"[Yard] ServerStorage.MapKit/MapKit2 missing: the Yard has colliders and TEMP art only"
		)
	end
	local placer = if kits then KitPlacer.new(kits) else nil
	local kitCount = 0
	local function kit(
		asset: string,
		cframe: CFrame,
		name: string?,
		opts: KitPlacer.PlaceOptions?,
		parent: Instance?
	): Model?
		if not placer then
			return nil
		end
		kitCount += 1
		return placer.place(
			asset,
			cframe,
			name or string.format("%s_%d", asset, kitCount),
			parent or art,
			opts
		)
	end
	local function tiled(asset: string, x1: number, z1: number, x2: number, z2: number)
		if not placer then
			return
		end
		kitCount += 1
		local dx, dz = x2 - x1, z2 - z1
		local length = math.sqrt(dx * dx + dz * dz)
		local center = CFrame.lookAt(
			Vector3.new((x1 + x2) / 2, P, (z1 + z2) / 2),
			Vector3.new(x2, P, z2)
		) * CFrame.Angles(0, math.rad(90), 0)
		placer.placeTiled(asset, center, Vector3.new(length, 1, 0.5), tostring(kitCount), art)
	end
	local function house(asset: string, x: number, z: number, yaw: number)
		local placed = kit(asset, yawAt(x, z, yaw), nil, { tint = true, occluder = true })
		if placed then
			placed:AddTag("WindowFlicker")
		end
	end

	-- Floor and ground -----------------------------------------------------------------------------
	local bounds = Layout.BOUNDS
	local floor = part(
		"Floor",
		Vector3.new(bounds.xMax - bounds.xMin + 16, 2, bounds.zMax - bounds.zMin + 28),
		CFrame.new(0, P - 1, (bounds.zMin + bounds.zMax) / 2 + 4),
		colliders
	)
	invisible(floor)
	model.PrimaryPart = floor
	for gx = -60, 60, 40 do
		for gz = 130, 250, 40 do
			local leafy = (gx // 40 + gz // 40) % 3 == 0
			kit(
				if leafy then "CS_Ground_B" else "CS_Ground_A",
				yawAt(gx, gz, ((gx + gz) // 40 % 4) * 90)
			)
		end
	end

	-- Bounds: invisible walls; the Graduation Gate's alcove on the south wall --------------------
	local grad = Layout.GRAD_GATE
	local gradHalf = grad.width / 2
	wall(bounds.xMin, bounds.zMin, bounds.xMax, bounds.zMin) -- north, the Keep Gate stays shut
	wall(bounds.xMin, bounds.zMin, bounds.xMin, bounds.zMax) -- west, behind the Monster Hall
	wall(bounds.xMax, bounds.zMin, bounds.xMax, bounds.zMax) -- east, behind the Practice Corner
	wall(bounds.xMin, bounds.zMax, grad.center.x - gradHalf - 0.6, bounds.zMax)
	wall(grad.center.x + gradHalf + 0.6, bounds.zMax, bounds.xMax, bounds.zMax)
	local alcoveBack = grad.center.z + grad.depth
	wall(grad.center.x - gradHalf - 0.6, grad.center.z, grad.center.x - gradHalf - 0.6, alcoveBack)
	wall(grad.center.x + gradHalf + 0.6, grad.center.z, grad.center.x + gradHalf + 0.6, alcoveBack)
	wall(grad.center.x - gradHalf - 0.6, alcoveBack, grad.center.x + gradHalf + 0.6, alcoveBack)
	-- The Graduation Gate's own collider: shut for everyone on the server; the graduating player's
	-- client opens it for themselves once their gate is open (YardPresentation).
	local gradCollider = part(
		YardWorld.GRAD_COLLIDER,
		Vector3.new(grad.width + 1.2, Layout.WALL_HEIGHT, 1.2),
		CFrame.new(grad.center.x, P + Layout.WALL_HEIGHT / 2, grad.center.z),
		colliders
	)
	invisible(gradCollider)
	gradCollider.CanQuery = false
	gradCollider.CanTouch = false

	-- Spawn markers (data: the service places bodies; nothing here is a match SpawnPoint) ----------
	for i in Layout.SPAWNS do
		local spawn = part(
			string.format("YardSpawn_%02d", i),
			Vector3.new(4, 0.2, 4),
			YardWorld.spawnFrame(i) - Vector3.new(0, 2.9, 0),
			markers
		)
		marker(spawn)
	end

	-- The bell yard: ring paving, the town bell tower, its glow -----------------------------------
	local bell = Layout.BELL
	kit(
		"CS_RingPaving",
		yawAt(bell.center.x, bell.center.z, 45),
		"BellYardPaving",
		{ scale = 1.35 }
	)
	kit("CS_BellTower2", yawAt(bell.center.x, bell.center.z, 180), "BellTower")
	local tower = part(
		"Collider_BellTower",
		Vector3.new(bell.size - 0.5, bell.height, bell.size - 0.5),
		CFrame.new(bell.center.x, P + bell.height / 2, bell.center.z),
		colliders
	)
	invisible(tower)
	local bellModel = Instance.new("Model")
	bellModel.Name = "Bell"
	local bellTop = part(
		"BellTop",
		Vector3.one,
		CFrame.new(bell.center.x, P + bell.height - 6, bell.center.z),
		bellModel
	)
	marker(bellTop)
	light(bellTop, CANDLE, 34, 0, "BellGlow")
	bellModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	bellModel.Parent = markers
	for i, spot in { { -20, 172, 45 }, { 20, 172, -45 }, { -20, 200, 135 }, { 20, 200, -135 } } do
		kit("CS_Bench_Curl", yawAt(spot[1], spot[2], spot[3]), "Bench_" .. i)
	end
	kit("CS_Planter", yawAt(-13, 168, 0))
	kit("CS_Planter", yawAt(13, 204, 180))
	kit("CS_Mailbox", yawAt(16, 166, -30))
	kit("CS_GrassClump", yawAt(-26, 186, 0))
	kit("CS_LeafPile", yawAt(24, 192, 40))

	-- Paths: the Keep path north (and on toward the arena's Old Gate), the candle path south ------
	for z = 134, 158, 8 do
		kit("CS_Path_Cobble", yawAt(0, z, 0))
	end
	for z = 110, 126, 8 do
		kit("CS_Path_Dirt", yawAt(0, z, 0)) -- outside the walls: the way the round goes
	end
	for z = 214, 242, 7 do
		kit("CS_Path_Flag", yawAt(0, z, 0), nil, { stretch = { 10 / 12, 1 } })
	end

	-- Gate leaves: TEMP iron bars in the kit's iron arch (the Keep Gate), animated by the client --
	local function ironLeaves(id: string, center: Layout.Point, width: number, height: number)
		local leaves = Instance.new("Model")
		leaves.Name = "TEMP_GateLeaves_" .. id
		leaves:SetAttribute("GateId", id)
		leaves:SetAttribute("TempArt", tempTag(id .. " gate leaves: FINAL_BLENDER_ASSET_REQUIRED"))
		leaves:SetAttribute("OpenToward", -1) -- out toward the arena (-Z)
		leaves:AddTag(YardWorld.GATE_TAG)
		leaves.WorldPivot = CFrame.new(v(center))
		local half = width / 2
		for _, side in { -1, 1 } do
			local hingeCF = CFrame.new(center.x + side * half, P, center.z)
			local leaf = tempPart(
				if side < 0 then "LeafL" else "LeafR",
				Vector3.new(half, 0.35, 0.4),
				hingeCF * CFrame.new(-side * half / 2, height * 0.55, 0),
				IRON,
				Enum.Material.Metal,
				leaves,
				id .. " gate leaves: FINAL_BLENDER_ASSET_REQUIRED"
			)
			local hinge = Instance.new("Attachment")
			hinge.Name = if side < 0 then "HingeL" else "HingeR"
			hinge.Parent = leaf
			hinge.WorldCFrame = hingeCF
			local bars = math.max(3, math.floor(half / 0.9))
			for b = 1, bars do
				local x = -side * (b - 0.5) * (half / bars)
				tempPart(
					"Bar",
					Vector3.new(0.3, height - 0.6, 0.3),
					hingeCF * CFrame.new(x, (height - 0.6) / 2, 0),
					IRON,
					Enum.Material.Metal,
					leaf,
					id .. " gate leaves: FINAL_BLENDER_ASSET_REQUIRED"
				)
			end
			for _, y in { 1.2, height - 1 } do
				tempPart(
					"Rail",
					Vector3.new(half, 0.35, 0.4),
					hingeCF * CFrame.new(-side * half / 2, y, 0),
					IRON,
					Enum.Material.Metal,
					leaf,
					id .. " gate leaves: FINAL_BLENDER_ASSET_REQUIRED"
				)
			end
		end
		leaves.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		leaves.Parent = gatesFolder
	end
	local keep = Layout.KEEP_GATE
	kit("CS_IronArch", yawAt(keep.center.x, keep.center.z, 0), "KeepGateArch", { scale = 1.3 })
	ironLeaves("Keep", keep.center, keep.width - 2, keep.height - 3)
	tiled(
		"CS_Fence_Iron2",
		bounds.xMin,
		bounds.zMin + 0.6,
		-keep.width / 2 - 0.4,
		bounds.zMin + 0.6
	)
	tiled("CS_Fence_Iron2", keep.width / 2 + 0.4, bounds.zMin + 0.6, bounds.xMax, bounds.zMin + 0.6)

	-- YardKit (Blender) or a TEMP stand-in with the same names and structure ----------------------
	local yardKit = ServerStorage:FindFirstChild(YardWorld.KIT)
	local function fromKit(asset: string, required: { string }, hinges: { string }): Model?
		local template = yardKit and yardKit:FindFirstChild(asset)
		if not (template and template:IsA("Model")) then
			return nil
		end
		local clone = template:Clone()
		for _, name in required do
			local child = clone:FindFirstChild(name)
			if not (child and child:IsA("BasePart")) then
				warn(
					string.format(
						"[Yard] YardKit.%s has no %s part: using the TEMP stand-in",
						asset,
						name
					)
				)
				clone:Destroy()
				return nil
			end
		end
		for _, name in hinges do
			if not clone:FindFirstChild(name, true) then
				warn(
					string.format(
						"[Yard] YardKit.%s has no %s attachment: using the TEMP stand-in",
						asset,
						name
					)
				)
				clone:Destroy()
				return nil
			end
		end
		for _, descendant in clone:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanQuery = false
				descendant.CanTouch = false
			end
		end
		return clone
	end

	-- The Graduation Gate at the far edge ---------------------------------------------------------
	local gradPivot = CFrame.new(v(grad.center))
	local gradGate = fromKit("YARD_GradGate", { "Frame", "LeafL", "LeafR" }, { "HingeL", "HingeR" })
	if gradGate then
		gradGate:PivotTo(gradPivot)
	else
		local stand = Instance.new("Model")
		stand.Name = "YARD_GradGate"
		stand:SetAttribute("TempArt", tempTag("graduation gate: YardKit.YARD_GradGate (Blender)"))
		stand.WorldPivot = gradPivot
		local frame = tempPart(
			"Frame",
			Vector3.new(grad.width + 4, 1.4, 1.6),
			gradPivot * CFrame.new(0, grad.height - 0.2, 0) * CFrame.Angles(0, 0, math.rad(-2)),
			STONE,
			Enum.Material.Slate,
			stand,
			"graduation gate: YardKit.YARD_GradGate (Blender)"
		)
		for _, side in { -1, 1 } do
			tempPart(
				"Post",
				Vector3.new(2.6, grad.height + 1, 2.6),
				gradPivot
					* CFrame.new(side * (gradHalf + 1.6), (grad.height + 1) / 2, 0)
					* CFrame.Angles(0, 0, math.rad(side * 2)),
				STONE,
				Enum.Material.Slate,
				frame,
				"graduation gate: YardKit.YARD_GradGate (Blender)"
			)
		end
		for _, side in { -1, 1 } do
			local hingeCF = gradPivot * CFrame.new(side * gradHalf, 0, 0)
			local leafHeight = grad.height - 2.4
			local leaf = tempPart(
				if side > 0 then "LeafL" else "LeafR",
				Vector3.new(gradHalf, 0.35, 0.35),
				hingeCF * CFrame.new(-side * gradHalf / 2, leafHeight * 0.55, 0),
				IRON,
				Enum.Material.Metal,
				stand,
				"graduation gate: YardKit.YARD_GradGate (Blender)"
			)
			local hinge = Instance.new("Attachment")
			hinge.Name = if side > 0 then "HingeL" else "HingeR"
			hinge.Parent = leaf
			hinge.WorldCFrame = hingeCF
			for b = 1, 6 do
				local x = -side * (b - 0.5) * (gradHalf / 6)
				local h = leafHeight - 0.6 + math.sin(math.pi * b / 7) * 1.2
				tempPart(
					"Bar",
					Vector3.new(0.22, h, 0.22),
					hingeCF * CFrame.new(x, h / 2, 0),
					IRON,
					Enum.Material.Metal,
					leaf,
					"graduation gate: YardKit.YARD_GradGate (Blender)"
				)
			end
			for _, y in { 1.2, leafHeight * 0.6, leafHeight - 0.6 } do
				tempPart(
					"Rail",
					Vector3.new(gradHalf - 0.2, 0.22, 0.3),
					hingeCF * CFrame.new(-side * gradHalf / 2, y, 0),
					IRON,
					Enum.Material.Metal,
					leaf,
					"graduation gate: YardKit.YARD_GradGate (Blender)"
				)
			end
		end
		gradGate = stand
	end
	local gate = gradGate :: Model
	gate:SetAttribute("GateId", "Grad")
	gate:SetAttribute("OpenToward", 1) -- out of the Yard, into the alcove (+Z)
	gate:AddTag(YardWorld.GATE_TAG)
	-- Two candle lamps on the posts: lit with the gate (the client), dark otherwise.
	for _, side in { -1, 1 } do
		local lamp = Instance.new("Attachment")
		lamp.Name = if side < 0 then "GateLampL" else "GateLampR"
		lamp.Parent = gate:FindFirstChild("Frame")
		lamp.WorldCFrame = gradPivot * CFrame.new(side * (gradHalf + 1.6), grad.height + 1.2, 0)
		light(lamp, CANDLE, 16, 0, "GateGlow")
	end
	gate.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	gate.Parent = gatesFolder
	tiled("CS_Fence_Iron2", bounds.xMin, bounds.zMax - 0.6, -gradHalf - 3.4, bounds.zMax - 0.6)
	tiled("CS_Fence_Iron2", gradHalf + 3.4, bounds.zMax - 0.6, bounds.xMax, bounds.zMax - 0.6)
	-- The town glimpsed through the gate (out of reach).
	house("CS_House_A", -24, 270, 0)
	house("CS_House_Store", 0, 282, 0)
	house("CS_House_B", 24, 270, 0)
	house("CS_House_K", -50, 264, 0)
	house("CS_House_C", 50, 264, 0)
	kit("CS_StringLights", yawAt(0, 260, 0), nil, { stretch = { 2.2, 1 } })
	kit("CS_LampDouble", yawAt(-8, 262, 0))
	kit("CS_LampDouble", yawAt(8, 262, 180))
	kit("CS_StreetSign", yawAt(9, 244, 0))

	-- The candle path: dim candles the graduating player's client wakes toward the exit ----------
	local candles = Instance.new("Model")
	candles.Name = "Candles"
	for i, spot in Layout.CANDLES do
		local holder = tempPart(
			"TEMP_Candle_" .. i,
			Vector3.new(0.5, 1.1, 0.5),
			CFrame.new(v(spot, 0.55)),
			WAX,
			Enum.Material.SmoothPlastic,
			candles,
			"path candle: FINAL_BLENDER_ASSET_REQUIRED"
		)
		holder:SetAttribute("IgniteOrder", (i + 1) // 2)
		holder:AddTag(YardWorld.CANDLE_TAG)
		local flame = Instance.new("Attachment")
		flame.Name = "Flame"
		flame.Position = Vector3.new(0, 0.8, 0)
		flame.Parent = holder
		light(flame, CANDLE, 7, 0.35, "Flame")
	end
	candles.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	candles.Parent = lightFolder

	-- The Monster Hall: four doors on the west wall, a house behind each --------------------------
	local displays: { [string]: CFrame } = {}
	local opening = Layout.DOOR_OPENING
	local HALL_HOUSES = { "CS_House_I", "CS_House_J", "CS_House_I", "CS_House_J" }
	for i, door in Layout.DOORS do
		local pivot = CFrame.new(v(door.pivot)) * CFrame.Angles(0, math.rad(door.yaw), 0)
		house(HALL_HOUSES[i], door.pivot.x - 8, door.pivot.z, door.yaw)
		local doorModel = fromKit(door.asset, { "Frame", "Leaf" }, { "Hinge" })
		local replacement = "monster door: YardKit." .. door.asset .. " (Blender)"
		if doorModel then
			doorModel:PivotTo(pivot)
		else
			local stand = Instance.new("Model")
			stand.Name = door.asset
			stand:SetAttribute("TempArt", tempTag(replacement))
			stand.WorldPivot = pivot
			local frame = tempPart(
				"Frame",
				Vector3.new(opening.width + 2.2, 1.2, 1.4),
				pivot * CFrame.new(0, opening.height + 0.6, 0),
				WOOD,
				Enum.Material.Wood,
				stand,
				replacement
			)
			for _, side in { -1, 1 } do
				tempPart(
					"Post",
					Vector3.new(1.1, opening.height + 1.2, 1.3),
					pivot
						* CFrame.new(
							side * (opening.width / 2 + 0.55),
							(opening.height + 1.2) / 2,
							0
						)
						* CFrame.Angles(0, 0, math.rad(side * (i % 2 == 0 and 1.5 or -1.5))),
					WOOD,
					Enum.Material.Wood,
					frame,
					replacement
				)
			end
			-- The leaf: hinge on its +X edge (the Blender doors' hinge side), its face at z -0.15.
			local hingeCF = pivot * CFrame.new(opening.width / 2, 0, -0.15)
			local leaf = tempPart(
				"Leaf",
				Vector3.new(opening.width, opening.height, 0.45),
				hingeCF * CFrame.new(-opening.width / 2, opening.height / 2, 0),
				DOOR_LEAF[door.monster] or WOOD,
				Enum.Material.Wood,
				stand,
				replacement
			)
			local hinge = Instance.new("Attachment")
			hinge.Name = "Hinge"
			hinge.Parent = leaf
			hinge.WorldCFrame = hingeCF
			for b = 1, 2 do
				tempPart(
					"Band",
					Vector3.new(opening.width - 0.3, 0.3, 0.55),
					hingeCF * CFrame.new(-opening.width / 2, opening.height * (b / 3), 0),
					IRON,
					Enum.Material.Metal,
					leaf,
					replacement
				)
			end
			local window = tempPart(
				"Window",
				Vector3.new(1.6, 1.2, 0.55),
				hingeCF * CFrame.new(-opening.width / 2, opening.height * 0.8, 0),
				Color3.fromRGB(28, 22, 30),
				Enum.Material.SmoothPlastic,
				leaf,
				replacement
			)
			window:SetAttribute("Window", true)
			doorModel = stand
		end
		local made = doorModel :: Model
		made:SetAttribute("Monster", door.monster)
		made:AddTag(YardWorld.DOOR_TAG)
		-- State dressing the presentation switches per player (code-made unless the art has it).
		if not made:FindFirstChild("LockBar") then
			local bar = tempPart(
				"LockBar",
				Vector3.new(opening.width + 1.6, 0.5, 0.5),
				pivot
					* CFrame.new(0, opening.height * 0.52, -0.7)
					* CFrame.Angles(0, 0, math.rad(-4)),
				IRON,
				Enum.Material.Metal,
				made,
				"door lock bar: FINAL_BLENDER_ASSET_REQUIRED"
			)
			bar.Transparency = 1
		end
		if not made:FindFirstChild("Interior") then
			local interior = tempPart(
				"Interior",
				Vector3.new(opening.width - 0.2, opening.height - 0.2, 0.2),
				pivot * CFrame.new(0, opening.height / 2, 1.6),
				Color3.fromRGB(255, 168, 92),
				Enum.Material.Neon,
				made,
				"door interior glow card: FINAL_BLENDER_ASSET_REQUIRED"
			)
			interior.Transparency = 1
		end
		local frame = made:FindFirstChild("Frame") :: BasePart
		local lamp = Instance.new("Attachment")
		lamp.Name = "Lamp"
		lamp.Parent = frame
		lamp.WorldCFrame = pivot * CFrame.new(0, opening.height + 1.6, -1.2)
		light(lamp, CANDLE, 14, 0, "Glow")
		local inner = Instance.new("Attachment")
		inner.Name = "InteriorLamp"
		inner.Parent = frame
		inner.WorldCFrame = pivot * CFrame.new(0, opening.height * 0.6, 0.6)
		light(inner, CANDLE, 10, 0, "InteriorGlow")
		-- The name plaque over the doorway (the client draws the name and this player's line).
		local plaque = tempPart(
			"TEMP_Plaque",
			Vector3.new(6.4, 1.8, 0.3),
			CFrame.new(v(door.plaque))
				* CFrame.Angles(0, math.rad(door.yaw), math.rad(i % 2 == 0 and 2 or -2)),
			WOOD,
			Enum.Material.Wood,
			made,
			"door name plaque: FINAL_BLENDER_ASSET_REQUIRED"
		)
		plaque:SetAttribute("Plaque", true)
		-- A collider over the doorway (the frame and leaf are visual only).
		local blocker = part(
			"Collider_Door_" .. door.monster,
			Vector3.new(opening.width + 3, Layout.WALL_HEIGHT, 1.8),
			pivot * CFrame.new(0, Layout.WALL_HEIGHT / 2, 0.2),
			colliders
		)
		invisible(blocker)
		blocker.CanQuery = false
		blocker.CanTouch = false
		made.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		made.Parent = doorsFolder
		-- The display monster stands in front of its door, facing the yard.
		displays[door.monster] = CFrame.new(v(door.display, 3))
			* CFrame.Angles(0, math.rad(door.yaw), 0)
		-- A low stone step under the display.
		local step = tempPart(
			"TEMP_Step_" .. door.monster,
			Vector3.new(1, 5, 5),
			CFrame.new(v(door.display, 0.5)) * CFrame.Angles(0, 0, math.rad(90)),
			STONE,
			Enum.Material.Slate,
			temp,
			"display step: FINAL_BLENDER_ASSET_REQUIRED"
		)
		step.Shape = Enum.PartType.Cylinder
		step.CanCollide = true
	end
	for i, z in { 150, 168, 186, 204, 222 } do
		kit(
			if i % 2 == 0 then "CS_Tree_Pine" else "CS_Tree_Broad",
			yawAt(-80, z, i * 61),
			nil,
			{ tint = true }
		)
	end
	kit("CS_Barrel", yawAt(-46, 150, 20))
	kit("CS_CrateStack", yawAt(-47, 222, -10))
	kit("CS_PorchClutter", yawAt(-46, 186, 90))

	-- The Practice Corner (east): scarecrows to chase, hay, toys, benches, string lights ----------
	kit("CS_Scarecrow", yawAt(52, 160, -70))
	kit("CS_Scarecrow", yawAt(56, 178, -100))
	kit("CS_Scarecrow", yawAt(50, 198, -80))
	kit("CS_HayBales", yawAt(46, 170, 20))
	kit("CS_HayBales", yawAt(58, 212, -30))
	kit("CS_ToyWagon", yawAt(52, 216, 60))
	kit("CS_RockingHorse", yawAt(59, 190, -90))
	kit("CS_NoticeBoard", yawAt(62, 186, 90))
	kit("CS_PumpkinCart", yawAt(50, 152, -40))
	kit("CS_Bench_Curl", yawAt(44, 206, 90))
	kit("CS_StringLights", yawAt(52, 186, 90), nil, { stretch = { 2, 1 } })
	house("CS_House_D", 73, 160, 90)
	house("CS_House_E", 73, 186, 90)
	house("CS_House_F", 73, 212, 90)
	for _, spot in
		{ { 46, 170, 2.6 }, { 58, 212, 2.6 }, { 52, 160, 1.2 }, { 56, 178, 1.2 }, { 50, 198, 1.2 } }
	do
		local blocker = part(
			"Collider_Practice",
			Vector3.new(spot[3] * 2, 5, spot[3] * 2),
			CFrame.new(spot[1], P + 2.5, spot[2]),
			colliders
		)
		invisible(blocker)
	end

	-- The edge toward the arena: trees framing the way to the Old Gate ----------------------------
	kit("CS_Tree_Pine", yawAt(-60, 122, 30), nil, { tint = true })
	kit("CS_Tree_Broad", yawAt(60, 122, 140), nil, { tint = true })
	kit("CS_Tree_Dead", yawAt(-24, 120, 80), nil, { tint = true })
	kit("CS_Tree_Snag", yawAt(26, 121, 200), nil, { tint = true })

	-- Lamp posts: warm pools, always lit -----------------------------------------------------------
	for i, lamp in Layout.LAMPS do
		local frame = yawAt(lamp.at.x, lamp.at.z, lamp.yaw)
		local post = Instance.new("Model")
		post.Name = "Lamp_" .. i
		kit("CS_LampPost", frame, "CS_LampPost", nil, post)
		local collider =
			part("Collider", Vector3.new(1, 8.4, 1), frame * CFrame.new(0, 4.2, 0), post)
		invisible(collider)
		local holder = part(
			"Lantern",
			Vector3.new(0.9, 1, 0.9),
			frame * CFrame.new(KitPlacer.LAMP_LIGHT),
			post
		)
		marker(holder)
		holder:AddTag("CandleFlicker")
		if lanternSpec then
			MapEnvironment.light(lanternSpec, holder)
		else
			light(holder, CANDLE, 18, 1.2)
		end
		post.Parent = lamps
	end

	-- Moonlight: a cool, high fill over the yard so it reads without flattening the warm pools ----
	for i, spot in { { -32, 160 }, { 32, 160 }, { -32, 214 }, { 32, 214 } } do
		local moon =
			part("MoonFill_" .. i, Vector3.one, CFrame.new(spot[1], P + 38, spot[2]), lightFolder)
		marker(moon)
		light(moon, MOON, 60, 0.45, "MoonFill")
	end
	-- Fireflies over the practice corner and the bell yard (restrained).
	for _, spot in { { 52, 186, 22, 64 }, { 0, 186, 40, 40 } } do
		local volume = part(
			"Fireflies",
			Vector3.new(spot[3], 4, spot[4]),
			CFrame.new(spot[1], P + 3.5, spot[2]),
			lightFolder
		)
		marker(volume)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color =
			ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(214, 255, 160))
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.22),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Lifetime = NumberRange.new(3, 5)
		emitter.Rate = 2
		emitter.Speed = NumberRange.new(0.2, 0.6)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, 0.12, 0)
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		emitter.Parent = volume
	end

	model.Parent = workspace
	print(
		string.format(
			"[Yard] built: %d kit pieces, %d walls, %d TEMP parts, kits %s, YardKit %s",
			kitCount,
			wallCount,
			tempCount,
			if placer then "present" else "MISSING",
			if yardKit then "present" else "missing (TEMP doors and gate)"
		)
	)
	return { model = model, displays = displays, gradCollider = gradCollider, tempCount = tempCount }
end

return YardWorld
