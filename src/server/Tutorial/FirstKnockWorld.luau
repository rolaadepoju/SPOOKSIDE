--!strict
-- Builds The First Knock's world into workspace.Map from Shared/Tutorial/FirstKnockLayout
-- (docs/tutorial/THE_FIRST_KNOCK.md). Collision and art stay separate (Maps/MapVisuals): every
-- bound and gate is an invisible collider; the look is the imported Crooked Suburb Blender kit
-- (Maps/KitPlacer) plus the tutorial's own hero props from ServerStorage.FirstKnockKit
-- (tools/blender/firstknock/build_firstknock_props.py, assets/firstknock/props.json). Until a prop
-- is imported (or when its template is refused: Maps/PropKit), a TEMP stand-in with the same names
-- is built instead:
--
--   FK_KnockDoor    Frame, Leaf, PeepSlit; Attachment Hinge    TEMP_GateLeaves_Door + door posts
--   FK_KnockSign    Frame, Board, Notice                       kit CS_Sign_Crooked + TEMP_SignNotice
--   FK_DashGate     LeafL, LeafR; HingeL, HingeR               TEMP_GateLeaves_Dash
--   FK_HallGate     LeafL, LeafR; HingeL, HingeR               TEMP_GateLeaves_Hall
--   FK_ArenaGate    LeafL, LeafR; HingeL, HingeR               TEMP_GateLeaves_Arena
--   FK_TownGate     Frame, LeafL, LeafR; HingeL, HingeR        kit iron arch + TEMP_GateLeaves_Exit
--   FK_NameBoard    Frame, Face                                TEMP_NameBoard_*
--   FK_Plinth       Plinth                                     TEMP_Plinth_*
--   FK_HeroBell     Frame, Yoke, Bell; Attachment Axle         none (the kit tower's own bell)
--   FK_GroundSkirt  Ground (the land past the woods)           TEMP_FarGround, a dark plane
--
-- Every TEMP piece carries a `TempArt` attribute saying what replaces it. Gate leaves, the door,
-- the sign and the bell are animated by the client (Presentation/Cinematic/FirstKnockPresentation)
-- from the state the server publishes on the map's `FirstKnock` folder; the server only switches
-- the colliders.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Tutorial.FirstKnockLayout)
local MapContent = require(Shared.Maps.MapContent)
local Maps = script.Parent.Parent.Maps
local KitPlacer = require(Maps.KitPlacer)
local MapEnvironment = require(Maps.MapEnvironment)
local MapVisuals = require(Maps.MapVisuals)
local PropKit = require(Maps.PropKit)

local FirstKnockWorld = {}

FirstKnockWorld.MAP_ID = "first_knock"
FirstKnockWorld.KIT = "FirstKnockKit" -- ServerStorage.FirstKnockKit (the Blender hero props)
FirstKnockWorld.STATE = "FirstKnock" -- the folder of published world state under the map
FirstKnockWorld.GATE_TAG = "FirstKnockGate"
FirstKnockWorld.LANTERN_TAG = "FirstKnockLantern"
FirstKnockWorld.DISPLAY_TAG = "FirstKnockDisplay"
FirstKnockWorld.BELL_TAG = "FirstKnockBell"
FirstKnockWorld.ARRIVAL_TAG = Layout.ARRIVAL_TAG -- the spawn area's key parts (the arrival veil)
FirstKnockWorld.ARRIVAL_COUNT = Layout.ARRIVAL_COUNT -- map attribute: how many carry the tag
-- The FirstKnockKit model each gate's art comes from.
FirstKnockWorld.GATE_ART = table.freeze({
	Door = "FK_KnockDoor",
	Dash = "FK_DashGate",
	Hall = "FK_HallGate",
	Arena = "FK_ArenaGate",
	Exit = "FK_TownGate",
} :: { [string]: string })

export type Gate = {
	id: string,
	collider: BasePart,
	leaves: Model,
}

export type World = {
	map: Model,
	state: Folder,
	gates: { [string]: Gate }, -- Door, Dash, Hall, Arena, Exit
	plinths: { [string]: CFrame }, -- display monster id -> where its display monster stands
	bellTop: BasePart,
}

local P = Layout.FLOOR_Y
local SKIRT_Z = -120 -- FK_GroundSkirt pivot: the middle of the ground tiles (z 40 .. -280)
local IRON = Color3.fromRGB(38, 34, 50)
local WOOD = Color3.fromRGB(70, 50, 46)
local STONE = Color3.fromRGB(84, 80, 96)
local CARD = Color3.fromRGB(196, 182, 156) -- matte notice card (never blown out by a lantern)
local CANDLE = Color3.fromRGB(255, 186, 102)
local SLIT_DARK = Color3.fromRGB(28, 22, 30) -- the eye slit before the door answers

local function v(point: Layout.Point, lift: number?): Vector3
	return Vector3.new(point.x, point.y + (lift or 0), point.z)
end

local function yawAt(x: number, z: number, degrees: number): CFrame
	return CFrame.new(x, P, z) * CFrame.Angles(0, math.rad(degrees), 0)
end

