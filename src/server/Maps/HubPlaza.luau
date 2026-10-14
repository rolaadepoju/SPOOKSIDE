--!strict
-- DEVELOPMENT Hub plaza for the first playable slice (docs/reconciliation/HUB_MINIMUM_SLICE.md §2):
-- a moonlit town square assembled in code from the Crooked Suburb Blender kit (ServerStorage.MapKit,
-- MapKit2). Code only places assets; every visible piece is a kit mesh. The floor and the bounds are
-- invisible colliders. NOT the final Hub: the hero Gate (H-01) is a separate Blender asset still to
-- be made, so the kit's woods gate stands in for it (tagged TEMP_GateStandIn), and the layout is a
-- placeholder for the Hub blockout. It never becomes workspace.Map: the Hub's Casual round plays on
-- its own map in a gameplay region far away (Casual/HubCasualHost,
-- docs/architecture/HUB_HOSTED_CASUAL.md).
--
-- Gameplay contract: a 16-point spawn crescent facing the Gate (≤ 6 s walk), the Gate's PLAY
-- prompt (Systems/HubSystem runs an ordinary casual.join for whoever triggers it), no pumpkin, no
-- objective, nothing that can push a player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapContent = require(ReplicatedStorage.Shared.Maps.MapContent)
local MapEnvironment = require(script.Parent.MapEnvironment)
local MapVisuals = require(script.Parent.MapVisuals)

local HubPlaza = {}

HubPlaza.NAME = "HubPlaza"
HubPlaza.GATE_POSITION = Vector3.new(0, 0, -34)
HubPlaza.SPAWNS = 16

local function template(kits: { Instance }, asset: string): Model?
	for _, kit in kits do
		local found = kit:FindFirstChild(asset)
		if found and found:IsA("Model") then
			return found
		end
	end
	warn("[HubPlaza] kit asset missing: " .. asset)
	return nil
end

