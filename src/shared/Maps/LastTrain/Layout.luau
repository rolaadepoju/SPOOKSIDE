--!strict
-- LAST TRAIN: the moonlit trainyard. Production layout (blockout pass 1) for BOTH Keep the Pumpkin
-- and Capture the Pumpkin: one yard, one set of collision, two marker sets.
--
--   N (z-)                  coal yard NW / water tower NE (north flank)
--   ┌──────────┬────────────────────────────────────────────────┬──────────┐
--   │ engine   │  freight shed     rakes  ═══  gantry ramp  ═══   rakes     │ engine  │
--   │ shed pod │ DEPOT A ─gate─ PLATFORM ─ ticket office ┃ TURNTABLE ┃ ... DEPOT B │ shed pod│
--   │ (spawns) │  (hearth)                       engine · tender · gantry   (hearth) │ (spawns)│
--   └──────────┴────────────────────────────────────────────────┴──────────┘
--   S (z+)                  water tower SW / coal yard SE (south flank)
--
-- Team A holds the WEST depot (x < 0), team B the EAST depot, the second a 180 degree rotation of the
-- first about the turntable: every collision box below exists twice, `<id>_a` and `<id>_b`, with
-- (x, z) -> (-x, -z) and yaw + 180 (specs check it). Boxes with an `asset` are gameplay collision
-- (an invisible part in the built map) and the anchor for that Blender kit asset, exactly as in
-- CrookedSuburb/Layout: the mesh pivot (base centre, front = local -Z) sits at the box's base
-- centre with the box's yaw. Visual-only set dressing and ground art live in Dressing.luau.
--
-- HEIGHT BANDS (TEAM_MODE_MAP_REQUIREMENTS M3): every surface a player or pumpkin can rest on is
-- either reachable by every monster (platform decks 1.2, turntable 1.5, the gantry deck at 12
-- reached by 40-stud ramps) or out of every monster's reach (roofs, wall tops, rake roofs, coal
-- hills, the water tower: all 11 or taller and not walkable). The builder tags those `NoRest`.
--
-- The Keep the Pumpkin layout is this table's own fields (spawns "ffa", `objective` on the turntable
-- hub). The Capture variant is `capture`: homes, team spawn groups, the hearth exits, the route
-- graph and the side-reveal cameras. Both share boxes, lanes, lanterns and cameras.
--
-- Unit: studs. +x east (team B), +z south, y up, ground at 0.

local MapLayout = require(script.Parent.Parent.MapLayout)

type Box = MapLayout.Box
local P = MapLayout.point

export type Home = { team: number, id: string, position: MapLayout.Point }

export type GraphNode = { id: string, x: number, z: number, y: number? }
-- kind: room | main | flank | shortcut | vertical | spawn. `raised` edges run on the gantry (their
-- length is the 3D distance); every other edge is measured on the collision grid (Analysis).
export type GraphEdge = {
	from: string,
	to: string,
	kind: string,
	raised: boolean?,
	declaredWidth: number?,
}

export type Capture = {
	homes: { Home },
	spawns: { MapLayout.Spawn },
	-- Where each team's hearth opens to the yard (one point just outside each opening) and the
	-- stand it opens from. Index: team 1 / 2.
	hearthExits: { { front: MapLayout.Point, left: MapLayout.Point, right: MapLayout.Point } },
	graph: { nodes: { GraphNode }, edges: { GraphEdge }, teams: { { ped: string, spawn: string } } },
	cameras: { MapLayout.CameraMarker },
	-- The three independent objective routes, named; each is a list of waypoints the analysis walks.
	routes: { { id: string, kind: string, via: { MapLayout.Point } } },
}

export type LastTrainLayout = {
	mapId: string,
	floorY: number,
	oobDepth: number,
	protectRadius: number,
	bounds: { min: MapLayout.Point, max: MapLayout.Point },
	objective: { id: string, position: MapLayout.Point },
	spawns: { MapLayout.Spawn },
	boxes: { Box },
	lanes: { MapLayout.Lane },
	loops: { MapLayout.Loop },
	cameras: { MapLayout.CameraMarker },
	lanterns: { MapLayout.Lantern },
	capture: Capture,
}

local boxes: { Box } = {}

type Opts = {
	cy: number?, -- centre height (default: sitting on the ground)
	asset: string?,
	assetB: string?, -- the B-side asset when it differs (the second depot, the mirrored platform)
	yaw: number?,
	shape: ("box" | "cylinder")?,
	partOf: string?,
	scale: number?,
}

