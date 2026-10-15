--!strict
-- The runtime half of the map contract (MODES_AND_MATCH_FLOW.md §8): where things are in a map,
-- separate from its identity (Catalog/MapCatalog). Pure data shapes plus validation, so a layout
-- is checked headless before it is built, and a built map's markers are checked in Studio with
-- the same rules (Server/Maps/MapMarkers reads them from workspace.Map).
--
-- Coordinates are studs, Y up, ground at y = 0. Plain number tables keep this engine-free.

export type Point = { x: number, y: number, z: number }

-- solid: buildings, towers, walls (block movement and sightlines)
-- cover: low pieces players fight around (benches, fences, gravestones; block sightlines >= 3)
-- walkable: raised floors players stand on (dais, terrace, porch, mound)
-- ramp: a slope rising toward its facing (`yaw`)
-- decor: no collision (pumpkin rows, foliage)
-- boundary: invisible walls behind environmental boundaries
export type BoxKind = "solid" | "cover" | "walkable" | "ramp" | "decor" | "boundary"

export type Box = {
	id: string,
	kind: BoxKind,
	center: Point,
	size: Point,
	yaw: number?, -- degrees about Y (0 = axis aligned; ramps rise toward their local +Z)
	shape: ("box" | "cylinder")?,
	-- The Blender kit asset placed on this box (assets manifest), if any: its pivot sits at the
	-- box's base centre with the box's yaw, uniformly scaled by `scale` (visual only).
	asset: string?,
	scale: number?,
	-- Collision for the kit asset on another box (a porch, steps, a turret): invisible when built.
	partOf: string?,
}

export type Spawn = {
	id: string,
	position: Point,
	facing: { x: number, z: number },
	group: string, -- SpawnGroup: "ffa" today; team groups later
	district: string, -- compass district (future Hoard: one team per district)
	wing: string, -- "west" | "east" (future Capture sides)
}

export type CameraMarker = { id: string, position: Point, lookAt: Point, fov: number? }

export type Lantern = { id: string, position: Point, igniteOrder: number, height: number? }

export type Lane = { id: string, points: { Point }, width: number }

export type Loop = { id: string, lanes: { string } }

export type Layout = {
	mapId: string,
	floorY: number,
	oobDepth: number,
	protectRadius: number,
	bounds: { min: Point, max: Point },
	objective: { id: string, position: Point },
	spawns: { Spawn },
	boxes: { Box },
	lanes: { Lane },
	loops: { Loop },
	cameras: { CameraMarker },
	lanterns: { Lantern },
}

-- What a built map exposes (from a Layout, or read from instances in Studio).
export type MarkerSet = {
	mapId: string?,
	objective: Point?,
	spawns: { { id: string, position: Point, group: string, district: string? } },
	cameras: { [string]: boolean },
	lanterns: number,
}

local MapLayout = {}

