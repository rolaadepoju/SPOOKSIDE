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
-- Every box with an `asset` is gameplay collision (an invisible part in the built map) and the
-- anchor for that Blender kit asset: the mesh's pivot (its base centre, front = local -Z) sits at
-- the box's base centre with the box's yaw. Fences and hedges tile along the box's long axis.
-- Sizes follow the imported meshes (assets/environment/crooked_suburb/kit, kit2); pass-2 house
-- colliders come straight from Blender through Kit.luau. Boxes without an asset are collision for
-- a kit piece (partOf: porches, steps, turrets, ramps, arch posts). Visual-only set dressing,
-- ground art and the woods live in Dressing.luau.

local Kit = require(script.Parent.Kit)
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
	extra: {
		yaw: number?,
		shape: ("box" | "cylinder")?,
		scale: number?,
		partOf: string?,
	}?
)
	table.insert(boxes, {
		id = id,
		kind = kind,
		center = center,
		size = size,
		asset = asset,
		yaw = extra and extra.yaw,
		shape = extra and extra.shape,
		scale = extra and extra.scale,
		partOf = extra and extra.partOf,
	})
end

-- Kit houses (pivot at the base centre, front = local -Z): the body collider carries the mesh;
-- the porch deck and steps the mesh shows get their own colliders, and turrets and extensions
-- their own solids. Pass-2 houses read these from Kit.luau (measured in Blender); the two pass-1
-- houses were fitted by hand. Bodies are at least 16 tall so no roof is in jump reach.
local PASS1_HOUSES: { [string]: Kit.HouseCollider } = {
	CS_House_A = {
		body = { 16.6, 24, 14.6 },
		porch = { x = 0, width = 6.2, front = 10.2 },
		extra = {},
	},
	CS_House_B = {
		body = { 13, 26, 13 },
		porch = { x = 1.2, width = 5, front = 8.8 },
		extra = { { kind = "cylinder", x = 5.4, z = -5.4, radius = 2.4, height = 16 } },
	},
}
local MIN_HOUSE_HEIGHT = 16
local function house(id: string, asset: string, x: number, z: number, yaw: number)
	local kit = Kit[asset]
	local spec = (kit and kit.collider) or PASS1_HOUSES[asset]
	assert(spec, "no collider data for house " .. asset)
	local r = math.rad(yaw)
	local function at(lx: number, lz: number): (number, number)
		return x + lx * math.cos(r) + lz * math.sin(r), z - lx * math.sin(r) + lz * math.cos(r)
	end
	local body = P(spec.body[1], math.max(spec.body[2], MIN_HOUSE_HEIGHT), spec.body[3])
	box(id, "solid", P(x, body.y / 2, z), body, asset, { yaw = yaw })
	local back = body.z / 2
	local porch = spec.porch
	if porch and porch.front > back + 0.5 then
		local deckX, deckZ = at(porch.x, -(back + porch.front) / 2)
		box(
			id .. "_porch",
			"walkable",
			P(deckX, 0.625, deckZ),
			P(porch.width, 1.25, porch.front - back),
			nil,
			{ yaw = yaw, partOf = id }
		)
		local stepsX, stepsZ = at(porch.x, -(porch.front + 1.5))
		box(
			id .. "_steps",
			"ramp",
			P(stepsX, 0.625, stepsZ),
			P(math.min(porch.width * 0.6, 4), 1.25, 3),
			nil,
			{ yaw = yaw, partOf = id }
		)
	end
	for i, e in spec.extra do
		local ex, ez = at(e.x, e.z)
		if e.kind == "cylinder" then
			local radius, height = e.radius :: number, e.height :: number
			box(
				string.format("%s_extra%d", id, i),
				"solid",
				P(ex, height / 2, ez),
				P(radius * 2, height, radius * 2),
				nil,
				{ shape = "cylinder", partOf = id }
			)
		else
			local size = e.size :: { number }
			box(
				string.format("%s_extra%d", id, i),
				"solid",
				P(ex, size[2] / 2, ez),
				P(size[1], size[2], size[3]),
				nil,
				{ yaw = yaw, partOf = id }
			)
		end
	end
end

-- Central contest zone: Lantern Plaza and the Pumpkin Shrine ----------------------------------
-- Two tiers: the outer step carries the shrine mesh; the pumpkin rests at y 1.1 on the inner one.
-- The cradle arms and candle posts have no collision, so players reach and grab the pumpkin.
box(
	"shrine_dais",
	"walkable",
	P(0, 0.3, 0),
	P(16, 0.6, 16),
	"CS_PumpkinShrine2",
	{ shape = "cylinder" }
)
box("shrine_dais_inner", "walkable", P(0, 0.5, 0), P(13.2, 1, 13.2), nil, {
	shape = "cylinder",
	partOf = "shrine_dais",
})
-- Curl benches: low cover around the plaza edge (throw shelter, never a fortress).
for i, angle in { 30, 150, 270 } do
	local a = math.rad(angle)
	box(
		"plaza_bench_" .. i,
		"cover",
		P(math.cos(a) * 17, 1.25, math.sin(a) * 17),
		P(6.2, 2.5, 2.4),
		"CS_Bench_Curl",
		{ yaw = -angle + 90 }
	)
