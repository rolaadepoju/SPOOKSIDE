--!strict
-- Registry of game modes (docs/architecture/MODES_AND_MATCH_FLOW.md §1). A mode declares its
-- shape and tunables; rules modules implement it on top of the shared mechanics. Every standard
-- mode is designed for the universal 16-player ceiling.

local CaptureThePumpkin = require(script.Parent.CaptureThePumpkin)
local KeepThePumpkin = require(script.Parent.KeepThePumpkin)
local PumpkinHoard = require(script.Parent.PumpkinHoard)

export type ModeStatus = "live" | "planned" | "disabled"

export type ModeDef = {
	id: string,
	displayName: string,
	status: ModeStatus,
	maxPlayers: number,
	minPlayers: number,
	teamCount: number, -- 0 = free-for-all
	teamSize: number,
	allowsJoinInProgress: boolean,
	rankedEligible: boolean,
	-- Ranked queue allows parties (team modes only; FFA Ranked is solo queue).
	rankedParties: boolean,
	tunables: { [string]: any }?,
	featureFlag: string?,
}

local MAX_PLAYERS = 16

local definitions: { ModeDef } = {
	{
		id = "keep_the_pumpkin",
		featureFlag = "mode_keep_the_pumpkin",
		displayName = "Keep the Pumpkin",
		status = "live",
		maxPlayers = MAX_PLAYERS,
		minPlayers = 2,
		teamCount = 0,
		teamSize = 0,
		allowsJoinInProgress = true,
		rankedEligible = true,
		rankedParties = false,
		tunables = KeepThePumpkin,
	},
	{
		id = "capture_the_pumpkin",
		featureFlag = "mode_capture_the_pumpkin",
		displayName = "Capture the Pumpkin",
		status = "planned",
		maxPlayers = MAX_PLAYERS,
		minPlayers = 4,
		teamCount = 2,
		teamSize = 8,
		allowsJoinInProgress = true,
		rankedEligible = true,
		rankedParties = true,
		tunables = CaptureThePumpkin,
	},
	{
		id = "pumpkin_hoard",
		featureFlag = "mode_pumpkin_hoard",
		displayName = "Pumpkin Hoard",
		status = "planned",
		maxPlayers = MAX_PLAYERS,
		minPlayers = 4,
		teamCount = 4, -- working format: 4 teams of 4 (UNRESOLVED)
		teamSize = 4,
		allowsJoinInProgress = true,
		rankedEligible = false,
		rankedParties = false,
		tunables = PumpkinHoard,
	},
}

local byId: { [string]: ModeDef } = {}
for _, def in definitions do
	assert(byId[def.id] == nil, "duplicate mode id " .. def.id)
	assert(def.maxPlayers <= MAX_PLAYERS, def.id .. " exceeds the 16-player ceiling")
	if def.teamCount > 0 then
		assert(def.teamCount * def.teamSize == def.maxPlayers, def.id .. " teams must fill 16")
	end
	byId[def.id] = table.freeze(def)
end
table.freeze(definitions)

local ModeCatalog = {}

ModeCatalog.MAX_PLAYERS = MAX_PLAYERS

function ModeCatalog.get(id: string): ModeDef?
	return byId[id]
end

function ModeCatalog.all(): { ModeDef }
	return definitions
end

function ModeCatalog.isPlayable(id: string, disabled: { [string]: boolean }?): boolean
	local def = byId[id]
	if not def or def.status ~= "live" then
		return false
	end
	local flag = def.featureFlag
	return not (flag and disabled and disabled[flag])
end

return table.freeze(ModeCatalog)
