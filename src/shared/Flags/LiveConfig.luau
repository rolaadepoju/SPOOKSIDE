--!strict
-- Typed live configuration (PRODUCT_BLUEPRINT.md §15): the feature flags plus the TUNABLE numbers
-- the platform services read (Ranked unlock and matchmaking, Casual registry, Customs, parties,
-- reward rules). Every setting has a safe code default and a validated range. The server resolves
-- overrides once (from a future remote-config source) and hands the frozen result to services;
-- invalid overrides are dropped and reported, never half-applied.
--
-- Clients only ever see `clientView`: presentation-safe values (unlock requirements, party size),
-- never matchmaking internals.

local Progression = require(script.Parent.Parent.Profile.Progression)
local FeatureFlags = require(script.Parent.FeatureFlags)

export type Settings = {
	ranked: {
		minLevel: number, -- unlock target (RANKED_SYSTEM.md §1)
		requireTutorial: boolean,
		minCasualMatches: number, -- official Casual matches before Ranked
		lobbyMin: number, -- smallest lobby a match may start with after `fillAfterSeconds`
		lobbyTarget: number, -- a lobby this size forms after `targetAfterSeconds`
		lobbyMax: number, -- a full lobby forms at once
		targetAfterSeconds: number, -- wait before a target-size (not full) lobby is accepted
		fillAfterSeconds: number, -- wait before a lobby below target (>= lobbyMin) is accepted
		mmrWindowStart: number, -- MMR distance accepted at queue start
		mmrWindowGrowth: number, -- extra MMR distance per second waited
		mmrWindowMax: number,
		loadTimeoutSeconds: number, -- expected players that never load are no-shows
		countdownSeconds: number,
		reconnectWindowSeconds: number,
	},
	casual: {
		heartbeatTtlSeconds: number, -- a match record older than this is dead
		joinCutoffSeconds: number, -- no join-in-progress in the last N seconds of a match
		reconnectWindowSeconds: number,
	},
	custom: {
		codeTtlSeconds: number, -- an unused code expires after this
		maxPerHost: number,
		allowDevMaps: boolean,
	},
	party: {
		maxSize: number,
		inviteTtlSeconds: number,
		staleSeconds: number, -- a member unseen this long is removed
	},
	premium: {
		verifyMaxAgeSeconds: number, -- membership facts older than this are re-checked
	},
	-- Live economy levers (docs/architecture/ECONOMY.md §15): bounded multipliers on OFFICIAL
	-- match rewards only (LiveOps/RewardModifiers). Never RP, never Customs, never per player.
	economy: {
		xpScale: number, -- match XP and Mastery XP
		coinScale: number, -- match Coins
		passXpScale: number, -- match Battle Pass XP
	},
	group: {
		-- The RolaWorks Roblox group id (446344096, owner directive). 0 = cleared by an operator:
		-- group rewards and the group round bonus then stay off.
		rolaworksGroupId: number,
	},
	battlePass: {
		-- The owner's pass window (UTC seconds; 0 = not scheduled: no pass runs, nothing expires).
		passId: string,
		startsAt: number,
		endsAt: number,
		-- Premium prompts close this long before the end so a receipt never outlives its pass.
		closeSalesSeconds: number,
	},
	firstNight: {
		-- The owner's public-launch moment (UTC seconds) for the First Night window
		-- (Meta/FirstNight). 0 = not set: the window stays open.
		launchAt: number,
	},
}

-- Code-side rules of the universe this server runs in (Platform/Roblox/PlaceConfig through
-- PlaceDirectory.matchEnvironment), attached with LiveConfig.withEnvironment. Never read from the
-- PlatformLiveConfig document. Matchmaking/MatchMapRules reads it.
export type Environment = {
	name: string,
	matchMaps: { [string]: boolean }?, -- the maps this environment's Match place builds
	devMinPlayers: number?, -- private-dev test override (MatchMapRules.minPlayers)
	devRankedMinPlayers: number?, -- private-dev test override (RankedQueue.lobbyMin)
}

export type Config = {
	flags: FeatureFlags.Flags,
	settings: Settings,
	events: { string }, -- active live event ids
	environment: Environment?, -- code-side universe rules (withEnvironment)
}

type Kind = "integer" | "number" | "boolean"
type Spec = { path: string, kind: Kind, min: number?, max: number?, clientSafe: boolean? }