local function insert(
	id: string,
	kind: MapLayout.BoxKind,
	x: number,
	z: number,
	size: MapLayout.Point,
	cy: number?,
	asset: string?,
	yaw: number,
	opts: Opts?,
	partOf: string?
)
	table.insert(boxes, {
		id = id,
		kind = kind,
		center = P(x, cy or size.y / 2, z),
		size = size,
		asset = asset,
		yaw = if yaw ~= 0 then yaw else nil,
		shape = opts and opts.shape,
		scale = opts and opts.scale,
		partOf = partOf,
	})
end

-- A box on the A (west) half, plus its 180 degree twin on the B half. `partOf` names another `put`
-- box by its base id: each copy points at the same-side copy.
local function put(
	id: string,
	kind: MapLayout.BoxKind,
	x: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	opts: Opts?
)
	local yaw = if opts and opts.yaw then opts.yaw else 0
	local asset = opts and opts.asset
	local assetB = if opts and opts.assetB then opts.assetB else asset
	local cy = opts and opts.cy
	local parent = opts and opts.partOf
	local size = P(sx, sy, sz)
	insert(
		id .. "_a",
		kind,
		x,
		z,
		size,
		cy,
		asset,
		yaw,
		opts,
		if parent then parent .. "_a" else nil
	)
	insert(
		id .. "_b",
		kind,
		-x,
		-z,
		size,
		cy,
		assetB,
		(yaw + 180) % 360,
		opts,
		if parent then parent .. "_b" else nil
	)
end

-- A box on the centre line (its own twin: the yard is symmetric about the origin).
local function mid(
	id: string,
	kind: MapLayout.BoxKind,
	x: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	opts: Opts?
)
	insert(
		id,
		kind,
		x,
		z,
		P(sx, sy, sz),
		opts and opts.cy,
		opts and opts.asset,
		if opts and opts.yaw then opts.yaw else 0,
		opts,
		opts and opts.partOf
	)
end

type Gap = {
	a: number,
	b: number,
	door: number?, -- a lintel from this height up
	sill: number?, -- a window: solid below `sill`, solid above `top`
	top: number?,
}

-- A wall of `thick` and `height` along an axis between `from` and `to`, with doors and windows.
-- axis "x": runs along x at z = fixed; axis "z": runs along z at x = fixed.
local function run(
	id: string,
	axis: string,
	fixed: number,
	from: number,
	to: number,
	thick: number,
	height: number,
	gaps: { Gap },
	asset: string?,
	partOf: string? -- the shell whose mesh draws this wall (its collision only)
)
	local sorted = table.clone(gaps)
	table.sort(sorted, function(l, r)
		return l.a < r.a
	end)
	local function seg(name: string, a: number, b: number, y0: number, y1: number)
		if b - a < 0.01 or y1 - y0 < 0.01 then
			return
		end
		local mid_ = (a + b) / 2
		local h = y1 - y0
		local opts: Opts = { cy = y0 + h / 2, asset = asset, partOf = partOf }
		if axis == "x" then
			put(name, "solid", mid_, fixed, b - a, h, thick, opts)
		else
			put(name, "solid", fixed, mid_, thick, h, b - a, opts)
		end
	end
	local cursor = from
	local count = 0
	for _, gap in sorted do
		count += 1
		seg(string.format("%s_w%d", id, count), cursor, gap.a, 0, height)
		if gap.door then
			seg(string.format("%s_lintel%d", id, count), gap.a, gap.b, gap.door, height)
		elseif gap.sill and gap.top then
			seg(string.format("%s_sill%d", id, count), gap.a, gap.b, 0, gap.sill)
			seg(string.format("%s_head%d", id, count), gap.a, gap.b, gap.top, height)
		end
		cursor = gap.b
	end
	seg(string.format("%s_w%d", id, count + 1), cursor, to, 0, height)
end

