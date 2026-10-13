--!strict
-- Short-lived seat holds on a match record, so two Hub servers sending players to the same
-- match at once cannot overfill it. A hold is taken inside the record's atomic update (the
-- capacity check and the hold are one write), released when the player arrives, and expires on
-- its own if the teleport never lands. Pure; used by the Casual and Custom stores.

export type Hold = { seats: number, userIds: { number }, expiresAt: number }
export type Holds = { [string]: Hold }

local SeatHolds = {}

SeatHolds.TTL = 45 -- seconds a hold survives without the player arriving (TUNABLE)

function SeatHolds.prune(holds: Holds?, now: number): Holds
	local live: Holds = {}
	local given: Holds = holds or {}
	for token, hold in given do
		if hold.expiresAt > now then
			live[token] = hold
		end
	end
	return live
end

function SeatHolds.count(holds: Holds?, now: number): number
	local seats = 0
	for _, hold in SeatHolds.prune(holds, now) do
		seats += hold.seats
	end
	return seats
end

-- Removes `userId` from any hold (they arrived). Empty holds disappear.
function SeatHolds.release(holds: Holds?, userId: number, now: number): Holds
	local live = SeatHolds.prune(holds, now)
	for token, hold in live do
		local index = table.find(hold.userIds, userId)
		if index then
			table.remove(hold.userIds, index)
			hold.seats = #hold.userIds
			if hold.seats == 0 then
				live[token] = nil
			end
		end
	end
	return live
end

return table.freeze(SeatHolds)
