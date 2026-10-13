--!strict
-- DEV ONLY: builds the Crooked Suburb BLOCKOUT (workspace.Map) from the production layout data
-- (Shared/Maps/CrookedSuburb/Layout) for crooked-suburb.project.json. Everything visible here is a
-- TEMPORARY proxy: each part is named TEMP_<asset>_<id> and carries `ReplacedBy` = the Blender kit
-- asset that replaces it (art-bible §17: code-built geometry is never final art). The markers it
-- writes are the production conventions (Server/Maps/MapMarkers), so an imported map is assembled
-- by swapping proxies for kit meshes and keeping the markers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapContent = require(Shared:WaitForChild("Maps"):WaitForChild("MapContent"))
local MapLayout = require(Shared.Maps.MapLayout)

local content = MapContent.get("crooked_suburb")
assert(content and content.layout and content.environment, "crooked_suburb content missing")
local layout = content.layout :: MapLayout.Layout
local environment = content.environment :: { [string]: any }

-- Blockout palette (art-bible §5 world palette): dark map edges, lighter play lanes.
local PALETTE = {
	ground = Color3.fromRGB(46, 42, 62),
	lane = Color3.fromRGB(104, 98, 124),
	plaza = Color3.fromRGB(128, 118, 138),
	solid = Color3.fromRGB(74, 58, 96),
	house = Color3.fromRGB(72, 66, 96),
	tower = Color3.fromRGB(64, 84, 104),
	cover = Color3.fromRGB(58, 74, 86),
	walkable = Color3.fromRGB(116, 104, 96),
	decor = Color3.fromRGB(112, 92, 78), -- muted: glowing orange is reserved for the objective
	tree = Color3.fromRGB(40, 58, 60),
	spawn = Color3.fromRGB(80, 160, 150),
	lamp = Color3.fromRGB(230, 214, 180),
}

local function v3(p: MapLayout.Point): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local map = Instance.new("Model")
map.Name = "Map"
map:SetAttribute("MapId", layout.mapId)
map:SetAttribute("Stage", "blockout")
map:SetAttribute("FloorY", layout.floorY)
map:SetAttribute("OutOfBoundsDepth", layout.oobDepth)
map:SetAttribute("SpawnProtectRadius", layout.protectRadius)
map:SetAttribute("DevMinPlayers", 1) -- solo Studio tests
map:SetAttribute("DevLiveSeconds", 60)

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = map
	return f
end
local geometry = folder("Blockout")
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

local function proxyColor(box: MapLayout.Box): Color3
	local asset = box.asset or ""
	if string.find(asset, "House") then
		return PALETTE.house
	elseif string.find(asset, "Tower") then
		return PALETTE.tower
	elseif string.find(asset, "Tree") then
		return PALETTE.tree
	end
	return (PALETTE :: any)[box.kind] or PALETTE.solid
end

