--!strict
-- Everything the PLATFORM needs to know about a mode, in one entry per mode id. ModeCatalog keeps
-- the gameplay shape (players, teams, join policy, Ranked eligibility, tunables); this registry
-- adds what Customs, join codes, map validation, stats, results and UI read. A new mode is one
-- ModeCatalog entry plus one entry here; no platform module branches on a mode id.

local ModeCatalog = require(script.Parent.ModeCatalog)

export type Range = { min: number, max: number, default: number }

export type MarkerRule = { kind: string, perTeam: boolean, min: number }

export type StatCounter = {
	key: string, -- MatchResult.Entry.modeStats key
	labelKey: string, -- localization key for stats screens
	challengeEvent: string?, -- ChallengeEvents name it feeds, if any
}

export type ModePlatformDef = {
	modeId: string,
	codePrefix: string, -- Custom join-code prefix (three letters)
	customCapable: boolean,
	custom: { roundTime: Range, scoreTarget: Range }, -- allowed Custom ranges (TUNABLE)
	markers: { MarkerRule }, -- objective markers a map must declare (MapObjectives)
	counters: { StatCounter }, -- mode-specific stat counters
	resultKind: "ffaScore" | "teamScore", -- how results/presentation read the scoreboard
	ui: { nameKey: string, descriptionKey: string, iconKey: string },
}

local DEFINITIONS: { ModePlatformDef } = {
	{
		modeId = "keep_the_pumpkin",
		codePrefix = "KTP",
		customCapable = true,
		custom = {
			roundTime = { min = 60, max = 900, default = 240 },
			scoreTarget = { min = 10, max = 300, default = 45 },
		},
		markers = {},
		counters = {},
		resultKind = "ffaScore",
		ui = {
			nameKey = "mode.keep.name",
			descriptionKey = "mode.keep.description",
			iconKey = "mode.keep.icon",
		},
	},
	{
		modeId = "capture_the_pumpkin",
		codePrefix = "CTP",
		customCapable = true,
		custom = {
			roundTime = { min = 120, max = 1200, default = 480 }, -- the official regulation
			scoreTarget = { min = 1, max = 10, default = 3 },
		},
		markers = {
			{ kind = "spawn", perTeam = true, min = 8 },
			{ kind = "base", perTeam = true, min = 1 },
			{ kind = "homePumpkin", perTeam = true, min = 1 },
		},
		counters = {
			{ key = "captures", labelKey = "stat.captures", challengeEvent = "Capture" },
			{ key = "returns", labelKey = "stat.returns", challengeEvent = "Return" },
			{ key = "carrierStops", labelKey = "stat.carrierStops" },
			{ key = "steals", labelKey = "stat.steals" },
		},
		resultKind = "teamScore",
		ui = {
			nameKey = "mode.capture.name",
			descriptionKey = "mode.capture.description",
			iconKey = "mode.capture.icon",
		},
	},
	{
		modeId = "pumpkin_hoard",
		codePrefix = "PHD",
		customCapable = true,
		custom = {
			roundTime = { min = 120, max = 1200, default = 480 },
			scoreTarget = { min = 5, max = 200, default = 40 },
		},
		markers = {
			{ kind = "spawn", perTeam = true, min = 4 },
			{ kind = "hoardBank", perTeam = true, min = 1 },
			{ kind = "pumpkinSpawn", perTeam = false, min = 6 },
		},
		counters = {
			{ key = "banked", labelKey = "stat.banked", challengeEvent = "BankPumpkin" },
			{ key = "stolen", labelKey = "stat.stolen" },
			{ key = "recoveries", labelKey = "stat.recoveries" },
		},
		resultKind = "teamScore",
		ui = {
			nameKey = "mode.hoard.name",
			descriptionKey = "mode.hoard.description",
			iconKey = "mode.hoard.icon",
		},
	},
}

local byId: { [string]: ModePlatformDef } = {}
local prefixes: { [string]: boolean } = {}
for _, def in DEFINITIONS do
	assert(ModeCatalog.get(def.modeId), "platform entry for unknown mode " .. def.modeId)
	assert(byId[def.modeId] == nil, "duplicate platform entry " .. def.modeId)
	assert(
		string.match(def.codePrefix, "^%u%u%u$") and not prefixes[def.codePrefix],
		"bad code prefix " .. def.codePrefix
	)
	prefixes[def.codePrefix] = true
	byId[def.modeId] = table.freeze(def)
end
-- Every catalog mode must have a platform entry, so nothing silently falls back.
for _, mode in ModeCatalog.all() do
	assert(byId[mode.id], "mode " .. mode.id .. " has no ModePlatform entry")
end
table.freeze(DEFINITIONS)

local ModePlatform = {}

ModePlatform.DEFAULT_PREFIX = "SPK"

function ModePlatform.get(modeId: string): ModePlatformDef?
	return byId[modeId]
end

function ModePlatform.all(): { ModePlatformDef }
	return DEFINITIONS
end

-- The challenge event a mode counter feeds (Capture/Return/BankPumpkin...), if any.
function ModePlatform.challengeEventFor(modeId: string, counter: string): string?
	local def = byId[modeId]
	if not def then
		return nil
	end
	for _, item in def.counters do
		if item.key == counter then
			return item.challengeEvent
		end
	end
	return nil
end

return table.freeze(ModePlatform)