local DEFAULTS: Settings = {
	ranked = {
		minLevel = Progression.CONFIG.RANKED_LEVEL,
		requireTutorial = true,
		minCasualMatches = 10,
		-- Launch population (owner-locked 2026-10-18): never require 8. A full 16 forms at once,
		-- 8+ after 20 s, and any 4+ after 50 s. 4 is also the smallest rated lobby (RankedMath).
		lobbyMin = 4,
		lobbyTarget = 8,
		lobbyMax = 16,
		targetAfterSeconds = 20,
		fillAfterSeconds = 50,
		mmrWindowStart = 150,
		mmrWindowGrowth = 5,
		mmrWindowMax = 600,
		loadTimeoutSeconds = 45,
		countdownSeconds = 5,
		reconnectWindowSeconds = 90,
	},
	casual = {
		heartbeatTtlSeconds = 30,
		joinCutoffSeconds = 30,
		reconnectWindowSeconds = 120,
	},
	custom = {
		codeTtlSeconds = 3600,
		maxPerHost = 1,
		allowDevMaps = false,
	},
	party = {
		maxSize = 4,
		inviteTtlSeconds = 60,
		staleSeconds = 120,
	},
	premium = {
		verifyMaxAgeSeconds = 300,
	},
	economy = {
		xpScale = 1,
		coinScale = 1,
		passXpScale = 1,
	},
	group = {
		-- RolaWorks (owner directive 2026-10-19). The group bonus and group claims read it.
		rolaworksGroupId = 446344096,
	},
	battlePass = {
		-- Season 1: Midnight Mail (owner decision 2026-10-21): runs from its activation build to
		-- 1 December 2026, 10:00 CST = 2026-12-01T16:00:00Z. The one canonical season end: the
		-- Pass Book and Rewards countdowns read it from query.hub, never from a local clock.
		passId = "midnight_mail",
		startsAt = 1792626000, -- 2026-10-21T23:40:00Z, when the activation build was made
		endsAt = 1796140800, -- 2026-12-01T16:00:00Z
		closeSalesSeconds = 3600,
	},
	firstNight = {
		launchAt = 0,
	},
}

local SPECS: { Spec } = {
	{ path = "ranked.minLevel", kind = "integer", min = 1, max = 100, clientSafe = true },
	{ path = "ranked.requireTutorial", kind = "boolean", clientSafe = true },
	{ path = "ranked.minCasualMatches", kind = "integer", min = 0, max = 200, clientSafe = true },
	{ path = "ranked.lobbyMin", kind = "integer", min = 2, max = 16 },
	{ path = "ranked.lobbyTarget", kind = "integer", min = 2, max = 16 },
	{ path = "ranked.lobbyMax", kind = "integer", min = 2, max = 16 },
	{ path = "ranked.targetAfterSeconds", kind = "number", min = 0, max = 600 },
	{ path = "ranked.fillAfterSeconds", kind = "number", min = 0, max = 600 },
	{ path = "ranked.mmrWindowStart", kind = "number", min = 0, max = 5000 },
	{ path = "ranked.mmrWindowGrowth", kind = "number", min = 0, max = 500 },
	{ path = "ranked.mmrWindowMax", kind = "number", min = 0, max = 10000 },
	{ path = "ranked.loadTimeoutSeconds", kind = "number", min = 5, max = 300 },
	{ path = "ranked.countdownSeconds", kind = "number", min = 0, max = 60 },
	{ path = "ranked.reconnectWindowSeconds", kind = "number", min = 0, max = 600 },
	{ path = "casual.heartbeatTtlSeconds", kind = "number", min = 5, max = 300 },
	{ path = "casual.joinCutoffSeconds", kind = "number", min = 0, max = 600 },
	{ path = "casual.reconnectWindowSeconds", kind = "number", min = 0, max = 900 },
	{ path = "custom.codeTtlSeconds", kind = "number", min = 60, max = 86400 },
	{ path = "custom.maxPerHost", kind = "integer", min = 1, max = 5 },
	{ path = "custom.allowDevMaps", kind = "boolean" },
	{ path = "party.maxSize", kind = "integer", min = 2, max = 16, clientSafe = true },
	{ path = "party.inviteTtlSeconds", kind = "number", min = 10, max = 600 },
	{ path = "party.staleSeconds", kind = "number", min = 10, max = 3600 },
	{ path = "premium.verifyMaxAgeSeconds", kind = "number", min = 0, max = 86400 },
	{ path = "economy.xpScale", kind = "number", min = 0.5, max = 1.5, clientSafe = true },
	{ path = "economy.coinScale", kind = "number", min = 0.5, max = 1.5, clientSafe = true },
	{ path = "economy.passXpScale", kind = "number", min = 0.5, max = 2, clientSafe = true },
	{ path = "group.rolaworksGroupId", kind = "integer", min = 0, max = 1e12 },
	{ path = "firstNight.launchAt", kind = "integer", min = 0, max = 4102444800 },
	{ path = "battlePass.startsAt", kind = "integer", min = 0, max = 4102444800 },
	{ path = "battlePass.endsAt", kind = "integer", min = 0, max = 4102444800 },
	{ path = "battlePass.closeSalesSeconds", kind = "integer", min = 0, max = 604800 },
}

local LiveConfig = {}

LiveConfig.DEFAULTS = DEFAULTS
LiveConfig.SPECS = SPECS

local function split(path: string): (string, string)
	local group, key = string.match(path, "^(%w+)%.(%w+)$")
	assert(group and key, "bad config path " .. path)
	return group, key
