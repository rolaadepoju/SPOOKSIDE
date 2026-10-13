--!strict
-- Result interpretation for team modes (ModePlatform resultKind "teamScore"): turns team scores
-- and individual scores into the strict placement order MatchResult needs. Teams rank by team
-- score; inside a team, players rank by their own score, then possession, then userId. A
-- free-for-all mode keeps MatchResult.place. Pure; the match service calls it before freezing.

export type Row = {
	userId: number,
	team: number,
	score: number,
	possession: number,
	finished: boolean,
	placement: number,
}

local TeamResult = {}

-- Team order (best first). Ties keep the lower team id first; the caller decides ties with
-- overtime before calling this.
function TeamResult.teamOrder(teamScores: { [number]: number }): { number }
	local teams = {}
	for team in teamScores do
		table.insert(teams, team)
	end
	table.sort(teams, function(a, b)
		if teamScores[a] ~= teamScores[b] then
			return teamScores[a] > teamScores[b]
		end
		return a < b
	end)
	return teams
end

-- Assigns placements 1..n in place and returns the rows sorted. Players who abandoned come last.
function TeamResult.place<R>(rows: { R & Row }, teamScores: { [number]: number }): { R & Row }
	local rank: { [number]: number } = {}
	for index, team in TeamResult.teamOrder(teamScores) do
		rank[team] = index
	end
	local sorted = table.clone(rows)
	table.sort(sorted, function(a, b)
		if a.finished ~= b.finished then
			return a.finished
		end
		local ra, rb = rank[a.team] or math.huge, rank[b.team] or math.huge
		if ra ~= rb then
			return ra < rb
		end
		if a.score ~= b.score then
			return a.score > b.score
		end
		if a.possession ~= b.possession then
			return a.possession > b.possession
		end
		return a.userId < b.userId
	end)
	for index, row in sorted do
		row.placement = index
	end
	return sorted
end

-- The winning team, or nil on a tie.
function TeamResult.winner(teamScores: { [number]: number }): number?
	local order = TeamResult.teamOrder(teamScores)
	local first, second = order[1], order[2]
	if not first or (second and teamScores[first] == teamScores[second]) then
		return nil
	end
	return first
end

return table.freeze(TeamResult)
