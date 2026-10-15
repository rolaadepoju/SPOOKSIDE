--!strict
-- The First Knock's world as data (docs/tutorial/THE_FIRST_KNOCK.md): one walk down a crooked lane,
-- straight ahead along -Z, each beat its own station. The server builds the world from these
-- numbers (Tutorial/FirstKnockWorld) and observes the player against them
-- (Tutorial/FirstKnockService); the client reads the same numbers for its presentation and its
-- prompts (never for a decision). Studs; the floor is y = 0.
--
--   z   +4  spawn, the lane with its lanterns and the crooked sign
--      -44  the knock door (closed until the player knocks)
--      -64  the inner dash gate (shuts when the player comes close)
--      -88  the pumpkin yard (grab, quick throw, heavy throw, the Lit Fuse)
--     -108  the hall gate
--     -139  the Monster Hall's four crooked doors (one display monster on each porch)
--     -143  the arena gate, between the two middle doors
--     -172  the bell ring (the final test)
--     -198  the town gate (opens after the reward; walking through it is the transfer)

export type Point = { x: number, y: number, z: number }

local function p(x: number, y: number, z: number): Point
	return table.freeze({ x = x, y = y, z = z })
end

export type Display = {
	monster: string, -- MonsterCatalog id
	plinth: Point, -- where the display monster stands
	mat: Point, -- where the player stands to choose it
	facing: number, -- yaw (degrees; 90 faces -X): side-on, previews run away from the player and any neighbour
}

local Layout = {}

Layout.FLOOR_Y = 0
Layout.OUT_OF_BOUNDS_DEPTH = 30
-- Invisible bounds: far higher than any jump, dash or burst launch. A live playtest saw a Lit Fuse
-- burst carry a ragdolled runner over the old 16-stud yard wall, so the walls are tall and the
-- service also returns anyone who leaves the stage's play area (Layout.inPlayArea).
Layout.WALL_HEIGHT = 48
Layout.RING_WALL_THICKNESS = 2 -- the yard and ring walls: a flung body never tunnels through

-- 0 Arrival and 1 the lane ---------------------------------------------------------------------
Layout.SPAWN = p(0, 0, 4)
Layout.LANE = table.freeze({ zFront = 10, zBack = -46, halfWidth = 7 })
Layout.ARRIVED_DISTANCE = 8 -- studs walked from the spawn that count as having arrived
Layout.ARRIVED_SECONDS = 8 -- or this long after the arrival (no camera metric to fail)
Layout.SIGN = p(6.8, 0, -15)
-- Arrival under StreamingEnabled: the server streams the spawn's street to the player before the
-- arrival body spawns, and tags the largest part of each ground tile and house this close to the
-- spawn; the client keeps its arrival veil up until it holds every tagged part (or the cap ran
-- out), so the arrival never opens on a void with only the lanterns in it.
Layout.ARRIVAL_TAG = "FirstKnockArrival"
Layout.ARRIVAL_COUNT = "ArrivalAnchors" -- map attribute: how many parts carry ARRIVAL_TAG
Layout.ARRIVAL_ANCHOR_RADIUS = 36
Layout.ARRIVAL_VEIL_MAX = 6 -- seconds: the veil never holds longer than this

-- True once the arrival may show: the map is here with every anchor (or it has none), or the cap
-- ran out. `expected` is the map's ARRIVAL_COUNT attribute (nil while no map has arrived).
function Layout.arrivalReady(present: number, expected: unknown, waited: number): boolean
	if waited >= Layout.ARRIVAL_VEIL_MAX then
		return true
	end
	if type(expected) ~= "number" then
		return false -- no map yet
	end
	return present >= expected
end
-- Lanterns along the lane, lit in this order on arrival.
Layout.LANTERNS = table.freeze({
	p(-7.5, 0, -2),
	p(7.5, 0, -8),
	p(-7.5, 0, -18),
	p(7.5, 0, -26),
	p(-7.5, 0, -34),
	p(7.5, 0, -40),
})

-- 2 The knock door ------------------------------------------------------------------------------
Layout.DOOR = table.freeze({
	center = p(0, 0, -44),
	width = 7,
	height = 10,
	knockRadius = 9, -- Grab pressed this close (and in front) knocks
	openDelay = 1.8, -- seconds of the door's answer before it swings open
})

-- 3 The dash gate -------------------------------------------------------------------------------
-- An alley between the two houses that flank the door.
Layout.DASH_CORRIDOR = table.freeze({ zFront = -44, zBack = -66, halfWidth = 4.5 })
Layout.DASH_GATE = table.freeze({ z = -64, width = 9, height = 10 })
Layout.DASH_CHECKPOINT = p(0, 0, -49)

-- 4-7 The pumpkin yard --------------------------------------------------------------------------
Layout.YARD = table.freeze({ center = p(0, 0, -88), radius = 19, entry = p(0, 0, -70) })
Layout.PUMPKIN_HOME = p(0, 0, -86)
-- A loose pumpkin farther than this from its current home, at rest, goes home at once (it left
-- the active area: over a wall, into a corner nobody reaches).
Layout.PUMPKIN_LEASH = 34

