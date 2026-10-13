--!strict
-- THE CROOKED SUBURB: set dressing, ground art and the woods (art pass 2). Everything here is a
-- VISUAL kit placement on top of the gameplay layout (Layout.luau): Blender-authored meshes from
-- the pass-2 kit (Kit.luau, assets/environment/crooked_suburb/kit2). A piece that players should
-- bump into carries a simple invisible collider (a box or a trunk cylinder); everything else has
-- no collision. Specs keep colliders out of lanes, spawns and the shrine (CrookedSuburb.spec).
--
-- Composition (art direction): each district gets its own clusters with breathing room around the
-- routes: Lantern Plaza (star paving, cobbled ring, double lanterns, storefront clutter), Leaning
-- Row (cobbled street and alleys, string lights, mailboxes, porch clutter, backyard toys), Bell
-- Tower terrace (flanking houses), Graveyard Edge (iron arches, crypt garden, varied graves, dead
-- trees), Pumpkin Patch (pumpkin rows, scarecrow, hay, rail fences, cart), the woods (a scattered,
-- layered band with undergrowth and far silhouettes; never a uniform tree wall).

local Layout = require(script.Parent.Layout)
local MapLayout = require(script.Parent.Parent.MapLayout)

export type Collider = { size: { number }?, radius: number?, height: number? }

export type Item = {
	asset: string,
	x: number,
	z: number,
	y: number?,
	yaw: number?,
	scale: number?,
	-- Non-uniform stretch of the mesh in its own X / Z (path tiles fitted to lane width and length).
	stretch: { number }?,
	collider: Collider?,
	district: string,
}

local items: { Item } = {}

local function put(
	district: string,
	asset: string,
	x: number,
	z: number,
	yaw: number?,
	extra: { y: number?, scale: number?, stretch: { number }?, collider: Collider? }?
)
	table.insert(items, {
		asset = asset,
		x = x,
		z = z,
		y = extra and extra.y,
		yaw = yaw,
		scale = extra and extra.scale,
		stretch = extra and extra.stretch,
		collider = extra and extra.collider,
		district = district,
	})
end

