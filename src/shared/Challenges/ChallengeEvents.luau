--!strict
-- Semantic gameplay events for challenges. Challenge code counts THESE, never combat internals:
-- the events are read from the frozen MatchResult entry (and its per-mode counters), so new
-- modes feed challenges by adding mode counters, not by touching ChallengeService.

local Shared = script.Parent.Parent
local MatchResult = require(Shared.Match.MatchResult)

export type EventName =
	"CompleteMatch"
	| "WinMatch"
	| "TopThree"
	| "PossessionSeconds"
	| "ForcedDrop"
	| "Steal"
	| "Recover"
	| "Capture"
	| "Return"
	| "BankPumpkin"
	| "PlayMonster"
	| "Grab" -- picking up / taking the pumpkin (carrying it)
	| "ChargedThrow" -- a charged pumpkin throw
	| "AbilityUse" -- the monster's ability really fired (server-counted, MatchResult modeStats)
	-- A finished match as a monster not yet counted for this challenge in this period (the
	-- service keeps one marker per monster), so "play 3 different monsters" needs 3 monsters.
	| "DistinctMonster"

export type MatchFacts = {
	matchId: string,
	matchType: string,
	mode: string,
	monster: string,
	counts: { [EventName]: number },
}

local ChallengeEvents = {}

ChallengeEvents.NAMES = table.freeze({
	"CompleteMatch",
	"WinMatch",
	"TopThree",
	"PossessionSeconds",
	"ForcedDrop",
	"Steal",
	"Recover",
	"Capture",
	"Return",
	"BankPumpkin",
	"PlayMonster",
	"Grab",
	"ChargedThrow",
	"AbilityUse",
	"DistinctMonster",
} :: { EventName })

function ChallengeEvents.isEvent(name: string): boolean
	return table.find(ChallengeEvents.NAMES, name :: any) ~= nil
end

function ChallengeEvents.fromMatch(result: MatchResult.Result, entry: MatchResult.Entry): MatchFacts
	local finished = entry.finished
	local modeStats = entry.modeStats
	local counts: { [EventName]: number } = {
		CompleteMatch = if finished then 1 else 0,
		WinMatch = if finished and entry.placement == 1 then 1 else 0,
		TopThree = if finished and entry.placement <= 3 then 1 else 0,
		PossessionSeconds = math.floor(entry.possession),
		ForcedDrop = entry.forcedDrops,
		Steal = entry.steals,
		Recover = entry.recoveries,
		Capture = modeStats.captures or 0,
		Return = modeStats.returns or 0,
		BankPumpkin = modeStats.banked or 0,
		PlayMonster = if finished then 1 else 0,
		Grab = entry.grabs,
		ChargedThrow = entry.chargedThrows,
		AbilityUse = modeStats.abilityUses or 0,
		DistinctMonster = if finished then 1 else 0,
	}
	return {
		matchId = result.matchId,
		matchType = result.matchType,
		mode = result.mode,
		monster = entry.monster,
		counts = counts,
	}
end

return table.freeze(ChallengeEvents)