end

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function deepFreeze(value: any): any
	if typeof(value) == "table" and not table.isfrozen(value) then
		for _, item in value do
			deepFreeze(item)
		end
		table.freeze(value)
	end
	return value
end

local function valid(spec: Spec, value: any): boolean
	if spec.kind == "boolean" then
		return typeof(value) == "boolean"
	end
	if typeof(value) ~= "number" or value ~= value then
		return false
	end
	if spec.kind == "integer" and math.floor(value) ~= value then
		return false
	end
	return (spec.min == nil or value >= spec.min) and (spec.max == nil or value <= spec.max)
end

function LiveConfig.get(settings: Settings, path: string): any
	local group, key = split(path)
	return ((settings :: any)[group] :: any)[key]
end

-- Builds the frozen live config. `settingOverrides` is keyed by dotted path
-- (`"ranked.minLevel"`); unknown paths and out-of-range or mistyped values are dropped and listed
-- in the returned problems. Cross-field rules are checked after the per-field pass.
function LiveConfig.resolve(
	flagOverrides: { [string]: any }?,
	settingOverrides: { [string]: any }?,
	events: { string }?
): (Config, { string })
	local problems = {}
	local settings: any = deepCopy(DEFAULTS)
	local known: { [string]: Spec } = {}
	for _, spec in SPECS do
		known[spec.path] = spec
	end
	local given: { [string]: any } = settingOverrides or {}
	for path, value in given do
		local spec = known[path]
		if not spec then
			table.insert(problems, "unknown setting " .. tostring(path))
		elseif not valid(spec, value) then
			table.insert(problems, "invalid value for " .. path)
		else
			local group, key = split(path)
			settings[group][key] = value
		end
	end
	local rankedRules = settings.ranked
	if
		rankedRules.lobbyMin > rankedRules.lobbyTarget
		or rankedRules.lobbyTarget > rankedRules.lobbyMax
	then
		table.insert(
			problems,
			"ranked lobby sizes must be lobbyMin <= lobbyTarget <= lobbyMax; using defaults"
		)
		rankedRules.lobbyMin = DEFAULTS.ranked.lobbyMin
		rankedRules.lobbyTarget = DEFAULTS.ranked.lobbyTarget
		rankedRules.lobbyMax = DEFAULTS.ranked.lobbyMax
	end
	if rankedRules.targetAfterSeconds > rankedRules.fillAfterSeconds then
		table.insert(
			problems,
			"ranked.targetAfterSeconds exceeds ranked.fillAfterSeconds; using defaults"
		)
		rankedRules.targetAfterSeconds = DEFAULTS.ranked.targetAfterSeconds
		rankedRules.fillAfterSeconds = DEFAULTS.ranked.fillAfterSeconds
	end
	if settings.ranked.mmrWindowStart > settings.ranked.mmrWindowMax then
		table.insert(problems, "ranked.mmrWindowStart exceeds ranked.mmrWindowMax; using defaults")
		settings.ranked.mmrWindowStart = DEFAULTS.ranked.mmrWindowStart
		settings.ranked.mmrWindowMax = DEFAULTS.ranked.mmrWindowMax
	end
	local eventIds = {}
	local ids: { any } = events or {}
	for _, id in ids do
		if typeof(id) == "string" and #id > 0 and #id <= 64 then
			table.insert(eventIds, id)
		else
			table.insert(problems, "invalid event id")
		end
	end
	local config: Config = {
		flags = FeatureFlags.resolve(flagOverrides),
		settings = deepFreeze(settings),
		events = table.freeze(eventIds),
	}
	return table.freeze(config), problems
end

-- The defaults with no overrides.
function LiveConfig.default(): Config
	return (LiveConfig.resolve(nil, nil, nil))
end

-- `config` with this universe's code-side environment rules attached (nil detaches them).
function LiveConfig.withEnvironment(config: Config, environment: Environment?): Config
	local copy = table.clone(config)
	copy.environment = if environment
		then table.freeze({
			name = environment.name,
			matchMaps = if environment.matchMaps
				then table.freeze(table.clone(environment.matchMaps))
				else nil,
			devMinPlayers = environment.devMinPlayers,
			devRankedMinPlayers = environment.devRankedMinPlayers,
		})
		else nil
	return table.freeze(copy)
end

function LiveConfig.eventActive(config: Config, eventId: string): boolean
	return table.find(config.events, eventId) ~= nil
end

-- What a client may see: every flag value (they already gate visible content) and only the
-- settings marked clientSafe. Matchmaking windows, timeouts and verification ages stay server-side.
function LiveConfig.clientView(
	config: Config
): { flags: FeatureFlags.Flags, settings: { [string]: any } }
	local view: { [string]: any } = {}
	for _, spec in SPECS do
		if spec.clientSafe then
			view[spec.path] = LiveConfig.get(config.settings, spec.path)
		end
	end
	return { flags = config.flags, settings = view }
end

return table.freeze(LiveConfig)
