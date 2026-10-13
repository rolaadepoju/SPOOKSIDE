--!strict
-- THE CROOKED SUBURB AT THE EDGE OF THE WOODS: production layout (blockout pass 1).
--
--                         N (z−)          woods
--        NW house ─┐   ┌─ BELL TOWER ─┐   ┌─ NE house (cul-de-sac)
--                  │   │ terrace(+5) │   │
--    LEANING ROW   │  ramp  ──────  ramp │      GRAVEYARD EDGE
--    3 houses,     │        ring         │      iron fence, gates,
--    2 lantern ────┼──  ( LANTERN PLAZA ) ┼────  gravestones, crypt
--    alleys        │      pumpkin shrine │
--        SW house ─┘   hedges · mound(+4)└─ SE house
--                       PUMPKIN PATCH
--                     OLD GATE TO THE WOODS (S, z+)
--
-- Keep the Pumpkin plays the central district: the shrine on an open plaza, a ring street for
-- chases, and five districts that each offer a loop back to the plaza. The outer back lanes
-- (spawns) are a sixth loop; the four compass districts each hold four spawns (future Hoard 4×4)
-- and the west/east halves eight each (future Capture wings).
--
-- Every box with an `asset` is a TEMPORARY blockout proxy for that Blender kit asset
-- (art/blender/environment/crooked_suburb, manifest in assets/environment/crooked_suburb).

local MapLayout = require(script.Parent.Parent.MapLayout)

type Box = MapLayout.Box
local P = MapLayout.point

local boxes: { Box } = {}
local function box(
	id: string,
	kind: MapLayout.BoxKind,
	center: MapLayout.Point,
	size: MapLayout.Point,
	asset: string?,
	extra: { yaw: number?, shape: ("box" | "cylinder")? }?
)
	table.insert(boxes, {
		id = id,
		kind = kind,
		center = center,
		size = size,
		asset = asset,
		yaw = extra and extra.yaw,
		shape = extra and extra.shape,
	})
end

-- Central contest zone: Lantern Plaza and the Pumpkin Shrine ----------------------------------
box(
	"shrine_dais",
	"walkable",
	P(0, 0.5, 0),
	P(16, 1, 16),
	"CS_PumpkinShrine",
	{ shape = "cylinder" }
)
-- Curl benches: low cover around the plaza edge (throw shelter, never a fortress).
for i, angle in { 30, 150, 270 } do
	local a = math.rad(angle)
	box(
		"plaza_bench_" .. i,
		"cover",
		P(math.cos(a) * 17, 1.25, math.sin(a) * 17),
		P(7, 2.5, 2),
		"CS_Bench_Curl",
		{ yaw = -angle + 90 }
	)
end

-- North: the Crooked Bell Tower and its terrace ------------------------------------------------
box("bell_tower", "solid", P(0, 22, -64), P(16, 44, 14), "CS_BellTower")
box("tower_terrace", "walkable", P(0, 2.5, -50), P(40, 5, 10), nil)
box("terrace_ramp_w", "ramp", P(-25, 2.5, -50), P(8, 5, 10), nil, { yaw = 90 })
box("terrace_ramp_e", "ramp", P(25, 2.5, -50), P(8, 5, 10), nil, { yaw = -90 })
box("terrace_rail", "cover", P(0, 5.75, -45.4), P(22, 1.5, 0.6), "CS_Fence_Iron")

-- West: the Leaning Row (three crooked houses, two lantern alleys) ----------------------------
for i, z in { -36, 0, 36 } do
	local tall = i == 2
	box(
		"row_house_" .. i,
		"solid",
		P(-63, if tall then 13 else 12, z),
		P(18, if tall then 26 else 24, 20),
		if tall then "CS_House_B" else "CS_House_A",
		{ yaw = 90 }
	)
	-- The porch is part of the house mesh; these are its collision (deck and steps).
	box("row_porch_" .. i, "walkable", P(-51, 1.5, z), P(6, 3, 10), nil)
	box("row_steps_" .. i, "ramp", P(-46, 1.5, z), P(4, 3, 6), nil, { yaw = -90 })
end
-- The NW house sits close to the row; a picket fence closes the 9-stud gap (not a route).
box("row_fence_n", "cover", P(-62, 1.5, -50.5), P(18, 3, 1), "CS_Fence_Picket")
box("row_fence_s", "cover", P(-62, 1.5, 50.5), P(18, 3, 1), "CS_Fence_Picket")

