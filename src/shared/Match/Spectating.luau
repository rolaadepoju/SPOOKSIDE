--!strict
-- Public-match spectating (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md "Spectating"). Pure
-- rules; the Match server decides (Platform/MatchAdmission), the client only follows.
--
-- A spectator is a player present in a Match server who is not on the roster: a late joiner
-- (the round locked its roster, or the join cutoff passed) or a player who arrived once the seats
-- were full. They hold no slot and never reach a result, a reward, a score, the pumpkin, rank or
-- progression: the match service never admits them, so no system that reads the roster sees them.
-- Custom keeps its host option (`spectatorsEnabled`); Casual always allows it; Ranked never does.

local Spectating = {}

-- The universal ceiling on everyone present in one Match server (players plus spectators).
Spectating.MAX_PRESENT = 16

-- Player attribute the Match server sets on a spectator (replicated; read-only to the client).
Spectating.ATTRIBUTE = "Spectating"

export type Facts = {
	matchType: string, -- "Casual" | "Ranked" | "Custom"
	phase: string,
	spectatorsEnabled: boolean?, -- Custom's host option
	present: number, -- players plus spectators already in this server
}

-- Whether the server may seat an arrival who cannot be a player as a spectator. Second value is
-- the refusal reason.
function Spectating.mayWatch(facts: Facts): (boolean, string?)
	if facts.matchType == "Ranked" then
		return false, "ranked"
	end
	if facts.phase == "Closed" then
		return false, "closed"
	end
	if facts.present >= Spectating.MAX_PRESENT then
		return false, "full"
	end
	if facts.matchType == "Custom" and facts.spectatorsEnabled ~= true then
		return false, "disabled"
	end
	return true, nil
end

-- The user ids a spectator can follow, in a stable order: live players that have a body.
function Spectating.targets(
	candidates: { { userId: number, live: boolean } },
	self: number
): { number }
	local list = {}
	for _, candidate in candidates do
		if candidate.live and candidate.userId ~= self then
			table.insert(list, candidate.userId)
		end
	end
	table.sort(list)
	return list
end

-- The next (+1) or previous (-1) target after `current`, wrapping; the first target when
-- `current` is not followable (or nil); nil with no targets. A step of 0 keeps `current`.
function Spectating.cycle(targets: { number }, current: number?, step: number): number?
	local count = #targets
	if count == 0 then
		return nil
	end
	local index = if current then table.find(targets, current) else nil
	if index == nil then
		return targets[1]
	end
	if step == 0 then
		return current
	end
	local direction = if step > 0 then 1 else -1
	return targets[((index - 1 + direction) % count) + 1]
end

return table.freeze(Spectating)
