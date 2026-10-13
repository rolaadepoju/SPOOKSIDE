--!strict
-- Final attendance for a match result: one answer per player, read from the state machines that
-- already exist instead of adding another one.
--
--   Ranked: Matchmaking/RankedRoster (+ its Sessions/ReconnectSessions book) owns expected,
--           arrived, excused (failed teleport), no-show, disconnected, reconnected and abandoned.
--   All:    the match service's presence record (`Stint`: joined/left times, with time from
--           earlier stints kept across a reconnect) says who is here at the end and for how long.
--
--   excused   failed Roblox teleport before arriving: no result entry, no penalty
--   noShow    expected (Ranked), never arrived inside the reconnect window: abandon result
--   abandoned left the match and was not back at the end: result with finished = false
--   finished  present at the end of the match
--
-- Pure; specs cover every row. Excused players never reach settlement, so a Roblox failure can
-- never cost RP; a slow loader keeps their slot for the reconnect window (RankedRoster.lock).

local RankedRoster = require(script.Parent.Parent.Matchmaking.RankedRoster)

export type Status = "finished" | "abandoned" | "noShow" | "excused"

-- Presence in this server. `priorSeconds` is play time from earlier stints (reconnects).
export type Stint = { joinedAt: number, leftAt: number?, priorSeconds: number? }

local Attendance = {}

-- A player arrives. Returns true when this is a reconnect (they had left earlier): the earlier
-- time is kept and the loadout/choices from that stint must stay as they were. Arriving while
-- already present changes nothing and returns false.
function Attendance.arrive(stint: Stint?, now: number): (Stint, boolean)
	if not stint then
		return { joinedAt = now, leftAt = nil, priorSeconds = 0 }, false
	end
	local left = stint.leftAt
	if not left then
		return stint, false
	end
	stint.priorSeconds = (stint.priorSeconds or 0) + math.max(0, left - stint.joinedAt)
	stint.joinedAt = now
	stint.leftAt = nil
	return stint, true
end

function Attendance.leave(stint: Stint, now: number)
	if stint.leftAt == nil then
		stint.leftAt = now
	end
end

-- Play starts: warm-up time never counts.
function Attendance.goLive(stint: Stint, now: number)
	stint.priorSeconds = 0
	if stint.leftAt == nil then
		stint.joinedAt = math.max(stint.joinedAt, now)
	end
end

-- Seconds actually played between `startedAt` and `endedAt`.
function Attendance.playedSeconds(stint: Stint, startedAt: number, endedAt: number): number
	local joined = math.max(stint.joinedAt, startedAt)
	local left = math.min(stint.leftAt or endedAt, endedAt)
	return (stint.priorSeconds or 0) + math.max(0, left - joined)
end

-- The final status of `userId`. `stint` is nil if they never arrived in this server; `ranked` is
-- the server's RankedRoster on Ranked matches. Nil = not part of this match at all.
function Attendance.status(
	userId: number,
	stint: Stint?,
	ranked: RankedRoster.Roster?,
	now: number
): Status?
	if ranked then
		local state = RankedRoster.abandonment(ranked, userId, now)
		if state == "excused" then
			return "excused"
		end
		if ranked.noShows[userId] then
			return "noShow"
		end
		if state == "abandoned" then
			return "abandoned"
		end
		if not stint and not RankedRoster.isExpected(ranked, userId) then
			return nil
		end
	end
	if not stint then
		return nil
	end
	return if stint.leftAt == nil then "finished" else "abandoned"
end

-- Ranked players owed an abandon result although they never arrived in this server.
function Attendance.missingRanked(
	ranked: RankedRoster.Roster?,
	present: { [number]: any },
	now: number
): { number }
	local out = {}
	if not ranked or not ranked.started then
		return out
	end
	for _, userId in ranked.config.expectedPlayers do
		if not present[userId] and Attendance.status(userId, nil, ranked, now) == "noShow" then
			table.insert(out, userId)
		end
	end
	return out
end

return table.freeze(Attendance)