-- ===== Depot hearths: the A depot on the west, a crooked hall with a platform gate, a freight door
-- and a ticket door; three entrances plus two 8 x 6 throw windows (M8). Walls are 18 tall: no roof
-- is reachable. Interior x -169.5..-132, z -22..22; the stand is at (-146, 0). ----------------------
local HOME_X = 146
local STAND_Y = 1.0
local WALL = 18
-- The shell carries the depot mesh; the wall boxes below are its collision.
put("depot_shell", "decor", -150.75, 0, 50, WALL, 43.5, {
	yaw = -90, -- the depot's front (the platform gate) faces east, toward the yard
	asset = "LT_DepotA",
	assetB = "LT_DepotB",
})
run(
	"hall_n",
	"x",
	-23.5,
	-172.5,
	-129,
	3,
	WALL,
	{ { a = -156, b = -140, door = 10 } },
	nil,
	"depot_shell"
)
run(
	"hall_s",
	"x",
	23.5,
	-172.5,
	-129,
	3,
	WALL,
	{ { a = -156, b = -140, door = 10 } },
	nil,
	"depot_shell"
)
put("hall_w", "solid", -171, 0, 3, WALL, 50, { partOf = "depot_shell" })
run("hall_e", "z", -130.5, -25, 25, 3, WALL, {
	{ a = -20, b = -12, sill = 3, top = 9 },
	{ a = -8, b = 8, door = 11 },
	{ a = 12, b = 20, sill = 3, top = 9 },
}, nil, "depot_shell")
-- The stand: a low round dais; the team pumpkin rests on top (CaptureHome marker, y 1.0).
put(
	"stand_dais",
	"walkable",
	-HOME_X,
	0,
	14,
	STAND_Y,
	14,
	{ shape = "cylinder", asset = "LT_StandDais" }
)
-- Pillars behind the stand break Pounce lines across the room.
put(
	"hall_pillar_n",
	"solid",
	-160,
	-10,
	2.8,
	WALL,
	2.8,
	{ shape = "cylinder", partOf = "depot_shell" }
)
put(
	"hall_pillar_s",
	"solid",
	-160,
	10,
	2.8,
	WALL,
	2.8,
	{ shape = "cylinder", partOf = "depot_shell" }
)

-- ===== Platforms: low lantern-lit decks in front of each gate (reachable by everyone) ------------
put(
	"platform",
	"walkable",
	-115,
	0,
	18,
	1.2,
	44,
	{ asset = "LT_Platform_A", assetB = "LT_Platform_B" }
)
put("platform_ramp_w", "ramp", -126, 0, 16, 1.2, 4, { yaw = 90, partOf = "platform" })
put("platform_ramp_e", "ramp", -104, 0, 16, 1.2, 4, { yaw = -90, partOf = "platform" })
put("platform_ramp_n", "ramp", -115, -24, 14, 1.2, 4, { yaw = 0, partOf = "platform" })
put("platform_ramp_s", "ramp", -115, 24, 14, 1.2, 4, { yaw = 180, partOf = "platform" })
-- Canopy posts at the deck corners (iron, 12 tall, out of the walking lines).
for i, spot in { { -121, -21 }, { -121, 21 }, { -109, -21 }, { -109, 21 } } do
	put(
		"platform_post_" .. i,
		"solid",
		spot[1],
		spot[2],
		1.6,
		12,
		1.6,
		{ shape = "cylinder", partOf = "platform" }
	)
end

-- ===== The ticket office breaks the stand-to-stand sightline along the main track -----------------
put("ticket_office", "solid", -91, 0, 18, 14, 12, { asset = "LT_TicketOffice" })

-- ===== Spawn pods: an engine shed (north-west) and a ticket yard (south-west) per team. Each is a
-- walled yard (14 tall) with two exits: a south/north gap toward the hall door and an east gap
-- forward. The spawns sit 18 apart in a 2 x 2 block. ----------------------------------------------
local function pod(id: string, zs: number)
	-- zs: 1 = north pod (z < 0), -1 = south pod.
	local function span(a: number, b: number): (number, number)
		local lo, hi = a * zs, b * zs
		return math.min(lo, hi), math.max(lo, hi)
	end
	local lo, hi = span(-101, -65)
	local g0, g1 = span(-92, -78)
	run(id .. "_e", "z", -134.5, lo, hi, 3, 14, { { a = g0, b = g1 } }, nil, id .. "_shell")
	put(id .. "_w", "solid", -171.5, -83 * zs, 3, 14, 36, { partOf = id .. "_shell" })
	run(
		id .. "_s",
		"x",
		-66.5 * zs,
		-173,
		-133,
		3,
		14,
		{ { a = -158, b = -144 } },
		nil,
		id .. "_shell"
	)
	put(id .. "_n", "solid", -153, -99.5 * zs, 40, 14, 3, { partOf = id .. "_shell" })
	put(id .. "_shell", "decor", -153, -83 * zs, 40, 14, 36, {
		asset = if zs > 0 then "LT_EngineShed" else "LT_TicketYard",
	})
end
pod("pod_nw", 1)
pod("pod_sw", -1)

