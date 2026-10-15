--!strict
-- THE YARD: the Beginner place's world as data (docs/architecture/THE_YARD.md). A compact, crooked
-- monster training yard just inside town, directly south of the Beginner Keep arena (the real
-- Crooked Suburb match map, built at the origin by Maps/MapLoader). The server builds the world
-- from these numbers (Beginner/YardWorld) and observes players against them (Beginner/YardService);
-- the client reads the same numbers for its presentation (never for a decision). Studs; the floor
-- is y = 0; north is -Z (toward the arena).
--
--   z  106  the arena's Old Gate to the Woods (Crooked Suburb, its south edge; the arena's
--           boundary wall is at z 114)
--      130  THE KEEP GATE: the Yard's north gate, the path to the arena (rounds start through it)
--      186  THE BELL YARD: the town bell tower in the middle of a round paved yard (spawns ring it)
--      246  THE GRADUATION GATE at the far edge, a candle path leading to it
--   x  -64..-40  west: THE MONSTER HALL, four monster doors facing the yard
--       40..64   east: THE PRACTICE CORNER (scarecrows, hay, benches, toys)

export type Point = { x: number, y: number, z: number }
export type Rect = { id: string, xMin: number, xMax: number, zMin: number, zMax: number }

local function p(x: number, y: number, z: number): Point
	return table.freeze({ x = x, y = y, z = z })
end

local function rect(id: string, xMin: number, xMax: number, zMin: number, zMax: number): Rect
	return table.freeze({ id = id, xMin = xMin, xMax = xMax, zMin = zMin, zMax = zMax })
end

export type Door = {
	monster: string, -- MonsterCatalog id
	asset: string, -- the YardKit model (ServerStorage.YardKit.<asset>), TEMP stand-in when missing
	pivot: Point, -- the doorway's ground centre (the model's WorldPivot)
	yaw: number, -- degrees; the door's front (local -Z) turned to face the yard (+X)
	display: Point, -- where the display monster stands, in front of its door
	plaque: Point, -- the name plaque over the doorway
}

local Layout = {}

Layout.FLOOR_Y = 0
Layout.WALL_HEIGHT = 16 -- invisible bounds: higher than any jump, dash or burst launch
Layout.OUT_OF_BOUNDS_DEPTH = 40 -- the arena's (one simulation world for both)

-- The arena: Crooked Suburb at the origin, unmoved, so its own layout numbers hold. Its boundary
-- walls stand at +-114; the Yard keeps clear of them by ARENA_GAP.
Layout.ARENA_OFFSET = p(0, 0, 0)
Layout.ARENA_BOUNDS = rect("arena", -114, 114, -114, 114)
Layout.ARENA_GAP = 12

-- The walkable Yard (inside the invisible walls).
Layout.BOUNDS = rect("yard", -64, 64, 130, 246)
Layout.CENTER = p(0, 0, 186)

-- The town bell: the kit's bell tower in the middle of the yard (a solid footprint).
Layout.BELL = table.freeze({ center = p(0, 0, 186), size = 16, height = 44 })
-- The hero bell's frame (YardKit.YARD_HeroBell) at the head of the Keep path, facing it.
Layout.BELL_STAND = p(0, 0, 162)
Layout.PLAZA = table.freeze({ center = p(0, 0, 186), radius = 24 })

-- The Keep Gate (north) and the path to the arena's Old Gate beyond it.
Layout.KEEP_GATE = table.freeze({ center = p(0, 0, 130), width = 12, height = 12 })
Layout.OLD_GATE = p(0, 0, 106) -- the arena's own gate (Crooked Suburb layout `woods_gate`)

-- The Graduation Gate at the far edge, with a short walled alcove behind its leaves: stepping into
-- the alcove (the threshold) is walking through.
Layout.GRAD_GATE = table.freeze({ center = p(0, 0, 246), width = 10, height = 12, depth = 8 })

-- The Monster Hall: four doors on the west wall, each with its display monster in front.
Layout.HALL = rect("hall", -64, -40, 150, 222)
Layout.DOOR_OPENING = table.freeze({ width = 4.6, height = 7 }) -- the Blender doors' opening
local DOOR_X = -63.2
local DISPLAY_X = -55
Layout.DOORS = table.freeze({
	table.freeze({
		monster = "werewolf",
		asset = "YARD_Door_Werewolf",
		pivot = p(DOOR_X, 0, 159),
		yaw = -90,
		display = p(DISPLAY_X, 0, 159),
		plaque = p(DOOR_X + 0.8, 10.5, 159),
	}),
	table.freeze({
		monster = "witch",
		asset = "YARD_Door_Witch",
		pivot = p(DOOR_X, 0, 177),
		yaw = -90,
		display = p(DISPLAY_X, 0, 177),
		plaque = p(DOOR_X + 0.8, 10.5, 177),
	}),
	table.freeze({
		monster = "ghost",
		asset = "YARD_Door_Ghost",
		pivot = p(DOOR_X, 0, 195),
		yaw = -90,
		display = p(DISPLAY_X, 0, 195),
		plaque = p(DOOR_X + 0.8, 10.5, 195),
	}),
	table.freeze({
		monster = "skeleton",
		asset = "YARD_Door_Skeleton",
		pivot = p(DOOR_X, 0, 213),
		yaw = -90,
		display = p(DISPLAY_X, 0, 213),
		plaque = p(DOOR_X + 0.8, 10.5, 213),
	}),
} :: { Door })
Layout.DOOR_PROMPT_DISTANCE = 9 -- studs from the doorway that a door's CHOOSE prompt reaches

