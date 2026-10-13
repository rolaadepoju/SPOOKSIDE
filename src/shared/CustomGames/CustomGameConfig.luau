--!strict
-- Custom Game options (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §7). 2-16 players. The
-- host's client sends a request table; `parse` keeps only known fields of the right type and
-- `validate` checks them against the mode's allowed ranges, the catalogs and the live flags. The
-- host id always comes from the server. Customs never grant progression (Meta/ProgressionPolicy);
-- nothing in a config can change that.

local Shared = script.Parent.Parent
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ModeCatalog = require(Shared.Modes.ModeCatalog)

export type Privacy = "codeOnly" | "friends"

export type TeamSettings = {
	teamCount: number, -- 0 = free-for-all
	teamSize: number,
	autoBalance: boolean,
}

export type CustomGameConfig = {
	hostUserId: number,
	privacy: Privacy,
	modeId: string,
	mapId: string,
	maxPlayers: number,
	roundTime: number, -- seconds
	scoreTarget: number, -- mode units (possession seconds in Keep, captures in Capture...)
	litFuse: boolean,
	abilitiesEnabled: boolean,
	spectatorsEnabled: boolean,
	joinInProgress: boolean,
	teams: TeamSettings,
}

type Range = { min: number, max: number, default: number }

-- Allowed ranges per mode (TUNABLE). A mode without an entry cannot be played as a Custom.
local RANGES: { [string]: { roundTime: Range, scoreTarget: Range } } = {
	keep_the_pumpkin = {
		roundTime = { min = 60, max = 900, default = 240 },
		scoreTarget = { min = 10, max = 300, default = 45 },
	},
	capture_the_pumpkin = {
		roundTime = { min = 120, max = 1200, default = 600 },
		scoreTarget = { min = 1, max = 10, default = 3 },
	},
	pumpkin_hoard = {
		roundTime = { min = 120, max = 1200, default = 480 },
		scoreTarget = { min = 5, max = 200, default = 40 },
	},
}

local CustomGameConfig = {}

CustomGameConfig.MIN_PLAYERS = 2
CustomGameConfig.MAX_PLAYERS = ModeCatalog.MAX_PLAYERS -- 16
CustomGameConfig.RANGES = RANGES

-- A valid starting config for a mode (the Create Custom screen's initial state).
function CustomGameConfig.defaults(
	hostUserId: number,
	modeId: string,
	mapId: string
): CustomGameConfig
	local mode = ModeCatalog.get(modeId)
	local ranges = RANGES[modeId] or RANGES.keep_the_pumpkin
	return {
		hostUserId = hostUserId,
		privacy = "codeOnly",
		modeId = modeId,
		mapId = mapId,
		maxPlayers = if mode then mode.maxPlayers else CustomGameConfig.MAX_PLAYERS,
		roundTime = ranges.roundTime.default,
		scoreTarget = ranges.scoreTarget.default,
		litFuse = true,
		abilitiesEnabled = true,
		spectatorsEnabled = false,
		joinInProgress = true,
		teams = {
			teamCount = if mode then mode.teamCount else 0,
			teamSize = if mode then mode.teamSize else 0,
			autoBalance = true,
		},
	}
end

local function isInt(value: any): boolean
	return typeof(value) == "number" and value == value and math.floor(value) == value
end

-- Strict shape check of the host's request. Unknown fields are ignored; a field of the wrong
-- type rejects the request. The server supplies `hostUserId`.
function CustomGameConfig.parse(raw: unknown, hostUserId: number): CustomGameConfig?
	if typeof(raw) ~= "table" then
		return nil
	end
	local t = raw :: { [any]: any }
	if
		typeof(t.modeId) ~= "string"
		or #t.modeId > 64
		or typeof(t.mapId) ~= "string"
		or #t.mapId > 64
	then
		return nil
	end
	local config = CustomGameConfig.defaults(hostUserId, t.modeId, t.mapId)
	local function take(field: string, kind: string): boolean
		local value = t[field]
		if value == nil then
			return true
		end
		if
			(kind == "integer" and not isInt(value))
			or (kind ~= "integer" and typeof(value) ~= kind)
		then
			return false
		end
		(config :: any)[field] = value
		return true
	end
	local ok = take("maxPlayers", "integer")
		and take("roundTime", "integer")
		and take("scoreTarget", "integer")
		and take("litFuse", "boolean")
		and take("abilitiesEnabled", "boolean")
		and take("spectatorsEnabled", "boolean")
		and take("joinInProgress", "boolean")
	if not ok then
		return nil
	end
	if t.privacy ~= nil then
		if t.privacy ~= "codeOnly" and t.privacy ~= "friends" then
			return nil
		end
		config.privacy = t.privacy
	end
	if t.teams ~= nil then
		local teams = t.teams
		if typeof(teams) ~= "table" or not isInt(teams.teamCount) or not isInt(teams.teamSize) then
			return nil
		end
		if teams.autoBalance ~= nil and typeof(teams.autoBalance) ~= "boolean" then
			return nil
		end
		config.teams = {
			teamCount = teams.teamCount,
			teamSize = teams.teamSize,
			autoBalance = teams.autoBalance ~= false,
		}
	end
	return config
end

-- Every problem with `config`; empty when it may be created.
function CustomGameConfig.validate(config: CustomGameConfig, live: LiveConfig.Config): { string }
	local problems = {}
	local disabled = FeatureFlags.disabledSet(live.flags)
	if not FeatureFlags.enabled(live.flags, "customs") then
		table.insert(problems, "customs disabled")
	end
	local mode = ModeCatalog.get(config.modeId)
	local ranges = RANGES[config.modeId]
	if not mode or not ranges or not ModeCatalog.isPlayable(config.modeId, disabled) then
		table.insert(problems, "mode unavailable")
		return problems
	end
	if
		not MapCatalog.isPlayable(
			config.mapId,
			config.modeId,
			disabled,
			live.settings.custom.allowDevMaps
		)
	then
		table.insert(problems, "map unavailable for mode")
	end
	local minimum = math.max(CustomGameConfig.MIN_PLAYERS, mode.minPlayers)
	if
		config.maxPlayers < minimum
		or config.maxPlayers > math.min(mode.maxPlayers, CustomGameConfig.MAX_PLAYERS)
	then
		table.insert(problems, string.format("maxPlayers must be %d-%d", minimum, mode.maxPlayers))
	end
	local function within(value: number, range: Range, name: string)
		if value < range.min or value > range.max then
			table.insert(problems, string.format("%s must be %d-%d", name, range.min, range.max))
		end
	end
	within(config.roundTime, ranges.roundTime, "roundTime")
	within(config.scoreTarget, ranges.scoreTarget, "scoreTarget")
	if config.litFuse and not FeatureFlags.enabled(live.flags, "litFuse") then
		table.insert(problems, "litFuse disabled")
	end
	local teams = config.teams
	if mode.teamCount == 0 then
		if teams.teamCount ~= 0 then
			table.insert(problems, "mode is free-for-all")
		end
	elseif
		teams.teamCount ~= mode.teamCount
		or teams.teamCount * teams.teamSize < config.maxPlayers
	then
		table.insert(problems, "teams must match the mode and seat every player")
	end
	return problems
end

-- Whether a lobby with `players` may start (minimum 2, or the mode's own minimum).
function CustomGameConfig.canStart(config: CustomGameConfig, players: number): boolean
	local mode = ModeCatalog.get(config.modeId)
	local minimum = math.max(CustomGameConfig.MIN_PLAYERS, if mode then mode.minPlayers else 2)
	return players >= minimum and players <= config.maxPlayers
end

return table.freeze(CustomGameConfig)