-- 8-9 The Monster Hall --------------------------------------------------------------------------
Layout.HALL_GATE = table.freeze({ z = -108, width = 9, height = 10 })
Layout.HALL = table.freeze({ zFront = -108, zBack = -143, halfWidth = 30, entry = p(0, 0, -114) })
Layout.DISPLAYS = table.freeze({
	table.freeze({
		monster = "werewolf",
		plinth = p(-24, 0, -138.5),
		mat = p(-24, 0, -129.5),
		facing = 90,
	}),
	table.freeze({
		monster = "witch",
		plinth = p(-10, 0, -138.5),
		mat = p(-10, 0, -129.5),
		facing = -90,
	}),
	table.freeze({
		monster = "ghost",
		plinth = p(10, 0, -138.5),
		mat = p(10, 0, -129.5),
		facing = 90,
	}),
	table.freeze({
		monster = "skeleton",
		plinth = p(24, 0, -138.5),
		mat = p(24, 0, -129.5),
		facing = -90,
	}),
} :: { Display })
Layout.CHOOSE_RADIUS = 5.5 -- standing this close to a display's mat and pressing Grab chooses it
Layout.PREVIEW_RADIUS = 11 -- coming this close to a display plays its attack preview
Layout.PREVIEW_COOLDOWN = 4.5 -- seconds between two previews of the same display

-- 10 The final test -----------------------------------------------------------------------------
Layout.ARENA_GATE = table.freeze({ z = -143, width = 7, height = 10 })
Layout.ARENA = table.freeze({ center = p(0, 0, -172), radius = 19, entry = p(0, 0, -157) })
Layout.BELL = p(-32, 0, -176)
-- The hero bell's frame (FirstKnockKit.FK_HeroBell), outside the ring wall, facing the ring.
-- Clear of the ring lamp at (-22, -166): at (-27, -161) the lamp post stood inside the frame.
Layout.BELL_STAND = p(-30, 0, -160)

-- 11-12 The reward and the town gate ------------------------------------------------------------
Layout.EXIT_GATE = table.freeze({ z = -198, width = 9, height = 10 })
Layout.EXIT_CHECKPOINT = p(0, 0, -186)
Layout.EXIT_CROSS_Z = -201 -- the player walking past this (gate open) starts the transfer

-- Where a player (re)spawns: the start of the station they are on.
Layout.CHECKPOINTS = table.freeze({
	ARRIVAL = Layout.SPAWN,
	KNOCK = Layout.SPAWN,
	DASH = Layout.DASH_CHECKPOINT,
	GRAB = Layout.YARD.entry,
	THROW_QUICK = Layout.YARD.entry,
	THROW_HEAVY = Layout.YARD.entry,
	LIT_FUSE = Layout.YARD.entry,
	MONSTER_CHOICE = Layout.HALL.entry,
	MONSTER_ATTACK = Layout.HALL.entry,
	FINAL_TEST = Layout.ARENA.entry,
	REWARD = Layout.EXIT_CHECKPOINT,
	GATE_OPEN = Layout.EXIT_CHECKPOINT,
	COMPLETE = Layout.EXIT_CHECKPOINT,
} :: { [string]: Point })

-- The pumpkin's home per stage: the yard for its lessons, the ring for the final test.
Layout.PUMPKIN_HOMES = table.freeze({
	FINAL_TEST = p(0, 0, -172),
} :: { [string]: Point })

-- The pumpkin lessons in the yard: while one runs and nobody holds the pumpkin, the client draws
-- its through-walls locator (live playtest: runners dashed straight past the low pumpkin).
Layout.PUMPKIN_LESSONS = table.freeze({
	GRAB = true,
	THROW_QUICK = true,
	THROW_HEAVY = true,
	LIT_FUSE = true,
} :: { [string]: boolean })

function Layout.pumpkinLesson(stage: unknown): boolean
	return type(stage) == "string" and Layout.PUMPKIN_LESSONS[stage] == true
end

-- The play area ---------------------------------------------------------------------------------
-- The walkable stations as flat shapes (the walls' inner faces) and which of them each stage may
-- use. A runner outside every allowed area for longer than OUT_OF_AREA_GRACE (thrown over a wall,
-- squeezed through a seam) is returned to the stage checkpoint by the server.
export type Area = {
	kind: "rect" | "circle",
	xMin: number,
	xMax: number,
	zMin: number,
	zMax: number,
	center: Point,
	radius: number,
}

local function rect(xMin: number, xMax: number, zMin: number, zMax: number): Area
	return table.freeze({
		kind = "rect" :: "rect",
		xMin = xMin,
		xMax = xMax,
		zMin = zMin,
		zMax = zMax,
		center = p(0, 0, 0),
		radius = 0,
	})
end

local function circle(center: Point, radius: number): Area
	return table.freeze({
		kind = "circle" :: "circle",
		xMin = 0,
		xMax = 0,
		zMin = 0,
		zMax = 0,
		center = center,
		radius = radius,
	})
end

Layout.OUT_OF_AREA_MARGIN = 3 -- studs of slack past an area's edge (walls, a body's width)
Layout.OUT_OF_AREA_GRACE = 0.6 -- seconds outside before the runner is returned

