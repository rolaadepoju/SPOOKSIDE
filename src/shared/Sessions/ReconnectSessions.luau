--!strict
-- Match sessions and reconnect slots (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §9). A
-- Match server keeps one book per match: every player who took a slot gets a session with their
-- original slot, team and locked loadout. When they drop, the slot is held until a deadline.
--
--   Casual  the original player may reclaim their slot (and score) inside the window; after it
--           they can only come back as an ordinary joiner if the match still accepts joiners.
--   Ranked  only the original player may reclaim their slot inside the window; nobody else can,
--           ever. After the window the slot is an abandon (RANKED_SYSTEM.md §3.5).
--   Custom  rejoin while the server is open and the host allows join-in-progress.
--
-- The claimant is always the server-verified UserId of the Player who arrived (never a value from
-- teleport data or a remote), and a claim names no slot: a user can only ever reach their own.

local Shared = script.Parent.Parent
local Loadout = require(Shared.Catalog.Loadout)
local MatchTypes = require(Shared.Match.MatchTypes)

export type ReconnectState = "connected" | "disconnected" | "expired" | "abandoned"

export type Session = {
	sessionId: string, -- PlayerSessionId
	matchId: string,
	matchType: MatchTypes.MatchType,
	expectedUserId: number,
	originalSlot: number,
	team: number,
	previousLoadout: Loadout.Loadout?,
	state: ReconnectState,
	disconnectedAt: number?,
	reconnectDeadline: number?,
	reconnects: number,
}

export type Book = {
	matchId: string,
	matchType: MatchTypes.MatchType,
	closed: boolean,
	rejoinAllowed: boolean, -- Custom: the host's join-in-progress option
	sessions: { [number]: Session },
	nextSlot: number,
}

export type ClaimRejection =
	"noSession" -- this user never held a slot here (random late joiner)
	| "notSlotOwner" -- someone tried to take another user's slot
	| "alreadyConnected"
	| "windowExpired"
	| "abandoned"
	| "matchClosed"
	| "rejoinDisabled"

export type ClaimResult = {
	ok: boolean,
	reason: ClaimRejection?,
	session: Session?,
}

local ReconnectSessions = {}

function ReconnectSessions.new(
	matchId: string,
	matchType: MatchTypes.MatchType,
	rejoinAllowed: boolean?
): Book
	assert(MatchTypes.isMatchId(matchId), "bad matchId")
	return {
		matchId = matchId,
		matchType = matchType,
		closed = false,
		rejoinAllowed = rejoinAllowed ~= false,
		sessions = {},
		nextSlot = 1,
	}
end

-- Gives `userId` a slot. Idempotent: an existing session is returned unchanged.
function ReconnectSessions.register(
	book: Book,
	userId: number,
	team: number,
	loadout: Loadout.Loadout?
): Session
	local existing = book.sessions[userId]
	if existing then
		return existing
	end
	local slot = book.nextSlot
	book.nextSlot += 1
	local session: Session = {
		sessionId = string.format("%s:%d:%d", book.matchId, userId, slot),
		matchId = book.matchId,
		matchType = book.matchType,
		expectedUserId = userId,
		originalSlot = slot,
		team = team,
		previousLoadout = loadout,
		state = "connected",
		disconnectedAt = nil,
		reconnectDeadline = nil,
		reconnects = 0,
	}
	book.sessions[userId] = session
	return session
end

function ReconnectSessions.setLoadout(book: Book, userId: number, loadout: Loadout.Loadout)
	local session = book.sessions[userId]
	if session then
		session.previousLoadout = loadout
	end
end

-- The player left the server. Holds their slot for `windowSeconds`.
function ReconnectSessions.disconnect(
	book: Book,
	userId: number,
	now: number,
	windowSeconds: number
)
	local session = book.sessions[userId]
	if not session or session.state ~= "connected" then
		return
	end
	session.state = "disconnected"
	session.disconnectedAt = now
	session.reconnectDeadline = now + windowSeconds
end

-- `claimantUserId` arrived and asks for `slotOwnerUserId`'s slot. In practice the server passes
-- the same id twice; the separate argument exists so a replacement attempt is explicit and denied.
function ReconnectSessions.claimSlot(
	book: Book,
	claimantUserId: number,
	slotOwnerUserId: number,
	now: number
): ClaimResult
	if claimantUserId ~= slotOwnerUserId then
		return { ok = false, reason = "notSlotOwner" }
	end
	if book.closed then
		return { ok = false, reason = "matchClosed" }
	end
	local session = book.sessions[slotOwnerUserId]
	if not session or session.expectedUserId ~= claimantUserId then
		return { ok = false, reason = "noSession" }
	end
	if book.matchType == "Custom" and not book.rejoinAllowed then
		return { ok = false, reason = "rejoinDisabled" }
	end
	if session.state == "connected" then
		return { ok = false, reason = "alreadyConnected" }
	elseif session.state == "abandoned" then
		return { ok = false, reason = "abandoned" }
	elseif session.state == "expired" then
		return { ok = false, reason = "windowExpired" }
	end
	local deadline = session.reconnectDeadline
	if deadline and now > deadline then
		ReconnectSessions.expire(book, now)
		return {
			ok = false,
			reason = if book.matchType == "Ranked" then "abandoned" else "windowExpired",
		}
	end
	session.state = "connected"
	session.disconnectedAt = nil
	session.reconnectDeadline = nil
	session.reconnects += 1
	return { ok = true, session = session }
end

-- A user arriving at this Match server reclaims their own slot.
function ReconnectSessions.claim(book: Book, userId: number, now: number): ClaimResult
	return ReconnectSessions.claimSlot(book, userId, userId, now)
end

-- Ends every hold whose deadline passed. Ranked holds become abandons (penalty applies); Casual
-- and Custom holds expire quietly. Returns the user ids that changed.
function ReconnectSessions.expire(book: Book, now: number): { number }
	local changed = {}
	for userId, session in book.sessions do
		local deadline = session.reconnectDeadline
		if session.state == "disconnected" and deadline and now > deadline then
			session.state = if book.matchType == "Ranked" then "abandoned" else "expired"
			table.insert(changed, userId)
		end
	end
	table.sort(changed)
	return changed
end

-- Whether the server should still advertise a hold for this user to the Router
-- (`ranked/slot/<UserId>` in PLACE_AND_MATCH_ARCHITECTURE.md §4).
function ReconnectSessions.holdsSlot(book: Book, userId: number, now: number): boolean
	local session = book.sessions[userId]
	local deadline = session and session.reconnectDeadline
	return not book.closed
		and session ~= nil
		and session.state == "disconnected"
		and deadline ~= nil
		and now <= deadline
end

function ReconnectSessions.close(book: Book)
	book.closed = true
end

-- Whether the player finished the match in the sense MatchResult.Entry.finished needs.
function ReconnectSessions.finished(book: Book, userId: number): boolean
	local session = book.sessions[userId]
	return session ~= nil and session.state == "connected"
end

return table.freeze(ReconnectSessions)
