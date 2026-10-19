--!strict
-- Builds the simulation World from a production map (docs/architecture/MODES_AND_MATCH_FLOW.md
-- §8). Map contract read here:
--   * the map root is `workspace.Map` (Model or Folder) with optional attributes
--       MapId (string), FloorY (number), OutOfBoundsDepth (number, default 40),
--       SpawnProtectRadius (number, default 18);
--   * spawn markers tagged "SpawnPoint" anywhere under it (Spawning/SpawnMarkers).
-- Spawns and respawns use SpawnResolver.pickSafe against the current actors and the pumpkin, so
-- up to 16 players are spread over the authored points instead of a fixed slot table. An optional
-- spawn rule, asked at every spawn, names an actor's own group and mode (a team mode's joiner,
-- respawn or out-of-bounds reset starts in its own team's area); without an answer, or without a
-- point for it, the world's group is used.

local Spawning = script.Parent.Parent.Spawning
local SpawnMarkers = require(Spawning.SpawnMarkers)
local SpawnResolver = require(Spawning.SpawnResolver)
local Context = require(script.Parent.Context)
local Types = require(script.Parent.Types)

local MapWorld = {}

MapWorld.DEFAULT_OOB_DEPTH = 40
MapWorld.DEFAULT_PROTECT_RADIUS = 18
MapWorld.INPUT_CONTEXT = "GameplayInput" -- matches src/server/Input/InputContexts

local function attribute(instance: Instance, name: string, default: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

-- Positions an incoming actor must keep away from: every other actor, every spawn position already
-- handed out (actors built in the same moment are not registered yet) and the pumpkin.
local function threats(exceptId: number, claimed: { [number]: Vector3 }): { Vector3 }
	local list = {}
	for id, position in claimed do
		if id ~= exceptId and not Context.actors[id] then
			table.insert(list, position)
		end
	end
	for id, actor in Context.actors do
		if id ~= exceptId then
			table.insert(list, actor.root.Position)
		end
	end
	for _, obj in Context.objectives do
		table.insert(list, obj.part.Position)
	end
	local primary = Context.objective
	if primary and #Context.objectives == 0 then
		table.insert(list, primary.part.Position)
	end
	return list
end

-- An actor's own spawn group and the mode whose points it may use, or nil for the world's group.
export type SpawnRule = (id: number) -> (string?, string?)

function MapWorld.fromMap(
	map: Instance,
	mode: string?,
	group: string?,
	rule: SpawnRule?
): Types.World
	local points = SpawnMarkers.collect(map)
	local lowest = math.huge
	for _, point in points do
		lowest = math.min(lowest, point.position.Y)
	end
	local floorY = attribute(map, "FloorY", if lowest < math.huge then lowest else 0)
	local protect = attribute(map, "SpawnProtectRadius", MapWorld.DEFAULT_PROTECT_RADIUS)
	local center = if map:IsA("Model") then map:GetPivot().Position else Vector3.new(0, floorY, 0)
	local spawnGroup = group or "ffa"

	local claimed: { [number]: Vector3 } = {}
	local function spawnFor(id: number): CFrame
		local around = threats(id, claimed)
		local point: SpawnResolver.Point? = nil
		if rule then
			local ownGroup, ownMode = rule(id)
			if ownGroup then
				point = SpawnResolver.pickSafe(points, ownGroup, around, protect, ownMode or mode)
			end
		end
		if not point then
			point = SpawnResolver.pickSafe(points, spawnGroup, around, protect, mode)
		end
		local position = if point then point.position else center
		claimed[id] = position
		position += Vector3.new(0, 3, 0) -- stand on the marker, not inside it
		-- Face the map centre on the horizontal plane.
		local look = Vector3.new(center.X, position.Y, center.Z)
		return if (look - position).Magnitude > 1e-3
			then CFrame.lookAt(position, look)
			else CFrame.new(position)
	end

	return {
		floorY = floorY,
		oobDepth = attribute(map, "OutOfBoundsDepth", MapWorld.DEFAULT_OOB_DEPTH),
		spawnFor = spawnFor,
		respawnFor = spawnFor,
		inputContext = MapWorld.INPUT_CONTEXT,
	}
end

return table.freeze(MapWorld)