-- ===== North flank (A side): freight shed and the coal yard ---------------------------------------
put("freight_shed", "solid", -108, -46, 26, 14, 12, { asset = "LT_FreightShed" })
put(
	"coal_hill_1",
	"solid",
	-88,
	-84,
	24,
	12,
	24,
	{ shape = "cylinder", asset = "LT_CoalHill", yaw = 20 }
)
put(
	"coal_hill_2",
	"solid",
	-52,
	-76,
	20,
	11,
	20,
	{ shape = "cylinder", asset = "LT_CoalHill_S", yaw = 140 }
)
put("coal_trestle", "solid", -124, -72, 10, 12, 8, { asset = "LT_CoalTrestle" })

-- ===== South flank (A side): the annex and the water tower ----------------------------------------
put("annex", "solid", -108, 46, 26, 14, 12, { asset = "LT_Annex", yaw = 180 })
put("water_tower", "solid", -82, 82, 13, 30, 13, { shape = "cylinder", asset = "LT_WaterTower" })
put("pump_house", "solid", -52, 72, 12, 12, 12, { asset = "LT_PumpHouse" })

-- ===== The track field: two rakes of boxcars per side leave a 14-wide crossing between them -----
for i, spot in { { -77, -34 }, { -37, -34 }, { -77, 34 }, { -37, 34 } } do
	put("rake_" .. i, "solid", spot[1], spot[2], 26, 12, 9, { asset = "LT_BoxcarRake" })
end

-- ===== Crates: low cover (4 tall) that breaks throwing lines without sealing a lane ---------------
for i, spot in
	{
		{ -164, -45 },
		{ -164, 45 },
	}
do
	put(
		"crates_" .. i,
		"cover",
		spot[1],
		spot[2],
		6,
		4,
		6,
		{ asset = "LT_CrateStack", yaw = (i * 37) % 90 }
	)
end

-- ===== Back sidings: density for Keep the Pumpkin ---------------
-- Two coal wagons on each far siding (north and south edges): cover and silhouette, clear of every lane.
-- A second trestle and crate stacks behind the flank lanes (cover for Keep, never in a lane).
put("coal_trestle_2", "solid", -32, -82, 10, 12, 8, { asset = "LT_CoalTrestle", yaw = 12 })
for i, spot in { { -60, -84 }, { -14, -75 }, { 14, -75 } } do
	put(
		"yard_crates_" .. i,
		"cover",
		spot[1],
		spot[2],
		6,
		4,
		6,
		{ asset = "LT_CrateStack", yaw = i * 53 }
	)
end
put("wagons_near", "solid", -24, -96, 22, 11, 8, { asset = "LT_CoalWagons" })
put("wagons_far", "solid", 24, -96, 22, 11, 8, { asset = "LT_CoalWagons" })

-- ===== The turntable, the engine and its tender, and the signal gantry (centre) -------------------
-- Rim 0.5, deck 1.0, hub dais 1.5: each step is 0.5, no ramps needed. The engine and the tender are
-- 14 tall (boiler tops unreachable) and sit at the bridge's two ends; the hub between them is open.
mid("turntable_rim", "walkable", 0, 0, 50, 0.5, 50, { shape = "cylinder", asset = "LT_Turntable" })
mid(
	"turntable_deck",
	"walkable",
	0,
	0,
	42,
	1.0,
	42,
	{ shape = "cylinder", partOf = "turntable_rim" }
)
mid("hub_dais", "walkable", 0, 0, 14, 1.5, 14, { shape = "cylinder", partOf = "turntable_rim" })
mid("engine", "solid", 0, -30, 9, 14, 24, { asset = "LT_Engine" })
mid("tender", "solid", 0, 30, 9, 14, 24, { asset = "LT_Tender" })
-- The gantry: a 12-high deck over the hub, entered by two 40-stud ramps (an 17 degree slope) on the
-- main track. Open sides: players drop off it into the lanes. Posts stand beside the deck.
mid("gantry_deck", "walkable", 0, 0, 60, 1, 10, { cy = 11.5, asset = "LT_SignalGantry" })
mid(
	"gantry_ramp_w",
	"ramp",
	-50,
	0,
	10,
	12,
	40,
	{ cy = 6, yaw = 90, asset = "LT_GantryRamp", partOf = "gantry_deck" }
)
mid(
	"gantry_ramp_e",
	"ramp",
	50,
	0,
	10,
	12,
	40,
	{ cy = 6, yaw = -90, asset = "LT_GantryRamp", partOf = "gantry_deck" }
)
for i, spot in { { -18, -5.8 }, { -18, 5.8 }, { 18, -5.8 }, { 18, 5.8 } } do
	mid(
		"gantry_post_" .. i,
		"solid",
		spot[1],
		spot[2],
		1.6,
		11,
		1.6,
		{ shape = "cylinder", partOf = "gantry_deck" }
	)
