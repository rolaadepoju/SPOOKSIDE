--!strict
-- Builds LAST TRAIN (workspace.Map) from its shared content data (Shared/Maps/LastTrain: Layout,
-- Dressing, Kit, Environment) and, where it exists, the imported Blender kit
-- (ServerStorage.LastTrainKit: RolaWorks-owned meshes, one shared SurfaceAppearance atlas).
-- Maps/MapLoader dispatches here for the map id "last_train".
--
-- Collision and art stay separate, exactly as for the Crooked Suburb (Maps/MapVisuals): every layout
-- box is an invisible collider with its kit mesh on it as visual only. WHEN A KIT MESH IS MISSING
-- (the kit is not imported yet, or this place does not carry it) that collider is left VISIBLE as a
-- greybox piece, coloured by role and marked TEMP (attribute TempArt, name prefix TEMP_), so the map
-- is fully playable and honest about what is placeholder: real collision for both variants, TEMP
-- art. Dressing without a mesh is simply absent. The result is a correct greybox for Keep the
-- Pumpkin AND Capture the Pumpkin, built once.
--
-- Markers: both variants live on the one map. Keep: PumpkinHome on the turntable hub and 16 "ffa"
-- spawns (SpawnModes keep_the_pumpkin). Capture (Match/CaptureStage contract): a CaptureHome part
-- per team with attribute Team 1 / 2 in the depot hearths and eight spawns per team in groups
-- teamA / teamB (SpawnModes capture_the_pumpkin). Colliders at 10 studs or taller that are not
-- walkable routes carry the NoRest tag (a pumpkin resting there is reset by the Capture rules).
--
-- Dressing carries its quality tier (attribute DressingTier, collection tag Dressing<Tier>) so a
-- client quality controller can cull MEDIUM and HIGH dressing on LOW; core pieces never carry it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local MapContent = require(Shared.Maps.MapContent)
local MapLayout = require(Shared.Maps.MapLayout)
local KitPlacer = require(script.Parent.KitPlacer)
local MapVisuals = require(script.Parent.MapVisuals)

local LastTrainBuilder = {}

local MAP_ID = "last_train"
-- Colliders this tall (and not a walkable route) are unreachable resting surfaces: tag NoRest.
local NO_REST_HEIGHT = 10
-- Kit-local socket of the lamp post (Blender socket in Roblox axes), as the Crooked Suburb kit.
local LAMP_LIGHT = Vector3.new(-0.95, 7.15, 0)
-- Core kit pieces large enough to stand between the camera and a player (see MapVisuals).
local OCCLUDERS: { [string]: boolean } = {
	LT_DepotA = true,
	LT_DepotB = true,
	LT_EngineShed = true,
	LT_TicketYard = true,
	LT_TicketOffice = true,
	LT_FreightShed = true,
	LT_Annex = true,
	LT_PumpHouse = true,
	LT_WaterTower = true,
	LT_CoalHill = true,
	LT_CoalHill_S = true,
	LT_BoxcarRake = true,
	LT_CoalWagons = true,
	LT_Engine = true,
	LT_Tender = true,
}