-- Deterministic pseudo-random numbers (the map is the same on every server and in specs).
local seed = 20261013
local function rand(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local function between(a: number, b: number): number
	return a + (b - a) * rand()
end

local BOX = function(x: number, y: number, z: number): Collider
	return { size = { x, y, z } }
end
local TRUNK = function(radius: number, height: number): Collider
	return { radius = radius, height = height }
end

-- Ground art -----------------------------------------------------------------------------------
put("plaza", "CS_PlazaPaving", 0, 0, 0)
for k = 0, 3 do
	put("plaza", "CS_RingPaving", 0, 0, k * 90)
end

-- Lane tiles (12 wide, 8 long along local Z): one style per district, stretched to the lane.
local PATH_STYLE: { [string]: string } = {
	west_street = "CS_Path_Cobble",
	alley_north = "CS_Path_Cobble",
	alley_south = "CS_Path_Cobble",
	row_passage_n = "CS_Path_Cobble",
	row_passage_s = "CS_Path_Cobble",
	tower_path_w = "CS_Path_Flag",
	tower_path_e = "CS_Path_Flag",
	grave_gate_n = "CS_Path_Flag",
	grave_gate_s = "CS_Path_Flag",
	grave_back = "CS_Path_Dirt",
	grave_path_n = "CS_Path_Dirt",
	grave_path_s = "CS_Path_Dirt",
	patch_path_w = "CS_Path_Dirt",
	patch_path_e = "CS_Path_Dirt",
	outer_lanes = "CS_Path_Dirt",
}
for laneIndex, lane in Layout.lanes do
	local asset = PATH_STYLE[lane.id]
	if asset then
		for i = 1, #lane.points - 1 do
			local a, b = lane.points[i], lane.points[i + 1]
			local dx, dz = b.x - a.x, b.z - a.z
			local length = math.sqrt(dx * dx + dz * dz)
			local tile = if lane.id == "outer_lanes" then 16 else 8
			local n = math.max(1, math.floor(length / tile + 0.5))
			local step = length / n
			local yaw = math.deg(math.atan2(dx, dz))
			for k = 1, n do
				local t = (k - 0.5) / n
				put(
					"paths",
					asset,
					a.x + dx * t,
					a.z + dz * t,
					yaw + (if k % 2 == 0 then 180 else 0),
					-- lanes stacked a hair apart so crossing tiles never z-fight
					{ y = laneIndex * 0.004, stretch = { lane.width / 12, step / 8 } }
				)
			end
		end
	end
end

-- Ground tiles (40 x 40, dipping just below the floor) under the whole district.
for gx = -100, 100, 40 do
	for gz = -100, 100, 40 do
		local leafy = (gx // 40 + gz // 40) % 3 == 0
		put(
			"ground",
			if leafy then "CS_Ground_B" else "CS_Ground_A",
			gx,
			gz,
			((gx * 7 + gz * 3) // 40 % 4) * 90
		)
	end
end

-- Lantern Plaza: double lanterns frame the shrine on the plaza's edge (inside the curb, out of the
-- ring street); storefront clutter in the east pockets ------------------------------------------
for _, spot in { { 21, 0, 90 }, { -21, 0, -90 }, { 0, 21, 0 }, { 0, -21, 180 } } do
	put("plaza", "CS_LampDouble", spot[1], spot[2], spot[3], { collider = TRUNK(0.55, 8) })
end
put("plaza", "CS_CrateStack", 39.6, -19.8, 12, { collider = BOX(2.6, 3, 1.6) })
put("plaza", "CS_Barrel", 39.0, -17.0, 0, { collider = TRUNK(0.85, 1.7) })
put("plaza", "CS_NoticeBoard", 38.6, -33.0, 90, { collider = BOX(3.6, 5, 0.8) })
put("plaza", "CS_Planter", 38.3, -30.2, 0, { collider = TRUNK(1.5, 1.3) })
put("plaza", "CS_ToyWagon", 39.4, 19.4, 200)
put("plaza", "CS_CrateStack", 39.6, 31.6, -8, { collider = BOX(2.6, 3, 1.6) })
put("plaza", "CS_Barrel", 39.2, 17.4, 0, { collider = TRUNK(0.85, 1.7) })
put("plaza", "CS_Planter", 38.3, 22.6, 0, { collider = TRUNK(1.5, 1.3) })

-- Leaning Row: string lights over both alleys, mailboxes by the street, porch and backyard life ---
for _, z in { -18, 18 } do
	put("row", "CS_StringLights", -52, z, 90)
	put("row", "CS_StringLights", -66, z, 90)
end
put("row", "CS_Mailbox", -49.4, -42.2, 90)
put("row", "CS_Mailbox", -49.4, -7.0, 90)
put("row", "CS_Mailbox", -49.4, 43.6, 90)
put("row", "CS_PorchClutter", -53.8, 31.4, -90, { y = 1.25 })
put("row", "CS_CrateStack", -77, -15, 20, { collider = BOX(2.6, 3, 1.6) })
put("row", "CS_Barrel", -74.6, -12.6, 0, { collider = TRUNK(0.85, 1.7) })
put("row", "CS_RockingHorse", -77, 21, 35)
put("row", "CS_ToyWagon", -74.5, 24.5, 140)
put("row", "CS_Pumpkin_Cluster", -50.5, 31.0, 30)
put("row", "CS_Pumpkin_Cluster", -50.6, -31.6, 70)
put("row", "CS_LeafPile", -80, 4, 10)
put("row", "CS_GrassClump", -66.5, -27.5, 0)
put("row", "CS_GrassClump", -55.2, 9.6, 40)
put("row", "CS_Mushrooms", -82, -24, 0)

-- Corner lots: mailboxes at the lanes, yard life -----------------------------------------------
put("lots", "CS_Mailbox", -37.4, -80.0, -90)
put("lots", "CS_Mailbox", 37.4, -66.0, 90)
put("lots", "CS_Mailbox", -37.4, 66.0, -90)
put("lots", "CS_Mailbox", 37.4, 80.0, 90)
put("lots", "CS_PorchClutter", -73.0, 69.6, 180, { y = 1.25 })
put("lots", "CS_CrateStack", -81, -73, -15, { collider = BOX(2.6, 3, 1.6) })
put("lots", "CS_Barrel", -82.5, -70.5, 0, { collider = TRUNK(0.85, 1.7) })
put("lots", "CS_ToyWagon", 63, -82, 40)
put("lots", "CS_LeafPile", 62, 66, 0)
put("lots", "CS_LeafPile", -60, -82, 120)
put("lots", "CS_Planter", -40.5, 61.5, 0, { collider = TRUNK(1.5, 1.3) })
put("lots", "CS_Pumpkin_Cluster", 39.5, 71.5, 160)
put("lots", "CS_GrassClump", 80, -66, 0)
put("lots", "CS_GrassClump", -80, 70, 0)

-- Bell Tower: a little life at the tower's feet behind the terrace -----------------------------
put("tower", "CS_Planter", -10.5, -58.5, 0, { collider = TRUNK(1.5, 1.3) })
put("tower", "CS_Planter", 10.5, -58.5, 0, { collider = TRUNK(1.5, 1.3) })
put("tower", "CS_Undergrowth", -9.8, -77, 30)
put("tower", "CS_Undergrowth", 9.6, -78, 200)

-- Graveyard Edge: crypt garden, varied graves and mounds, a plot fence, dead trees ------------
put("graveyard", "CS_CryptGarden", 70, 0, 90)
type Placement = { asset: string, x: number, z: number, yaw: number }
local GRAVES: { Placement } = {
	{ asset = "CS_Gravestone_D", x = 70, z = -25.5, yaw = 12 },
	{ asset = "CS_Gravestone_E", x = 81.5, z = -25, yaw = -18 },
	{ asset = "CS_Gravestone_F", x = 67.5, z = -18, yaw = 4 },
	{ asset = "CS_Gravestone_D", x = 71, z = 25.5, yaw = 172 },
	{ asset = "CS_Gravestone_E", x = 81, z = 24.5, yaw = 196 },
	{ asset = "CS_Gravestone_F", x = 66.5, z = 18.5, yaw = 182 },
}
for _, g in GRAVES do
	put("graveyard", g.asset, g.x, g.z, g.yaw, { collider = BOX(1.8, 2.5, 0.8) })
end
put("graveyard", "CS_GraveMound", 70.5, -22.8, 2)
put("graveyard", "CS_GraveMound", 73.8, -18.5, 90)
put("graveyard", "CS_GraveMound", 71.5, 22.8, 178)
put("graveyard", "CS_PlotFence", 59.6, -26.5, 0)
put("graveyard", "CS_PlotFence", 77.5, 26.0, 180)
put("graveyard", "CS_Tree_Dead", 81.5, -27.5, 40, { collider = TRUNK(0.9, 12) })
put("graveyard", "CS_Tree_Snag", 56.0, 27.0, 210, { collider = TRUNK(0.8, 9) })
put("graveyard", "CS_Mushrooms", 63.5, -27.5, 0)
put("graveyard", "CS_LeafPile", 80.5, 10.5, 60)
put("graveyard", "CS_Roots", 81.0, -25.0, 15)
put("graveyard", "CS_GrassClump", 55.5, -27.5, 0)
put("graveyard", "CS_StonePatch", 44.0, -15.4, 0)
put("tower", "CS_StonePatch", -31.0, -35.0, 70)

-- Pumpkin Patch: pumpkin rows east of the central path, the scarecrow among them, hay, rail
-- fences at the back lane (a 28-wide opening stays in the middle), a cart near the south spawns --
for _, z in { 63, 68.5, 74, 79.5 } do
	put("patch", "CS_PumpkinRow", 9.5, z, 0)
	put("patch", "CS_PumpkinRow", 18.0, z, 180)
end
put("patch", "CS_Scarecrow", 13.8, 71.3, -10, { collider = TRUNK(0.45, 6.5) })
put("patch", "CS_HayBales", -20.5, 82.5, 15, { collider = BOX(4.2, 2.4, 2.0) })
put("patch", "CS_HayBales", 22.5, 83.0, -10, { collider = BOX(4.2, 2.4, 2.0) })
put("patch", "CS_PumpkinCart", 5.5, 81.0, 80, { collider = BOX(5, 2.6, 2.6) })
for _, x in { -18, 18 } do
	put("patch", "CS_RailFence", x, 84.6, 0, { collider = BOX(8.2, 2.6, 0.4) })
end
put("patch", "CS_Pumpkin_Cluster", -5.0, 63.5, 40)
put("patch", "CS_Pumpkin_Cluster", -26.5, 84.0, 110)
put("patch", "CS_Pumpkin_Cluster", 24.0, 62.0, 200)
put("patch", "CS_Puddle", -2.0, 88.5, 30)
put("patch", "CS_StonePatch", 27.0, 34.0, 20)
put("patch", "CS_StreetSign", -37.0, 33.0, 45, { collider = TRUNK(0.3, 6) })
put("patch", "CS_LeafPile", -24.0, 60.5, 10)

-- The woods: a scattered, layered band (never a wall): a jittered row of mixed species with trunk
-- colliders between the back lane and the boundary, undergrowth, roots and rocks at their feet,
-- and two rings of far silhouettes behind it so the horizon is never flat (kept to one tree row:
-- the woods were the largest share of the scene's triangles) -----------------------------------
local SPECIES = {
	{ asset = "CS_Tree_Pine", weight = 0.45, radius = 0.6, height = 17 },
	{ asset = "CS_Tree_Broad", weight = 0.38, radius = 1.0, height = 10 },
	{ asset = "CS_Tree_Spiral", weight = 0.07, radius = 1.2, height = 13 },
	{ asset = "CS_Tree_Dead", weight = 0.05, radius = 0.9, height = 12 },
	{ asset = "CS_Tree_Snag", weight = 0.05, radius = 0.8, height = 9 },
}
local function species()
	local r = rand()
	for _, s in SPECIES do
		r -= s.weight
		if r <= 0 then
			return s
		end
	end
	return SPECIES[1]
end
local WOODS_GATE_CLEAR = 15 -- keep the Old Gate to the Woods framed
for side = 1, 4 do
	for row = 1, 1 do
		local depth = 105
		local spacing = 11
		local t = -128 + between(0, spacing)
		while t < 128 do
			local d = depth + between(-3, 3)
			local x, z
			if side == 1 then
				x, z = t, -d
			elseif side == 2 then
				x, z = t, d
			elseif side == 3 then
				x, z = -d, t
			else
				x, z = d, t
			end
			local inside = math.abs(x) < 113 and math.abs(z) < 113
			local nearGate = side == 2 and math.abs(x) < WOODS_GATE_CLEAR
			if not nearGate then
				local s = species()
				put("woods", s.asset, x, z, between(0, 360), {
					scale = between(0.85, 1.2),
					collider = if inside then TRUNK(s.radius, s.height) else nil,
				})
				if row == 1 and rand() < 0.45 then
					put(
						"woods",
						"CS_Undergrowth",
						x + between(-3, 3),
						z + between(-3, 3),
						between(0, 360)
					)
				end
				if row == 1 and rand() < 0.25 then
					put("woods", "CS_Roots", x, z, between(0, 360))
				end
				if rand() < 0.15 then
					put(
						"woods",
						"CS_Rocks",
						x + between(-4, 4),
						z + between(-4, 4),
						between(0, 360)
					)
				end
			end
			t += spacing * between(0.75, 1.25)
		end
	end
end
for _, side in { -1, 1 } do -- roots and undergrowth hug the gate's pillars
	put("woods", "CS_Undergrowth", side * 13.5, 108, side * 40)
	put("woods", "CS_Roots", side * 12.5, 104.5, side * 70)
end
for ring = 1, 2 do
	local radius = if ring == 1 then 140 else 176
	local count = if ring == 1 then 16 else 20
	for k = 0, count - 1 do
		local a = (k + (if ring == 2 then 0.5 else 0)) / count * math.pi * 2
		put(
			"woods",
			"CS_WoodsBackdrop",
			math.cos(a) * radius,
			math.sin(a) * radius,
			-(math.deg(a) + 90),
			{
				scale = if ring == 1 then 1.0 else 1.35,
			}
		)
	end
end

-- Chimney smoke comes from the pass-2 house sockets (ChimneyTop*) in the builder.

local Dressing = {}
Dressing.items = items

-- Problems with the dressing against the gameplay layout (empty = fine).
function Dressing.validate(layout: MapLayout.Layout): { string }
	local problems = {}
	local objective = layout.objective.position
	for _, item in items do
		local c = item.collider
		if c then
			-- The collider exactly as built: a trunk cylinder, or a box turned with the item.
			local probe: MapLayout.Box = if c.radius
				then {
					id = "probe",
					kind = "solid",
					center = MapLayout.point(item.x, 0, item.z),
					size = MapLayout.point(c.radius * 2, 1, c.radius * 2),
					shape = "cylinder",
				}
				else {
					id = "probe",
					kind = "solid",
					center = MapLayout.point(item.x, 0, item.z),
					size = MapLayout.point((c.size :: { number })[1], 1, (c.size :: { number })[3]),
					yaw = item.yaw,
				}
			for _, lane in layout.lanes do
				local hit = false
				for i = 1, #lane.points - 1 do
					local a, b = lane.points[i], lane.points[i + 1]
					local dx, dz = b.x - a.x, b.z - a.z
					local len = math.sqrt(dx * dx + dz * dz)
					local nx, nz = -dz / len, dx / len
					for t = 0, len, 0.5 do
						for _, off in { 0, 0.85, -0.85 } do
							local x = a.x + dx * t / len + nx * off * lane.width / 2
							local z = a.z + dz * t / len + nz * off * lane.width / 2
							hit = hit or MapLayout.inside(probe, x, z)
						end
					end
				end
				if hit then
					table.insert(
						problems,
						string.format(
							"%s at (%.1f, %.1f) blocks lane %s",
							item.asset,
							item.x,
							item.z,
							lane.id
						)
					)
				end
			end
			for _, spawn in layout.spawns do
				if MapLayout.inside(probe, spawn.position.x, spawn.position.z, 4) then
					table.insert(
						problems,
						string.format("%s crowds spawn %s", item.asset, spawn.id)
					)
				end
			end
			if MapLayout.inside(probe, objective.x, objective.z, 8) then
				table.insert(
					problems,
					string.format("%s inside the shrine's clear radius", item.asset)
				)
			end
		end
	end
	return problems
end

return table.freeze(Dressing)
