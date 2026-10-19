--!strict
-- Map registry (docs/architecture/MODES_AND_MATCH_FLOW.md §8). The data half of the map contract:
-- routing, the Casual registry and Customs validate map ids here. Authored geometry declares the
-- same id in `workspace.Map:GetAttribute("MapId")` (Gameplay/MapWorld).
--
-- Ids are saved in match history, so an id is never renamed or reused.

export type MapStatus = "live" | "planned" | "dev" | "disabled"

-- How far a map's production has come (status says whether players may get it).
export type ProductionStage = "concept" | "blockout" | "artImport" | "final"

export type MapDef = {
	id: string,
	displayName: string,
	status: MapStatus,
	-- Mode ids this map can host.
	supportedModes: { string },
	maxPlayers: number,
	featureFlag: string?,
	stage: ProductionStage?,
	-- Folder under Shared/Maps with the runtime content (layout, environment, presentation, audio).
	content: string?,
	-- Authored sequence ids (UX/SequenceRegistry, Maps/<content>/Presentation); nil = generic.
	presentation: { intro: string?, outro: string? }?,
	lightingProfile: string?,
}

local definitions: { MapDef } = {
	{
		-- The first production environment (PRODUCT_BLUEPRINT.md §13). The Blender kit is imported
		-- (RolaWorks) and built by the production loader (Server/Maps/MapLoader) on Match servers.
		-- LIVE for launch (2026-10-18): the only launch map, offered by production Match servers
		-- (Ranked, Customs) as well as the Hub and Yard rounds. KEEP THE PUMPKIN ONLY: a map is never
		-- advertised for a mode it cannot host, and the suburb has no Capture homes, no team spawn
		-- groups and no Hoard banks (docs/modes/TEAM_MODE_MAP_REQUIREMENTS.md section 3 notes its
		-- layout is too small for Capture). Capture and Hoard maps are separate content (Last Train).
		id = "crooked_suburb",
		displayName = "The Crooked Suburb",
		status = "live",
		supportedModes = { "keep_the_pumpkin" },
		maxPlayers = 16,
		featureFlag = "map_crooked_suburb",
		stage = "artImport",
		content = "CrookedSuburb",
		presentation = { intro = "crooked_suburb_intro", outro = "crooked_suburb_outro" },
		lightingProfile = "crooked_suburb_night",
	},
	{
		-- LAST TRAIN: the moonlit trainyard (docs/maps/LAST_TRAIN.md). One yard, two marker sets: a
		-- dense Keep the Pumpkin layout (16 FFA spawns, the pumpkin on the turntable hub) and a fair,
		-- 180 degree symmetric Capture layout (CaptureHome 1/2 in the depot hearths, teamA/teamB spawn
		-- groups). DEV until the Studio playtest and the kit upload: the loader builds it with TEMP
		-- greybox art wherever a kit mesh is missing (Maps/LastTrainBuilder), never offered to
		-- players until the owner flips the status.
		id = "last_train",
		displayName = "Last Train",
		status = "dev",
		supportedModes = { "keep_the_pumpkin", "capture_the_pumpkin" },
		maxPlayers = 16,
		featureFlag = "map_last_train",
		stage = "blockout",
		content = "LastTrain",
		presentation = { intro = "last_train_intro", outro = "last_train_outro" },
		lightingProfile = "last_train_moonlit",
	},
	{
		-- The greybox arena used by the gameplay test harness. Never offered to players.
		id = "greybox_arena",
		displayName = "Greybox Arena",
		status = "dev",
		supportedModes = { "keep_the_pumpkin" },
		maxPlayers = 16,
		featureFlag = "map_greybox_arena",
	},
	{
		-- The throwaway map built by dev/production-test (16 FFA spawns, PumpkinHome) for running
		-- the production runtime in Studio. Dev only, never offered to players.
		id = "dev_greybox_yard",
		displayName = "Dev Greybox Yard",
		status = "dev",
		supportedModes = { "keep_the_pumpkin" },
		maxPlayers = 16,
		featureFlag = nil,
	},
}

local byId: { [string]: MapDef } = {}
for _, def in definitions do
	assert(byId[def.id] == nil, "duplicate map id " .. def.id)
	assert(def.maxPlayers <= 16, def.id .. " exceeds the 16-player ceiling")
	table.freeze(def.supportedModes)
	if def.presentation then
		table.freeze(def.presentation)
	end
	byId[def.id] = table.freeze(def)
end
table.freeze(definitions)

local MapCatalog = {}

function MapCatalog.get(id: string): MapDef?
	return byId[id]
end

function MapCatalog.all(): { MapDef }
	return definitions
end

function MapCatalog.supports(def: MapDef, modeId: string): boolean
	return table.find(def.supportedModes, modeId) ~= nil
end

-- Whether `id` can host `modeId` right now. Dev maps only count when `allowDev` is set (test
-- servers and developer Customs); flags switch maps off without a code change.
function MapCatalog.isPlayable(
	id: string,
	modeId: string,
	disabled: { [string]: boolean }?,
	allowDev: boolean?
): boolean
	local def = byId[id]
	if not def or not MapCatalog.supports(def, modeId) then
		return false
	end
	if not (def.status == "live" or (def.status == "dev" and allowDev == true)) then
		return false
	end
	local flag = def.featureFlag
	return not (flag and disabled and disabled[flag])
end

-- Every map that can host `modeId` right now.
function MapCatalog.playableFor(
	modeId: string,
	disabled: { [string]: boolean }?,
	allowDev: boolean?
): { string }
	local ids = {}
	for _, def in definitions do
		if MapCatalog.isPlayable(def.id, modeId, disabled, allowDev) then
			table.insert(ids, def.id)
		end
	end
	return ids
end

return table.freeze(MapCatalog)