end

-- North: the Crooked Bell Tower and its terrace ------------------------------------------------
-- The clock and door face the plaza (yaw 180).
box("bell_tower", "solid", P(0, 22, -64), P(15.5, 44, 15.5), "CS_BellTower2", { yaw = 180 })
-- The terrace mesh (retaining wall, flagstones, stairs at both ends) faces the plaza; its stairs
-- are drawn over the two ramp colliders.
box("tower_terrace", "walkable", P(0, 2.5, -50), P(40, 5, 10), "CS_Terrace", { yaw = 180 })
box("terrace_ramp_w", "ramp", P(-25, 2.5, -50), P(8, 5, 10), nil, {
	yaw = 90,
	partOf = "tower_terrace",
})
box("terrace_ramp_e", "ramp", P(25, 2.5, -50), P(8, 5, 10), nil, {
	yaw = -90,
	partOf = "tower_terrace",
})
-- Two narrow houses flank the tower (vertical framing for the plaza and the intro).
house("tower_flank_w", "CS_House_I", -17, -70, 180)
house("tower_flank_e", "CS_House_J", 17, -70, 180)
box("terrace_rail", "cover", P(0, 6.5, -45.4), P(22, 3, 0.6), "CS_Fence_Iron2")

-- West: the Leaning Row (three crooked houses, two lantern alleys) ----------------------------
-- Fronts face the west street (yaw -90); porch steps end at the street's edge.
for i, asset in { "CS_House_D", "CS_House_B", "CS_House_E" } do
	house("row_house_" .. i, asset, -61, ({ -36, 0, 36 })[i], -90)
end
-- Between the row and each west corner lot a 10-wide back passage links the back lane to the
-- west street's end (lanes row_passage_n/s).

-- East: the Graveyard Edge ---------------------------------------------------------------------
box("grave_fence_w1", "cover", P(52, 1.5, -22), P(1, 3, 16), "CS_Fence_Iron2")
box("grave_fence_w2", "cover", P(52, 1.5, 0), P(1, 3, 8), "CS_Fence_Iron2")
box("grave_fence_w3", "cover", P(52, 1.5, 22), P(1, 3, 16), "CS_Fence_Iron2")
box("grave_fence_n", "cover", P(68, 1.5, -30), P(32, 3, 1), "CS_Fence_Iron2")
box("grave_fence_s", "cover", P(68, 1.5, 30), P(32, 3, 1), "CS_Fence_Iron2")
box("grave_fence_e1", "cover", P(84, 1.5, -17.5), P(1, 3, 25), "CS_Fence_Iron2")
box("grave_fence_e2", "cover", P(84, 1.5, 17.5), P(1, 3, 25), "CS_Fence_Iron2")
-- The crypt door faces the gates (yaw 90).
box("grave_crypt", "solid", P(70, 5, 0), P(10.6, 10, 12.6), "CS_Crypt", { yaw = 90 })
-- Iron arches over both graveyard gates (posts sit in the fence line, outside the 10-wide lanes).
for i, z in { -9, 9 } do
	local arch = "grave_arch_" .. i
	box(arch, "decor", P(52, 5, z), P(1.5, 10, 12.7), "CS_IronArch", { yaw = 90 })
	for k, dz in { -5.6, 5.6 } do
		box(
			string.format("%s_post%d", arch, k),
			"cover",
			P(52, 2.2, z + dz),
			P(1.2, 4.4, 1.2),
			nil,
			{ partOf = arch }
		)
	end
end
local GRAVESTONES = {
	A = P(2.4, 3.6, 0.7), -- round-top slab
	B = P(1.9, 3.4, 0.7), -- keyhole stone
	C = P(1.6, 4.4, 1.6), -- crooked obelisk
}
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
	local size = GRAVESTONES[variant]
	box(
		"gravestone_" .. i,
		"cover",
		P(spot[1], size.y / 2, spot[2]),
		size,
		"CS_Gravestone_" .. variant,
		{ yaw = spot[3] }
	)
end

-- South: the Pumpkin Patch, the hay mound and the Old Gate to the Woods ------------------------
-- Two hedge segments each (squeezed ~5% to keep the blockout footprint: ends at x 26, gap 8).
box("patch_hedge_w", "cover", P(-15, 1.9, 58), P(22, 3.8, 2.4), "CS_Hedge_Curl")
box("patch_hedge_e", "cover", P(15, 1.9, 58), P(22, 3.8, 2.4), "CS_Hedge_Curl")
box("hay_mound", "walkable", P(-14, 2, 70), P(14, 4, 14), "CS_HayMound", { shape = "cylinder" })
box("hay_mound_ramp", "ramp", P(-14, 2, 79.5), P(6, 4, 5), nil, { yaw = 180, partOf = "hay_mound" })
-- Pumpkin rows, the scarecrow, hay and fences are set dressing (Dressing.luau).
box("woods_gate", "solid", P(0, 6.5, 106), P(21, 13, 3.4), "CS_WoodsGate2")

