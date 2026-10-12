--!strict
-- The frozen result of one match (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §8). The
-- server computes it once when the match ends; presentation, rewards, stats and RP all read the
-- same value.

local MatchTypes = require(script.Parent.MatchTypes)

export type Entry = {
	userId: number,
	placement: number,
	score: number,
	team: number, -- 0 in free-for-all
	monster: string,
	attack: string,
	possession: number,
	longestPossession: number,
	grabs: number,
	steals: number,
	recoveries: number,
	forcedDrops: number,
	chargedThrows: number,
	bursts: number,
	participated: boolean,
	finished: boolean, -- false if the player abandoned
}

export type Result = {
	matchId: string,
	matchType: MatchTypes.MatchType,
	mode: string,
	map: string,
	seasonId: string?,
	startedAt: number,
	endedAt: number,
	entries: { Entry }, -- sorted by placement
}

local MatchResult = {}

-- Orders entries and assigns placements 1..n. Ties are broken deterministically, so two players
-- never share a placement (Ranked needs a strict order): score, then possession, then forced
-- drops, then finishers over abandoners, then lower userId.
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

-- Freezes a result so nothing downstream can change it.
function MatchResult.freeze(result: Result): Result
	for _, entry in result.entries do
		table.freeze(entry)
	end
	table.freeze(result.entries)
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
