--!strict
-- The ONE rule for which map and mode a match on a Match place may run (review P0-1). The Hub uses
-- it to pick and list Casual matches (Matchmaking/CasualMatchRegistry: creationTarget, evaluate);
-- the Match server uses the same function before it starts (Match/MatchService refusal). So the Hub
-- can never reserve a match the Match server will refuse.
--
--   * the map is registered, supports the mode, and its flag is on; the mode has a gameplay
--     runtime and is playable;
--   * production (no environment rules): only `live` maps; Customs may also use `dev` maps when the
--     live setting custom.allowDevMaps is on;
--   * an environment that declares `matchMaps` (code-side Platform/Roblox/PlaceConfig, carried in
--     LiveConfig.environment; never a DataStore document) may run exactly those maps, whatever their
--     status: they are the maps its Match place builds (Maps/MapLoader). The private dev universe
--     declares Crooked Suburb this way, so production stays strict.
--
-- Also the private-dev-only minimum player override (review P0-3), clearly a test setting.

local Shared = script.Parent.Parent
local MapCatalog = require(Shared.Catalog.MapCatalog)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchTypes = require(Shared.Match.MatchTypes)
local ModeCatalog = require(Shared.Modes.ModeCatalog)

export type Refusal =
	"unknownMap"
	| "modeNotSupported"
	| "noRuntime"
	| "modeDisabled"
	| "mapDisabled"
	| "notOffered"

local MatchMapRules = {}

-- Modes with a gameplay runtime on a Match place (Hoard is a contract only). Capture runs on a map
-- that supports it (MapCatalog: Last Train); Ranked Capture stays behind its own flag
-- (ModeCatalog rankedFlag), so this only opens Custom Capture.
MatchMapRules.RUNTIME_MODES = table.freeze({ keep_the_pumpkin = true, capture_the_pumpkin = true })

-- The environment name whose test overrides are honoured.
MatchMapRules.PRIVATE_DEV = "private-dev"

-- Why `mapId`/`modeId` may not host a `matchType` match on a Match place here; nil when it may.
function MatchMapRules.refusal(
	mapId: string,
	modeId: string,
	matchType: MatchTypes.MatchType,
	config: LiveConfig.Config
): Refusal?
	local def = MapCatalog.get(mapId)
	if not def then
		return "unknownMap"
	end
	if not MapCatalog.supports(def, modeId) then
		return "modeNotSupported"
	end
	if not MatchMapRules.RUNTIME_MODES[modeId] then
		return "noRuntime"
	end
	local disabled = FeatureFlags.disabledSet(config.flags)
	if not ModeCatalog.isPlayable(modeId, disabled) then
		return "modeDisabled"
	end
	local flag = def.featureFlag
	if flag and disabled[flag] then
		return "mapDisabled"
	end
	local environment = config.environment
	local declared = environment and environment.matchMaps
	if declared then
		-- This environment's Match place builds exactly these maps.
		return if declared[mapId] and def.status ~= "disabled" then nil else "notOffered"
	end
	if def.status == "live" then
		return nil
	end
	if matchType == "Custom" and def.status == "dev" and config.settings.custom.allowDevMaps then
		return nil
	end
	return "notOffered"
end

-- The maps a new Casual match may be created on, in catalog order (the first is used).
function MatchMapRules.casualMaps(modeId: string, config: LiveConfig.Config): { string }
	local maps = {}
	for _, def in MapCatalog.all() do
		if MatchMapRules.refusal(def.id, modeId, "Casual", config) == nil then
			table.insert(maps, def.id)
		end
	end
	return maps
end

-- Players a managed match needs before leaving Waiting. The canonical mode minimum, except the
-- private dev universe's declared test value (devMinPlayers), so one developer can run a full
-- Hub → Match → Hub loop alone. Never anywhere else; never Ranked (its roster decides).
function MatchMapRules.minPlayers(
	mode: ModeCatalog.ModeDef,
	matchType: MatchTypes.MatchType,
	config: LiveConfig.Config
): number
	local environment = config.environment
	local override = environment and environment.devMinPlayers
	if
		matchType ~= "Ranked"
		and environment
		and environment.name == MatchMapRules.PRIVATE_DEV
		and typeof(override) == "number"
		and override >= 1
	then
		return math.min(override, mode.minPlayers)
	end
	return mode.minPlayers
end

return table.freeze(MatchMapRules)
