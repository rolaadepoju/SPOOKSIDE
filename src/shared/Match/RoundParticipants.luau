--!strict
-- Departed locked players still belong to this round's result. Their seats cannot be reused
-- by another user; reconnects reclaim the same seat. Pre-lock departures are removed by the host.
local MatchResult = require(script.Parent.MatchResult)

local RoundParticipants = {}

function RoundParticipants.count(roster: { [number]: any }): number
	local count = 0
	for _ in roster do
		count += 1
	end
	return count
end

function RoundParticipants.canAdmit(
	roster: { [number]: any },
	userId: number,
	capacity: number
): boolean
	return roster[userId] ~= nil
		or RoundParticipants.count(roster) < math.min(capacity, MatchResult.MAX_ENTRIES)
end

return table.freeze(RoundParticipants)
