--!strict
-- Server-side team assignment for team modes (docs/architecture/MODES_AND_MATCH_FLOW.md §6).
-- Works for any team count (Capture 2×8, Hoard 4×4 or another format). Parties stay together
-- when they fit; teams stay as even as possible; the result is deterministic for the same input,
-- so a retried assignment never shuffles players.

export type TeamId = number

export type Group = {
	members: { number }, -- userIds; a solo player is a group of one
}

export type Assignment = {
	teams: { { number } }, -- index = TeamId (1..teamCount)
	byUser: { [number]: TeamId },
	splitParties: number, -- parties that had to be split to fit
}

local TeamAssignment = {}

function TeamAssignment.assign(groups: { Group }, teamCount: number, teamSize: number): Assignment
	assert(teamCount >= 2 and teamSize >= 1, "team modes need at least two teams")
	local teams: { { number } } = {}
	for index = 1, teamCount do
		teams[index] = {}
	end
	-- Larger groups first (hardest to place); ties by smallest userId for determinism.
	local ordered = table.clone(groups)
	local function lowest(group: Group): number
		local low = math.huge
		for _, id in group.members do
			low = math.min(low, id)
		end
		return low
	end
	table.sort(ordered, function(a, b)
		if #a.members ~= #b.members then
			return #a.members > #b.members
		end
		return lowest(a) < lowest(b)
	end)
	local function emptiest(need: number): number?
		local best: number? = nil
		for index, team in teams do
			if teamSize - #team >= need and (best == nil or #team < #teams[best]) then
				best = index
			end
		end
		return best
	end
	local split = 0
	for _, group in ordered do
		local members = table.clone(group.members)
		table.sort(members)
		local target = emptiest(#members)
		if target then
			for _, id in members do
				table.insert(teams[target], id)
			end
		else
			split += if #members > 1 then 1 else 0
			for _, id in members do
				local seat = emptiest(1)
				if seat then
					table.insert(teams[seat], id)
				end
			end
		end
	end
	local byUser: { [number]: TeamId } = {}
	for index, team in teams do
		for _, id in team do
			byUser[id] = index
		end
	end
	return { teams = teams, byUser = byUser, splitParties = split }
end

-- Team for a join-in-progress player: the smallest team with a free seat (lowest id on ties).
function TeamAssignment.forJoiner(teams: { { number } }, teamSize: number): TeamId?
	local best: TeamId? = nil
	for index, team in teams do
		if #team < teamSize and (best == nil or #team < #teams[best]) then
			best = index
		end
	end
	return best
end

-- Historical teams keep departed participants until settlement. Reconnects keep their own
-- team; new entrants must reserve a real seat before their body enters Capture.
function TeamAssignment.join(teams: { { number } }, userId: number, teamSize: number): TeamId?
	for index, team in teams do
		if table.find(team, userId) then
			return index
		end
	end
	local team = TeamAssignment.forJoiner(teams, teamSize)
	if team then
		table.insert(teams[team], userId)
	end
	return team
end

return table.freeze(TeamAssignment)