-- Corners: two houses per lot close the districts and hide the spawn lanes. The tall House_B sits
-- on the compass spawn's line to the shrine and faces the tower or patch path; House_A sits on the
-- wing spawn's line (east) or backs the Leaning Row (west), facing the lot's lane.
house("corner_house_nw", "CS_House_G", -50, -74, -90)
house("corner_house_nw2", "CS_House_H", -68, -62, 0)
house("corner_house_ne", "CS_House_B", 50, -74, 90)
house("corner_house_ne2", "CS_House_A", 72, -58, 180)
house("corner_house_sw", "CS_House_F", -50, 74, -90)
house("corner_house_sw2", "CS_House_K", -68, 62, 180)
house("corner_house_se", "CS_House_H", 50, 74, 90)
house("corner_house_se2", "CS_House_A", 72, 58, 0)
-- Plaza storefronts in the two east pockets, facing the ring street, flanking the grave gates.
house("plaza_shop_n", "CS_House_C", 45, -24, 90)
house("plaza_shop_s", "CS_House_Store", 45, 24, 90)
-- Picket backyard fences behind the east lots (cover; no route crosses them).
box("yard_fence_ne", "cover", P(72, 1.5, -80), P(16, 3, 1), "CS_Fence_Picket")
box("yard_fence_se", "cover", P(72, 1.5, 80), P(16, 3, 1), "CS_Fence_Picket")

-- A crooked sign at each district mouth ------------------------------------------------------
-- Just outside the lane corners (a post in a lane is an obstacle for 16 players).
for i, spot in { { -37.5, -48, 45 }, { 37.5, -48, -45 }, { -37.5, 48, 135 }, { 37.5, 48, -135 } } do
	box(
		"district_sign_" .. i,
		"cover",
		P(spot[1], 2.5, spot[2]),
		P(1, 5, 1),
		"CS_Sign_Crooked",
		{ yaw = spot[3] }
	)
end

-- Boundary: the woods (Dressing.luau scatters a layered wood band with trunk colliders), and
-- invisible walls behind them. Accent trees inside the district, one species each.
local ACCENT_TREES: { { x: number, z: number, asset: string } } = {
	{ x = -42, z = -52, asset = "CS_Tree_Broad" },
	{ x = 42, z = -52, asset = "CS_Tree_Dead" },
	{ x = -44, z = 52, asset = "CS_Tree_Broad" },
	{ x = 44, z = 52, asset = "CS_Tree_Pine" },
}
for i, spot in ACCENT_TREES do
	box("accent_tree_" .. i, "solid", P(spot.x, 9, spot.z), P(3, 18, 3), spot.asset, {
		shape = "cylinder",
		yaw = (i * 97) % 360,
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
spawn("spawn_w2", -92, -43, 0, -1, "west")
spawn("spawn_w3", -92, 43, 0, 1, "west")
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
	{ id = "row_passage_n", points = { P(-85, 0, -49.5), P(-48, 0, -49.5) }, width = 10 },
	{ id = "row_passage_s", points = { P(-85, 0, 49.5), P(-48, 0, 49.5) }, width = 10 },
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
-- Alley lamps line the alley edges, staggered, so the 16-wide alleys stay clear.
lantern("lamp_alley_n1", -56, 0, -26.4, 1)
lantern("lamp_alley_n2", -70, 0, -9.6, 1)
lantern("lamp_alley_s1", -56, 0, 26.4, 1)
lantern("lamp_alley_s2", -70, 0, 9.6, 1)
lantern("lamp_gate_n", 50, 0, -16, 1)
lantern("lamp_gate_s", 50, 0, 16, 1)
lantern("lamp_patch_w", -6, 0, 55, 1)
lantern("lamp_patch_e", 6, 0, 55, 1)
-- Back-lane lamps (lighting audit 2026-10-15): the spawns sit on the outer lanes, which read
-- near-black in play; one lamp between each district's spawn pairs, just outside the 14-wide lane.
lantern("lamp_back_n1", -36, 0, -101.5, 1)
lantern("lamp_back_n2", 36, 0, -101.5, 1)
lantern("lamp_back_s1", -36, 0, 101.5, 1)
lantern("lamp_back_s2", 36, 0, 101.5, 1)
lantern("lamp_back_e1", 101.5, 0, -54, 1)
lantern("lamp_back_e2", 101.5, 0, 54, 1)
lantern("lamp_back_w1", -101.5, 0, -52.5, 1)
lantern("lamp_back_w2", -101.5, 0, 52.5, 1)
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
	-- Off the candle axis so the front candle post never crosses the pumpkin (Studio review).
	{ id = "intro_shrine", position = P(7, 7.5, 18.5), lookAt = P(0, 2, 0), fov = 55 },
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
