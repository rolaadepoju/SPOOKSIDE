--!strict
-- Consecutive rounds on a server that runs its own match (review P0-4: Beginner servers, and local
-- test places). After a round closed and its settlement finished, the server starts a fresh round
-- with a NEW match id, so the next settlement uses new ledger keys and the previous round's can
-- never be paid twice. Platform Match servers never restart: they return everyone to the Hub.

local MatchCycle = {}

-- Seconds between Closed and the next round (TUNABLE): the results choice, and time for a
-- Beginner graduate to be sent to the Hub before the next round can pin them.
MatchCycle.NEXT_ROUND_SECONDS = 20

function MatchCycle.shouldRestart(
	phase: string,
	closedAt: number?,
	now: number,
	managed: boolean,
	settlementDone: boolean
): boolean
	return phase == "Closed"
		and not managed
		and settlementDone
		and closedAt ~= nil
		and now - closedAt >= MatchCycle.NEXT_ROUND_SECONDS
end

return table.freeze(MatchCycle)
