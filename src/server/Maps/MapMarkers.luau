--!strict
-- Reads a built map's markers (workspace.Map) into Maps/MapLayout's MarkerSet and checks them with
-- the layout rules, so a hand-assembled or imported map is validated exactly like its layout data.
-- Problems are reported, never fatal: the match runtime has its own fallbacks (ring spawns, map
-- centre) and a map in production review should still be playable.
--
-- Marker conventions (also written by dev/crooked-suburb's blockout builder):
--   SpawnPoint   tag; SpawnGroup, District, Wing attributes (Spawning/SpawnMarkers)
--   PumpkinHome  tag (Objective/PumpkinSpawner)
--   CameraMarker tag; MarkerId attribute; the part's CFrame looks at the target
--   MapLantern   tag; IgniteOrder attribute; a PointLight inside

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapLayout = require(ReplicatedStorage.Shared.Maps.MapLayout)

local MapMarkers = {}

local function point(v: Vector3): MapLayout.Point
	return MapLayout.point(v.X, v.Y, v.Z)
end

local function positionOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Attachment") then
		return instance.WorldPosition
	end
	return nil
end

function MapMarkers.read(map: Instance): MapLayout.MarkerSet
	local function inMap(instance: Instance): boolean
		return instance:IsDescendantOf(map)
	end
	local spawns = {}
	for index, marker in CollectionService:GetTagged("SpawnPoint") do
		local position = inMap(marker) and positionOf(marker)
		if position then
			local group = marker:GetAttribute("SpawnGroup")
			local district = marker:GetAttribute("District")
			table.insert(spawns, {
				id = marker:GetAttribute("MarkerId") or (marker.Name .. "#" .. index),
				position = point(position),
				group = if typeof(group) == "string" then group else "ffa",
				district = if typeof(district) == "string" then district else nil,
			})
		end
	end
	local objective: MapLayout.Point? = nil
	for _, marker in CollectionService:GetTagged("PumpkinHome") do
		local position = inMap(marker) and positionOf(marker)
		if position then
			objective = point(position)
		end
	end
	local cameras: { [string]: boolean } = {}
	for _, marker in CollectionService:GetTagged("CameraMarker") do
		local id = marker:GetAttribute("MarkerId")
		if inMap(marker) and typeof(id) == "string" then
			cameras[id] = true
		end
	end
	local lanterns = 0
	for _, marker in CollectionService:GetTagged("MapLantern") do
		if inMap(marker) then
			lanterns += 1
		end
	end
	local mapId = map:GetAttribute("MapId")
	return {
		mapId = if typeof(mapId) == "string" then mapId else nil,
		objective = objective,
		spawns = spawns,
		cameras = cameras,
		lanterns = lanterns,
	}
end

-- Validates `map` against the rules; warns once per problem. Returns the problems.
function MapMarkers.check(map: Instance, requiredCameras: { string }): { string }
	local problems = MapLayout.validateMarkers(MapMarkers.read(map), requiredCameras)
	for _, problem in problems do
		warn("[Map] " .. problem)
	end
	return problems
end

return MapMarkers