local laneEdge = Layout.LANE.halfWidth + 2
local passageHalf = Layout.ARENA_GATE.width / 2 + 0.6
local exitHalf = Layout.EXIT_GATE.width / 2 + 0.6
local alleyHalf = Layout.DASH_CORRIDOR.halfWidth
local yardTop = Layout.YARD.center.z + Layout.YARD.radius
local ringTop = Layout.ARENA.center.z + Layout.ARENA.radius
local ringBottom = Layout.ARENA.center.z - Layout.ARENA.radius
Layout.AREAS = table.freeze({
	lane = rect(-laneEdge, laneEdge, Layout.DOOR.center.z, Layout.LANE.zFront),
	alley = rect(-alleyHalf, alleyHalf, yardTop, Layout.DOOR.center.z),
	yard = circle(Layout.YARD.center, Layout.YARD.radius + 1),
	hall = rect(
		-Layout.HALL.halfWidth,
		Layout.HALL.halfWidth,
		Layout.HALL.zBack,
		Layout.HALL.zFront
	),
	passage = rect(-passageHalf, passageHalf, ringTop, Layout.ARENA_GATE.z),
	arena = circle(Layout.ARENA.center, Layout.ARENA.radius + 1),
	exit = rect(-exitHalf, exitHalf, Layout.EXIT_GATE.z - 14, ringBottom),
} :: { [string]: Area })

-- Every area up to the stage's frontier (a gate behind the runner may still stand open).
local LANE_ONLY = table.freeze({ "lane" })
local TO_YARD = table.freeze({ "lane", "alley", "yard" })
local TO_HALL = table.freeze({ "lane", "alley", "yard", "hall" })
local TO_RING = table.freeze({ "lane", "alley", "yard", "hall", "passage", "arena" })
local EVERYWHERE = table.freeze({ "lane", "alley", "yard", "hall", "passage", "arena", "exit" })
Layout.STAGE_AREAS = table.freeze({
	ARRIVAL = LANE_ONLY,
	KNOCK = LANE_ONLY,
	DASH = TO_YARD,
	GRAB = TO_YARD,
	THROW_QUICK = TO_YARD,
	THROW_HEAVY = TO_YARD,
	LIT_FUSE = TO_YARD,
	MONSTER_CHOICE = TO_HALL,
	MONSTER_ATTACK = TO_HALL,
	FINAL_TEST = TO_RING,
	REWARD = EVERYWHERE,
	GATE_OPEN = EVERYWHERE,
	COMPLETE = EVERYWHERE,
} :: { [string]: { string } })

function Layout.inArea(area: Area, point: Point, margin: number): boolean
	if area.kind == "circle" then
		return Layout.flatDistance(point, area.center) <= area.radius + margin
	end
	return point.x >= area.xMin - margin
		and point.x <= area.xMax + margin
		and point.z >= area.zMin - margin
		and point.z <= area.zMax + margin
end

-- True while `point` is inside the play area the stage allows (an unknown stage allows anywhere).
function Layout.inPlayArea(stage: string, point: Point): boolean
	local names = Layout.STAGE_AREAS[stage]
	if not names then
		return true
	end
	for _, name in names do
		if Layout.inArea(Layout.AREAS[name], point, Layout.OUT_OF_AREA_MARGIN) then
			return true
		end
	end
	return false
end

function Layout.checkpoint(stage: string): Point
	return Layout.CHECKPOINTS[stage] or Layout.SPAWN
end

function Layout.pumpkinHome(stage: string): Point
	return Layout.PUMPKIN_HOMES[stage] or Layout.PUMPKIN_HOME
end

-- Flat (x/z) distance between two points.
function Layout.flatDistance(a: Point, b: Point): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- The display at `point` within the choose radius, if any.
function Layout.displayAt(point: Point): Display?
	for _, display in Layout.DISPLAYS do
		if Layout.flatDistance(point, display.mat) <= Layout.CHOOSE_RADIUS then
			return display
		end
	end
	return nil
end

-- True when `point` is in front of the knock door and close enough to knock.
function Layout.atDoor(point: Point): boolean
	local door = Layout.DOOR.center
	return point.z > door.z and Layout.flatDistance(point, door) <= Layout.DOOR.knockRadius
end

-- Distance in front of the dash gate (positive before it, negative once past it).
function Layout.beforeDashGate(point: Point): number
	return point.z - Layout.DASH_GATE.z
end

return table.freeze(Layout)