-- The collision group of visual pieces that stop the camera (Server/Maps/MapVisuals): it collides
-- with Default (camera rays, the pumpkin), never with characters. Shared so client-moved art (The
-- First Knock's shut gate leaves) can take the same treatment.
MapLayout.OCCLUDER_GROUP = "MapOccluder"

-- TUNABLE layout rules for the 16-player envelope.
MapLayout.RULES = table.freeze({
	FFA_SPAWNS = 16,
	MIN_SPAWN_SPACING = 18, -- studs between FFA spawns
	MIN_SPAWN_OBJECTIVE_DISTANCE = 45, -- ~3 s of running at walk speed 16
	MIN_LANE_WIDTH = 10, -- 16 players never jam a corridor narrower than this
	MIN_LOOPS = 3,
	SIGHTLINE_BLOCK_HEIGHT = 3, -- cover at least this tall breaks a spawn's view of the objective
	MAX_LANTERNS = 32, -- dynamic light budget (mobile)
})

function MapLayout.point(x: number, y: number, z: number): Point
	return { x = x, y = y, z = z }
end

local function flatDistance(a: Point, b: Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- `p` in the box's local XZ frame (yaw undone).
local function toLocal(box: Box, x: number, z: number): (number, number)
	local dx, dz = x - box.center.x, z - box.center.z
	local yaw = math.rad(box.yaw or 0)
	local c, s = math.cos(yaw), math.sin(yaw)
	return dx * c - dz * s, dx * s + dz * c
end

-- Whether the XZ point lies inside the box footprint (plus `margin`).
function MapLayout.inside(box: Box, x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local lx, lz = toLocal(box, x, z)
	if box.shape == "cylinder" then
		local radius = math.max(box.size.x, box.size.z) / 2 + m
		return lx * lx + lz * lz <= radius * radius
	end
	return math.abs(lx) <= box.size.x / 2 + m and math.abs(lz) <= box.size.z / 2 + m
end

-- Whether the XZ segment a→b crosses the box footprint (sampled every half stud).
function MapLayout.crosses(box: Box, a: Point, b: Point): boolean
	local length = flatDistance(a, b)
	local steps = math.max(1, math.ceil(length * 2))
	for i = 0, steps do
		local t = i / steps
		if MapLayout.inside(box, a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t) then
			return true
		end
	end
	return false
end

-- The boxes that break the line between `a` and `b` (solid, or cover tall enough).
function MapLayout.sightlineBlockers(layout: Layout, a: Point, b: Point): { string }
	local out = {}
	for _, box in layout.boxes do
		local blocks = box.kind == "solid"
			or (box.kind == "cover" and box.size.y >= MapLayout.RULES.SIGHTLINE_BLOCK_HEIGHT)
		if blocks and MapLayout.crosses(box, a, b) then
			table.insert(out, box.id)
		end
	end
	return out
end

local function within(bounds: { min: Point, max: Point }, p: Point): boolean
	return p.x >= bounds.min.x
		and p.x <= bounds.max.x
		and p.z >= bounds.min.z
		and p.z <= bounds.max.z
end

-- The markers a layout produces when built (the same shape Studio reads back).
function MapLayout.markers(layout: Layout): MarkerSet
	local spawns = {}
	for _, spawn in layout.spawns do
		table.insert(spawns, {
			id = spawn.id,
			position = spawn.position,
			group = spawn.group,
			district = spawn.district,
		})
	end
	local cameras = {}
	for _, camera in layout.cameras do
		cameras[camera.id] = true
	end
	return {
		mapId = layout.mapId,
		objective = layout.objective.position,
		spawns = spawns,
		cameras = cameras,
		lanterns = #layout.lanterns,
	}
end

-- Problems with a built map's markers (runtime-checkable rules). Empty = ready to host.
function MapLayout.validateMarkers(markers: MarkerSet, requiredCameras: { string }): { string }
	local problems = {}
	if not markers.objective then
		table.insert(problems, "no objective (PumpkinHome) marker")
	end
	local ffa = {}
	local ids: { [string]: boolean } = {}
	for _, spawn in markers.spawns do
		if ids[spawn.id] then
			table.insert(problems, "duplicate spawn id " .. spawn.id)
		end
		ids[spawn.id] = true
		if spawn.group == "ffa" then
			table.insert(ffa, spawn)
		end
	end
	local rules = MapLayout.RULES
	if #ffa < rules.FFA_SPAWNS then
		table.insert(problems, string.format("%d FFA spawns, need %d", #ffa, rules.FFA_SPAWNS))
	end
	for i = 1, #ffa do
		for j = i + 1, #ffa do
			local d = flatDistance(ffa[i].position, ffa[j].position)
			if d < rules.MIN_SPAWN_SPACING then
				table.insert(
					problems,
					string.format("spawns %s and %s only %.1f apart", ffa[i].id, ffa[j].id, d)
				)
			end
		end
		local objective = markers.objective
		if objective then
			local d = flatDistance(ffa[i].position, objective)
			if d < rules.MIN_SPAWN_OBJECTIVE_DISTANCE then
				table.insert(
					problems,
					string.format("spawn %s only %.1f from the objective", ffa[i].id, d)
				)
			end
		end
	end
	for _, id in requiredCameras do
		if not markers.cameras[id] then
			table.insert(problems, "missing camera marker " .. id)
		end
	end
	if markers.lanterns > rules.MAX_LANTERNS then
		table.insert(
			problems,
			string.format(
				"%d lanterns exceed the %d light budget",
				markers.lanterns,
				rules.MAX_LANTERNS
			)
		)
	end
	return problems
end

-- Problems with a layout (design-time rules on top of the marker rules). Empty = valid.
function MapLayout.validate(layout: Layout, requiredCameras: { string }): { string }
	local problems = MapLayout.validateMarkers(MapLayout.markers(layout), requiredCameras)
	local rules = MapLayout.RULES
	local ids: { [string]: boolean } = {}
	local function unique(id: string)
		if ids[id] then
			table.insert(problems, "duplicate id " .. id)
		end
		ids[id] = true
	end
	for _, box in layout.boxes do
		unique(box.id)
	end
	for _, spawn in layout.spawns do
		unique(spawn.id)
	end
	for _, camera in layout.cameras do
		unique(camera.id)
	end
	for _, lantern in layout.lanterns do
		unique(lantern.id)
	end
	unique(layout.objective.id)

	local objective = layout.objective.position
	if not within(layout.bounds, objective) then
		table.insert(problems, "objective outside the map bounds")
	end
	for _, box in layout.boxes do
		if
			(box.kind == "solid" or box.kind == "cover")
			and MapLayout.inside(box, objective.x, objective.z)
		then
			table.insert(problems, "objective inside " .. box.id)
		end
	end
	for _, spawn in layout.spawns do
		if not within(layout.bounds, spawn.position) then
			table.insert(problems, "spawn " .. spawn.id .. " outside the map bounds")
		end
		for _, box in layout.boxes do
			if
				box.kind ~= "decor" and MapLayout.inside(box, spawn.position.x, spawn.position.z, 2)
			then
				table.insert(problems, string.format("spawn %s inside %s", spawn.id, box.id))
			end
		end
		-- No spawn looks straight at the objective: something solid breaks the line.
		if #MapLayout.sightlineBlockers(layout, spawn.position, objective) == 0 then
			table.insert(
				problems,
				"spawn " .. spawn.id .. " has an open sightline to the objective"
			)
		end
	end
	local lanes: { [string]: boolean } = {}
	for _, lane in layout.lanes do
		lanes[lane.id] = true
		if lane.width < rules.MIN_LANE_WIDTH then
			table.insert(
				problems,
				string.format(
					"lane %s is %.1f wide (min %d)",
					lane.id,
					lane.width,
					rules.MIN_LANE_WIDTH
				)
			)
		end
	end
	if #layout.loops < rules.MIN_LOOPS then
		table.insert(
			problems,
			string.format("%d route loops, need %d", #layout.loops, rules.MIN_LOOPS)
		)
	end
	for _, loop in layout.loops do
		for _, laneId in loop.lanes do
			if not lanes[laneId] then
				table.insert(problems, "loop " .. loop.id .. " uses unknown lane " .. laneId)
			end
		end
	end
	for _, camera in layout.cameras do
		if
			not within({
				min = MapLayout.point(layout.bounds.min.x - 80, 0, layout.bounds.min.z - 80),
				max = MapLayout.point(layout.bounds.max.x + 80, 0, layout.bounds.max.z + 80),
			}, camera.position)
		then
			table.insert(problems, "camera " .. camera.id .. " is far outside the map")
		end
	end
	return problems
end

-- Counts per value of a spawn field (district or wing), for balance checks.
function MapLayout.countBy(layout: Layout, field: "district" | "wing"): { [string]: number }
	local out: { [string]: number } = {}
	for _, spawn in layout.spawns do
		local key = spawn[field]
		out[key] = (out[key] or 0) + 1
	end
	return out
end

return table.freeze(MapLayout)