function FirstKnockWorld.build(): World
	local existing = workspace:FindFirstChild("Map")
	if existing then
		existing:Destroy() -- a place file may carry an edit-time map; the tutorial builds its own
	end
	MapVisuals.registerGroups()
	local content = MapContent.get("crooked_suburb")
	local environment = content and content.environment
	if environment then
		MapEnvironment.apply(environment)
	end

	local map = Instance.new("Model")
	map.Name = "Map"
	map:SetAttribute("MapId", FirstKnockWorld.MAP_ID)
	map:SetAttribute("FloorY", Layout.FLOOR_Y)
	map:SetAttribute("OutOfBoundsDepth", Layout.OUT_OF_BOUNDS_DEPTH)
	map:SetAttribute("SpawnProtectRadius", 0)

	local function folder(name: string, parent: Instance?): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent or map
		return f
	end
	local colliders = folder("Colliders")
	local art = folder("Art")
	local temp = folder("Temp")
	local markers = folder("Markers")
	local lamps = folder("Lanterns")
	local gatesFolder = folder("Gates")
	local state = folder(FirstKnockWorld.STATE)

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
		p:SetAttribute("TempArt", string.sub(replacement, 1, 50)) -- string attributes stop at 50
		return p
	end

	-- An invisible wall from (x1, z1) to (x2, z2), Layout.WALL_HEIGHT tall, overlapping its
	-- neighbours by `pad` (default: its thickness) so corners close.
	local wallCount = 0
	local function wall(
		x1: number,
		z1: number,
		x2: number,
		z2: number,
		thickness: number?,
		pad: number?
	)
		local dx, dz = x2 - x1, z2 - z1
		local length = math.sqrt(dx * dx + dz * dz)
		if length < 0.05 then
			return
		end
		wallCount += 1
		local height = Layout.WALL_HEIGHT
		local center = Vector3.new((x1 + x2) / 2, P + height / 2, (z1 + z2) / 2)
		local cframe = CFrame.lookAt(center, center + Vector3.new(dx, 0, dz))
		local w = part(
			"Wall_" .. wallCount,
			Vector3.new(thickness or 1, height, length + (pad or thickness or 1)),
			cframe,
			colliders
		)
		invisible(w)
		w.CanQuery = false
		w.CanTouch = false
	end

	-- A ring of walls around `center`, leaving gaps (half-widths) at the given angles (degrees,
	-- 0 = +X, 90 = +Z). Each segment is RING_WALL_THICKNESS thick, grown outward: its inner face
	-- stays at `radius` - 0.5, where a one-stud wall had it.
	local function ringWall(center: Layout.Point, radius: number, gaps: { { number } })
		local thickness = Layout.RING_WALL_THICKNESS
		local inward = radius - 0.5 + thickness / 2
		local segments = 28
		for i = 0, segments - 1 do
			local a0 = i / segments * math.pi * 2
			local a1 = (i + 1) / segments * math.pi * 2
			local mid = (a0 + a1) / 2
			local x0, z0 = center.x + math.cos(a0) * radius, center.z + math.sin(a0) * radius
			local x1, z1 = center.x + math.cos(a1) * radius, center.z + math.sin(a1) * radius
			local open = false
			for _, gap in gaps do
				local gx = center.x + math.cos(math.rad(gap[1])) * radius
				local gz = center.z + math.sin(math.rad(gap[1])) * radius
				local mx, mz = center.x + math.cos(mid) * radius, center.z + math.sin(mid) * radius
				if math.abs(mx - gx) <= gap[2] and math.abs(mz - gz) <= gap[2] then
					open = true
				end
			end
			if not open then
				-- Pushed out to the thick wall's centre line (the gaps above are measured on `radius`).
				local push = inward / radius
				wall(
					center.x + (x0 - center.x) * push,
					center.z + (z0 - center.z) * push,
					center.x + (x1 - center.x) * push,
					center.z + (z1 - center.z) * push,
					thickness,
					1 -- as the one-stud ring: the gaps keep their width
				)
			end
		end
	end

	-- Kit art (skipped with a warning when the kits are missing: gameplay still works) -----------
	local kits = KitPlacer.kits()
	if not kits then
		warn("[FirstKnock] ServerStorage.MapKit/MapKit2 missing: the world has colliders only")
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
	-- Arrival anchors: the largest part of each piece near the spawn (the ground under it, the
	-- houses around it) carries ARRIVAL_TAG. Parts stream one by one, so the client holds its
	-- arrival veil until it holds every tagged part (the map's `ArrivalAnchors` count).
	local anchorCount = 0
	local function anchorNearSpawn(model: Model?, x: number, z: number)
		if not model then
			return
		end
		if
			Layout.flatDistance(Layout.SPAWN, { x = x, y = P, z = z })
			> Layout.ARRIVAL_ANCHOR_RADIUS
		then
			return
		end
		local biggest: BasePart? = nil
		local volume = 0
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				local size = descendant.Size
				if size.X * size.Y * size.Z > volume then
					biggest, volume = descendant, size.X * size.Y * size.Z
				end
			end
		end
		if biggest then
			biggest:AddTag(FirstKnockWorld.ARRIVAL_TAG)
			anchorCount += 1
		end
	end
	local function house(asset: string, x: number, z: number, yaw: number)
		-- Occluders: the camera can swing behind the hall's houses from the ring's passage.
		local model = kit(asset, yawAt(x, z, yaw), nil, { tint = true, occluder = true })
		if model then
			model:AddTag("WindowFlicker")
		end
		anchorNearSpawn(model, x, z)
	end
	local function tree(asset: string, x: number, z: number, yaw: number, scale: number?)
		kit(asset, yawAt(x, z, yaw), nil, { tint = true, scale = scale })
	end

	-- Floor, ground and the far ground --------------------------------------------------------------
	local floor = part("Floor", Vector3.new(160, 2, 300), CFrame.new(0, P - 1, -95), colliders)
	invisible(floor)
	map.PrimaryPart = floor
	-- FK_GroundSkirt: the land around the tiles (flat under the woods, low ridges on the horizon);
	-- its pivot is the middle of the tiled ground at floor height.
	local propKit = PropKit.new(FirstKnockWorld.KIT, "FirstKnock")
	local skirt = propKit.clone("FK_GroundSkirt", { "Ground" }, {})
	if skirt then
		skirt:PivotTo(CFrame.new(0, P, SKIRT_Z))
		skirt.Name = "FarGround"
		local ground = skirt:FindFirstChild("Ground") :: BasePart
		ground.CastShadow = false
		skirt.Parent = art
	else
		local far =
			part("TEMP_FarGround", Vector3.new(1400, 1, 1400), CFrame.new(0, P - 1.6, -95), temp)
		far.Color = Color3.fromRGB(20, 26, 26)
		far.CanQuery = false
		far:SetAttribute("TempArt", "far ground: FirstKnockKit.FK_GroundSkirt (Blender)")
	end
	for gx = -60, 60, 40 do
		for gz = 20, -260, -40 do
			local leafy = (gx // 40 + gz // 40) % 3 == 0
			local tile = kit(
				if leafy then "CS_Ground_B" else "CS_Ground_A",
				yawAt(gx, gz, ((gx + gz) // 40 % 4) * 90)
			)
			anchorNearSpawn(tile, gx, gz)
		end
	end

	-- Markers: the spawn and the pumpkin's home ---------------------------------------------------
	local spawn = part(
		"Spawn_Arrival",
		Vector3.new(4, 0.2, 4),
		CFrame.lookAt(v(Layout.SPAWN, 0.1), v(Layout.SPAWN, 0.1) + Vector3.new(0, 0, -1)),
		markers
	)
	marker(spawn)
	spawn:SetAttribute("MarkerId", "first_knock_arrival")
	spawn:SetAttribute("SpawnGroup", "ffa")
	spawn:SetAttribute("SpawnModes", "keep_the_pumpkin")
	spawn:AddTag("SpawnPoint")
	local home =
		part("PumpkinHome", Vector3.new(4, 0.2, 4), CFrame.new(v(Layout.PUMPKIN_HOME)), markers)
	marker(home)
	home:AddTag("PumpkinHome")
	home:SetAttribute("MarkerId", "first_knock_yard")

	-- Lanterns: a kit lamp post each (light from the night profile), lit by the client in order --
	local lanternSpec = environment and environment.lantern
	local function lantern(x: number, z: number, order: number, yaw: number, id: string)
		local frame = yawAt(x, z, yaw)
		local lamp = Instance.new("Model")
		lamp.Name = "Lamp_" .. id
		kit("CS_LampPost", frame, "CS_LampPost", nil, lamp)
		local collider =
			part("Collider", Vector3.new(1, 8.4, 1), frame * CFrame.new(0, 4.2, 0), lamp)
		invisible(collider)
		local holder = part(
			"Lantern",
			Vector3.new(0.9, 1, 0.9),
			frame * CFrame.new(KitPlacer.LAMP_LIGHT),
			lamp
		)
		marker(holder)
		holder:SetAttribute("IgniteOrder", order)
		holder:AddTag(FirstKnockWorld.LANTERN_TAG)
		holder:AddTag("CandleFlicker")
		if lanternSpec then
			MapEnvironment.light(lanternSpec, holder)
		end
		-- Streaming: the client lights the lane in order, so its lamps are always there.
		lamp.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		lamp.Parent = lamps
	end
	for i, point in Layout.LANTERNS do
		-- Kit lamps hang the lantern on local -X: toward the lane from either side.
		lantern(point.x, point.z, i, if point.x < 0 then 180 else 0, "Lane" .. i)
	end
	-- Lit from the start: the yard, the hall, the ring and the town gate.
	for i, spot in
		{
			{ -11, -74, 180 },
			{ 11, -74, 0 },
			{ -14, -104, 180 },
			{ 14, -104, 0 },
			{ -29, -112, 180 },
			{ 29, -112, 0 },
			{ -6, -157, 180 },
			{ 6, -157, 0 },
			{ -22, -166, 180 },
			{ 22, -166, 0 },
			{ -22, -182, 180 },
			{ 22, -182, 0 },
			{ -12, -193, 180 },
			{ 12, -193, 0 },
		}
	do
		lantern(spot[1], spot[2], 0, spot[3], "Path" .. i)
	end

	-- FirstKnockKit (Blender hero props; `propKit` above), each with a TEMP stand-in of the same names

	-- The eye slit's light, dark until the door answers (the client lights the slit and the light).
	local function slitGlow(slit: BasePart)
		local glow = Instance.new("PointLight")
		glow.Name = "SlitGlow"
		glow.Color = CANDLE
		glow.Range = 9
		glow.Brightness = 0
		glow.Shadows = false
		glow.Parent = slit
	end

	-- FK_KnockDoor: the frame stays as art; the leaf and the slit go into `leaves` (the client turns
	-- every part there about the leaf's `Hinge` attribute, a world CFrame with no rotation).
	local function knockDoorArt(leaves: Model, z: number): boolean
		local model = propKit.clone(
			FirstKnockWorld.GATE_ART.Door,
			{ "Frame", "Leaf", "PeepSlit" },
			{
				"Hinge",
			}
		)
		if not model then
			return false
		end
		-- The door's front (local -Z) faces the lane (+Z); its hinge lands on the lane's left (-X).
		model:PivotTo(CFrame.new(0, P, z) * CFrame.Angles(0, math.pi, 0))
		local leaf = model:FindFirstChild("Leaf") :: BasePart
		local slit = model:FindFirstChild("PeepSlit") :: BasePart
		local hinge = model:FindFirstChild("Hinge", true) :: Attachment
		leaf:SetAttribute("Hinge", CFrame.new(hinge.WorldPosition))
		PropKit.glow(slit, SLIT_DARK, false)
		slitGlow(slit)
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") and child.Name ~= "Frame" then
				child.Parent = leaves
			end
		end
		model.Name = "KnockDoor"
		MapVisuals.prepare(model, true)
		model.Parent = art
		return true
	end

	-- A two-leaf FirstKnockKit gate: each leaf becomes a LeftLeaf/RightLeaf model with the `Side`
	-- and `Hinge` attributes the client reads. Returns whether it was used and whether it brought
	-- its own frame (then no kit iron arch is placed).
	local function gateArt(id: string, leaves: Model, z: number): (boolean, boolean)
		local model = propKit.clone(
			FirstKnockWorld.GATE_ART[id],
			{ "LeafL", "LeafR" },
			{ "HingeL", "HingeR" }
		)
		if not model then
			return false, false
		end
		-- Front (local -Z) toward the arriving player (+Z).
		local centre = CFrame.new(0, P, z) * CFrame.Angles(0, math.pi, 0)
		model:PivotTo(centre)
		for _, pair in { { "LeafL", "HingeL" }, { "LeafR", "HingeR" } } do
			local leafPart = model:FindFirstChild(pair[1]) :: BasePart
			local hinge = model:FindFirstChild(pair[2], true) :: Attachment
			local at = hinge.WorldPosition
			local side = if at.X < centre.Position.X then -1 else 1
			local leaf = Instance.new("Model")
			leaf.Name = if side < 0 then "LeftLeaf" else "RightLeaf"
			leaf:SetAttribute("Side", side)
			leaf:SetAttribute("Hinge", CFrame.new(at))
			leafPart.Parent = leaf
			leaf.Parent = leaves
		end
		if model:FindFirstChild("Frame") then
			model.Name = "Gate_" .. id
			MapVisuals.prepare(model, false)
			model.Parent = art
			return true, true
		end
		model:Destroy()
		return true, false
	end

	-- Gates: art leaves (or TEMP leaves) in a kit iron arch or their own frame, one collider ------
	local gates: { [string]: Gate } = {}
	local function gate(id: string, z: number, width: number, height: number, door: boolean): Gate
		local leaves = Instance.new("Model")
		leaves.Name = "GateLeaves_" .. id
		leaves:SetAttribute("GateId", id)
		leaves:AddTag(FirstKnockWorld.GATE_TAG)
		local half = width / 2
		local fromArt, ownFrame = false, false
		if door then
			fromArt = knockDoorArt(leaves, z)
		else
			fromArt, ownFrame = gateArt(id, leaves, z)
			if not ownFrame then
				-- Scaled up so the default camera passes under the crown lantern, never through it.
				kit("CS_IronArch", yawAt(0, z, 0), "Arch_" .. id, { scale = 1.3 })
			end
		end
		local replacement = id
			.. " gate: FirstKnockKit."
			.. FirstKnockWorld.GATE_ART[id]
			.. " (Blender)"
		if not fromArt then
			leaves.Name = "TEMP_GateLeaves_" .. id
			leaves:SetAttribute("TempArt", string.sub(replacement, 1, 50)) -- string attributes stop at 50
		end
		if not fromArt and door then
			-- One wooden leaf hinged on the left, a knocker ring, a peep slit that lights up.
			local hinge = CFrame.new(-half, P, z)
			local leaf = tempPart(
				"Leaf",
				Vector3.new(width, height, 0.6),
				hinge * CFrame.new(half, height / 2, 0),
				WOOD,
				Enum.Material.Wood,
				leaves,
				replacement
			)
			leaf:SetAttribute("Hinge", hinge)
			for i = 1, 3 do
				tempPart(
					"Band",
					Vector3.new(width - 0.4, 0.35, 0.75),
					hinge * CFrame.new(half, height * (i / 4), 0),
					IRON,
					Enum.Material.Metal,
					leaves,
					replacement
				)
			end
			local knocker = tempPart(
				"Knocker",
				Vector3.new(0.3, 1.4, 1.4),
				hinge * CFrame.new(half, height * 0.55, 0.55) * CFrame.Angles(0, math.rad(90), 0),
				IRON,
				Enum.Material.Metal,
				leaves,
				replacement
			)
			knocker.Shape = Enum.PartType.Cylinder
			local slit = tempPart(
				"PeepSlit",
				Vector3.new(2.2, 0.35, 0.7),
				hinge * CFrame.new(half, height * 0.78, 0.05),
				SLIT_DARK,
				Enum.Material.SmoothPlastic,
				leaves,
				replacement
			)
			slitGlow(slit)
			-- The frame: two crooked posts and a lintel (the house walls hide the rest).
			for _, side in { -1, 1 } do
				tempPart(
					"Post",
					Vector3.new(1.2, height + 1.2, 1.2),
					CFrame.new(side * (half + 0.6), P + (height + 1.2) / 2, z)
						* CFrame.Angles(0, 0, math.rad(side * 1.5)),
					WOOD,
					Enum.Material.Wood,
					temp,
					replacement
				)
			end
			tempPart(
				"Lintel",
				Vector3.new(width + 3.2, 1.2, 1.4),
				CFrame.new(0, P + height + 0.8, z) * CFrame.Angles(0, 0, math.rad(-2.5)),
				WOOD,
				Enum.Material.Wood,
				temp,
				replacement
			)
		elseif not fromArt then
			for _, side in { -1, 1 } do
				local hinge = CFrame.new(side * half, P, z)
				local leaf = Instance.new("Model")
				leaf.Name = if side < 0 then "LeftLeaf" else "RightLeaf"
				leaf:SetAttribute("Side", side)
				leaf:SetAttribute("Hinge", hinge)
				local bars = math.max(3, math.floor(half / 0.9))
				for b = 1, bars do
					local x = -side * (b - 0.5) * (half / bars)
					local bar = tempPart(
						"Bar",
						Vector3.new(0.3, height - 0.6, 0.3),
						hinge * CFrame.new(x, (height - 0.6) / 2, 0),
						IRON,
						Enum.Material.Metal,
						leaf,
						replacement
					)
					bar.CastShadow = true
				end
				for _, y in { 1.2, height * 0.55, height - 1 } do
					tempPart(
						"Rail",
						Vector3.new(half, 0.35, 0.4),
						hinge * CFrame.new(-side * half / 2, y, 0),
						IRON,
						Enum.Material.Metal,
						leaf,
						replacement
					)
				end
				leaf.Parent = leaves
			end
		end
		-- Streaming: the client swings these leaves, so they are always there and arrive whole.
		leaves.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		leaves.Parent = gatesFolder
		local collider = part(
			"Collider_" .. id,
			Vector3.new(width, Layout.WALL_HEIGHT, 1.2),
			CFrame.new(0, P + Layout.WALL_HEIGHT / 2, z),
			colliders
		)
		invisible(collider)
		collider.CanQuery = false
		collider.CanTouch = false
		local made = { id = id, collider = collider, leaves = leaves }
		gates[id] = made
		return made
	end

	-- 0-1 The lane: picket fences on the bounds, houses behind them, the crooked sign -------------
	local lane = Layout.LANE
	local laneEdge = lane.halfWidth + 2
	wall(-laneEdge, lane.zFront, laneEdge, lane.zFront)
	wall(-laneEdge, lane.zFront, -laneEdge, Layout.DOOR.center.z)
	wall(laneEdge, lane.zFront, laneEdge, Layout.DOOR.center.z)
	for z = 6, -38, -8 do
		kit("CS_Path_Cobble", yawAt(0, z, 0), nil, { stretch = { 14 / 12, 1 } })
	end
	tiled("CS_Fence_Picket", -laneEdge, lane.zFront - 2, -laneEdge, Layout.DOOR.center.z + 1)
	tiled("CS_Fence_Picket", laneEdge, lane.zFront - 2, laneEdge, Layout.DOOR.center.z + 1)
	house("CS_House_D", -20, 4, -90)
	house("CS_House_E", -20, -16, -90)
	house("CS_House_F", -20, -35, -90)
	house("CS_House_G", 20, 4, 90)
	house("CS_House_H", 20, -16, 90)
	house("CS_House_C", 20, -35, 90)
	house("CS_House_K", 0, 30, 0)
	kit("CS_Mailbox", yawAt(-8, -9, 90))
	kit("CS_PorchClutter", yawAt(-10.5, -24, -90))
	kit("CS_Planter", yawAt(10.5, -4, 0))

	kit("CS_GrassClump", yawAt(5.5, 2, 0))
	kit("CS_Puddle", yawAt(2.5, -21, 15))
	local signAt = yawAt(Layout.SIGN.x, Layout.SIGN.z, 0)
	local signCollider =
		part("Collider_Sign", Vector3.new(1, 5, 1), signAt * CFrame.new(0, 2.5, 0), colliders)
	invisible(signCollider)
	-- The board model the client turns about its centre to show the notice (`Notice` part: the
	-- client writes "NEW MONSTER? KNOCK." on its front face).
	local board = Instance.new("Model")
	board.Name = "SignBoard"
	board:AddTag("FirstKnockSign")
	local signArt = propKit.clone("FK_KnockSign", { "Frame", "Board", "Notice" }, {})
	if signArt then
		-- FK_KnockSign: the post stays as art; the hanging board and its notice card turn.
		signArt:PivotTo(signAt)
		local plank = signArt:FindFirstChild("Board") :: BasePart
		local card = signArt:FindFirstChild("Notice") :: BasePart
		board:SetAttribute("Hinge", plank.CFrame * CFrame.new(0, plank.Size.Y / 2, 0))
		card:SetAttribute("Notice", true)
		plank.Parent = board
		card.Parent = board
		signArt.Name = "CrookedSign"
		MapVisuals.prepare(signArt, false)
		signArt.Parent = art
		board.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		board.Parent = art
	else
		kit("CS_Sign_Crooked", signAt, "CrookedSign")
		local hingeFrame = signAt * CFrame.new(KitPlacer.SIGN_HINGE)
		board:SetAttribute("Hinge", hingeFrame)
		-- The notice pinned to the back of the kit board's real bounds (matte card stock, so the
		-- lantern beside it never blows it out).
		local boardFrame, boardSize =
			hingeFrame * CFrame.new(-1.7, -0.8, 0), Vector3.new(3.4, 1.6, 0.3)
		if placer then
			local placed = placer.place("CS_Sign_Crooked_Board", hingeFrame, "Board", board)
			boardFrame, boardSize = placed:GetBoundingBox()
		end
		local thin = math.min(boardSize.X, boardSize.Y, boardSize.Z)
		local wide = math.max(boardSize.X, boardSize.Z)
		local notice = tempPart(
			"TEMP_SignNotice",
			Vector3.new(wide * 0.86, boardSize.Y * 0.74, 0.06),
			CFrame.new(boardFrame.Position) * CFrame.new(0, 0, -(thin / 2 + 0.05)),
			CARD,
			Enum.Material.Fabric,
			board,
			"sign board and notice: FirstKnockKit.FK_KnockSign (Blender)"
		)
		notice:SetAttribute("Notice", true)
		board.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		board.Parent = temp
	end

	-- 2 The knock door between two narrow houses; 3 the alley and the dash gate ------------------
	local door = Layout.DOOR
	local alley = Layout.DASH_CORRIDOR
	local doorHalf = door.width / 2
	wall(-laneEdge, door.center.z, -doorHalf - 0.6, door.center.z)
	wall(doorHalf + 0.6, door.center.z, laneEdge, door.center.z)
	gate("Door", door.center.z, door.width, door.height, true)
	house("CS_House_I", -10.6, door.center.z - 7.2, 180)
	house("CS_House_J", 11, door.center.z - 7.6, 180)
	wall(-alley.halfWidth, door.center.z, -alley.halfWidth, alley.zBack)
	wall(alley.halfWidth, door.center.z, alley.halfWidth, alley.zBack)
	for z = -50, -62, -8 do
		kit("CS_Path_Flag", yawAt(0, z, 0), nil, { stretch = { 8 / 12, 1 } })
	end
	local dash = Layout.DASH_GATE
	gate("Dash", dash.z, dash.width, dash.height, false)
	kit("CS_Barrel", yawAt(-3.4, -56, 20))
	kit("CS_CrateStack", yawAt(3.3, -53, -10))

	-- 4-7 The yard: the ring paving, a fence, hay and a scarecrow ---------------------------------
	local yard = Layout.YARD
	kit("CS_RingPaving", yawAt(yard.center.x, yard.center.z, 0))
	wall(-alley.halfWidth, alley.zBack, -alley.halfWidth, yard.center.z + yard.radius)
	wall(alley.halfWidth, alley.zBack, alley.halfWidth, yard.center.z + yard.radius)
	-- Gaps (angle, half-width): the alley in (+Z side, 90°) and the hall gate out (-Z, 270°).
	ringWall(yard.center, yard.radius + 1, { { 90, 5.2 }, { 270, 5.2 } })
	for i = 0, 11 do
		local a0, a1 = i / 12 * math.pi * 2, (i + 1) / 12 * math.pi * 2
		local mid = math.deg((a0 + a1) / 2)
		if math.abs(mid - 90) > 20 and math.abs(mid - 270) > 20 then
			local r = yard.radius + 1.5
			tiled(
				"CS_Fence_Picket",
				yard.center.x + math.cos(a0) * r,
				yard.center.z + math.sin(a0) * r,
				yard.center.x + math.cos(a1) * r,
				yard.center.z + math.sin(a1) * r
			)
		end
	end
	kit("CS_HayBales", yawAt(-24, -80, 30))
	kit("CS_HayMound", yawAt(30, -92, -20))
	kit("CS_Scarecrow", yawAt(-25, -96, 60))
	kit("CS_PumpkinCart", yawAt(25, -76, -40))
	kit("CS_PumpkinRow", yawAt(-23, -86, 90))
	kit("CS_Pumpkin_Cluster", yawAt(22, -102, 0))
	tree("CS_Tree_Dead", -30, -72, 40)
	tree("CS_Tree_Spiral", 34, -108, 200)

	-- 8-9 The Monster Hall: four narrow houses, a display monster on each porch ------------------
	local hall = Layout.HALL
	local hallGate = Layout.HALL_GATE
	gate("Hall", hallGate.z, hallGate.width, hallGate.height, false)
	wall(-hall.halfWidth, hall.zFront, -hallGate.width / 2 - 0.6, hall.zFront)
	wall(hallGate.width / 2 + 0.6, hall.zFront, hall.halfWidth, hall.zFront)
	wall(-hall.halfWidth, hall.zFront, -hall.halfWidth, hall.zBack)
	wall(hall.halfWidth, hall.zFront, hall.halfWidth, hall.zBack)
	local arenaGate = Layout.ARENA_GATE
	local arenaHalf = arenaGate.width / 2
	wall(-hall.halfWidth, arenaGate.z, -arenaHalf - 0.6, arenaGate.z)
	wall(arenaHalf + 0.6, arenaGate.z, hall.halfWidth, arenaGate.z)
	gate("Arena", arenaGate.z, arenaGate.width, arenaGate.height, false)
	kit("CS_PlazaPaving", yawAt(0, -129, 0), nil, { stretch = { 1.2, 0.8 } })
	local plinths: { [string]: CFrame } = {}
	local HOUSES = { "CS_House_I", "CS_House_J", "CS_House_J", "CS_House_I" }
	for i, display in Layout.DISPLAYS do
		house(HOUSES[i], display.plinth.x, display.plinth.z - 9.2, 180)
		local plinthFrame = CFrame.new(v(display.plinth, 0.6)) * CFrame.Angles(0, 0, math.rad(90))
		local plinthArt = propKit.clone("FK_Plinth", { "Plinth" }, {})
		if plinthArt then
			plinthArt.Name = "Plinth_" .. display.monster
			plinthArt:PivotTo(CFrame.new(v(display.plinth)))
			plinthArt.Parent = art
			-- The art is visual only: the display stands on the same invisible drum as before.
			local drum = part(
				"Collider_Plinth_" .. display.monster,
				Vector3.new(1.2, 6, 6),
				plinthFrame,
				colliders
			)
			drum.Shape = Enum.PartType.Cylinder
			invisible(drum)
			drum.CanQuery = false
			drum.CanTouch = false
		else
			local plinth = tempPart(
				"TEMP_Plinth_" .. display.monster,
				Vector3.new(1.2, 6, 6),
				plinthFrame,
				STONE,
				Enum.Material.Slate,
				temp,
				"display plinth: FirstKnockKit.FK_Plinth (Blender)"
			)
			plinth.Shape = Enum.PartType.Cylinder
			plinth.CanCollide = true
		end
		-- The name board: the client writes the monster's name on the tagged face.
		local boardFrame = CFrame.new(display.plinth.x, P + 9.6, display.plinth.z - 1.6)
			* CFrame.Angles(0, math.rad(180), math.rad((i % 2 == 0) and 2 or -2))
		local boardModel = propKit.clone("FK_NameBoard", { "Frame", "Face" }, {})
		local nameBoard: BasePart
		if boardModel then
			boardModel:PivotTo(boardFrame)
			nameBoard = boardModel:FindFirstChild("Face") :: BasePart
		else
			boardModel = Instance.new("Model")
			nameBoard = tempPart(
				"TEMP_NameBoard_" .. display.monster,
				Vector3.new(7.5, 2.2, 0.3),
				boardFrame,
				WOOD,
				Enum.Material.Wood,
				boardModel :: Model,
				"display name board: FirstKnockKit.FK_NameBoard (Blender)"
			)
		end
		local displayBoard = boardModel :: Model
		nameBoard:SetAttribute("Monster", display.monster)
		nameBoard:AddTag(FirstKnockWorld.DISPLAY_TAG)
		displayBoard.Name = "Board_" .. display.monster
		displayBoard.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		displayBoard.Parent = if nameBoard:GetAttribute("TempArt") ~= nil then temp else art
		local mat = part(
			"ChoiceMat_" .. display.monster,
			Vector3.new(Layout.CHOOSE_RADIUS * 2, 0.2, Layout.CHOOSE_RADIUS * 2),
			CFrame.new(v(display.mat, 0.1)),
			markers
		)
		marker(mat)
		mat:SetAttribute("Monster", display.monster)
		plinths[display.monster] = CFrame.new(v(display.plinth, 1.2))
			* CFrame.Angles(0, math.rad(display.facing), 0)
		local light = Instance.new("PointLight")
		light.Color = CANDLE
		light.Range = 14
		light.Brightness = 0.9
		light.Shadows = false
		light.Parent = nameBoard
	end
	kit("CS_Bench_Curl", yawAt(-16, -118, 0))
	kit("CS_Bench_Curl", yawAt(16, -118, 0))

	-- 10 The ring and the bell -------------------------------------------------------------------
	local arena = Layout.ARENA
	kit("CS_RingPaving", yawAt(arena.center.x, arena.center.z, 45))
	wall(-arenaHalf - 0.6, arenaGate.z, -arenaHalf - 0.6, arena.center.z + arena.radius)
	wall(arenaHalf + 0.6, arenaGate.z, arenaHalf + 0.6, arena.center.z + arena.radius)
	ringWall(arena.center, arena.radius + 1, { { 90, 4.6 }, { 270, 6.4 } })
	for i = 0, 11 do
		local a0, a1 = i / 12 * math.pi * 2, (i + 1) / 12 * math.pi * 2
		local mid = math.deg((a0 + a1) / 2)
		if math.abs(mid - 90) > 20 and math.abs(mid - 270) > 20 then
			local r = arena.radius + 1.5
			tiled(
				"CS_Fence_Iron2",
				arena.center.x + math.cos(a0) * r,
				arena.center.z + math.sin(a0) * r,
				arena.center.x + math.cos(a1) * r,
				arena.center.z + math.sin(a1) * r
			)
		end
	end
	kit("CS_BellTower2", yawAt(Layout.BELL.x, Layout.BELL.z, -90), "BellTower")
	local bellTop =
		part("BellTop", Vector3.one, CFrame.new(Layout.BELL.x, P + 40, Layout.BELL.z), markers)
	marker(bellTop)
	local bellLight = Instance.new("PointLight")
	bellLight.Name = "BellGlow"
	bellLight.Color = CANDLE
	bellLight.Range = 30
	bellLight.Brightness = 0
	bellLight.Shadows = false
	bellLight.Parent = bellTop
	-- The hero bell on its own frame beside the ring, facing it: the client swings it when the
	-- final test ends (no TEMP stand-in: the kit tower carries a bell of its own).
	local heroBell = propKit.clone("FK_HeroBell", { "Frame", "Yoke", "Bell" }, { "Axle" })
	if heroBell then
		local stand = Layout.BELL_STAND
		heroBell:PivotTo(
			CFrame.lookAt(
				Vector3.new(stand.x, P, stand.z),
				Vector3.new(arena.center.x, P, arena.center.z)
			)
		)
		heroBell.Name = "HeroBell"
		heroBell:AddTag(FirstKnockWorld.BELL_TAG)
		heroBell.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		heroBell.Parent = art
	end
	kit("CS_Gravestone_A", yawAt(28, -165, 0))
	kit("CS_Gravestone_C", yawAt(31, -172, 10))
	kit("CS_Tree_Snag", yawAt(28, -186, 70))

	-- 11-12 The town gate and the town beyond it -------------------------------------------------
	local exit = Layout.EXIT_GATE
	local exitHalf = exit.width / 2
	wall(-exitHalf - 0.6, arena.center.z - arena.radius, -exitHalf - 0.6, exit.z)
	wall(exitHalf + 0.6, arena.center.z - arena.radius, exitHalf + 0.6, exit.z)
	gate("Exit", exit.z, exit.width, exit.height, false)
	wall(-exitHalf - 0.6, exit.z, -exitHalf - 0.6, exit.z - 14)
	wall(exitHalf + 0.6, exit.z, exitHalf + 0.6, exit.z - 14)
	wall(-exitHalf - 0.6, exit.z - 14, exitHalf + 0.6, exit.z - 14)
	for z = -204, -228, -8 do
		kit("CS_Path_Cobble", yawAt(0, z, 0))
	end
	-- The town glimpsed through the gate (out of reach).
	house("CS_House_A", -22, -232, 180)
	house("CS_House_Store", 0, -246, 180)
	house("CS_House_B", 22, -232, 180)
	kit("CS_StringLights", yawAt(0, -224, 0), nil, { stretch = { 2.2, 1 } })
	kit("CS_LampDouble", yawAt(-8, -218, 0))
	kit("CS_LampDouble", yawAt(8, -218, 180))

	-- The woods around everything (visual) --------------------------------------------------------
	for k = 0, 21 do
		local a = k / 22 * math.pi * 2
		local x, z = math.cos(a) * 72, -110 + math.sin(a) * 150
		kit("CS_WoodsBackdrop", yawAt(x, z, -(math.deg(a) + 90)), nil, { scale = 1.15 })
	end
	for i, spot in
		{
			{ -34, -30, "CS_Tree_Pine" },
			{ 36, -58, "CS_Tree_Broad" },
			{ -44, -130, "CS_Tree_Pine" },
			{ 44, -140, "CS_Tree_Broad" },
			{ -36, -200, "CS_Tree_Broad" },
			{ 36, -205, "CS_Tree_Pine" },
			{ -40, 14, "CS_Tree_Dead" },
			{ 38, 18, "CS_Tree_Pine" },
		}
	do
		tree(spot[3], spot[1], spot[2], i * 67)
	end

	map:SetAttribute(FirstKnockWorld.ARRIVAL_COUNT, anchorCount)
	map.Parent = workspace
	for name, value in
		{
			Stage = "ARRIVAL",
			Door = "closed", -- closed | answering | open
			DoorAnsweredAt = 0,
			Dash = "open", -- DashGate phase
			DashChangedAt = 0,
			DashClosesAt = 0,
			Hall = "closed",
			Arena = "closed",
			Exit = "closed",
			SignFlipped = false,
			BellAt = 0,
			FinalEndsAt = 0,
		} :: { [string]: any }
	do
		state:SetAttribute(name, value)
	end
	print(
		string.format(
			"[FirstKnock] world built: %d kit pieces, %d walls, %d TEMP pieces, kits %s, FirstKnockKit %s",
			kitCount,
			wallCount,
			PropKit.countTemp(map),
			if placer then "present" else "MISSING",
			if propKit.present then "present" else "missing (TEMP props)"
		)
	)
	return { map = map, state = state, gates = gates, plinths = plinths, bellTop = bellTop }
end

-- Switches a gate's collider (the client animates the leaves from the published state).
function FirstKnockWorld.setGate(world: World, id: string, open: boolean)
	local found = world.gates[id]
	if found then
		found.collider.CanCollide = not open
	end
end

return FirstKnockWorld
