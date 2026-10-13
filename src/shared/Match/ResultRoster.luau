--!strict
-- Who a match result is built from, read from the attendance answers that already exist
-- (Match/Attendance over the match service's roster and, on Ranked, Matchmaking/RankedRoster).
-- Pure; the match service calls it once when the match ends, and specs run the same code.
--
--   in the roster with a monster   status from Attendance: finished | abandoned | noShow
--                                  (excused players are left out: no result, no penalty)
--   in the roster without one      never locked in (left or still choosing before the lock):
--                                  not part of the result
--   expected Ranked, never arrived an abandon result as a no-show (Attendance.missingRanked)
--
-- Entries are copies with their final status, so a leave after the match ended can never change
-- a result that was already built.

local KeepThePumpkinResult = require(script.Parent.KeepThePumpkinResult)
local Attendance = require(script.Parent.Attendance)
local RankedRoster = require(script.Parent.Parent.Matchmaking.RankedRoster)

export type Member = KeepThePumpkinResult.RosterEntry

local ResultRoster = {}

-- `members`: the roster by userId. `now`: wall-clock time the Ranked roster runs on; `endedAt`:
-- the lifecycle time the match ended. `noShowLoadout(userId)` is the monster and attack a no-show
-- is recorded with.
function ResultRoster.collect(
	members: { [number]: Member },
	ranked: RankedRoster.Roster?,
	now: number,
	endedAt: number,
	noShowLoadout: (userId: number) -> { monster: string, attack: string }
): { Member }
	local ids = {}
	for userId in members do
		table.insert(ids, userId)
	end
	table.sort(ids)
	local entries: { Member } = {}
	local present: { [number]: boolean } = {}
	for _, userId in ids do
		local member = members[userId]
		present[userId] = true
		if member.monster == "" then
			continue
		end
		local status = Attendance.status(userId, member, ranked, now)
		if status and status ~= "excused" then
			local entry: Member = {
				userId = member.userId,
				actorId = member.actorId,
				monster = member.monster,
				attack = member.attack,
				team = member.team,
				joinedAt = member.joinedAt,
				leftAt = member.leftAt,
				priorSeconds = member.priorSeconds,
				status = status :: Attendance.Status,
			}
			table.insert(entries, entry)
		end
	end
	for _, userId in Attendance.missingRanked(ranked, present, now) do
		local loadout = noShowLoadout(userId)
		table.insert(entries, {
			userId = userId,
			actorId = userId,
			monster = loadout.monster,
			attack = loadout.attack,
			joinedAt = endedAt,
			leftAt = endedAt,
			priorSeconds = 0,
			status = "noShow" :: Attendance.Status,
		})
	end
	return entries
end

return table.freeze(ResultRoster)
