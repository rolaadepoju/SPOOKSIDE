--!strict
-- The Ranked Match server's roster (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §6). Built
-- from the server-side ReservedMatchConfig, never from teleport data alone: only expected players
-- may enter, there is no random join-in-progress, and after the start only the original player
-- may reclaim their slot (Sessions/ReconnectSessions).
--
--   Waiting for expected players ─┬ all arrived            → start (countdown)
--                                 ├ load timeout, enough   → start; missing players are no-shows
--                                 └ load timeout, too few  → abort (nobody is charged)

local Shared = script.Parent.Parent
local ReconnectSessions = require(Shared.Sessions.ReconnectSessions)
local RankedQueue = require(script.Parent.RankedQueue)

-- "excused": the player never arrived because the teleport itself failed (a Roblox failure, not
-- a choice). They are left out of the match entirely: no result, no abandon penalty.
export type AbandonmentState = "none" | "disconnected" | "abandoned" | "noShow" | "excused"

export type ArrivalRejection = "notExpected" | "rosterLocked" | "abandoned"

export type StartDecision = "wait" | "start" | "abort"

export type Roster = {
	config: RankedQueue.ReservedMatchConfig,
	createdAt: number,
	arrived: { [number]: boolean },
	started: boolean,
	noShows: { [number]: boolean },
	excused: { [number]: boolean },
	sessions: ReconnectSessions.Book,
}

local RankedRoster = {}

function RankedRoster.new(config: RankedQueue.ReservedMatchConfig, now: number): Roster
	return {
		config = config,
		createdAt = now,
		arrived = {},
		started = false,
		noShows = {},
		excused = {},
		sessions = ReconnectSessions.new(config.matchId, "Ranked", false),
	}
end

function RankedRoster.isExpected(roster: Roster, userId: number): boolean
	return table.find(roster.config.expectedPlayers, userId) ~= nil
end

-- A Player joined this server. `userId` is the joining Player's own UserId.
function RankedRoster.arrive(
	roster: Roster,
	userId: number,
	now: number
): (boolean, ArrivalRejection?)
	if not RankedRoster.isExpected(roster, userId) then
		return false, "notExpected" -- random joiners never enter a Ranked match
	end
	if not roster.started then
		roster.excused[userId] = nil -- a retried teleport landed after all
		roster.arrived[userId] = true
		return true, nil
	end
	if roster.excused[userId] then
		return false, "abandoned"
	end
	local claim = ReconnectSessions.claim(roster.sessions, userId, now)
	if claim.ok then
		roster.noShows[userId] = nil -- a late loader made it inside the window
		roster.arrived[userId] = true
		return true, nil
	end
	return false,
		if claim.reason == "abandoned" or claim.reason == "windowExpired"
			then "abandoned"
			else "rosterLocked"
end

function RankedRoster.arrivedCount(roster: Roster): number
	local count = 0
	for _ in roster.arrived do
		count += 1
	end
	return count
end

function RankedRoster.startDecision(roster: Roster, now: number): StartDecision
	if roster.started then
		return "start"
	end
	local arrived = RankedRoster.arrivedCount(roster)
	if arrived == RankedRoster.awaitedCount(roster) then
		return if arrived >= roster.config.minPlayersToStart then "start" else "abort"
	end
	if now - roster.createdAt < roster.config.loadTimeoutSeconds then
		return "wait"
	end
	return if arrived >= roster.config.minPlayersToStart then "start" else "abort"
end

-- The server that sent this player reported a failed teleport before they ever arrived. Only an
-- expected player who has not arrived can be excused, and only before the roster locks.
function RankedRoster.excuse(roster: Roster, userId: number): boolean
	if roster.started or roster.arrived[userId] or not RankedRoster.isExpected(roster, userId) then
		return false
	end
	roster.excused[userId] = true
	return true
end

-- Expected players still able to arrive (not excused).
function RankedRoster.awaitedCount(roster: Roster): number
	local count = 0
	for _, userId in roster.config.expectedPlayers do
		if not roster.excused[userId] then
			count += 1
		end
	end
	return count
end

-- Locks the roster: everyone present gets a session slot. Everyone missing (and not excused)
-- also gets a slot, held like a disconnect for the reconnect window: a slow device that is still
-- loading can take its place late instead of being charged at once. Only if they never arrive
-- inside the window do they become a no-show (the abandon result, not a free exit).
-- Returns the user ids still missing at lock time.
function RankedRoster.lock(roster: Roster, now: number?): { number }
	assert(not roster.started, "roster already locked")
	roster.started = true
	local at = now or (roster.createdAt + roster.config.loadTimeoutSeconds)
	local missing = {}
	for _, userId in roster.config.expectedPlayers do
		if roster.arrived[userId] then
			ReconnectSessions.register(roster.sessions, userId, 0, nil)
		elseif not roster.excused[userId] then
			roster.noShows[userId] = true
			ReconnectSessions.register(roster.sessions, userId, 0, nil)
			ReconnectSessions.disconnect(
				roster.sessions,
				userId,
				at,
				roster.config.reconnectWindowSeconds
			)
			table.insert(missing, userId)
		end
	end
	return missing
end

function RankedRoster.leave(roster: Roster, userId: number, now: number)
	if not roster.started then
		roster.arrived[userId] = nil
		return
	end
	ReconnectSessions.disconnect(roster.sessions, userId, now, roster.config.reconnectWindowSeconds)
end

function RankedRoster.abandonment(roster: Roster, userId: number, now: number): AbandonmentState
	if roster.excused[userId] then
		return "excused"
	end
	ReconnectSessions.expire(roster.sessions, now)
	local session = roster.sessions.sessions[userId]
	if not session then
		return "none"
	end
	if session.state == "abandoned" then
		return if roster.noShows[userId] then "noShow" else "abandoned"
	elseif session.state == "disconnected" then
		return "disconnected"
	end
	return "none"
end

return table.freeze(RankedRoster)
