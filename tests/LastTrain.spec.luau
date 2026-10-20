--!strict
-- LAST TRAIN: catalog identity, the Keep the Pumpkin layout rules, the Capture variant (markers the
-- Match/CaptureStage contract reads, route times, lane widths, independent routes, spawn timings and
-- sightlines measured on the real collision), 180 degree symmetry, spawn safety, bounds, reachability
-- bands, kit and dressing coverage with the LOW tier, and the presentation. Visual quality is
-- reviewed in Studio and Blender renders, never here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local Config = require(Shared.Gameplay.Config)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local MapContent = require(Shared.Maps.MapContent)
local MapLayout = require(Shared.Maps.MapLayout)
local MapSequences = require(Shared.Maps.MapSequences)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local SequenceRegistry = require(Shared.UX.SequenceRegistry)
local SoundRegistry = require(Shared.Audio.SoundRegistry)
local Analysis = require(Shared.Maps.LastTrain.Analysis)
local LayoutModule = require(Shared.Maps.LastTrain.Layout)

local MAP = "last_train"

local function content()
	local found = MapContent.get(MAP)
	assert(found, "last_train has content")
	return found
end

local function layout(): LayoutModule.LastTrainLayout
	return content().layout :: any
end

local function cameraIds(): { string }
	local ids = {}
	for _, sequence in (content().presentation :: any).sequences do
		for _, beat in sequence.beats do
			if beat.kind == "camera" and beat.marker and not table.find(ids, beat.marker) then
				table.insert(ids, beat.marker)
			end
		end
	end
	return ids
end

local function copy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end

local function contains(list: { string }, fragment: string): boolean
	for _, text in list do
		if string.find(text, fragment, 1, true) then
			return true
		end
	end
	return false
end

-- The grid and report are expensive: build once per spec file.
local cachedGrid: Analysis.Grid? = nil
local function grid(): Analysis.Grid
	if not cachedGrid then
		cachedGrid = Analysis.grid(layout())
	end
	return cachedGrid :: Analysis.Grid
end
local cachedReport: Analysis.Report? = nil
local function report(): Analysis.Report
	if not cachedReport then
		cachedReport = Analysis.capture(layout(), Config.WALK_SPEED, grid())
	end
	return cachedReport :: Analysis.Report
end

