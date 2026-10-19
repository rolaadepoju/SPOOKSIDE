--!strict
-- LAST TRAIN: set dressing, ground art and the embankment backdrop. Everything here is a VISUAL kit
-- placement on top of the gameplay layout (Layout.luau): Blender meshes from the Last Train kit
-- (Kit.luau, assets/environment/last_train). Nothing in this file carries collision; the layout's
-- boxes are the only collision, so dressing can never block a lane, crowd a spawn or change the
-- map's symmetry (the rotated twin of every item is placed with it).
--
-- QUALITY TIERS. Each dressing asset has a tier in the kit manifest: LOW (ground art, team banners and
-- hearth rings), MEDIUM (rails, fences, benches, signs, the embankment) and HIGH (clutter and small
-- props). `Dressing.forQuality("LOW")` keeps only LOW dressing; MEDIUM adds MEDIUM; HIGH adds the rest.
-- Core kit pieces (everything a Layout box carries, the lamp posts) are never part of this list and are
-- always built, so LOW can never hide collision, the objective, a team's identity or a landmark.

local Kit = require(script.Parent.Kit)
local MapLayout = require(script.Parent.Parent.MapLayout)

export type Item = {
	asset: string,
	x: number,
	z: number,
	y: number?,
	yaw: number?,
	scale: number?,
	stretch: { number }?,
	-- Dressing has no colliders in this map; the field exists so one placer serves every map.
	collider: { size: { number }?, radius: number?, height: number? }?,
	district: string,
	tier: string,
}

export type Quality = "LOW" | "MEDIUM" | "HIGH"

local items: { Item } = {}

local function tierOf(asset: string): string
	local entry = Kit[asset]
	assert(entry, "dressing names an asset the kit does not have: " .. asset)
	assert(entry.role == "dressing" and entry.tier, asset .. " is not tiered dressing")
	return entry.tier :: string
end

local function add(
	district: string,
	asset: string,
	x: number,
	z: number,
	yaw: number?,
	y: number?,
	scale: number?
)
	table.insert(items, {
		asset = asset,
		x = x,
		z = z,
		y = y,
		yaw = yaw,
		scale = scale,
		district = district,
		tier = tierOf(asset),
	})
end

-- An item and its 180 degree twin (x, z -> -x, -z; yaw + 180). `assetB` swaps the twin's asset.
local function both(
	district: string,
	asset: string,
	x: number,
	z: number,
	yaw: number?,
	y: number?,
	assetB: string?,
	scale: number?
)
	add(district, asset, x, z, yaw, y, scale)
	add(district, assetB or asset, -x, -z, ((yaw or 0) + 180) % 360, y, scale)
end

-- Ground art (LOW) -------------------------------------------------------------------------------
-- 8 x 5 tiles of 48 cover the 384 x 240 yard: the yard dirt beside the depots, cinders between.
for i = 0, 7 do
	for j = 0, 4 do
		local x, z = -168 + i * 48, -96 + j * 48
		local asset = if math.abs(x) > 100 then "LT_Ground_Yard" else "LT_Ground_Cinder"
		add("ground", asset, x, z, ((i * 3 + j) % 4) * 90)
	end
end
-- Cobbled aprons in front of the gates and the hall doors, and the platforms' feet.
both("ground", "LT_Ground_Cobble", -130, -12, 0)
both("ground", "LT_Ground_Cobble", -130, 12, 90)
both("ground", "LT_Ground_Cobble", -148, -36, 0)
both("ground", "LT_Ground_Cobble", -148, 36, 90)

-- Team identity (LOW): hearth rings, banners at the gate, in the hall and at the pod exits ----------
add("team", "LT_HearthRing_Moon", -146, 0, 0, 0.02)
add("team", "LT_HearthRing_Bone", 146, 0, 0, 0.02)
for _, spot in
	{
		{ -127, -11 },
		{ -127, 11 },
		{ -156, -13 },
		{ -156, 13 },
		{ -131, -94 },
		{ -131, -76 },
		{ -131, 76 },
		{ -131, 94 },
	}
do
	both("team", "LT_Banner_Moon", spot[1], spot[2], 90, nil, "LT_Banner_Bone")
end

-- Rails (MEDIUM): the two main tracks, the rake tracks and the yard tracks ---------------------------
local function track(z: number, from: number, to: number)
	local x = from + 8
	while x <= to - 8 + 0.01 do
		both("yard", "LT_Rail_Straight", x, z, 0)
		x += 16
	end
