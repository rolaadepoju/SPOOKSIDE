--!strict
-- DEV ONLY: assembles the Crooked Suburb (workspace.Map) for crooked-suburb.project.json from the
-- production layout data (Shared/Maps/CrookedSuburb/Layout) and the imported Blender kit
-- (ServerStorage.MapKit, RolaWorks-owned meshes sharing one SurfaceAppearance atlas).
--
-- Collision and art stay separate: every layout box is an invisible collider, and the kit mesh
-- named by the box sits on it as visual only (Server/Maps/MapVisuals). Pieces the kit does not
-- cover yet (ground, paths, the tower terrace and the hay mound) stay visible greybox named
-- TEMP_*. The markers it writes are the production conventions (Server/Maps/MapMarkers).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapContent = require(Shared:WaitForChild("Maps"):WaitForChild("MapContent"))
local MapLayout = require(Shared.Maps.MapLayout)
local MapVisuals = require(
	ServerScriptService:WaitForChild("Server"):WaitForChild("Maps"):WaitForChild("MapVisuals")
)

local content = MapContent.get("crooked_suburb")
assert(content and content.layout and content.environment, "crooked_suburb content missing")
local layout = content.layout :: MapLayout.Layout
local environment = content.environment :: { [string]: any }
local kit = ServerStorage:WaitForChild("MapKit")

-- Kit pieces big enough to stand between the camera and a player (see MapVisuals).
local OCCLUDERS = {
	CS_House_A = true,
	CS_House_B = true,
	CS_BellTower = true,
	CS_Crypt = true,
	CS_WoodsGate = true,
	CS_Tree_Spiral = true,
}
-- Segment length (studs) of kit pieces that tile along a box's long axis.
local TILES = { CS_Fence_Iron = 8, CS_Fence_Picket = 8, CS_Hedge_Curl = 11.65 }
-- Sockets in kit-local studs (Blender sockets in Roblox axes: x = -x, y = z, z = y).
local LAMP_LIGHT = Vector3.new(-0.95, 7.15, 0)
local SIGN_HINGE = Vector3.new(-1.5, 4.2, 0)
local OBJECTIVE_LIGHT = Vector3.new(0, 4, 0)

-- Greybox palette (art-bible §5 world palette) for what the kit does not cover yet. Kept darker
-- than the kit's lightest swatches: under the lantern pools a lighter greybox washed to pale
-- lavender and out-shone the art (Studio review).
local PALETTE = {
	ground = Color3.fromRGB(38, 34, 50),
	lane = Color3.fromRGB(66, 62, 80),
	plaza = Color3.fromRGB(80, 74, 88),
	walkable = Color3.fromRGB(88, 78, 74),
	solid = Color3.fromRGB(74, 58, 96),
}

local function v3(p: MapLayout.Point): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

MapVisuals.registerGroups()

local map = Instance.new("Model")
map.Name = "Map"
map:SetAttribute("MapId", layout.mapId)
map:SetAttribute("Stage", "artImport")
map:SetAttribute("FloorY", layout.floorY)
map:SetAttribute("OutOfBoundsDepth", layout.oobDepth)
map:SetAttribute("SpawnProtectRadius", layout.protectRadius)
map:SetAttribute("DevMinPlayers", 1) -- solo Studio tests
map:SetAttribute("DevLiveSeconds", 120) -- time to walk the routes in Studio

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = map
	return f
end
local greybox = folder("Greybox")
local colliders = folder("Colliders")
local art = folder("Art")
local markers = folder("Markers")
local cameras = folder("Cameras")
local lamps = folder("Lanterns")