-- East: the Graveyard Edge ---------------------------------------------------------------------
box("grave_fence_w1", "cover", P(52, 1.5, -22), P(1, 3, 16), "CS_Fence_Iron")
box("grave_fence_w2", "cover", P(52, 1.5, 0), P(1, 3, 8), "CS_Fence_Iron")
box("grave_fence_w3", "cover", P(52, 1.5, 22), P(1, 3, 16), "CS_Fence_Iron")
box("grave_fence_n", "cover", P(68, 1.5, -30), P(32, 3, 1), "CS_Fence_Iron")
box("grave_fence_s", "cover", P(68, 1.5, 30), P(32, 3, 1), "CS_Fence_Iron")
box("grave_fence_e1", "cover", P(84, 1.5, -17.5), P(1, 3, 25), "CS_Fence_Iron")
box("grave_fence_e2", "cover", P(84, 1.5, 17.5), P(1, 3, 25), "CS_Fence_Iron")
box("grave_crypt", "solid", P(70, 5, 0), P(10, 10, 12), "CS_Crypt")
for i, spot in
	{
		{ 59, -22, 8 },
		{ 64, -14, -12 },
		{ 76, -22, 14 },
		{ 60, 14, -6 },
		{ 66, 22, 10 },
		{ 78, 16, -15 },
		{ 58, -2, 4 },
		{ 79, -8, 7 },
	}
do
	local variant = ({ "A", "B", "C" })[(i - 1) % 3 + 1]
	box(
		"gravestone_" .. i,
		"cover",
		P(spot[1], 1.75, spot[2]),
		P(3, 3.5, 1.2),
		"CS_Gravestone_" .. variant,
		{ yaw = spot[3] }
	)
end

-- South: the Pumpkin Patch, the hay mound and the Old Gate to the Woods ------------------------
box("patch_hedge_w", "cover", P(-15, 1.75, 58), P(22, 3.5, 2), "CS_Hedge_Curl")
box("patch_hedge_e", "cover", P(15, 1.75, 58), P(22, 3.5, 2), "CS_Hedge_Curl")
box("hay_mound", "walkable", P(-14, 2, 70), P(14, 4, 14), nil, { shape = "cylinder" })
box("hay_mound_ramp", "ramp", P(-14, 2, 79.5), P(6, 4, 5), nil, { yaw = 180 })
for i, spot in { { 8, 66 }, { 18, 72 }, { 10, 80 }, { 24, 64 }, { -2, 76 }, { -26, 66 } } do
	box(
		"patch_pumpkins_" .. i,
		"decor",
		P(spot[1], 0.8, spot[2]),
		P(4, 1.6, 4),
		"CS_Pumpkin_Cluster",
		{ yaw = i * 37 }
	)
end
box("woods_gate", "solid", P(0, 9, 106), P(20, 18, 3), "CS_WoodsGate")

-- Corners: houses that close the districts and hide the spawn lanes ---------------------------
box("corner_house_nw", "solid", P(-60, 13, -64), P(26, 26, 24), "CS_House_B", { yaw = 180 })
box("corner_house_ne", "solid", P(60, 12, -64), P(26, 24, 24), "CS_House_A", { yaw = 180 })
box("corner_house_sw", "solid", P(-60, 12, 64), P(26, 24, 24), "CS_House_A")
box("corner_house_se", "solid", P(60, 13, 64), P(26, 26, 24), "CS_House_B")

-- Lamp posts (thin solids) and a crooked sign at each district mouth --------------------------
for i, spot in { { -40, -40, 45 }, { 40, -40, -45 }, { -40, 40, 135 }, { 40, 40, -135 } } do
	box(
		"district_sign_" .. i,
		"cover",
		P(spot[1], 2.5, spot[2]),
		P(1, 5, 1),
		"CS_Sign_Crooked",
		{ yaw = spot[3] }
	)
end

