--!strict
-- Builds a production map (workspace.Map) from its shared content data and the imported Blender
-- kits. Match servers build the map their reservation names (Systems/GameplaySystem); a Hub builds
-- its public Casual map far from the plaza with `offset` (Casual/HubCasualHost); test places call it
-- with `dev = true` (solo start, a longer Live for walking the routes). One builder serves every
-- host: the offset moves the whole finished map, markers included, before it is parented.
--
-- Crooked Suburb: the layout and dressing data (Shared/Maps/CrookedSuburb: Layout, Dressing) over
-- the imported kits (ServerStorage.MapKit pass 1, ServerStorage.MapKit2 pass 2: RolaWorks-owned
-- meshes, one shared SurfaceAppearance atlas per pass). Collision and art stay separate: every
-- layout box is an invisible collider with its kit mesh on it as visual only (Maps/MapVisuals); set
-- dressing, ground art and the woods are visual placements, a few with simple invisible colliders.
-- The floor is an invisible flat collider under the authored ground. Markers follow the production
-- conventions (Maps/MapMarkers). Known placeholder: TEMP_FarGround, a dark plane past the woods.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local MapContent = require(Shared.Maps.MapContent)
local MapLayout = require(Shared.Maps.MapLayout)
local MapVisuals = require(script.Parent.MapVisuals)

local MapLoader = {}

-- Kit pieces big enough to stand between the camera and a player (see MapVisuals).
local OCCLUDERS: { [string]: boolean } = {
	CS_House_A = true,
	CS_House_B = true,
	CS_Crypt = true,
	CS_Tree_Spiral = true,
	CS_BellTower2 = true,
	CS_WoodsGate2 = true,
	CS_Terrace = true,
	CS_HayMound = true,
	CS_Tree_Pine = true,
	CS_Tree_Broad = true,
	CS_Tree_Dead = true,
	CS_Tree_Snag = true,
}
-- Segment length (studs) of kit pieces that tile along a box's long axis.
local TILES = { CS_Fence_Iron = 8, CS_Fence_Iron2 = 8, CS_Fence_Picket = 8, CS_Hedge_Curl = 11.65 }
-- Flat or small pieces that never need to cast a moon shadow (the shadow pass is the expensive
-- one with ShadowMap; ground, paths and scatter only receive shadows).
local NO_SHADOW: { [string]: boolean } = {
	CS_PlazaPaving = true,
	CS_RingPaving = true,
	CS_Path_Cobble = true,
	CS_Path_Flag = true,
	CS_Path_Dirt = true,
	CS_Ground_A = true,
	CS_Ground_B = true,
	CS_GrassClump = true,
	CS_LeafPile = true,
	CS_Roots = true,
	CS_StonePatch = true,
	CS_Mushrooms = true,
	CS_Puddle = true,
	CS_Undergrowth = true,
	CS_Rocks = true,
	CS_PumpkinRow = true,
	CS_Pumpkin_Cluster = true,
	CS_GraveMound = true,
	CS_WoodsBackdrop = true,
}
-- Sockets in kit-local studs (Blender sockets in Roblox axes: x = -x, y = z, z = y).
local LAMP_LIGHT = Vector3.new(-0.95, 7.15, 0)
local SIGN_HINGE = Vector3.new(-1.5, 4.2, 0)
local OBJECTIVE_LIGHT = Vector3.new(0, 4, 0)
-- Pass-1 chimney tops (pass-2 houses carry ChimneyTop sockets in Kit.luau).
local PASS1_CHIMNEYS: { [string]: Vector3 } = {
	CS_House_A = Vector3.new(-5.1, 26.9, 2.7),
	CS_House_B = Vector3.new(-4.1, 27.9, 3.2),
}
-- Subtle per-instance SurfaceAppearance tints (within the palette) so a repeated mesh never
-- reads identically: neutral, cool moonlit, warm candlelit, mossy.
local TINTS = {
	Color3.new(1, 1, 1),
	Color3.new(0.92, 0.95, 1),
	Color3.new(1, 0.94, 0.9),
	Color3.new(0.94, 1, 0.95),
	Color3.new(0.96, 0.92, 0.98),
}