end

-- ===== Boundary: invisible walls outside an iron fence and the embankment (Dressing.luau) ---------
mid("bound_n", "boundary", 0, -116, 372, 40, 4)
mid("bound_s", "boundary", 0, 116, 372, 40, 4)
mid("bound_w", "boundary", -182, 0, 4, 40, 236)
mid("bound_e", "boundary", 182, 0, 4, 40, 236)

-- ===== Spawns ---------------------------------------------------------------------------------------
-- 16 FFA spawns (Keep): the flank yards behind the rakes, eight per half, all hidden from the hub.
-- 16 team spawns (Capture): the four pods, two per team, four per pod.
local ffa: { MapLayout.Spawn } = {}
local function ffaSpawn(id: string, x: number, z: number, district: string)
	local length = math.sqrt(x * x + z * z)
	table.insert(ffa, {
		id = id,
		position = P(x, 0, z),
		facing = { x = -x / length, z = -z / length },
		group = "ffa",
		district = district,
		wing = if x < 0 then "west" else "east",
	})
end
local FFA_A: { { id: string, x: number, z: number, district: string } } = {
	{ id = "n1", x = -94, z = -62, district = "north" },
	{ id = "n2", x = -112, z = -84, district = "north" },
	{ id = "n3", x = -70, z = -62, district = "north" },
	{ id = "n4", x = -113, z = -62, district = "north" },
	{ id = "s1", x = -94, z = 62, district = "south" },
	{ id = "s2", x = -112, z = 84, district = "south" },
	{ id = "s3", x = -70, z = 62, district = "south" },
	{ id = "s4", x = -113, z = 62, district = "south" },
}
for _, s in FFA_A do
	ffaSpawn("spawn_w_" .. s.id, s.x, s.z, s.district)
end
for _, s in FFA_A do
	-- the rotated twin sits in the opposite compass district
	ffaSpawn("spawn_e_" .. s.id, -s.x, -s.z, if s.district == "north" then "south" else "north")
end

local teamSpawns: { MapLayout.Spawn } = {}
local function teamSpawn(
	id: string,
	x: number,
	z: number,
	group: string,
	district: string,
	fx: number,
	fz: number
)
	local length = math.sqrt(fx * fx + fz * fz)
	table.insert(teamSpawns, {
		id = id,
		position = P(x, 0, z),
		facing = { x = fx / length, z = fz / length },
		group = group,
		district = district,
		wing = if group == "teamA" then "west" else "east",
	})
end
-- Each spawn faces its pod's forward (east) exit; team B is team A rotated 180 degrees.
for i, offset in { { -9, -9 }, { 9, -9 }, { -9, 9 }, { 9, 9 } } do
	local nx, nz = -150 + offset[1], -82 + offset[2]
	teamSpawn("team_a_nw" .. i, nx, nz, "teamA", "north", -134.5 - nx, -85 - nz)
	teamSpawn("team_b_se" .. i, -nx, -nz, "teamB", "south", 134.5 + nx, 85 + nz)
	local sx, sz = -150 + offset[1], 82 + offset[2]
	teamSpawn("team_a_sw" .. i, sx, sz, "teamA", "south", -134.5 - sx, 85 - sz)
	teamSpawn("team_b_ne" .. i, -sx, -sz, "teamB", "north", 134.5 + sx, -85 + sz)
end