local function collider(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Transparency = 1
	p.CastShadow = false
	p.CanQuery = false
	p.Parent = parent
	return p
end

-- Builds the plaza (once) and returns it, or nil when the kit is missing from this place.
function HubPlaza.build(): Model?
	local existing = workspace:FindFirstChild(HubPlaza.NAME)
	if existing and existing:IsA("Model") then
		return existing
	end
	local kit1 = ServerStorage:FindFirstChild("MapKit")
	local kit2 = ServerStorage:FindFirstChild("MapKit2")
	if not (kit1 and kit2) then
		warn("[HubPlaza] needs ServerStorage.MapKit and MapKit2")
		return nil
	end
	local kits = { kit1, kit2 }
	MapVisuals.registerGroups()

	local plaza = Instance.new("Model")
	plaza.Name = HubPlaza.NAME
	plaza:SetAttribute("Stage", "development")
	local art = Instance.new("Folder")
	art.Name = "Art"
	art.Parent = plaza
	local colliders = Instance.new("Folder")
	colliders.Name = "Colliders"
	colliders.Parent = plaza
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = plaza

	local count = 0
	local function place(asset: string, cframe: CFrame, occluder: boolean?): Model?
		local source = template(kits, asset)
		if not source then
			return nil
		end
		local model = source:Clone()
		count += 1
		model.Name = string.format("%s_%d", asset, count)
		model:PivotTo(cframe)
		MapVisuals.prepare(model, occluder == true)
		model:SetAttribute("KitAsset", asset)
		model.Parent = art
		return model
	end
	local function facingCenter(position: Vector3): CFrame
		local look = Vector3.new(0, position.Y, 0)
		return CFrame.lookAt(position, look)
	end

	-- Floor and bounds (invisible), the kit ground and the central paving (visual).
	local floor = collider("Floor", Vector3.new(220, 2, 220), CFrame.new(0, -1, 0), colliders)
	plaza.PrimaryPart = floor
	for _, wall in
		{
			{ Vector3.new(220, 40, 2), Vector3.new(0, 20, -96) },
			{ Vector3.new(220, 40, 2), Vector3.new(0, 20, 96) },
			{ Vector3.new(2, 40, 220), Vector3.new(-96, 20, 0) },
			{ Vector3.new(2, 40, 220), Vector3.new(96, 20, 0) },
		}
	do
		collider("Bound", wall[1], CFrame.new(wall[2]), colliders)
	end
	for gx = -2, 2 do
		for gz = -2, 2 do
			place(
				if (gx + gz) % 2 == 0 then "CS_Ground_A" else "CS_Ground_B",
				CFrame.new(gx * 40, -0.55, gz * 40)
					* CFrame.Angles(0, math.rad(90 * ((gx * 3 + gz) % 4)), 0)
			)
		end
	end
	place("CS_PlazaPaving", CFrame.new(0, 0.02, 0))

	-- The Gate (TEMP stand-in for the hero asset H-01) and its PLAY prompt.
	local gate = place("CS_WoodsGate2", CFrame.new(HubPlaza.GATE_POSITION), true)
	if gate then
		gate:AddTag("TEMP_GateStandIn")
	end
	local gatePrompt = collider(
		"GatePrompt",
		Vector3.new(8, 8, 2),
		CFrame.new(HubPlaza.GATE_POSITION + Vector3.new(0, 4, 3)),
		plaza
	)
	gatePrompt.CanCollide = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PlayPrompt"
	prompt.ActionText = "PLAY"
	prompt.ObjectText = "Current Game"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = gatePrompt
	local gateLight = Instance.new("PointLight")
	gateLight.Color = Color3.fromRGB(255, 196, 120)
	gateLight.Range = 28
	gateLight.Brightness = 2.2
	gateLight.Parent = gatePrompt
	place("CS_NoticeBoard", CFrame.new(16, 0, -30) * CFrame.Angles(0, math.rad(-20), 0))

	-- Houses in a crescent around the square, lamps on the paving edge, benches and planters.
	local houses = {
		"CS_House_A",
		"CS_House_C",
		"CS_House_E",
		"CS_House_G",
		"CS_House_Store",
		"CS_House_K",
		"CS_House_I",
		"CS_House_E",
	}
	for index, asset in houses do
		local angle = math.rad(-150 + (index - 1) * (300 / (#houses - 1)))
		local position = Vector3.new(math.sin(angle) * 62, 0, math.cos(angle) * 62)
		local model = place(asset, facingCenter(position), true)
		if model then
			model:AddTag("WindowFlicker")
		end
	end
	for index = 1, 8 do
		local angle = math.rad(22.5 + (index - 1) * 45)
		local position = Vector3.new(math.sin(angle) * 26, 0, math.cos(angle) * 26)
		local frame = CFrame.new(position)
			* CFrame.Angles(0, math.atan2(-position.Z, position.X), 0)
		place("CS_LampPost", frame)
		local holder =
			collider("Lantern", Vector3.new(0.9, 1, 0.9), frame * CFrame.new(-0.95, 7.15, 0), plaza)
		holder.CanCollide = false
		holder:AddTag("CandleFlicker")
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 110)
		light.Range = 22
		light.Brightness = 1.6
		light.Parent = holder
		collider("LampCollider", Vector3.new(1, 8.4, 1), frame * CFrame.new(0, 4.2, 0), colliders)
	end
	for index = 1, 4 do
		local angle = math.rad(-60 + (index - 1) * 40)
		local position = Vector3.new(math.sin(angle) * 34, 0, math.cos(angle) * 34)
		place(if index % 2 == 0 then "CS_Planter" else "CS_Bench_Curl", facingCenter(position))
	end
	for index, asset in { "CS_Tree_Spiral", "CS_Tree_Broad", "CS_Tree_Spiral", "CS_Tree_Broad" } do
		local x = if index <= 2 then -82 else 82
		local z = if index % 2 == 0 then -60 else 60
		place(asset, CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(index * 47), 0), true)
	end

	-- Spawn crescent: 16 points facing the Gate, all within a short walk of it.
	for index = 1, HubPlaza.SPAWNS do
		local t = (index - 1) / (HubPlaza.SPAWNS - 1)
		local angle = math.rad(-60 + t * 120)
		local position = Vector3.new(math.sin(angle) * 20, 0.6, 16 + math.cos(angle) * 6)
		local spawnPoint = Instance.new("SpawnLocation")
		spawnPoint.Name = "Spawn" .. index
		spawnPoint.Anchored = true
		spawnPoint.Neutral = true
		spawnPoint.Size = Vector3.new(4, 1, 4)
		spawnPoint.CFrame = CFrame.lookAt(
			position,
			Vector3.new(HubPlaza.GATE_POSITION.X, 0.6, HubPlaza.GATE_POSITION.Z)
		)
		spawnPoint.Transparency = 1
		spawnPoint.CanCollide = false
		spawnPoint.CastShadow = false
		spawnPoint.Duration = 0 -- no force field: nothing in the Hub can hurt anyone
		local decal = spawnPoint:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end
		spawnPoint.Parent = spawns
	end

	-- The moonlit night of the Crooked Suburb (the Hub sits in the same world).
	local content = MapContent.get("crooked_suburb")
	if content and content.environment then
		MapEnvironment.apply(content.environment)
	end
	plaza.Parent = workspace
	print(
		string.format(
			"[HubPlaza] development plaza: %d kit models, %d spawns",
			count,
			HubPlaza.SPAWNS
		)
	)
	return plaza
end

-- The Gate's PLAY prompt, once the plaza exists.
function HubPlaza.prompt(): ProximityPrompt?
	local plaza = workspace:FindFirstChild(HubPlaza.NAME)
	local holder = plaza and plaza:FindFirstChild("GatePrompt")
	local prompt = holder and holder:FindFirstChild("PlayPrompt")
	return if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

return table.freeze(HubPlaza)