-- Ground and lanes -----------------------------------------------------------------------------
local floor = part(
	"TEMP_Ground",
	Vector3.new(240, 2, 240),
	CFrame.new(0, layout.floorY - 1, 0),
	PALETTE.ground,
	geometry
)
map.PrimaryPart = floor
-- Dark ground to the horizon (the woods will fill it; never an empty void under the haze).
local farGround = part(
	"TEMP_FarGround",
	Vector3.new(2048, 1, 2048),
	CFrame.new(0, layout.floorY - 1.6, 0),
	Color3.fromRGB(30, 26, 40),
	geometry
)
farGround.CanQuery = false
local function disc(name: string, radius: number, height: number, color: Color3)
	local d = part(
		name,
		Vector3.new(0.1, radius * 2, radius * 2),
		CFrame.new(0, layout.floorY + height, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		geometry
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
					geometry
				)
				strip.CanCollide = false
			end
		end
	end
end

-- Proxies ---------------------------------------------------------------------------------------
for _, box in layout.boxes do
	local cframe = CFrame.new(v3(box.center)) * CFrame.Angles(0, math.rad(box.yaw or 0), 0)
	local name = string.format("TEMP_%s_%s", box.asset or box.kind, box.id)
	local p: BasePart
	if box.kind == "ramp" then
		local wedge = Instance.new("WedgePart")
		wedge.Name = name
		wedge.Anchored = true
		wedge.Size = v3(box.size)
		wedge.CFrame = cframe
		wedge.Color = PALETTE.walkable
		wedge.Material = Enum.Material.SmoothPlastic
		wedge.Parent = geometry
		p = wedge
	elseif box.shape == "cylinder" then
		p = part(
			name,
			Vector3.new(box.size.y, box.size.x, box.size.z),
			cframe * CFrame.Angles(0, 0, math.rad(90)),
			proxyColor(box),
			geometry
		)
		p.Shape = Enum.PartType.Cylinder
	else
		p = part(name, v3(box.size), cframe, proxyColor(box), geometry)
	end
	p:SetAttribute("Proxy", true)
	p:SetAttribute("LayoutId", box.id)
	if box.asset then
		p:SetAttribute("ReplacedBy", box.asset)
	end
	if box.kind == "decor" then
		p.CanCollide = false
		p.CanQuery = false
	elseif box.kind == "boundary" then
		p.Transparency = 1
		p.CanQuery = false
	end
	if box.asset == "CS_Sign_Crooked" then
		-- The hanging board sways gently (Presentation/Ambient).
		local board = part(
			"TEMP_SignBoard_" .. box.id,
			Vector3.new(3.4, 1.4, 0.3),
			cframe * CFrame.new(1.4, 1.6, 0),
			PALETTE.lamp,
			p
		)
		board.CanCollide = false
		board:AddTag("AmbientSway")
	end
end

-- Objective: the shrine's pumpkin home and its own warm light ----------------------------------
local home = part(
	"PumpkinHome",
	Vector3.new(4, 0.2, 4),
	CFrame.new(v3(layout.objective.position)),
	PALETTE.decor,
	markers
)
home.Transparency = 1
home.CanCollide = false
home.CanQuery = false
home:AddTag("PumpkinHome")
home:SetAttribute("MarkerId", layout.objective.id)
local glow = part("TEMP_ShrineLight", Vector3.one, CFrame.new(0, 4, 0), PALETTE.decor, markers)
glow.Transparency = 1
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
		PALETTE.spawn,
		markers
	)
	marker.Transparency = 0.6
	marker.CanCollide = false
	marker.CanQuery = false
	marker:SetAttribute("MarkerId", spawn.id)
	marker:SetAttribute("SpawnGroup", spawn.group)
	marker:SetAttribute("SpawnModes", "keep_the_pumpkin")
	marker:SetAttribute("District", spawn.district)
	marker:SetAttribute("Wing", spawn.wing)
	marker:AddTag("SpawnPoint")
end

-- Lanterns (lamp-post proxies for CS_LampPost; light pools for the lighting pass) -------------
for _, lantern in layout.lanterns do
	local base = v3(lantern.position)
	local post = part(
		"TEMP_CS_LampPost_" .. lantern.id,
		Vector3.new(0.8, 9, 0.8),
		CFrame.new(base + Vector3.new(0, 4.5, 0)),
		PALETTE.tower,
		lamps
	)
	post:SetAttribute("Proxy", true)
	post:SetAttribute("ReplacedBy", "CS_LampPost")
	local head = part(
		"Lantern",
		Vector3.new(1.4, 1.6, 1.4),
		CFrame.new(base + Vector3.new(0.9, 8.6, 0)),
		PALETTE.lamp,
		post
	)
	head.CanCollide = false
	head.Material = Enum.Material.Glass
	head.Transparency = 0.25
	head:SetAttribute("MarkerId", lantern.id)
	head:SetAttribute("IgniteOrder", lantern.igniteOrder)
	head:AddTag("MapLantern")
	head:AddTag("CandleFlicker")
	local light = Instance.new("PointLight")
	local l = environment.lantern
	light.Color = rgb(l.Color)
	light.Range = l.Range
	light.Brightness = l.Brightness
	light.Shadows = l.Shadows == true
	light.Parent = head
end

-- Camera markers --------------------------------------------------------------------------------
for _, camera in layout.cameras do
	local marker = part(
		"Camera_" .. camera.id,
		Vector3.new(1, 1, 2),
		CFrame.lookAt(v3(camera.position), v3(camera.lookAt)),
		PALETTE.spawn,
		cameras
	)
	marker.Transparency = 1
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
		"[CrookedSuburb] blockout built: %d proxies, %d spawns, %d lanterns, %d cameras",
		#geometry:GetChildren(),
		#layout.spawns,
		#layout.lanterns,
		#layout.cameras
	)
)
