--!strict
-- The Crooked Suburb production map data: catalog identity, the 16-player layout rules, Keep the
-- Pumpkin staging, presentation sequences and their fallbacks. Visual quality is reviewed in
-- Studio and Blender renders, never here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local MapCatalog = require(Shared.Catalog.MapCatalog)
local MapContent = require(Shared.Maps.MapContent)
local MapLayout = require(Shared.Maps.MapLayout)
local MapSequences = require(Shared.Maps.MapSequences)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local SequenceRegistry = require(Shared.UX.SequenceRegistry)

local MAP = "crooked_suburb"

local function content()
	local found = MapContent.get(MAP)
	assert(found, "crooked_suburb has content")
	return found
end

local function layout(): MapLayout.Layout
	return content().layout :: MapLayout.Layout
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

return {
	["the catalog entry is the identity: live for the slice, art import, Keep the Pumpkin first"] = function()
		local def = MapCatalog.get(MAP) :: MapCatalog.MapDef
		Expect.equal(def.status, "live", "the first playable slice's Current Game map")
		Expect.equal(def.stage, "artImport")
		Expect.truthy(MapCatalog.supports(def, "keep_the_pumpkin"))
		Expect.equal(def.maxPlayers, 16)
		Expect.truthy(MapCatalog.isPlayable(MAP, "keep_the_pumpkin"))
		Expect.falsy(
			MapCatalog.isPlayable(MAP, "keep_the_pumpkin", { map_crooked_suburb = true }),
			"its flag still switches it off without a code change"
		)
		Expect.equal(layout().mapId, MAP)
		Expect.equal((def.presentation :: any).intro, "crooked_suburb_intro")
	end,

	["the layout passes every 16-player rule"] = function()
		Expect.deepEqual(MapLayout.validate(layout(), cameraIds()), {})
	end,

	["sixteen FFA spawns: four per district, eight per wing, all hidden from the shrine"] = function()
		local l = layout()
		Expect.equal(#l.spawns, 16)
		Expect.deepEqual(
			MapLayout.countBy(l, "district"),
			{ north = 4, south = 4, west = 4, east = 4 }
		)
		Expect.deepEqual(MapLayout.countBy(l, "wing"), { west = 8, east = 8 })
		for _, spawn in l.spawns do
			Expect.truthy(
				#MapLayout.sightlineBlockers(l, spawn.position, l.objective.position) > 0,
				spawn.id
			)
		end
	end,

	["the shrine is reachable on open ground, not walled in"] = function()
		local l = layout()
		local objective = l.objective.position
		local open = 0
		for angle = 0, 345, 15 do
			local a = math.rad(angle)
			local edge = MapLayout.point(math.cos(a) * 22, 0, math.sin(a) * 22)
			if #MapLayout.sightlineBlockers(l, edge, objective) == 0 then
				open += 1
			end
		end
		-- From the plaza edge almost every direction is open (only the curl benches give cover).
		Expect.truthy(open >= 20, "open approaches: " .. open)
	end,

	["the validator catches spawn, sightline, lane and camera mistakes"] = function()
		local broken = copy(layout())
		broken.spawns[1].position = MapLayout.point(0, 0, 30) -- on the ring, facing the shrine
		broken.spawns[2].position = MapLayout.point(broken.spawns[3].position.x + 5, 0, -92)
		broken.lanes[1].width = 6
		broken.loops = { broken.loops[1] }
		local problems = MapLayout.validate(broken, { "intro_wide", "missing_cam" })
		local text = table.concat(problems, "\n")
		Expect.truthy(string.find(text, "only 30.0 from the objective", 1, true) ~= nil, text)
		Expect.truthy(string.find(text, "open sightline", 1, true) ~= nil, text)
		Expect.truthy(string.find(text, "apart", 1, true) ~= nil, text)
		Expect.truthy(string.find(text, "is 6.0 wide", 1, true) ~= nil, text)
		Expect.truthy(string.find(text, "route loops", 1, true) ~= nil, text)
		Expect.truthy(string.find(text, "missing camera marker missing_cam", 1, true) ~= nil, text)
	end,

	["built-map markers are checked with the same rules"] = function()
		local markers = MapLayout.markers(layout())
		Expect.deepEqual(MapLayout.validateMarkers(markers, cameraIds()), {})
		markers.objective = nil
		table.remove(markers.spawns)
		table.insert(markers.spawns, markers.spawns[1])
		local problems = table.concat(MapLayout.validateMarkers(markers, {}), "\n")
		Expect.truthy(string.find(problems, "no objective", 1, true) ~= nil)
		Expect.truthy(string.find(problems, "duplicate spawn id", 1, true) ~= nil)
	end,

	["every map piece names an imported Blender kit asset, and the map uses the whole kit"] = function()
		local kit = content().kit :: { [string]: any }
		assert(kit, "the kit manifest is generated")
		-- Lantern posts come from the lantern list; the sign board hangs from each sign. Pass-1
		-- pieces superseded by their pass-2 versions stay in the kit but are no longer placed.
		local names = { "CS_LampPost", "CS_Sign_Crooked_Board" }
		local superseded = { "CS_PumpkinShrine", "CS_BellTower", "CS_WoodsGate", "CS_Fence_Iron" }
		for _, box in layout().boxes do
			if box.asset and not table.find(names, box.asset) then
				table.insert(names, box.asset)
			end
		end
		for _, item in (content().dressing :: any).items do
			if not table.find(names, item.asset) then
				table.insert(names, item.asset)
			end
		end
		for _, name in superseded do
			Expect.falsy(
				table.find(names, name) ~= nil,
				name .. " is superseded by its pass-2 version"
			)
			table.insert(names, name)
		end
		for _, name in names do
			local asset = kit[name]
			Expect.truthy(asset ~= nil, name .. " is in the kit")
			Expect.equal(asset.status, "modeled", name)
			Expect.truthy(asset.imported, name .. " is imported")
			Expect.truthy(typeof(asset.meshId) == "number" and asset.meshId > 0, name .. " mesh id")
		end
		for name in kit do
			Expect.truthy(table.find(names, name) ~= nil, name .. " is placed in the map")
		end
	end,

	["set dressing never blocks a lane, crowds a spawn or walls in the shrine"] = function()
		local dressing = content().dressing :: any
		Expect.deepEqual(dressing.validate(layout()), {})
		local districts = {}
		for _, item in dressing.items do
			districts[item.district] = (districts[item.district] or 0) + 1
		end
		for _, district in
			{ "plaza", "row", "lots", "tower", "graveyard", "patch", "woods", "paths", "ground" }
		do
			Expect.truthy((districts[district] or 0) > 0, district .. " is dressed")
		end
	end,

	["the pumpkin rests on the shrine's inner dais, clear of every collider above it"] = function()
		local l = layout()
		local objective = l.objective.position
		local floor = 0
		for _, box in l.boxes do
			if MapLayout.inside(box, objective.x, objective.z) then
				local top = box.center.y + box.size.y / 2
				Expect.equal(box.kind, "walkable", box.id .. " under the pumpkin")
				floor = math.max(floor, top)
			end
		end
		Expect.truthy(objective.y >= floor and objective.y - floor < 0.25, "rests on the dais")
	end,

	["the light budget is respected"] = function()
		Expect.truthy(#layout().lanterns <= MapLayout.RULES.MAX_LANTERNS)
	end,

	["intro and outro validate and fit inside their phases"] = function()
		local c = content()
		local presentation = c.presentation :: any
		local cameras = MapLayout.markers(layout()).cameras
		local phase = { MapIntro = "Intro", MapOutro = "Outro" }
		for _, moment in { "MapIntro", "MapOutro" } do
			local registered = SequenceRegistry.resolve(moment :: any, MAP)
			local sequence = MapSequences.find(presentation.sequences, registered.id)
			assert(sequence, moment .. " is authored")
			Expect.deepEqual(
				MapSequences.validate(
					sequence,
					cameras,
					presentation.strings,
					c.audio :: any,
					registered.maxSeconds
				),
				{}
			)
			Expect.truthy(
				sequence.duration < MatchLifecycle.DEFAULT_DURATIONS[phase[moment]],
				"the lifecycle keeps time after the sequence"
			)
		end
	end,

	["missing or unknown presentation falls back to the generic sequence"] = function()
		Expect.equal(SequenceRegistry.resolve("MapIntro", "dev_greybox_yard").id, "generic_intro")
		Expect.equal(
			SequenceRegistry.resolve("MapIntro", MAP, nil, { crooked_suburb_intro = true }).id,
			"generic_intro"
		)
		Expect.equal(MapSequences.find((content().presentation :: any).sequences, "nope"), nil)
		Expect.equal(MapContent.get("dev_greybox_yard"), nil)
		Expect.equal(MapContent.get("no_such_map"), nil)
	end,

	["late joiners start part-way, and after the sequence they see none of it"] = function()
		local intro = MapSequences.find(
			(content().presentation :: any).sequences,
			"crooked_suburb_intro"
		) :: MapSequences.Sequence
		Expect.equal(MapSequences.startOffset(intro, 8, 108, 100), 0)
		Expect.equal(MapSequences.startOffset(intro, 8, 108, 102), 2)
		Expect.equal(MapSequences.startOffset(intro, 8, 108, 106), nil)
		local state = MapSequences.stateAt(intro, 2)
		Expect.equal((state.camera :: MapSequences.Beat).marker, "intro_tower")
		Expect.equal(state.lanterns, 2)
		Expect.equal(MapSequences.stateAt(intro, 0).lanterns, 0)
		local outro = MapSequences.find(
			(content().presentation :: any).sequences,
			"crooked_suburb_outro"
		) :: MapSequences.Sequence
		Expect.equal(MapSequences.stateAt(outro, 0).lanterns, math.huge, "lit until it begins")
		Expect.equal(MapSequences.stateAt(outro, 1.1).lanterns, 1)
		Expect.equal(#MapSequences.beatsBetween(intro, 0, 0.15), 4)
	end,
}
