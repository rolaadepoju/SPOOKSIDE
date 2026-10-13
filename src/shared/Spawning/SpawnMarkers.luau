--!strict
-- Reads map-authored spawn markers into SpawnResolver points. A marker is any BasePart or
-- Attachment tagged "SpawnPoint" under the map, with optional attributes:
--   SpawnGroup  "ffa" | "teamA" | "teamB" | "any"   (default "any")
--   SpawnModes  comma-separated mode ids             (default: every mode)
-- Markers are named uniquely within a map; the name is the stable point id.

local CollectionService = game:GetService("CollectionService")

local SpawnResolver = require(script.Parent.SpawnResolver)

local SpawnMarkers = {}

SpawnMarkers.TAG = "SpawnPoint"

local function splitModes(value: unknown): { string }?
	if typeof(value) ~= "string" or value == "" then
		return nil
	end
	local modes = {}
	for mode in string.gmatch(value, "[^,%s]+") do
		table.insert(modes, mode)
	end
	return modes
end

function SpawnMarkers.collect(map: Instance): { SpawnResolver.Point }
	local points: { SpawnResolver.Point } = {}
	for _, marker in CollectionService:GetTagged(SpawnMarkers.TAG) do
		if not marker:IsDescendantOf(map) then
			continue
		end
		local position: Vector3? = nil
		if marker:IsA("BasePart") then
			position = marker.Position
		elseif marker:IsA("Attachment") then
			position = marker.WorldPosition
		end
		if not position then
			continue
		end
		local group = marker:GetAttribute("SpawnGroup")
		table.insert(points, {
			id = marker.Name,
			position = position,
			group = if typeof(group) == "string" then group else "any",
			modes = splitModes(marker:GetAttribute("SpawnModes")),
		})
	end
	return points
end

return table.freeze(SpawnMarkers)