-- TEMP greybox colours by role (muted plum / teal / ochre: never the objective's orange).
local TEMP_COLORS: { [string]: Color3 } = {
	solid = Color3.fromRGB(88, 74, 114),
	cover = Color3.fromRGB(140, 112, 82),
	walkable = Color3.fromRGB(70, 122, 114),
	ramp = Color3.fromRGB(98, 152, 132),
	LT_CoalHill = Color3.fromRGB(34, 34, 46),
	LT_CoalHill_S = Color3.fromRGB(34, 34, 46),
	LT_Engine = Color3.fromRGB(62, 112, 114),
	LT_Tender = Color3.fromRGB(112, 72, 104),
	LT_BoxcarRake = Color3.fromRGB(86, 70, 104),
	LT_WaterTower = Color3.fromRGB(150, 118, 70),
	LT_SignalGantry = Color3.fromRGB(70, 86, 122),
	LT_GantryRamp = Color3.fromRGB(92, 98, 122),
}
local TEAM_RING_COLORS: { Color3 } = {
	Color3.fromRGB(150, 172, 226), -- team 1: Moon (moon silver, never a saturated colour)
	Color3.fromRGB(226, 216, 186), -- team 2: Bone (bone cream)
}

local function v3(p: MapLayout.Point): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function kitFolder(): Instance?
	return ServerStorage:FindFirstChild("LastTrainKit")
end

-- Builds the map. `dev`: solo Studio start with a long Live. `placement`: moves the finished map.
-- Always builds (greybox where the kit is missing); returns nil only when the content is missing.
function LastTrainBuilder.build(dev: boolean, placement: Vector3?): Model?
	local content = MapContent.get(MAP_ID)
	if
		not (
			content
			and content.layout
			and content.environment
			and content.dressing
			and content.kit
		)
	then
		warn("[LastTrainBuilder] last_train content missing")
		return nil
	end
	local layout = content.layout :: any
	local capture = layout.capture
	local environment = content.environment :: { [string]: any }
	local dressing = content.dressing :: any
	local kitData = content.kit :: { [string]: any }
	local folder = kitFolder()
	local placer = if folder then KitPlacer.new({ folder }) else nil
	MapVisuals.registerGroups()

	local tempCount = 0
	-- Whether the kit carries a mesh for `asset` in this place (imported and present in the folder).
	local function hasMesh(asset: string?): boolean
		if not (asset and folder) then
			return false
		end
		local found = folder:FindFirstChild(asset)
		return found ~= nil and found:IsA("Model")
	end

	local map = Instance.new("Model")
	map.Name = "Map"
	map:SetAttribute("MapId", layout.mapId)
	map:SetAttribute("Stage", "blockout")
	map:SetAttribute("FloorY", layout.floorY)
	map:SetAttribute("OutOfBoundsDepth", layout.oobDepth)
	map:SetAttribute("SpawnProtectRadius", layout.protectRadius)
	if dev then
		map:SetAttribute("DevMinPlayers", 1) -- solo Studio tests
		map:SetAttribute("DevLiveSeconds", 120) -- time to walk the routes in Studio
		-- Studio only (Match/MatchService honours it on an unconfigured place): workspace attribute
		-- DevMode = "capture_the_pumpkin" plays Capture on this map; unset = Keep the Pumpkin.
		map:SetAttribute("DevMode", workspace:GetAttribute("DevMode"))
		map:SetAttribute("DevMatchType", workspace:GetAttribute("DevMatchType"))
	end

	local function newFolder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = map
		return f
	end
	local colliders = newFolder("Colliders")
	local art = newFolder("Art")
	local dressed = newFolder("Dressing")
	local ground = newFolder("Ground")
	local markers = newFolder("Markers")
	local cameras = newFolder("Cameras")
	local lamps = newFolder("Lanterns")
	local fx = newFolder("Atmosphere")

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

	-- Marks a visible greybox piece: attribute, tag and name prefix, so nothing TEMP is ever mistaken
	-- for final art (the Studio check counts them with CollectionService:GetTagged("TempArt")).
	local function markTemp(p: BasePart, label: string)
		p.Name = "TEMP_" .. label
		p:SetAttribute("TempArt", true)
		p:AddTag("TempArt")
		tempCount += 1
	end

	-- Floor: a flat collider under the authored ground (TEMP-visible until the ground tiles exist) ---
	local floor =
		part("Floor", Vector3.new(390, 2, 246), CFrame.new(0, layout.floorY - 1, 0), colliders)
	map.PrimaryPart = floor
	local groundImported = hasMesh("LT_Ground_Cinder") or hasMesh("LT_Ground_Yard")
	if groundImported then
		hide(floor)
	else
		floor.Color = Color3.fromRGB(34, 38, 48)
		markTemp(floor, "Floor")
	end
	local farGround = part(
		"TEMP_FarGround",
		Vector3.new(2048, 1, 2048),
		CFrame.new(0, layout.floorY - 1.6, 0),
		ground
	)
	farGround.Color = Color3.fromRGB(18, 22, 24)
	farGround.CanQuery = false

	-- Layout boxes: colliders carrying kit art, or visible TEMP greybox ---------------------------------
	-- A box `partOf` another (a depot's wall, a pod's wall, a platform post, the gantry's ramps and
	-- posts) is drawn by its parent's mesh: once that mesh exists it is collision only.
	local boxById: { [string]: any } = {}
	for _, box in layout.boxes do
		boxById[box.id] = box
	end
	local function drawnByParent(box: any): boolean
		local parent = box.partOf and boxById[box.partOf]
		return parent ~= nil and parent.asset ~= nil and hasMesh(parent.asset)
	end
	local noRest = 0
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
			wedge.Material = Enum.Material.SmoothPlastic
			wedge.Parent = colliders
			p = wedge
		elseif box.shape == "cylinder" then
			local cylinder = part(
				name,
				Vector3.new(size.Y, size.X, size.Z),
				cframe * CFrame.Angles(0, 0, math.rad(90)),
				colliders
			)
			cylinder.Shape = Enum.PartType.Cylinder
			p = cylinder
		else
			p = part(name, size, cframe, colliders)
		end
		p:SetAttribute("LayoutId", box.id)
		if box.kind == "decor" then
			p.CanCollide = false
			p.CanQuery = false
			hide(p)
		elseif box.kind == "boundary" then
			p.CanQuery = false
			hide(p)
		else
			local top = box.center.y + box.size.y / 2
			if top >= NO_REST_HEIGHT and (box.kind == "solid" or box.kind == "cover") then
				p:AddTag("NoRest")
				p:SetAttribute("NoRest", true)
				noRest += 1
			end
		end

		local asset = box.asset
		local meshed = asset ~= nil and hasMesh(asset)
		if meshed and placer and asset then
			hide(p)
			local base = CFrame.new(box.center.x, box.center.y - box.size.y / 2, box.center.z) * yaw
			local entry = kitData[asset]
			local occluder = OCCLUDERS[asset] == true
			local model = placer.place(asset, base, string.format("%s_%s", asset, box.id), art, {
				scale = box.scale,
				occluder = occluder,
			})
			model:SetAttribute("LayoutId", box.id)
			if entry and entry.role == "core" then
				model:SetAttribute("Core", true)
			end
		elseif drawnByParent(box) then
			hide(p)
		elseif box.kind ~= "decor" and box.kind ~= "boundary" then
			-- TEMP greybox: the collider itself, visible and marked.
			local color = TEMP_COLORS[asset or ""] or TEMP_COLORS[box.kind]
			p.Color = color or p.Color
			p.CastShadow = true
			markTemp(p, box.id)
		end
	end

	-- Dressing: kit meshes only (a missing mesh is absent, never a greybox) --------------------------
	local dressingBuilt = 0
	for i, item in dressing.items do
		if not (placer and hasMesh(item.asset)) then
			continue
		end
		local base = CFrame.new(item.x, layout.floorY + (item.y or 0), item.z)
			* CFrame.Angles(0, math.rad(item.yaw or 0), 0)
		local parent = if item.district == "ground" then ground else dressed
		local model = placer.place(
			item.asset,
			base,
			string.format("%s_%s_%d", item.asset, item.district, i),
			parent,
			{ scale = item.scale, stretch = item.stretch }
		)
		model:SetAttribute("DressingTier", item.tier)
		model:AddTag("Dressing" .. item.tier)
		dressingBuilt += 1
	end

	-- Objective (Keep): the turntable hub's pumpkin home and its own warm light -----------------------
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
	local glow = part(
		"HubLight",
		Vector3.one,
		CFrame.new(
			layout.objective.position.x,
			layout.objective.position.y + 3,
			layout.objective.position.z
		),
		markers
	)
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

	-- Spawns: Keep (ffa) and Capture (teamA / teamB) ------------------------------------------------
	local function spawnMarker(spawn: any, modeId: string)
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
		marker:SetAttribute("SpawnModes", modeId)
		marker:SetAttribute("District", spawn.district)
		marker:SetAttribute("Wing", spawn.wing)
		marker:AddTag("SpawnPoint")
	end
	for _, spawn in layout.spawns do
		spawnMarker(spawn, "keep_the_pumpkin")
	end
	for _, spawn in capture.spawns do
		spawnMarker(spawn, "capture_the_pumpkin")
	end

	-- Capture homes (Match/CaptureStage contract: CaptureHome tag + Team attribute) --------------------
	for _, h in capture.homes do
		local stand = part(
			"CaptureHome" .. h.team,
			Vector3.new(4, 0.2, 4),
			CFrame.new(v3(h.position)),
			markers
		)
		hide(stand)
		stand.CanCollide = false
		stand.CanQuery = false
		stand:SetAttribute("Team", h.team)
		stand:SetAttribute("MarkerId", h.id)
		stand:AddTag("CaptureHome")
		if not (hasMesh("LT_HearthRing_Moon") and hasMesh("LT_HearthRing_Bone")) then
			-- TEMP team mark: a translucent hearth disc (radius 8, the capture circle) in the team's
			-- kit colour, so the sides read in the greybox (M10; never saturated orange or red).
			local ring = part(
				"TeamRing",
				Vector3.new(0.2, 16, 16),
				CFrame.new(h.position.x, h.position.y + 0.15, h.position.z)
					* CFrame.Angles(0, 0, math.rad(90)),
				markers
			)
			ring.Shape = Enum.PartType.Cylinder
			ring.Color = TEAM_RING_COLORS[h.team]
			ring.Transparency = 0.45
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CanTouch = false
			ring.CastShadow = false
			markTemp(ring, "HearthRing" .. h.team)
		end
	end

	-- Lanterns: a kit lamp post per lantern, or a TEMP post and lantern ---------------------------------
	for _, lantern in layout.lanterns do
		local base = v3(lantern.position)
		-- Kit lamps hang the lantern on local -X; turn that toward the map centre.
		local frame = CFrame.new(base) * CFrame.Angles(0, math.atan2(-base.Z, base.X), 0)
		local lamp = Instance.new("Model")
		lamp.Name = "Lamp_" .. lantern.id
		local meshed = placer ~= nil and hasMesh("LT_LampPost")
		if meshed and placer then
			placer.place("LT_LampPost", frame, "LT_LampPost", lamp)
		else
			local pole =
				part("Pole", Vector3.new(0.5, 7.4, 0.5), frame * CFrame.new(0, 3.7, 0), lamp)
			pole.Color = Color3.fromRGB(34, 32, 44)
			markTemp(pole, "LampPole")
			pole.Name = "TEMP_LampPole"
		end
		local collider =
			part("Collider", Vector3.new(1, 8.4, 1), frame * CFrame.new(0, 4.2, 0), lamp)
		hide(collider)
		local holder =
			part("Lantern", Vector3.new(0.9, 1, 0.9), frame * CFrame.new(LAMP_LIGHT), lamp)
		if meshed then
			hide(holder)
		else
			holder.Color = Color3.fromRGB(255, 206, 132)
			holder.Material = Enum.Material.Neon
			markTemp(holder, "Lantern")
			holder.Name = "Lantern"
		end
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

	-- Cameras (intro/outro and the Capture side reveals) ------------------------------------------------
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

	-- Atmosphere (presentation only): the engine's stack steam and a low yard mist ---------------------
	local steam = environment.steam
	local entry = kitData.LT_Engine
	local chimney = entry and entry.sockets and entry.sockets.Chimney
	local stackAt = Vector3.new(0, 0, -30)
		+ (
			if chimney
				then Vector3.new(chimney[1], chimney[2], chimney[3])
				else Vector3.new(0, 14, -11)
		)
	local function emitter(
		name: string,
		at: Vector3,
		volumeSize: Vector3,
		emitterSpec: any,
		texture: string
	)
		local volume = part(name, volumeSize, CFrame.new(at), fx)
		hide(volume)
		volume.CanCollide = false
		volume.CanQuery = false
		volume.CanTouch = false
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Color = ColorSequence.new(rgb(emitterSpec.color))
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Size = NumberSequence.new(emitterSpec.size[1], emitterSpec.size[2])
		e.Lifetime = NumberRange.new(emitterSpec.lifetime[1], emitterSpec.lifetime[2])
		e.Rate = emitterSpec.rate
		e.Speed = NumberRange.new(1.2, 2)
		e.SpreadAngle = Vector2.new(12, 12)
		e.Acceleration = Vector3.new(0.4, 0.5, 0.2)
		e.LightInfluence = 1
		e.Rotation = NumberRange.new(0, 360)
		e.Parent = volume
	end
	emitter(
		"EngineSteam",
		stackAt,
		Vector3.new(1, 1, 1),
		steam.engineStack,
		"rbxasset://textures/particles/smoke_main.dds"
	)
	emitter(
		"YardMist",
		Vector3.new(0, 3, 0),
		Vector3.new(300, 4, 180),
		steam.yardMist,
		"rbxasset://textures/particles/smoke_main.dds"
	)

	if tempCount > 0 then
		map:SetAttribute("TempArt", tempCount)
	end
	if placement and placement.Magnitude > 0 then
		map:PivotTo(map:GetPivot() + placement) -- every part and marker moves with it
	end
	map.Parent = workspace
	print(
		string.format(
			"[LastTrain] map: %d colliders (%d NoRest), %d kit models, %d dressing, %d lamps, %d TEMP greybox pieces%s",
			#colliders:GetChildren(),
			noRest,
			#art:GetChildren(),
			dressingBuilt,
			#layout.lanterns,
			tempCount,
			if tempCount > 0 then " (kit not imported: greybox)" else ""
		)
	)
	return map
end

return table.freeze(LastTrainBuilder)