-- The Practice Corner (east).
Layout.PRACTICE = rect("practice", 40, 64, 150, 222)

-- Paths (paved, lit): the Keep path north and the candle path to the Graduation Gate.
Layout.KEEP_PATH = rect("keepPath", -6, 6, 130, 162)
Layout.GRAD_PATH = rect("gradPath", -6, 6, 210, 246)

-- Candles along the graduation path, woken in this order toward the exit (per player).
Layout.CANDLES = table.freeze({
	p(-5, 0, 214),
	p(5, 0, 214),
	p(-5, 0, 220),
	p(5, 0, 220),
	p(-5, 0, 226),
	p(5, 0, 226),
	p(-5, 0, 232),
	p(5, 0, 232),
	p(-5, 0, 238),
	p(5, 0, 238),
	p(-5, 0, 243),
	p(5, 0, 243),
})

-- Lamp posts: warm pools, always lit (the kit lamp hangs its lantern on local -X; `yaw` turns it).
Layout.LAMPS = table.freeze({
	{ at = p(-9, 0, 138), yaw = 180 },
	{ at = p(9, 0, 138), yaw = 0 },
	{ at = p(-9, 0, 154), yaw = 180 },
	{ at = p(9, 0, 154), yaw = 0 },
	{ at = p(-28, 0, 166), yaw = 135 },
	{ at = p(28, 0, 166), yaw = 45 },
	{ at = p(-28, 0, 206), yaw = 225 },
	{ at = p(28, 0, 206), yaw = -45 },
	{ at = p(-42, 0, 168), yaw = 180 },
	{ at = p(-42, 0, 204), yaw = 180 },
	{ at = p(42, 0, 168), yaw = 0 },
	{ at = p(42, 0, 204), yaw = 0 },
	{ at = p(-9, 0, 240), yaw = 180 },
	{ at = p(9, 0, 240), yaw = 0 },
})

-- Spawn markers: a ring around the bell, facing out into the yard (the bell yard's dressing).
Layout.SPAWN_RADIUS = 16
Layout.SPAWNS = table.freeze((function()
	local list = {}
	for i = 0, 15 do
		local a = (i + 0.5) / 16 * math.pi * 2
		table.insert(
			list,
			p(
				Layout.CENTER.x + math.cos(a) * Layout.SPAWN_RADIUS,
				0,
				Layout.CENTER.z + math.sin(a) * Layout.SPAWN_RADIUS
			)
		)
	end
	return list
end)() :: { Point })

-- Arrivals: where SOCIAL bodies appear (the Yard's SpawnLocations; docs/architecture/THE_YARD.md
-- §2). Bodies in the Yard are always social: only a player who pressed PLAY becomes a round actor,
-- and the round places its actors in the arena itself. Two arcs on the bell yard's west side,
-- every one facing the Monster Hall, so the first thing a player sees is their monster in front of
-- the doors (the bell tower never stands between them and the Hall).
Layout.ARRIVAL_FACING = p(-55, 0, 186) -- the Monster Hall's display line, mid-way along it
Layout.ARRIVALS = table.freeze((function()
	local list = {}
	for ring, radius in { 15, 21 } do
		for i = 0, 7 do
			local degrees = 112 + (i + (ring - 1) * 0.5) * (136 / 7.5)
			local a = math.rad(degrees)
			table.insert(
				list,
				p(Layout.CENTER.x + math.cos(a) * radius, 0, Layout.CENTER.z + math.sin(a) * radius)
			)
		end
	end
	return list
end)() :: { Point })

-- The named districts that must never overlap one another (spec-checked).
Layout.DISTRICTS = table.freeze({
	Layout.HALL,
	Layout.PRACTICE,
	rect(
		"plaza",
		Layout.PLAZA.center.x - Layout.PLAZA.radius,
		Layout.PLAZA.center.x + Layout.PLAZA.radius,
		Layout.PLAZA.center.z - Layout.PLAZA.radius,
		Layout.PLAZA.center.z + Layout.PLAZA.radius
	),
	Layout.KEEP_PATH,
	Layout.GRAD_PATH,
} :: { Rect })

-- Rules ------------------------------------------------------------------------------------------

-- Whether the Keep Gate shows open (the round's players go through it, and come back).
function Layout.keepGateOpen(phase: string?): boolean
	return phase == "Locked" or phase == "Loading" or phase == "Closed"
end

function Layout.inRect(r: Rect, x: number, z: number): boolean
	return x >= r.xMin and x <= r.xMax and z >= r.zMin and z <= r.zMax
end

function Layout.inYard(x: number, z: number): boolean
	return Layout.inRect(Layout.BOUNDS, x, z)
end

-- The Graduation Gate's threshold: past its leaves, inside the alcove.
function Layout.inGradThreshold(x: number, z: number): boolean
	local gate = Layout.GRAD_GATE
	return math.abs(x - gate.center.x) <= gate.width / 2
		and z >= gate.center.z + 1
		and z <= gate.center.z + gate.depth
end

function Layout.overlaps(a: Rect, b: Rect): boolean
	return a.xMin < b.xMax and b.xMin < a.xMax and a.zMin < b.zMax and b.zMin < a.zMax
end

function Layout.flatDistance(a: Point, b: Point): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- The door for a monster id, if the Hall has one.
function Layout.door(monster: string): Door?
	for _, door in Layout.DOORS do
		if door.monster == monster then
			return door
		end
	end
	return nil
end

return table.freeze(Layout)