-- ===== Routes, lanes, loops --------------------------------------------------------------------------
local lanes: { MapLayout.Lane } = {
	{
		id = "main_north",
		points = { P(-130, 0, -12), P(-90, 0, -17), P(0, 0, -14), P(90, 0, 17), P(130, 0, 12) },
		width = 16,
	},
	{
		id = "main_south",
		points = { P(-130, 0, 12), P(-90, 0, 17), P(0, 0, 14), P(90, 0, -17), P(130, 0, -12) },
		width = 16,
	},
	{
		id = "north_flank",
		points = {
			P(-148, 0, -24),
			P(-140, 0, -52),
			P(-110, 0, -64),
			P(0, 0, -58),
			P(110, 0, -64),
			P(140, 0, -52),
			P(148, 0, -24),
		},
		width = 14,
	},
	{
		id = "south_flank",
		points = {
			P(-148, 0, 24),
			P(-140, 0, 52),
			P(-110, 0, 64),
			P(0, 0, 58),
			P(110, 0, 64),
			P(140, 0, 52),
			P(148, 0, 24),
		},
		width = 14,
	},
	{
		id = "hub_ring",
		points = { P(0, 0, -30), P(30, 0, 0), P(0, 0, 30), P(-30, 0, 0), P(0, 0, -30) },
		width = 14,
	},
	{ id = "rake_cross_nw", points = { P(-57, 0, -24), P(-57, 0, -50) }, width = 14 },
	{ id = "rake_cross_sw", points = { P(-57, 0, 24), P(-57, 0, 50) }, width = 14 },
	{ id = "rake_cross_ne", points = { P(57, 0, -24), P(57, 0, -50) }, width = 14 },
	{ id = "rake_cross_se", points = { P(57, 0, 24), P(57, 0, 50) }, width = 14 },
	{ id = "pod_exit_nw", points = { P(-134, 0, -85), P(-110, 0, -76) }, width = 14 },
	{ id = "pod_exit_sw", points = { P(-134, 0, 85), P(-110, 0, 76) }, width = 14 },
}
local loops: { MapLayout.Loop } = {
	{ id = "hub_loop", lanes = { "hub_ring" } },
	{ id = "north_circuit", lanes = { "main_north", "rake_cross_nw", "north_flank" } },
	{ id = "south_circuit", lanes = { "main_south", "rake_cross_sw", "south_flank" } },
	{ id = "grand_loop", lanes = { "north_flank", "south_flank", "main_north", "main_south" } },
}

-- ===== Lanterns (warm lamps; <= 32): outside in -- pods and gates, platforms and rakes, the hub --
local lanterns: { MapLayout.Lantern } = {}
local function lantern(id: string, x: number, y: number, z: number, order: number)
	table.insert(lanterns, { id = id, position = P(x, y, z), igniteOrder = order })
	table.insert(
		lanterns,
		{ id = id:gsub("_a$", "_b"), position = P(-x, y, -z), igniteOrder = order }
	)
end
lantern("lamp_pod_nw_a", -150, 0, -82, 1)
lantern("lamp_pod_sw_a", -150, 0, 82, 1)
lantern("lamp_gate_n_a", -127, 0, -11, 1)
lantern("lamp_gate_s_a", -127, 0, 11, 1)
lantern("lamp_door_n_a", -136, 0, -28, 1)
lantern("lamp_door_s_a", -136, 0, 28, 1)
lantern("lamp_deck_nw_a", -122, 1.2, -20, 2)
lantern("lamp_deck_sw_a", -122, 1.2, 20, 2)
lantern("lamp_deck_ne_a", -104, 1.2, -20, 2)
lantern("lamp_deck_se_a", -104, 1.2, 20, 2)
lantern("lamp_office_a", -74, 0, -9, 2)
lantern("lamp_cross_n_a", -57, 0, -40, 2)
lantern("lamp_cross_s_a", -57, 0, 40, 2)
local hubLamps = { { 12, 12 }, { -12, 12 }, { 12, -12 }, { -12, -12 } }
for i, spot in hubLamps do
	table.insert(
		lanterns,
		{ id = "lamp_hub_" .. i, position = P(spot[1], 1.5, spot[2]), igniteOrder = 3 }
	)
end

-- ===== Cameras (intro/outro and the Capture side reveals) -------------------------------------------
local cameras: { MapLayout.CameraMarker } = {
	{ id = "intro_wide", position = P(0, 70, 150), lookAt = P(0, 14, -10), fov = 62 },
	{ id = "intro_lamps", position = P(-140, 9, 40), lookAt = P(-96, 4, 4), fov = 62 },
	{ id = "intro_depot", position = P(-104, 7, -34), lookAt = P(-150, 8, 0), fov = 58 },
	{ id = "intro_engine", position = P(34, 6, 40), lookAt = P(0, 8, -22), fov = 56 },
	{ id = "intro_hub", position = P(8, 7.5, 20), lookAt = P(0, 2, 0), fov = 55 },
	{ id = "intro_land", position = P(0, 34, 60), lookAt = P(0, 0, 0), fov = 65 },
	{ id = "outro_hub", position = P(10, 6, 14), lookAt = P(0, 3, 0), fov = 55 },
	{ id = "outro_engine", position = P(0, 24, 40), lookAt = P(0, 8, -30), fov = 60 },
	{ id = "outro_wide", position = P(0, 96, 130), lookAt = P(0, 0, -10), fov = 60 },
}
local captureCameras: { MapLayout.CameraMarker } = {
	-- Side reveals: your hearth, then the far depot across the yard.
	{ id = "capture_side_reveal_1", position = P(-118, 9, 18), lookAt = P(-148, 3, 0), fov = 58 },
	{ id = "capture_side_reveal_2", position = P(118, 9, -18), lookAt = P(148, 3, 0), fov = 58 },
}