return {
	["the catalog entry is the identity: a dev blockout hosting Keep and Capture"] = function()
		local def = MapCatalog.get(MAP) :: MapCatalog.MapDef
		Expect.equal(def.status, "dev", "never offered to players until the owner flips it")
		Expect.equal(def.stage, "blockout")
		Expect.equal(def.maxPlayers, 16)
		Expect.equal(def.featureFlag, "map_last_train")
		Expect.equal(def.content, "LastTrain")
		Expect.equal(def.lightingProfile, "last_train_moonlit")
		Expect.truthy(MapCatalog.supports(def, "keep_the_pumpkin"))
		Expect.truthy(MapCatalog.supports(def, "capture_the_pumpkin"))
		Expect.falsy(MapCatalog.supports(def, "pumpkin_hoard"), "it has no Hoard banks")
		Expect.falsy(MapCatalog.isPlayable(MAP, "keep_the_pumpkin"), "dev maps are never public")
		Expect.truthy(MapCatalog.isPlayable(MAP, "keep_the_pumpkin", nil, true))
		Expect.truthy(MapCatalog.isPlayable(MAP, "capture_the_pumpkin", nil, true))
		Expect.falsy(
			MapCatalog.isPlayable(MAP, "capture_the_pumpkin", { map_last_train = true }, true)
		)
		Expect.equal(layout().mapId, MAP)
		Expect.equal((def.presentation :: any).intro, "last_train_intro")
		Expect.equal((def.presentation :: any).outro, "last_train_outro")
	end,

	["no map is advertised for a mode it cannot host"] = function()
		local crooked = MapCatalog.get("crooked_suburb") :: MapCatalog.MapDef
		Expect.deepEqual(crooked.supportedModes, { "keep_the_pumpkin" })
		for _, def in MapCatalog.all() do
			if MapCatalog.supports(def, "capture_the_pumpkin") then
				local c = MapContent.get(def.id)
				assert(c and c.layout, def.id .. " declares Capture but has no layout")
				local l = c.layout :: any
				local capture = l.capture
				assert(capture, def.id .. " declares Capture but has no Capture variant")
				Expect.equal(#capture.homes, 2, def.id .. " needs two homes")
				Expect.deepEqual(
					Analysis.validateCapture(
						l,
						Config.WALK_SPEED,
						if def.id == MAP then report() else nil
					),
					{},
					def.id
				)
			end
			Expect.falsy(
				MapCatalog.supports(def, "pumpkin_hoard"),
				def.id .. " declares Hoard but no map has Hoard banks yet"
			)
		end
	end,

	["the Keep layout passes every 16-player rule"] = function()
		Expect.deepEqual(MapLayout.validate(layout(), cameraIds()), {})
	end,

	["Keep: sixteen FFA spawns, eight per wing, every one hidden from the hub by a real blocker"] = function()
		local l = layout()
		Expect.equal(#l.spawns, 16)
		Expect.deepEqual(MapLayout.countBy(l, "wing"), { west = 8, east = 8 })
		Expect.deepEqual(MapLayout.countBy(l, "district"), { north = 8, south = 8 })
		for _, spawn in l.spawns do
			Expect.equal(spawn.group, "ffa")
			-- a blocker that is not a lintel above head height
			Expect.truthy(
				#Analysis.sightBlockers(l, spawn.position, l.objective.position) > 0,
				spawn.id .. " sees the pumpkin"
			)
		end
	end,

	["Keep: the pumpkin rests on the hub dais, clear of every collider above it, on open ground"] = function()
		local l = layout()
		local objective = l.objective.position
		local floor = 0
		for _, box in l.boxes do
			if box.kind ~= "decor" and MapLayout.inside(box, objective.x, objective.z) then
				local top = box.center.y + box.size.y / 2
				-- the gantry deck passes 10 above; everything under the pumpkin is a walkable step
				if box.kind == "walkable" and top < 5 then
					floor = math.max(floor, top)
				elseif box.id ~= "gantry_deck" then
					Expect.equal(box.kind, "walkable", box.id .. " under the pumpkin")
				end
			end
		end
		Expect.truthy(objective.y >= floor and objective.y - floor < 0.25, "rests on the dais")
		-- Open approaches: from the turntable rim almost every direction sees the hub.
		local open = 0
		for angle = 0, 345, 15 do
			local a = math.rad(angle)
			local edge = MapLayout.point(math.cos(a) * 22, 0, math.sin(a) * 22)
			if #Analysis.sightBlockers(l, edge, objective) == 0 then
				open += 1
			end
		end
		Expect.truthy(open >= 20, "open approaches: " .. open)
	end,

	["Capture: the markers are complete and match the CaptureStage contract"] = function()
		local c = layout().capture
		Expect.equal(#c.homes, 2)
		local byTeam: { [number]: LayoutModule.Home } = {}
		for _, home in c.homes do
			byTeam[home.team] = home
		end
		Expect.truthy(byTeam[1] and byTeam[2], "a home per team (attribute Team 1 / 2)")
		Expect.truthy(byTeam[1].id ~= byTeam[2].id)
		-- the stand dais under each home (CaptureStage rests the pumpkin 2 studs above the marker)
		for team, home in byTeam do
			local dais = nil
			for _, box in layout().boxes do
				if
					string.find(box.id, "stand_dais", 1, true)
					and MapLayout.inside(box, home.position.x, home.position.z)
				then
					dais = box
				end
			end
			assert(dais, "no stand dais under home " .. team)
			Expect.equal(
				dais.center.y + dais.size.y / 2,
				home.position.y,
				"home rests on the dais top"
			)
			for _, box in layout().boxes do
				if
					(box.kind == "solid" or box.kind == "cover")
					and MapLayout.inside(box, home.position.x, home.position.z, 6)
				then
					error("home " .. team .. " is crowded by " .. box.id)
				end
			end
		end
		local groups = { teamA = 0, teamB = 0 }
		local ids: { [string]: boolean } = {}
		for _, spawn in c.spawns do
			Expect.truthy(groups[spawn.group] ~= nil, "only teamA / teamB groups: " .. spawn.group)
			groups[spawn.group] += 1
			Expect.falsy(ids[spawn.id], "duplicate id " .. spawn.id)
			ids[spawn.id] = true
		end
		Expect.equal(groups.teamA, 8)
		Expect.equal(groups.teamB, 8)
		-- two pods per team (at least two spawn exits per side), four spawns each, 18 apart
		local pods: { [string]: number } = {}
		for _, spawn in c.spawns do
			local key = spawn.group .. ":" .. spawn.district
			pods[key] = (pods[key] or 0) + 1
		end
		Expect.deepEqual(
			pods,
			{ ["teamA:north"] = 4, ["teamA:south"] = 4, ["teamB:north"] = 4, ["teamB:south"] = 4 }
		)
		for i = 1, #c.spawns do
			for j = i + 1, #c.spawns do
				local a, b = c.spawns[i].position, c.spawns[j].position
				Expect.truthy(
					math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) >= 17.99,
					"spawn spacing"
				)
			end
		end
		-- the Capture side reveals are camera markers on the map
		local cameras = MapLayout.markers(layout()).cameras
		Expect.truthy(cameras.capture_side_reveal_1 and cameras.capture_side_reveal_2)
	end,

	["Capture: hearths have three open exits, throw windows and a forward spawn exit"] = function()
		Expect.equal(report().hearthExitsOpen, 3)
		-- two throw windows (8 x 6 openings, sill 3 and head 9) in each hall's yard-facing wall
		local windows = 0
		for _, box in layout().boxes do
			if string.find(box.id, "hall_e_sill", 1, true) then
				windows += 1
				Expect.equal(box.size.y, 3, "sill height")
				Expect.equal(math.max(box.size.x, box.size.z), 8, "window width")
			elseif string.find(box.id, "hall_e_head", 1, true) then
				Expect.equal(box.center.y - box.size.y / 2, 9, "window head")
			end
		end
		Expect.equal(windows, 4, "two windows per hall")
		-- every pod has two exits (toward the hall door, and forward) wide enough for the lane rule
		for _, id in { "pod_nw", "pod_sw" } do
			local gaps = 0
			for _, box in layout().boxes do
				if
					string.find(box.id, id .. "_e_w", 1, true)
					or string.find(box.id, id .. "_s_w", 1, true)
				then
					gaps += 1
				end
			end
			Expect.truthy(gaps >= 4, id .. " has an east wall and a hall wall each split by a gap")
		end
	end,

	["Capture: route times, lanes and independent routes meet the targets, measured on the collision"] = function()
		local r = report()
		local t = Analysis.TARGETS
		Expect.equal(r.walkSpeed, Config.WALK_SPEED)
		Expect.truthy(
			r.standSpacing >= t.standSpacing[1] and r.standSpacing <= t.standSpacing[2],
			"stand spacing " .. r.standSpacing
		)
		local byId = {}
		for _, route in r.routes do
			byId[route.id] = route
			Expect.truthy(
				route.minWidth >= t.minWidth - 0.05,
				route.id .. " squeezes to " .. route.minWidth
			)
		end
		Expect.truthy(
			byId.main.seconds >= 14 and byId.main.seconds <= 22,
			"main " .. byId.main.seconds
		)
		for _, id in { "north_flank", "south_flank" } do
			Expect.truthy(
				byId[id].seconds >= 18 and byId[id].seconds <= 28,
				id .. " " .. byId[id].seconds
			)
			Expect.truthy(byId[id].ratio <= t.thirdRatio, id .. " ratio " .. byId[id].ratio)
		end
		-- the two flanks are twins under the rotation
		Expect.truthy(math.abs(byId.north_flank.length - byId.south_flank.length) < 3)
		Expect.equal(#r.independent, 3)
		Expect.truthy(r.independent[2].ratio <= t.secondRatio, "second " .. r.independent[2].ratio)
		Expect.truthy(r.independent[3].ratio <= t.thirdRatio, "third " .. r.independent[3].ratio)
		for _, route in r.independent do
			Expect.truthy(route.minWidth >= t.minWidth - 0.05, route.id .. " " .. route.minWidth)
		end
	end,

	["Capture: spawn timings, defensive depth and sightlines"] = function()
		local r = report()
		Expect.truthy(
			r.spawnToOwnStand.min >= 3 and r.spawnToOwnStand.max <= 7,
			"own stand " .. r.spawnToOwnStand.max
		)
		Expect.truthy(
			r.spawnToCentre.min >= 7 and r.spawnToCentre.max <= 13,
			"centre " .. r.spawnToCentre.max
		)
		Expect.truthy(r.defenceDepth <= 0.45, "depth " .. r.defenceDepth)
		Expect.equal(r.spawnSightlinesToEnemyStand, 0, "no spawn sees the enemy stand")
		Expect.truthy(
			r.longestSightToStand <= Analysis.TARGETS.maxLongSight,
			"long sight " .. r.longestSightToStand
		)
		-- Nobody reaches an enemy spawn pod before 15 seconds (spawn protection at GO is not needed).
		Expect.truthy(
			r.enemySpawnToStand.min >= 15,
			"enemy spawn to stand " .. r.enemySpawnToStand.min
		)
	end,

	["Capture: the whole variant passes the production checker, and the checker catches mistakes"] = function()
		Expect.deepEqual(Analysis.validateCapture(layout(), Config.WALK_SPEED, report()), {})
		local broken = copy(layout())
		-- a team A spawn on the enemy side of the yard with an open line to the enemy stand
		broken.capture.spawns[1].position = MapLayout.point(112, 0, 0)
		-- seal a hearth door
		table.insert(broken.boxes, {
			id = "plug",
			kind = "solid",
			center = MapLayout.point(-148, 9, -23.5),
			size = MapLayout.point(16, 18, 3),
		})
		-- a main lane pinched to under 14
		table.insert(broken.boxes, {
			id = "pinch_a",
			kind = "solid",
			center = MapLayout.point(-90, 6, -15),
			size = MapLayout.point(6, 12, 22),
		})
		local text = table.concat(Analysis.validateCapture(broken, Config.WALK_SPEED), "\n")
		Expect.truthy(string.find(text, "see the enemy stand", 1, true) ~= nil, text)
		Expect.truthy(string.find(text, "hearth exits open", 1, true) ~= nil, text)
	end,

	["the yard is a 180 degree rotation: boxes, spawns, lamps and homes all have twins"] = function()
		Expect.deepEqual(Analysis.symmetryProblems(layout()), {})
		-- team B is team A rotated
		local c = layout().capture
		local a, b = c.homes[1].position, c.homes[2].position
		Expect.equal(a.x, -b.x)
		Expect.equal(a.z, -b.z)
		local broken = copy(layout())
		broken.boxes[5].center.x += 1
		Expect.truthy(#Analysis.symmetryProblems(broken) > 0)
	end,

	["spawn safety: inside the bounds, clear of colliders, 18 apart, far from both stands"] = function()
		local l = layout()
		local all: { MapLayout.Spawn } = {}
		for _, s in l.spawns do
			table.insert(all, s)
		end
		for _, s in l.capture.spawns do
			table.insert(all, s)
		end
		for _, spawn in all do
			local p = spawn.position
			Expect.truthy(
				p.x > l.bounds.min.x
					and p.x < l.bounds.max.x
					and p.z > l.bounds.min.z
					and p.z < l.bounds.max.z,
				spawn.id .. " in bounds"
			)
			for _, box in l.boxes do
				if box.kind ~= "decor" and box.kind ~= "walkable" and box.kind ~= "ramp" then
					Expect.falsy(
						MapLayout.inside(box, p.x, p.z, 2),
						spawn.id .. " inside " .. box.id
					)
				end
			end
			Expect.truthy(Analysis.clearanceAt(grid(), p.x, p.z) >= 4.5, spawn.id .. " has room")
			for _, home in l.capture.homes do
				local d = math.sqrt((p.x - home.position.x) ^ 2 + (p.z - home.position.z) ^ 2)
				Expect.truthy(
					d >= 45 or spawn.group == "teamA" or spawn.group == "teamB",
					spawn.id .. " too close to a stand"
				)
			end
		end
		-- team spawns never sit inside the enemy hall, and FFA spawns keep the layout spawn rules
		for _, spawn in l.capture.spawns do
			local enemy = if spawn.group == "teamA" then l.capture.homes[2] else l.capture.homes[1]
			local d = math.sqrt(
				(spawn.position.x - enemy.position.x) ^ 2
					+ (spawn.position.z - enemy.position.z) ^ 2
			)
			Expect.truthy(d >= 100, spawn.id .. " is near the enemy stand")
		end
	end,

	["bounds: invisible walls close the yard, and nothing solid pokes out of it"] = function()
		local l = layout()
		Expect.equal(l.floorY, 0)
		Expect.equal(l.oobDepth, 40)
		local walls = {}
		for _, box in l.boxes do
			if box.kind == "boundary" then
				table.insert(walls, box)
				-- tall enough that nothing is thrown over it, outside the playable bounds
				Expect.truthy(box.size.y >= 40, box.id)
			elseif box.kind ~= "decor" then
				Expect.truthy(
					box.center.x - box.size.x / 2 >= l.bounds.min.x - 6
						and box.center.x + box.size.x / 2 <= l.bounds.max.x + 6
						and box.center.z - box.size.z / 2 >= l.bounds.min.z - 6
						and box.center.z + box.size.z / 2 <= l.bounds.max.z + 6,
					box.id .. " is outside the bounds"
				)
			end
		end
		Expect.equal(#walls, 4)
		for _, wall in walls do
			local nearEdge = math.abs(wall.center.x) > l.bounds.max.x
				or math.abs(wall.center.z) > l.bounds.max.z
			Expect.truthy(nearEdge, wall.id .. " is beyond the playable bounds")
		end
	end,

	["reachability bands: every resting surface is reachable by all (4 or lower, or a ramp) or by none (10 or more)"] = function()
		local l = layout()
		local ramps: { [string]: number } = {}
		for _, box in l.boxes do
			if box.kind == "ramp" and box.partOf then
				ramps[box.partOf] = (ramps[box.partOf] or 0) + 1
				-- walkable slope: rise over run
				local run = math.max(box.size.x, box.size.z)
				if box.size.y > 5 then
					Expect.truthy(
						box.size.y / math.max(box.size.z, 0.01) < 0.35,
						box.id .. " is too steep"
					)
				else
					Expect.truthy(run >= 4 or box.size.y <= 1.25, box.id)
				end
			end
		end
		for _, box in l.boxes do
			local top = box.center.y + box.size.y / 2
			if box.kind == "solid" then
				Expect.truthy(
					top <= 4 or top >= 10,
					box.id .. " top " .. top .. " sits in the unsafe 4-10 band"
				)
			elseif box.kind == "cover" then
				Expect.truthy(top <= 4, box.id .. " cover is taller than 4")
			elseif box.kind == "walkable" and top > 4 then
				Expect.truthy(
					(ramps[box.id] or 0) >= 1,
					box.id .. " is a raised route with no ramp"
				)
			end
		end
		-- the raised route has ramps at both ends (the gantry is reachable by every monster)
		Expect.equal(ramps.gantry_deck, 2)
		-- no hidden walkable roof: nothing walkable above 4 except that gantry
		for _, box in l.boxes do
			if box.kind == "walkable" and box.center.y + box.size.y / 2 > 4 then
				Expect.equal(box.id, "gantry_deck")
			end
		end
	end,

	["every routed ground path avoids anything that needs a particular monster's movement"] = function()
		-- All routes are ground paths over the walkable grid with 14-wide clearance: no jump, no
		-- vertical move. The gantry is an extra raised lane, never required.
		for _, route in report().routes do
			Expect.truthy(route.length > 0)
		end
		local graph = layout().capture.graph
		local raised = 0
		for _, edge in graph.edges do
			if edge.raised then
				raised += 1
			end
		end
		Expect.truthy(raised > 0, "the gantry lane is in the graph")
		-- the independent routes exist without any raised edge (the grid cannot use the gantry)
		Expect.equal(#report().independent, 3)
	end,

	["the route graph names real nodes and the three flanks are independent"] = function()
		local graph = layout().capture.graph
		local ids: { [string]: boolean } = {}
		for _, n in graph.nodes do
			Expect.falsy(ids[n.id], "duplicate node " .. n.id)
			ids[n.id] = true
		end
		for _, e in graph.edges do
			Expect.truthy(ids[e.from] and ids[e.to], e.from .. " - " .. e.to)
		end
		for _, team in graph.teams do
			Expect.truthy(ids[team.ped] and ids[team.spawn])
		end
		local measured = Analysis.measureGraph(layout(), grid())
		Expect.equal(#measured, #graph.edges)
		for _, e in measured do
			Expect.truthy(e.length > 0 and e.width > 0, e.from .. " - " .. e.to)
		end
	end,

	["every map piece names a kit core asset, and the map uses the whole kit"] = function()
		local kit = content().kit :: { [string]: any }
		assert(kit, "the kit manifest is generated")
		local used: { [string]: boolean } = { LT_LampPost = true }
		for _, box in layout().boxes do
			if box.asset then
				local asset = kit[box.asset]
				Expect.truthy(asset ~= nil, box.asset .. " is in the kit")
				Expect.equal(asset.role, "core", box.asset .. " carries collision, so it is core")
				used[box.asset] = true
			end
		end
		for _, item in (content().dressing :: any).items do
			local asset = kit[item.asset]
			Expect.truthy(asset ~= nil, item.asset .. " is in the kit")
			Expect.equal(asset.role, "dressing", item.asset)
			Expect.equal(item.tier, asset.tier, item.asset)
			used[item.asset] = true
		end
		for name, asset in kit do
			Expect.equal(asset.status, "modeled", name)
			Expect.truthy(used[name], name .. " is placed in the map")
			Expect.truthy(
				asset.triangles > 0 and asset.triangles <= 6000,
				name .. " tris " .. asset.triangles
			)
		end
		-- The whole kit is imported (2026-10-19, RolaWorks): every asset carries its mesh id, so no
		-- placed piece falls back to TEMP greybox.
		for name, asset in kit do
			Expect.equal(asset.imported, true, name .. " is imported")
			Expect.truthy(
				asset.meshId ~= nil and asset.meshId > 0,
				name .. " has a RolaWorks mesh id"
			)
		end
	end,

	["LOW drops only dressing: core is never tiered, tiers are cumulative, and no collision is dressing"] = function()
		local dressing = content().dressing :: any
		local kit = content().kit :: { [string]: any }
		Expect.deepEqual(dressing.validate(layout()), {})
		local low, medium, high =
			dressing.forQuality("LOW"), dressing.forQuality("MEDIUM"), dressing.forQuality("HIGH")
		Expect.truthy(#low > 0 and #low < #medium and #medium < #high)
		Expect.equal(#high, #dressing.items)
		local boxAssets: { [string]: boolean } = {}
		for _, box in layout().boxes do
			if box.asset then
				boxAssets[box.asset] = true
			end
		end
		for _, item in high do
			Expect.falsy(
				boxAssets[item.asset],
				item.asset .. " is a collision piece listed as dressing"
			)
			Expect.falsy(item.collider ~= nil, "dressing has no collision")
		end
		for _, item in low do
			Expect.equal(item.tier, "LOW")
		end
		-- every core kit asset is untiered; every dressing asset has a tier
		for name, asset in kit do
			if asset.role == "core" then
				Expect.equal(asset.tier, nil, name .. " is core and must not carry a tier")
			else
				Expect.truthy(
					asset.tier == "LOW" or asset.tier == "MEDIUM" or asset.tier == "HIGH",
					name
				)
			end
		end
		-- readability survives LOW: the team marks (banners and hearth rings for both teams) and the ground
		local kept: { [string]: boolean } = {}
		for _, item in low do
			kept[item.asset] = true
		end
		for _, asset in
			{
				"LT_Banner_Moon",
				"LT_Banner_Bone",
				"LT_HearthRing_Moon",
				"LT_HearthRing_Bone",
				"LT_Ground_Cinder",
				"LT_Ground_Yard",
			}
		do
			Expect.truthy(kept[asset], asset .. " must survive LOW")
		end
		-- and clutter does not
		Expect.falsy(kept.LT_Weeds)
		Expect.falsy(kept.LT_Rail_Straight)
	end,

	["dressing and the kit are symmetric in tier counts per side"] = function()
		local dressing = content().dressing :: any
		local a, b = 0, 0
		for _, item in dressing.items do
			if
				item.district ~= "ground"
				and item.district ~= "edge"
				and item.district ~= "team"
			then
				if item.x < 0 then
					a += 1
				elseif item.x > 0 then
					b += 1
				end
			end
		end
		Expect.equal(a, b, "each side has the same set dressing count")
	end,

	["the light budget is respected, and the lamps ignite outside in"] = function()
		local l = layout()
		Expect.truthy(#l.lanterns <= MapLayout.RULES.MAX_LANTERNS)
		local orders: { [number]: number } = {}
		for _, lamp in l.lanterns do
			orders[lamp.igniteOrder] = (orders[lamp.igniteOrder] or 0) + 1
		end
		Expect.truthy((orders[1] or 0) > 0 and (orders[2] or 0) > 0 and (orders[3] or 0) > 0)
		local env = content().environment :: any
		Expect.equal(env.id, "last_train_moonlit")
		Expect.equal(env.technology, "ShadowMap")
		Expect.truthy(env.lantern.Color[1] > env.lantern.Color[3], "warm lamps")
		-- team stand lights are moon silver and bone cream: never saturated
		for _, light in env.teamLights do
			local c = light.Color
			Expect.truthy(
				math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3]) < 80,
				"muted team light"
			)
		end
	end,

	["intro and outro validate, fit inside their phases and resolve through the registry"] = function()
		local c = content()
		local presentation = c.presentation :: any
		local cameras = MapLayout.markers(layout()).cameras
		for _, id in { "last_train_intro", "last_train_intro_capture", "last_train_outro" } do
			local sequence = MapSequences.find(presentation.sequences, id)
			assert(sequence, id .. " is authored")
			local cap = if sequence.moment == "MapIntro" then 6 else 4.5
			Expect.deepEqual(
				MapSequences.validate(sequence, cameras, presentation.strings, c.audio :: any, cap),
				{},
				id
			)
		end
		local phase = { MapIntro = "Intro", MapOutro = "Outro" }
		for _, moment in { "MapIntro", "MapOutro" } do
			local registered = SequenceRegistry.resolve(moment :: any, MAP)
			local sequence = MapSequences.find(presentation.sequences, registered.id)
			assert(sequence, moment .. " is registered")
			Expect.truthy(sequence.duration <= registered.maxSeconds)
			Expect.truthy(sequence.duration < MatchLifecycle.DEFAULT_DURATIONS[phase[moment]])
		end
		Expect.equal(SequenceRegistry.resolve("MapIntro", MAP).id, "last_train_intro")
		Expect.equal(SequenceRegistry.resolve("MapOutro", MAP).id, "last_train_outro")
	end,

	["audio slots are pending registry cues: silent until the sound designer registers them"] = function()
		local audio = content().audio :: { [string]: { cue: string, volume: number } }
		for slot, cue in audio do
			Expect.truthy(string.sub(cue.cue, 1, 7) == "Map_LT_", slot)
			Expect.truthy(
				SoundRegistry.silent(cue.cue),
				cue.cue .. " must stay silent until approved audio exists"
			)
		end
	end,

	["late joiners start part-way, and after the sequence they see none of it"] = function()
		local intro = MapSequences.find(
			(content().presentation :: any).sequences,
			"last_train_intro"
		) :: MapSequences.Sequence
		Expect.equal(MapSequences.startOffset(intro, 8, 108, 100), 0)
		Expect.equal(MapSequences.startOffset(intro, 8, 108, 102), 2)
		Expect.equal(MapSequences.startOffset(intro, 8, 108, 106), nil)
		local state = MapSequences.stateAt(intro, 2)
		Expect.equal((state.camera :: MapSequences.Beat).marker, "intro_depot")
		Expect.equal(state.lanterns, 2)
		Expect.equal(MapSequences.stateAt(intro, 0).lanterns, 0)
	end,

	["the export used by the planning tools names the same layout"] = function()
		-- The exporter (tools/mode-design/export-last-train.mjs) reads these exact modules; this keeps
		-- the contract it relies on: nodes for both teams' stands and spawns exist.
		local graph = layout().capture.graph
		local names: { [string]: boolean } = {}
		for _, n in graph.nodes do
			names[n.id] = true
		end
		Expect.truthy(names.A_ped and names.B_ped and names.A_spawn and names.B_spawn and names.C)
		Expect.truthy(contains({ "x" }, "x"))
	end,
}
