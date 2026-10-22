--!strict
-- The frozen result of one match (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §8). The server
-- builds it once when the match ends (e.g. Match/KeepThePumpkinResult) and validates it; rewards,
-- stats, RP, history and presentation all read the same frozen value. A client never builds or
-- sends one.

local MatchTypes = require(script.Parent.MatchTypes)

-- Why the match ended. Aborted matches (server shutdown, too few players) grant nothing.
export type Completion = "scoreTarget" | "timer" | "aborted"

-- How much a player actually took part (Match/Participation).
export type Participation = "active" | "passive" | "absent"

export type Entry = {
	userId: number,
	placement: number,
	score: number,
	team: number, -- 0 in free-for-all
	monster: string, -- catalog id
	attack: string, -- catalog id
	playedSeconds: number, -- time actually in the match (late joiners, leavers)
	possession: number,
	longestPossession: number,
	grabs: number,
	steals: number,
	recoveries: number,
	forcedDrops: number,
	chargedThrows: number,
	bursts: number,
	-- Mode-specific counters (Capture: captures, returns, carrierStops, defenses; Hoard: banked,
	-- stolen, recoveries...). Stats add them per mode without schema changes.
	modeStats: { [string]: number },
	participation: Participation,
	participated: boolean, -- participation == "active"
	finished: boolean, -- false if the player abandoned
}

export type Result = {
	matchId: string,
	matchType: MatchTypes.MatchType,
	beginner: boolean, -- played in the Beginner place (official Casual rules, level-gated)
	mode: string,
	map: string, -- map id
	seasonId: string?,
	startedAt: number,
	endedAt: number,
	completion: Completion,
	entries: { Entry }, -- sorted by placement
	-- Team modes (Capture): the rules' outcome. A team win is never inferred from individual
	-- placement; a draw names no team. Nil in free-for-all.
	teamOutcome: TeamOutcome?,
}

export type TeamOutcome = {
	kind: "win" | "draw",
	team: number?,
	scores: { [number]: number },
}

local MatchResult = {}

MatchResult.MAX_ENTRIES = 16

function MatchResult.durationSeconds(result: Result): number
	return math.max(0, result.endedAt - result.startedAt)
end

-- Orders entries and assigns placements 1..n. Ties are broken deterministically, so two players
-- never share a placement (Ranked needs a strict order): finishers before abandoners, then score,
-- possession, forced drops, and lower userId.
function MatchResult.place(entries: { Entry }): { Entry }
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		if a.finished ~= b.finished then
			return a.finished
		elseif a.score ~= b.score then
			return a.score > b.score
		elseif a.possession ~= b.possession then
			return a.possession > b.possession
		elseif a.forcedDrops ~= b.forcedDrops then
			return a.forcedDrops > b.forcedDrops
		end
		return a.userId < b.userId
	end)
	for index, entry in sorted do
		entry.placement = index
	end
	return sorted
end

-- Structural checks the server runs before freezing. Returns every problem found.
function MatchResult.validate(result: Result): { string }
	local problems = {}
	if not MatchTypes.isMatchId(result.matchId) then
		table.insert(problems, "bad matchId")
	end
	if not MatchTypes.isMatchType(result.matchType) then
		table.insert(problems, "bad matchType")
	end
	if result.endedAt < result.startedAt then
		table.insert(problems, "ends before it starts")
	end
	if #result.entries > MatchResult.MAX_ENTRIES then
		table.insert(problems, "more than 16 entries")
	end
	local seen: { [number]: boolean } = {}
	for index, entry in result.entries do
		if seen[entry.userId] then
			table.insert(problems, "duplicate user " .. entry.userId)
		end
		seen[entry.userId] = true
		if entry.placement ~= index then
			table.insert(
				problems,
				string.format("entry %d has placement %d", index, entry.placement)
			)
		end
		if entry.score < 0 or entry.possession < 0 or entry.playedSeconds < 0 then
			table.insert(problems, "negative stat for " .. entry.userId)
		end
		if entry.participated ~= (entry.participation == "active") then
			table.insert(problems, "participation flags disagree for " .. entry.userId)
		end
	end
	return problems
end

-- Validates, then freezes, so nothing downstream can change it.
function MatchResult.freeze(result: Result): Result
	local problems = MatchResult.validate(result)
	assert(#problems == 0, "invalid match result: " .. table.concat(problems, "; "))
	for _, entry in result.entries do
		table.freeze(entry.modeStats)
		table.freeze(entry)
	end
	table.freeze(result.entries)
	local outcome = result.teamOutcome
	if outcome then
		table.freeze(outcome.scores)
		table.freeze(outcome)
	end
	return table.freeze(result)
end

function MatchResult.entryFor(result: Result, userId: number): Entry?
	for _, entry in result.entries do
		if entry.userId == userId then
			return entry
		end
	end
	return nil
end

function MatchResult.topThree(result: Result): { Entry }
	local top = {}
	for index = 1, math.min(3, #result.entries) do
		table.insert(top, result.entries[index])
	end
	return top
end

return table.freeze(MatchResult)