-- Per-asset SurfaceAppearance multipliers from the Studio review: the ground stays a dark moonlit
-- green (not a lit lawn), and harvest pieces stay muted so no decor pumpkin competes with the
-- objective's glowing orange (art-bible §5).
local ASSET_TINT: { [string]: Color3 } = {
	CS_Ground_A = Color3.new(0.5, 0.55, 0.6),
	CS_Ground_B = Color3.new(0.5, 0.55, 0.6),
	CS_HayMound = Color3.new(0.72, 0.68, 0.62),
	CS_HayBales = Color3.new(0.72, 0.68, 0.62),
	CS_PumpkinRow = Color3.new(0.74, 0.66, 0.7),
	CS_PumpkinCart = Color3.new(0.78, 0.72, 0.74),
}

local function v3(p: MapLayout.Point): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

-- Crooked Suburb from its layout, dressing and kit. Nil (with a warning) when its content or the
-- kits are missing from this place.
local function buildCrookedSuburb(dev: boolean, placement: Vector3?): Model?
	local content = MapContent.get("crooked_suburb")
	if not (content and content.layout and content.environment) then
		warn("[MapLoader] crooked_suburb content missing")
		return nil
	end
	local kit1 = ServerStorage:FindFirstChild("MapKit")
	local kit2 = ServerStorage:FindFirstChild("MapKit2")
	if not (kit1 and kit2) then
		warn("[MapLoader] crooked_suburb needs ServerStorage.MapKit and MapKit2 in this place")
		return nil
	end
	local layout = content.layout :: MapLayout.Layout
	local environment = content.environment :: { [string]: any }
	local dressing = content.dressing :: any
	local kitData = content.kit :: { [string]: any }
	local kits = { kit1, kit2 }
	MapVisuals.registerGroups()

	local map = Instance.new("Model")
	map.Name = "Map"
	map:SetAttribute("MapId", layout.mapId)
	map:SetAttribute("Stage", "artImport")
	map:SetAttribute("FloorY", layout.floorY)
	map:SetAttribute("OutOfBoundsDepth", layout.oobDepth)
	map:SetAttribute("SpawnProtectRadius", layout.protectRadius)
	if dev then
		map:SetAttribute("DevMinPlayers", 1) -- solo Studio tests
		map:SetAttribute("DevLiveSeconds", 120) -- time to walk the routes in Studio
	end

	local function folder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = map
		return f
	end
	local colliders = folder("Colliders")
	local art = folder("Art")
	local dressed = folder("Dressing")
	local ground = folder("Ground")
	local markers = folder("Markers")
	local cameras = folder("Cameras")
	local lamps = folder("Lanterns")
	local fx = folder("Atmosphere")

	local function part(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cframe
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(74, 58, 96)
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	local function hide(p: BasePart)
		p.Transparency = 1
		p.CastShadow = false
	end

	local function hash(text: string): number
		local h = 7
		for i = 1, #text do
			h = (h * 31 + string.byte(text, i)) % 1000003
		end
		return h
	end

	local function template(asset: string): Model
		for _, kit in kits do
			local found = kit:FindFirstChild(asset)
			if found and found:IsA("Model") then
				return found
			end
		end
		error("kit asset missing from MapKit/MapKit2: " .. asset)
	end

	-- A kit model with its pivot (base centre) at `cframe`, visual only.
	local function place(
		asset: string,
		cframe: CFrame,
		name: string,
		parent: Instance,
		opts: { scale: number?, stretch: { number }?, tint: boolean? }?
	): Model
		local model = template(asset):Clone()
		model.Name = name
		local scale = opts and opts.scale
		if scale and scale ~= 1 then
			model:ScaleTo(scale)
		end
		local stretch = opts and opts.stretch
		if stretch then
			for _, mesh in model:GetDescendants() do
				if mesh:IsA("MeshPart") then
					local pivot = mesh:GetPivot()
					local offset = mesh.PivotOffset
					mesh.Size =
						Vector3.new(mesh.Size.X * stretch[1], mesh.Size.Y, mesh.Size.Z * stretch[2])
					mesh.PivotOffset = CFrame.new(
						offset.Position.X * stretch[1],
						offset.Position.Y,
						offset.Position.Z * stretch[2]
					)
					mesh:PivotTo(pivot)
				end
			end
		end
		model:PivotTo(cframe)
		MapVisuals.prepare(model, OCCLUDERS[asset] == true)
		if NO_SHADOW[asset] then
			for _, mesh in model:GetDescendants() do
				if mesh:IsA("BasePart") then
					mesh.CastShadow = false
				end
			end
		end
		local fixed = ASSET_TINT[asset]
		if fixed or (opts and opts.tint) then
			local tint = fixed or TINTS[hash(name) % #TINTS + 1]
			for _, sa in model:GetDescendants() do
				if sa:IsA("SurfaceAppearance") then
					sa.Color = tint
				end
			end
		end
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

	local function smoke(at: CFrame, model: Model)
		local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
		if not mesh then
			return
		end
		local anchor = Instance.new("Attachment")
		anchor.Name = "ChimneySmoke"
		anchor.Parent = mesh
		anchor.WorldCFrame = at
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color =
			ColorSequence.new(Color3.fromRGB(150, 140, 168), Color3.fromRGB(96, 90, 120))
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Size = NumberSequence.new(0.8, 3.6)
		emitter.Lifetime = NumberRange.new(4, 6)
		emitter.Rate = 1.4
		emitter.Speed = NumberRange.new(1.2, 1.8)
		emitter.SpreadAngle = Vector2.new(10, 10)
		emitter.Acceleration = Vector3.new(0.5, 0.15, 0.2) -- a slow drift with the night air
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-12, 12)
		emitter.LightInfluence = 1
		emitter.Parent = anchor
	end

	-- Fireflies / candle motes: a few slow warm sparks over a volume (restrained).
	local function motes(name: string, center: Vector3, size: Vector3, rate: number)
		local volume = part(name, size, CFrame.new(center), fx)
		hide(volume)
		volume.CanCollide = false
		volume.CanQuery = false
		volume.CanTouch = false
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
		emitter.Rate = rate
		emitter.Speed = NumberRange.new(0.2, 0.6)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, 0.12, 0)
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		emitter.Parent = volume
	end

	-- Floor: a flat invisible collider (the authored ground dips just below it) and a dark far plane
	-- beyond the ground tiles and the woods ---------------------------------------------------------
	local floor =
		part("Floor", Vector3.new(240, 2, 240), CFrame.new(0, layout.floorY - 1, 0), colliders)
	hide(floor)
	map.PrimaryPart = floor
	local farGround = part(
		"TEMP_FarGround",
		Vector3.new(2048, 1, 2048),
		CFrame.new(0, layout.floorY - 1.6, 0),
		ground
	)
	farGround.Color = Color3.fromRGB(20, 26, 26)
	farGround.CanQuery = false

	-- Layout boxes: invisible colliders carrying kit art ------------------------------------------
	for _, box in layout.boxes do
		local yaw = CFrame.Angles(0, math.rad(box.yaw or 0), 0)
		local cframe = CFrame.new(v3(box.center)) * yaw
		local size = v3(box.size)
		local name = "Collider_" .. box.id
		local p: BasePart
		if box.kind == "ramp" then
			local wedge = Instance.new("WedgePart")
			wedge.Name = name
			wedge.Anchored = true
			wedge.Size = size
			wedge.CFrame = cframe
			wedge.Parent = colliders
			p = wedge
		elseif box.shape == "cylinder" then
			p = part(
				name,
				Vector3.new(size.Y, size.X, size.Z),
				cframe * CFrame.Angles(0, 0, math.rad(90)),
				colliders
			)
			p.Shape = Enum.PartType.Cylinder
		else
			p = part(name, size, cframe, colliders)
		end
		p:SetAttribute("LayoutId", box.id)
		hide(p)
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
				local isHouse = string.find(asset, "CS_House_", 1, true) ~= nil
				local isTree = string.find(asset, "CS_Tree_", 1, true) ~= nil
				local model = place(asset, base, string.format("%s_%s", asset, box.id), art, {
					scale = box.scale,
					tint = isHouse or isTree,
				})
				if isHouse then
					model:AddTag("WindowFlicker")
					local sockets = kitData[asset] and kitData[asset].sockets
					local top = sockets and sockets.ChimneyTop0
					local socket = if top
						then Vector3.new(top[1], top[2], top[3])
						else PASS1_CHIMNEYS[asset]
					if socket then
						smoke(base * CFrame.new(socket), model)
					end
				end
				if asset == "CS_Sign_Crooked" then
					-- The hanging board sways gently on the client (Presentation/Ambient).
					local board = place(
						"CS_Sign_Crooked_Board",
						base * CFrame.new(SIGN_HINGE),
						"Board",
						model
					)
					local boardMesh = board:FindFirstChildWhichIsA("MeshPart", true)
					if boardMesh then
						boardMesh:AddTag("AmbientSway")
					end
				end
			end
		end
	end

	-- Set dressing, ground art and the woods (visual; simple invisible colliders where needed) -----
	for i, item in dressing.items do
		local base = CFrame.new(item.x, layout.floorY + (item.y or 0), item.z)
			* CFrame.Angles(0, math.rad(item.yaw or 0), 0)
		local parent = if item.district == "ground" or item.district == "paths"
			then ground
			else dressed
		local name = string.format("%s_%s_%d", item.asset, item.district, i)
		local isTree = string.find(item.asset, "CS_Tree_", 1, true) ~= nil
		place(item.asset, base, name, parent, {
			scale = item.scale,
			stretch = item.stretch,
			tint = isTree,
		})
		local c = item.collider
		if c then
			local p: Part
			if c.radius then
				local height = c.height or 6
				p = part(
					"Collider_" .. name,
					Vector3.new(height, c.radius * 2, c.radius * 2),
					CFrame.new(item.x, layout.floorY + height / 2, item.z)
						* CFrame.Angles(0, 0, math.rad(90)),
					colliders
				)
				p.Shape = Enum.PartType.Cylinder
			else
				local s = c.size :: { number }
				p = part(
					"Collider_" .. name,
					Vector3.new(s[1], s[2], s[3]),
					base * CFrame.new(0, s[2] / 2, 0),
					colliders
				)
			end
			hide(p)
			p.CanTouch = false
		end
	end

	-- Atmosphere: fireflies over the patch, the graveyard and the south woods (chimney smoke rides on
	-- the houses) --------------------------------------------------------------------------------
	motes("Fireflies_Patch", Vector3.new(4, 3.5, 72), Vector3.new(40, 4, 22), 3)
	motes("Motes_Graveyard", Vector3.new(68, 3, 0), Vector3.new(28, 4, 56), 2)
	motes("Fireflies_WoodsSouth", Vector3.new(0, 4, 104), Vector3.new(120, 6, 14), 3)

	-- Objective: the shrine's pumpkin home and its own warm light ----------------------------------
	local home = part(
		"PumpkinHome",
		Vector3.new(4, 0.2, 4),
		CFrame.new(v3(layout.objective.position)),
		markers
	)
	hide(home)
	home.CanCollide = false
	home.CanQuery = false
	home:AddTag("PumpkinHome")
	home:SetAttribute("MarkerId", layout.objective.id)
	local glow = part("ShrineLight", Vector3.one, CFrame.new(OBJECTIVE_LIGHT), markers)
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
			part("Collider", Vector3.new(1, 8.4, 1), frame * CFrame.new(0, 4.2, 0), lamp)
		hide(collider)
		local holder =
			part("Lantern", Vector3.new(0.9, 1, 0.9), frame * CFrame.new(LAMP_LIGHT), lamp)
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

	if placement and placement.Magnitude > 0 then
		map:PivotTo(map:GetPivot() + placement) -- every part and marker moves with it
	end
	map.Parent = workspace
	print(
		string.format(
			"[CrookedSuburb] map: %d kit models, %d dressing, %d ground, %d colliders, %d lamps",
			#art:GetChildren() + #lamps:GetChildren(),
			#dressed:GetChildren(),
			#ground:GetChildren(),
			#colliders:GetChildren(),
			#layout.lanterns
		)
	)
	return map
end

local BUILDERS: { [string]: (dev: boolean, offset: Vector3?) -> Model? } = {
	crooked_suburb = buildCrookedSuburb,
}

-- Whether this server has a builder for `mapId` (its kit may still be missing from the place).
function MapLoader.canBuild(mapId: string): boolean
	return BUILDERS[mapId] ~= nil
end

-- Builds `mapId` into workspace.Map and returns it. An existing workspace.Map with the same MapId
-- is returned as is; a different one is never replaced. Nil when the map cannot be built here.
function MapLoader.build(mapId: string, options: { dev: boolean?, offset: Vector3? }?): Model?
	local existing = workspace:FindFirstChild("Map")
	if existing then
		if existing:GetAttribute("MapId") == mapId and existing:IsA("Model") then
			return existing
		end
		warn(
			string.format(
				"[MapLoader] workspace.Map is %s, not %s",
				tostring(existing:GetAttribute("MapId")),
				mapId
			)
		)
		return nil
	end
	local builder = BUILDERS[mapId]
	if not builder then
		warn("[MapLoader] no builder for map " .. mapId)
		return nil
	end
	return builder(options ~= nil and options.dev == true, if options then options.offset else nil)
end

return table.freeze(MapLoader)