-- Boundary: the woods (spiral trees) around the outer lanes, invisible walls behind them -------
local treeIndex = 0
for _, edge in { -106, 106 } do
	for t = -96, 96, 16 do
		treeIndex += 1
		box("tree_ns_" .. treeIndex, "solid", P(t, 9, edge), P(3, 18, 3), "CS_Tree_Spiral", {
			shape = "cylinder",
		})
		if math.abs(t) < 96 then
			treeIndex += 1
			box("tree_ew_" .. treeIndex, "solid", P(edge, 9, t), P(3, 18, 3), "CS_Tree_Spiral", {
				shape = "cylinder",
			})
		end
	end
end
-- Accent trees inside the district (twisted silhouettes against the moon).
for i, spot in { { -30, -60 }, { 30, -60 }, { -44, 52 }, { 44, 52 }, { 36, 8 } } do
	box("accent_tree_" .. i, "solid", P(spot[1], 9, spot[2]), P(3, 18, 3), "CS_Tree_Spiral", {
		shape = "cylinder",
	})
end
box("bound_n", "boundary", P(0, 20, -114), P(236, 40, 4), nil)
box("bound_s", "boundary", P(0, 20, 114), P(236, 40, 4), nil)
box("bound_w", "boundary", P(-114, 20, 0), P(4, 40, 236), nil)
box("bound_e", "boundary", P(114, 20, 0), P(4, 40, 236), nil)

-- Spawns: the outer back lanes, four per district, each hidden from the shrine ----------------
local spawns: { MapLayout.Spawn } = {}
local function spawn(id: string, x: number, z: number, fx: number, fz: number, district: string)
	table.insert(spawns, {
		id = id,
		position = P(x, 0, z),
		facing = { x = fx, z = fz },
		group = "ffa",
		district = district,
		wing = if x < 0 then "west" else "east",
	})
end
spawn("spawn_n1", -62, -92, 1, 0, "north")
spawn("spawn_n2", -10, -92, -1, 0, "north")
spawn("spawn_n3", 10, -92, 1, 0, "north")
spawn("spawn_n4", 62, -92, -1, 0, "north")
spawn("spawn_s1", -62, 92, 1, 0, "south")
spawn("spawn_s2", -10, 92, -1, 0, "south")
spawn("spawn_s3", 10, 92, 1, 0, "south")
spawn("spawn_s4", 62, 92, -1, 0, "south")
spawn("spawn_w1", -92, -62, 0, 1, "west")
spawn("spawn_w2", -92, -36, 0, -1, "west")
spawn("spawn_w3", -92, 36, 0, 1, "west")
spawn("spawn_w4", -92, 62, 0, -1, "west")
spawn("spawn_e1", 92, -72, 0, 1, "east")
spawn("spawn_e2", 92, -36, 0, -1, "east")
spawn("spawn_e3", 92, 36, 0, 1, "east")
spawn("spawn_e4", 92, 72, 0, -1, "east")

-- Routes (centerlines and widths) and the loops they form -------------------------------------
local function ring(radius: number): { MapLayout.Point }
	local points = {}
	for i = 0, 16 do
		local a = i / 16 * 2 * math.pi
		table.insert(points, P(math.cos(a) * radius, 0, math.sin(a) * radius))
	end
	return points
end
local lanes: { MapLayout.Lane } = {
	{ id = "inner_ring", points = ring(30), width = 16 },
	{
		id = "outer_lanes",
		points = { P(-92, 0, -92), P(92, 0, -92), P(92, 0, 92), P(-92, 0, 92), P(-92, 0, -92) },
		width = 14,
	},
	{ id = "west_street", points = { P(-43, 0, -46), P(-43, 0, 46) }, width = 10 },
	{ id = "alley_north", points = { P(-38, 0, -18), P(-92, 0, -18) }, width = 16 },
	{ id = "alley_south", points = { P(-38, 0, 18), P(-92, 0, 18) }, width = 16 },
	{ id = "tower_path_w", points = { P(-30, 0, -36), P(-30, 0, -92) }, width = 12 },
	{ id = "tower_path_e", points = { P(30, 0, -36), P(30, 0, -92) }, width = 12 },
	{
		id = "terrace",
		points = { P(-29, 0, -50), P(-20, 5, -50), P(20, 5, -50), P(29, 0, -50) },
		width = 10,
	},
	{ id = "grave_gate_n", points = { P(38, 0, -9), P(66, 0, -9) }, width = 10 },
	{ id = "grave_gate_s", points = { P(38, 0, 9), P(66, 0, 9) }, width = 10 },
	{ id = "grave_back", points = { P(66, 0, -9), P(92, 0, 0), P(66, 0, 9) }, width = 10 },
	{ id = "grave_path_n", points = { P(36, 0, -40), P(92, 0, -40) }, width = 12 },
	{ id = "grave_path_s", points = { P(36, 0, 40), P(92, 0, 40) }, width = 12 },
	{ id = "patch_path_w", points = { P(-30, 0, 36), P(-30, 0, 92) }, width = 12 },
	{ id = "patch_path_e", points = { P(30, 0, 36), P(30, 0, 92) }, width = 12 },
}
local loops: { MapLayout.Loop } = {
	{ id = "plaza_ring", lanes = { "inner_ring" } },
	{ id = "back_lanes", lanes = { "outer_lanes" } },
	{ id = "leaning_row", lanes = { "inner_ring", "alley_north", "outer_lanes", "alley_south" } },
	{ id = "tower_terrace", lanes = { "inner_ring", "terrace" } },
	{ id = "graveyard", lanes = { "inner_ring", "grave_gate_n", "grave_back", "grave_gate_s" } },
	{
		id = "pumpkin_patch",
		lanes = { "inner_ring", "patch_path_w", "outer_lanes", "patch_path_e" },
	},
}