local function part(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	parent: Instance
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

-- A kit model with its pivot (base centre) at `cframe`, visual only.
local function place(asset: string, cframe: CFrame, name: string, parent: Instance, scale: number?)
	local template = kit:FindFirstChild(asset)
	assert(template and template:IsA("Model"), "kit asset missing from MapKit: " .. asset)
	local model = template:Clone()
	model.Name = name
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	model:PivotTo(cframe)
	MapVisuals.prepare(model, OCCLUDERS[asset] == true)
	model:SetAttribute("KitAsset", asset)
	model.Parent = parent
	return model
end

-- Fences and hedges: whole segments along the box's long axis, stretched by at most a few
-- percent to fill it exactly.
local function placeTiled(asset: string, base: CFrame, size: Vector3, id: string)
	local alongX = size.X >= size.Z
	local length = if alongX then size.X else size.Z
	local count = math.max(1, math.floor(length / TILES[asset] + 0.5))
	local step = length / count
	local turn = if alongX then CFrame.identity else CFrame.Angles(0, math.rad(90), 0)
	for i = 1, count do
		local offset = (i - 0.5) * step - length / 2
		local at = base
			* (if alongX then CFrame.new(offset, 0, 0) else CFrame.new(0, 0, offset))
			* turn
		local model = place(asset, at, string.format("%s_%s_%d", asset, id, i), art)
		local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
		if mesh then
			local stretch = step / mesh.Size.X
			local pivot = mesh:GetPivot()
			mesh.Size = Vector3.new(mesh.Size.X * stretch, mesh.Size.Y, mesh.Size.Z)
			mesh:PivotTo(pivot)
		end
	end
end

-- Ground and lanes (greybox: the kit has no ground or path pieces yet) -----------------------
local floor = part(
	"TEMP_Ground",
	Vector3.new(240, 2, 240),
	CFrame.new(0, layout.floorY - 1, 0),
	PALETTE.ground,
	greybox
)
map.PrimaryPart = floor
-- Dark ground to the horizon (the woods fill it; never an empty void under the haze).
local farGround = part(
	"TEMP_FarGround",
	Vector3.new(2048, 1, 2048),
	CFrame.new(0, layout.floorY - 1.6, 0),
	Color3.fromRGB(30, 26, 40),
	greybox
)
farGround.CanQuery = false
local function disc(name: string, radius: number, height: number, color: Color3)
	local d = part(
		name,
		Vector3.new(0.1, radius * 2, radius * 2),
		CFrame.new(0, layout.floorY + height, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		greybox
	)
	d.Shape = Enum.PartType.Cylinder
	d.CanCollide = false
end
disc("TEMP_RingStreet", 38, 0.02, PALETTE.lane)
disc("TEMP_PlazaCobbles", 22, 0.04, PALETTE.plaza)
for _, lane in layout.lanes do
	if lane.id ~= "inner_ring" then
		for i = 1, #lane.points - 1 do
			local a, b = v3(lane.points[i]), v3(lane.points[i + 1])
			a = Vector3.new(a.X, layout.floorY, a.Z)
			b = Vector3.new(b.X, layout.floorY, b.Z)
			local length = (b - a).Magnitude
			if length > 0.5 then
				local strip = part(
					string.format("TEMP_Lane_%s_%d", lane.id, i),
					Vector3.new(lane.width, 0.06, length + lane.width * 0.5),
					CFrame.lookAt(
						(a + b) / 2 + Vector3.new(0, 0.03, 0),
						b + Vector3.new(0, 0.03, 0)
					),
					PALETTE.lane,
					greybox
				)
				strip.CanCollide = false
			end
		end
	end
end

-- Layout boxes: invisible colliders carrying kit art, or greybox ------------------------------
for _, box in layout.boxes do
	local yaw = CFrame.Angles(0, math.rad(box.yaw or 0), 0)
	local cframe = CFrame.new(v3(box.center)) * yaw
	local size = v3(box.size)
	local isGreybox = box.asset == nil and box.partOf == nil and box.kind ~= "boundary"
	local name = if isGreybox
		then string.format("TEMP_%s_%s", box.kind, box.id)
		else "Collider_" .. box.id
	local parent = if isGreybox then greybox else colliders
	local p: BasePart
	if box.kind == "ramp" then
		local wedge = Instance.new("WedgePart")
		wedge.Name = name
		wedge.Anchored = true
		wedge.Size = size
		wedge.CFrame = cframe
		wedge.Color = PALETTE.walkable
		wedge.Material = Enum.Material.SmoothPlastic
		wedge.Parent = parent
		p = wedge
	elseif box.shape == "cylinder" then
		p = part(
			name,
			Vector3.new(size.Y, size.X, size.Z),
			cframe * CFrame.Angles(0, 0, math.rad(90)),
			PALETTE.walkable,
			parent
		)
		p.Shape = Enum.PartType.Cylinder
	else
		p = part(name, size, cframe, PALETTE.solid, parent)
	end
	p:SetAttribute("LayoutId", box.id)
	if not isGreybox then
		hide(p)
	end
	if box.kind == "decor" then
		p.CanCollide = false
		p.CanQuery = false
	elseif box.kind == "boundary" then
		p.CanQuery = false
	end

	local asset = box.asset
	if asset then
		local base = CFrame.new(box.center.x, box.center.y - box.size.y / 2, box.center.z) * yaw
		if TILES[asset] then
			placeTiled(asset, base, size, box.id)
		else
			local model = place(asset, base, string.format("%s_%s", asset, box.id), art, box.scale)
			if asset == "CS_Sign_Crooked" then
				-- The hanging board sways gently on the client (Presentation/Ambient).
				local board =
					place("CS_Sign_Crooked_Board", base * CFrame.new(SIGN_HINGE), "Board", model)
				local boardMesh = board:FindFirstChildWhichIsA("MeshPart", true)
				if boardMesh then
					boardMesh:AddTag("AmbientSway")
				end
			end
		end
	end
end

-- Objective: the shrine's pumpkin home and its own warm light ----------------------------------
local home = part(
	"PumpkinHome",
	Vector3.new(4, 0.2, 4),
	CFrame.new(v3(layout.objective.position)),
	PALETTE.walkable,
	markers
)
hide(home)
home.CanCollide = false
home.CanQuery = false
home:AddTag("PumpkinHome")
home:SetAttribute("MarkerId", layout.objective.id)
local glow =
	part("ShrineLight", Vector3.one, CFrame.new(OBJECTIVE_LIGHT), PALETTE.walkable, markers)
hide(glow)
glow.CanCollide = false
glow.CanQuery = false
glow:AddTag("ObjectiveLight")
local objectiveLight = Instance.new("PointLight")
local spec = environment.objectiveLight
objectiveLight.Color = rgb(spec.Color)
objectiveLight.Range = spec.Range
objectiveLight.Brightness = spec.Brightness
objectiveLight.Shadows = false
objectiveLight.Parent = glow

-- Spawns ---------------------------------------------------------------------------------------
for _, spawn in layout.spawns do
	local position = v3(spawn.position) + Vector3.new(0, 0.1, 0)
	local marker = part(
		"Spawn_" .. spawn.id,
		Vector3.new(4, 0.2, 4),
		CFrame.lookAt(position, position + Vector3.new(spawn.facing.x, 0, spawn.facing.z)),
		PALETTE.lane,
		markers
	)
	hide(marker)
	marker.CanCollide = false
	marker.CanQuery = false
	marker:SetAttribute("MarkerId", spawn.id)
	marker:SetAttribute("SpawnGroup", spawn.group)
	marker:SetAttribute("SpawnModes", "keep_the_pumpkin")
	marker:SetAttribute("District", spawn.district)
	marker:SetAttribute("Wing", spawn.wing)
	marker:AddTag("SpawnPoint")
end

-- Lanterns: a kit lamp post per lantern, its lantern hung toward the plaza --------------------
for _, lantern in layout.lanterns do
	local base = v3(lantern.position)
	-- Kit lamps hang the lantern on local -X; turn that toward the map centre.
	local frame = CFrame.new(base) * CFrame.Angles(0, math.atan2(-base.Z, base.X), 0)
	local lamp = Instance.new("Model")
	lamp.Name = "Lamp_" .. lantern.id
	place("CS_LampPost", frame, "CS_LampPost", lamp)
	local collider =
		part("Collider", Vector3.new(1, 8.4, 1), frame * CFrame.new(0, 4.2, 0), PALETTE.solid, lamp)
	hide(collider)
	local holder = part(
		"Lantern",
		Vector3.new(0.9, 1, 0.9),
		frame * CFrame.new(LAMP_LIGHT),
		PALETTE.solid,
		lamp
	)
	hide(holder)
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder:SetAttribute("MarkerId", lantern.id)
	holder:SetAttribute("IgniteOrder", lantern.igniteOrder)
	holder:AddTag("MapLantern")
	holder:AddTag("CandleFlicker")
	local light = Instance.new("PointLight")
	local l = environment.lantern
	light.Color = rgb(l.Color)
	light.Range = l.Range
	light.Brightness = l.Brightness
	light.Shadows = l.Shadows == true
	light.Parent = holder
	lamp.Parent = lamps
end

-- Camera markers --------------------------------------------------------------------------------
for _, camera in layout.cameras do
	local marker = part(
		"Camera_" .. camera.id,
		Vector3.new(1, 1, 2),
		CFrame.lookAt(v3(camera.position), v3(camera.lookAt)),
		PALETTE.lane,
		cameras
	)
	hide(marker)
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker:SetAttribute("MarkerId", camera.id)
	marker:SetAttribute("Fov", camera.fov or 70)
	marker:AddTag("CameraMarker")
end

map.Parent = workspace
print(
	string.format(
		"[CrookedSuburb] map: %d kit models, %d colliders, %d greybox, %d spawns, %d lamps, %d cams",
		#art:GetChildren() + #lamps:GetChildren(),
		#colliders:GetChildren(),
		#greybox:GetChildren(),
		#layout.spawns,
		#layout.lanterns,
		#layout.cameras
	)
)