-- ===== The Capture variant ---------------------------------------------------------------------------
local homes: { Home } = {
	{ team = 1, id = "home_a", position = P(-HOME_X, STAND_Y, 0) },
	{ team = 2, id = "home_b", position = P(HOME_X, STAND_Y, 0) },
}
local hearthExits = {
	{ front = P(-126, 0, 0), left = P(-148, 0, -28), right = P(-148, 0, 28) },
	{ front = P(126, 0, 0), left = P(148, 0, 28), right = P(148, 0, -28) },
}

-- Route graph: team A's half, then its 180 degree rotation (names A_ -> B_; the shared flank
-- crossings Cn / Cs swap). Coordinates are the layout's; Analysis measures the real edge lengths and
-- widths on the collision grid.
local TEMPLATE_NODES: { GraphNode } = {
	{ id = "A_ped", x = -HOME_X, z = 0 },
	{ id = "A_door_f", x = -128, z = 0 },
	{ id = "A_door_n", x = -148, z = -26 },
	{ id = "A_door_s", x = -148, z = 26 },
	{ id = "A_spawn", x = -150, z = -82 },
	{ id = "A_spawn2", x = -150, z = 82 },
	{ id = "A_pod_s", x = -151, z = -63 },
	{ id = "A_pod_s2", x = -151, z = 63 },
	{ id = "A_pod_e", x = -131, z = -85 },
	{ id = "A_pod_e2", x = -131, z = 85 },
	{ id = "A_platform", x = -115, z = 0, y = 1.2 },
	{ id = "A_kiosk_n", x = -90, z = -17 },
	{ id = "A_kiosk_s", x = -90, z = 17 },
	{ id = "A_foot", x = -76, z = 0 },
	{ id = "A_top", x = -30, z = 0, y = 12 },
	{ id = "A_cross_n", x = -57, z = -34 },
	{ id = "A_cross_s", x = -57, z = 34 },
	{ id = "A_freight", x = -136, z = -50 },
	{ id = "A_north_yard", x = -102, z = -60 },
	{ id = "A_coal", x = -70, z = -63 },
	{ id = "A_ticket", x = -136, z = 50 },
	{ id = "A_south_yard", x = -102, z = 60 },
	{ id = "A_water", x = -66, z = 58 },
	{ id = "Cn", x = 0, z = -56 },
	{ id = "Cs", x = 0, z = 56 },
	{ id = "C", x = 0, z = 0, y = 1.5 },
	{ id = "Cg", x = 0, z = 0, y = 12 },
}
local TEMPLATE_EDGES: { GraphEdge } = {
	{ from = "A_spawn", to = "A_pod_s", kind = "spawn" },
	{ from = "A_spawn", to = "A_pod_e", kind = "spawn" },
	{ from = "A_spawn2", to = "A_pod_s2", kind = "spawn" },
	{ from = "A_spawn2", to = "A_pod_e2", kind = "spawn" },
	{ from = "A_pod_s", to = "A_door_n", kind = "spawn" },
	{ from = "A_pod_s2", to = "A_door_s", kind = "spawn" },
	{ from = "A_pod_e", to = "A_north_yard", kind = "spawn" },
	{ from = "A_pod_e2", to = "A_south_yard", kind = "spawn" },
	{ from = "A_ped", to = "A_door_f", kind = "room" },
	{ from = "A_ped", to = "A_door_n", kind = "room" },
	{ from = "A_ped", to = "A_door_s", kind = "room" },
	{ from = "A_door_f", to = "A_platform", kind = "main" },
	{ from = "A_platform", to = "A_kiosk_n", kind = "main" },
	{ from = "A_platform", to = "A_kiosk_s", kind = "main" },
	{ from = "A_kiosk_n", to = "C", kind = "main" },
	{ from = "A_kiosk_s", to = "C", kind = "main" },
	{ from = "A_kiosk_n", to = "A_foot", kind = "shortcut" },
	{ from = "A_kiosk_s", to = "A_foot", kind = "shortcut" },
	{ from = "A_foot", to = "A_top", kind = "vertical", raised = true, declaredWidth = 10 },
	{ from = "A_top", to = "Cg", kind = "vertical", raised = true, declaredWidth = 10 },
	{ from = "Cg", to = "C", kind = "vertical", raised = true, declaredWidth = 10 },
	{ from = "A_kiosk_n", to = "A_cross_n", kind = "shortcut" },
	{ from = "A_kiosk_s", to = "A_cross_s", kind = "shortcut" },
	{ from = "A_cross_n", to = "A_north_yard", kind = "shortcut" },
	{ from = "A_cross_s", to = "A_south_yard", kind = "shortcut" },
	{ from = "A_door_n", to = "A_freight", kind = "flank" },
	{ from = "A_freight", to = "A_north_yard", kind = "flank" },
	{ from = "A_north_yard", to = "A_coal", kind = "flank" },
	{ from = "A_coal", to = "Cn", kind = "flank" },
	{ from = "A_door_s", to = "A_ticket", kind = "flank" },
	{ from = "A_ticket", to = "A_south_yard", kind = "flank" },
	{ from = "A_south_yard", to = "A_water", kind = "flank" },
	{ from = "A_water", to = "Cs", kind = "flank" },
	{ from = "A_pod_e", to = "A_cross_n", kind = "shortcut" },
	{ from = "A_pod_e2", to = "A_cross_s", kind = "shortcut" },
	{ from = "A_cross_n", to = "C", kind = "shortcut" },
	{ from = "A_cross_s", to = "C", kind = "shortcut" },
	{ from = "A_platform", to = "A_freight", kind = "shortcut" },
	{ from = "A_platform", to = "A_ticket", kind = "shortcut" },
}
local SHARED = { Cn = "Cs", Cs = "Cn" }