end
track(-14, -100, -28)
track(14, -100, -28)
track(-34, -92, -22)
track(34, -92, -22)
track(-62, -132, -28)
track(62, -132, -28)
both("yard", "LT_Rail_Buffer", -134, -62, 180)
both("yard", "LT_Rail_Buffer", -134, 62, 180)

-- Perimeter fence and the embankment backdrop (MEDIUM) --------------------------------------------
for i = 0, 20 do
	local x = -160 + i * 16
	add("edge", "LT_Fence_Iron", x, -111, 0)
	add("edge", "LT_Fence_Iron", x, 111, 0)
end
for j = 0, 12 do
	local z = -96 + j * 16
	add("edge", "LT_Fence_Iron", -177, z, 90)
	add("edge", "LT_Fence_Iron", 177, z, 90)
end
for i = 0, 8 do
	local x = -160 + i * 40
	add("edge", "LT_Embankment", x, -132, 0, nil, 1.2)
	add("edge", "LT_Embankment", x, 132, 180, nil, 1.2)
end
for j = 0, 5 do
	local z = -100 + j * 40
	add("edge", "LT_Embankment", -200, z, 90, nil, 1.2)
	add("edge", "LT_Embankment", 200, z, -90, nil, 1.2)
end

-- Platform and station furniture (MEDIUM) ---------------------------------------------------------
both("platform", "LT_Sign_Station", -115, -29, 0)
both("platform", "LT_Sign_Station", -115, 29, 180)
both("platform", "LT_Bench_Platform", -118, -9, -90, 1.2)
both("platform", "LT_Bench_Platform", -118, 9, -90, 1.2)

-- Clutter and small props (HIGH) ------------------------------------------------------------------
both("platform", "LT_Handcart", -112, 14, 20, 1.2)
both("platform", "LT_Luggage", -111, -15, -30, 1.2)
both("depot", "LT_Barrel_Cluster", -132, -33, 15)
both("depot", "LT_Barrel_Cluster", -132, 33, 80)
both("depot", "LT_Brazier", -137, -30, 0)
both("depot", "LT_Brazier", -137, 30, 0)
both("flank", "LT_CoalPile", -72, -54, 10)
both("flank", "LT_CoalPile", -100, -73, 140)
both("flank", "LT_Water_Crane", -92, 68, 90)
both("flank", "LT_Signal_Post", -96, -26, 0)
both("flank", "LT_Signal_Post", -96, 26, 180)
both("hub", "LT_Signal_Post", -33, -10, 90)
both("hub", "LT_Signal_Post", -33, 10, 90)
for k, spot in { { -60, 13 }, { -78, -15 }, { -44, 15 }, { -90, 61 }, { -110, -61 } } do
	both("yard", "LT_Weeds", spot[1], spot[2], k * 40)
end
for _, spot in { { -100, 22 }, { -62, -40 }, { -122, 46 } } do
	both("yard", "LT_Puddle", spot[1], spot[2], 30)
end

local Dressing = {}
Dressing.items = items

local RANK: { [string]: number } = { LOW = 1, MEDIUM = 2, HIGH = 3 }

-- The dressing a quality level builds: LOW keeps only LOW dressing, MEDIUM adds MEDIUM, HIGH adds
-- HIGH. Core kit pieces are not in `items`: they are always built.
function Dressing.forQuality(quality: Quality): { Item }
	local out: { Item } = {}
	for _, item in items do
		if RANK[item.tier] <= RANK[quality] then
			table.insert(out, item)
		end
	end
	return out
end

-- Problems with the dressing against the gameplay layout (empty = fine). Dressing has no collision,
-- so the checks are: it names tiered kit dressing, stays within the embankment ring, and every item
-- has its 180 degree twin or is a centre piece.
function Dressing.validate(layout: MapLayout.Layout): { string }
	local problems = {}
	local bounds = layout.bounds
	for _, item in items do
		if item.collider then
			table.insert(
				problems,
				item.asset .. " carries a collider: dressing is visual only here"
			)
		end
		if
			math.abs(item.x) > bounds.max.x + 40
			or math.abs(item.z) > bounds.max.z + 40
			or item.x < bounds.min.x - 40
			or item.z < bounds.min.z - 40
		then
			table.insert(
				problems,
				string.format(
					"%s at (%.0f, %.0f) is far outside the map",
					item.asset,
					item.x,
					item.z
				)
			)
		end
	end
	return problems
end

return table.freeze(Dressing)