-- Lanterns: ignite outside-in during the intro (alleys and gates, ring, plaza) ----------------
local lanterns: { MapLayout.Lantern } = {}
local function lantern(id: string, x: number, y: number, z: number, order: number)
	table.insert(lanterns, { id = id, position = P(x, y, z), igniteOrder = order })
end
lantern("lamp_alley_n1", -56, 0, -18, 1)
lantern("lamp_alley_n2", -70, 0, -18, 1)
lantern("lamp_alley_s1", -56, 0, 18, 1)
lantern("lamp_alley_s2", -70, 0, 18, 1)
lantern("lamp_gate_n", 50, 0, -16, 1)
lantern("lamp_gate_s", 50, 0, 16, 1)
lantern("lamp_patch_w", -6, 0, 55, 1)
lantern("lamp_patch_e", 6, 0, 55, 1)
lantern("lamp_terrace_w", -14, 5, -46, 2)
lantern("lamp_terrace_e", 14, 5, -46, 2)
for i = 1, 8 do
	local a = math.rad(22.5 + (i - 1) * 45)
	lantern("lamp_ring_" .. i, math.cos(a) * 39.5, 0, math.sin(a) * 39.5, 2)
end
for i, spot in { { 12, 12 }, { -12, 12 }, { 12, -12 }, { -12, -12 } } do
	lantern("lamp_plaza_" .. i, spot[1], 0, spot[2], 3)
end

-- Camera markers for the intro and outro (Shared/Maps/CrookedSuburb/Presentation) -------------
local cameras: { MapLayout.CameraMarker } = {
	{ id = "intro_wide", position = P(0, 60, 150), lookAt = P(0, 34, -60), fov = 60 },
	{ id = "intro_lamps", position = P(-96, 9, -18), lookAt = P(-40, 5, -18), fov = 62 },
	{ id = "intro_tower", position = P(16, 8, -28), lookAt = P(0, 34, -64), fov = 58 },
	{ id = "intro_shrine", position = P(0, 8, 20), lookAt = P(0, 2, 0), fov = 55 },
	{ id = "intro_land", position = P(0, 34, 52), lookAt = P(0, 0, 0), fov = 65 },
	{ id = "outro_shrine", position = P(9, 6, 13), lookAt = P(0, 3, 0), fov = 55 },
	{ id = "outro_tower", position = P(0, 22, 26), lookAt = P(0, 34, -64), fov = 60 },
	{ id = "outro_wide", position = P(0, 90, 120), lookAt = P(0, 0, -20), fov = 60 },
}

local layout: MapLayout.Layout = {
	mapId = "crooked_suburb",
	floorY = 0,
	oobDepth = 40,
	protectRadius = 18,
	bounds = { min = P(-112, 0, -112), max = P(112, 0, 112) },
	objective = { id = "pumpkin_home", position = P(0, 1.1, 0) },
	spawns = spawns,
	boxes = boxes,
	lanes = lanes,
	loops = loops,
	cameras = cameras,
	lanterns = lanterns,
}

return layout