local function rotateName(id: string): string
	if string.sub(id, 1, 2) == "A_" then
		return "B_" .. string.sub(id, 3)
	end
	return SHARED[id] or id
end

local graphNodes: { GraphNode } = {}
local seenNode: { [string]: boolean } = {}
for _, n in TEMPLATE_NODES do
	graphNodes[#graphNodes + 1] = n
	seenNode[n.id] = true
end
for _, n in TEMPLATE_NODES do
	local twin = rotateName(n.id)
	if not seenNode[twin] then
		seenNode[twin] = true
		graphNodes[#graphNodes + 1] = { id = twin, x = -n.x, z = -n.z, y = n.y }
	end
end
local graphEdges: { GraphEdge } = {}
local seenEdge: { [string]: boolean } = {}
local function addEdge(a: string, b: string, e: GraphEdge)
	local key = if a < b then a .. "|" .. b else b .. "|" .. a
	if seenEdge[key] then
		return
	end
	seenEdge[key] = true
	graphEdges[#graphEdges + 1] = {
		from = a,
		to = b,
		kind = e.kind,
		raised = e.raised,
		declaredWidth = e.declaredWidth,
	}
end
for _, e in TEMPLATE_EDGES do
	addEdge(e.from, e.to, e)
end
for _, e in TEMPLATE_EDGES do
	addEdge(rotateName(e.from), rotateName(e.to), e)
end

-- The three independent objective routes (waypoints for the grid analysis).
local STAND_A, STAND_B = P(-HOME_X, STAND_Y, 0), P(HOME_X, STAND_Y, 0)
local routes = {
	{
		id = "main",
		kind = "main",
		via = { STAND_A, P(-128, 0, 0), P(0, 0, 0), P(128, 0, 0), STAND_B },
	},
	{
		id = "north_flank",
		kind = "flank",
		via = { STAND_A, P(-148, 0, -26), P(0, 0, -56), P(148, 0, -26), STAND_B },
	},
	{
		id = "south_flank",
		kind = "flank",
		via = { STAND_A, P(-148, 0, 26), P(0, 0, 56), P(148, 0, 26), STAND_B },
	},
}

local capture: Capture = {
	homes = homes,
	spawns = teamSpawns,
	hearthExits = hearthExits,
	graph = {
		nodes = graphNodes,
		edges = graphEdges,
		teams = { { ped = "A_ped", spawn = "A_spawn" }, { ped = "B_ped", spawn = "B_spawn" } },
	},
	cameras = captureCameras,
	routes = routes,
}

-- The Capture side reveals are ordinary camera markers on the built map too.
local allCameras: { MapLayout.CameraMarker } = table.clone(cameras)
for _, camera in captureCameras do
	table.insert(allCameras, camera)
end

local layout: LastTrainLayout = {
	mapId = "last_train",
	floorY = 0,
	oobDepth = 40,
	protectRadius = 18,
	bounds = { min = P(-180, 0, -114), max = P(180, 0, 114) },
	objective = { id = "pumpkin_home", position = P(0, 1.6, 0) },
	spawns = ffa,
	boxes = boxes,
	lanes = lanes,
	loops = loops,
	cameras = allCameras,
	lanterns = lanterns,
	capture = capture,
}

return layout
