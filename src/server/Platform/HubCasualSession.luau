--!strict
-- Hub-hosted public Casual (docs/architecture/HUB_HOSTED_CASUAL.md): who in THIS Hub server takes
-- part in its rotating Casual round, and what PLAY, Ready, Play Next and Return to Hub do.
--
-- Shared by every same-server social host: the Hub and THE YARD (the Beginner place, internal name;
-- docs/architecture/THE_YARD.md) run this exact state machine. The Yard adds only a Policy: a
-- round that earned a progression moment ends back in the social space (holdAfter: the results
-- offer only the way back, never Play Next).
--
-- Pure and server-authoritative. The engine host (Casual/HubCasualHost) feeds it the round's facts
-- from the shared match runtime (Match/MatchService) and carries out what it decides: add to or take
-- out of the round's roster, move a body into the gameplay region or back to the Hub. Public Casual
-- never travels: nothing here reserves a server, discovers another server or teleports.
--
--   SOCIAL ──PLAY──▶ QUEUED (Waiting) ──Loadout──▶ LOADOUT ──Ready──▶ READY
--      ▲                                                 └──── lock ────▶ PLAYING ──end──▶ POSTMATCH
--      │◀──────────── Return to Hub / 45 s ───────────────────────────────────────────────────┘
--      └── Play Next: QUEUED for the next round, back in the Hub while it forms
--
-- A SOCIAL player is never enrolled by anything but their own PLAY. PLAY never fails silently:
-- when this round cannot take them (results showing, past the join-in-progress cut-off, full or no
-- join-in-progress for the mode) they are queued for the next round with a reason code.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local MatchTypes = require(Shared.Match.MatchTypes)
local CurrentGame = require(Shared.Platform.CurrentGame)

local HubCasualSession = {}

HubCasualSession.POSTMATCH_SECONDS = 45 -- TUNABLE: the Play Next / Return choice before the auto-return

-- The round the shared match runtime is running on this server (Match/MatchService.roundFacts).
export type Round = {
	matchId: string,
	modeId: string,
	mapId: string,
	phase: MatchTypes.Phase,
	endsAt: number?, -- server time the phase ends (nil when open-ended)
	liveLeft: number?, -- seconds of Live left (Live only)
	joinInProgress: boolean, -- the mode and live config allow join-in-progress
	joinCutoff: number, -- no join-in-progress with less Live time left than this
	participants: number, -- rostered and present
	roundParticipants: number?, -- historical seats, including locked players who left
	capacity: number,
	minPlayers: number,
	ready: { [number]: boolean }, -- pressed Ready this loadout
	settled: boolean, -- the round's settlement finished (Closed rounds)
	soloStart: boolean?, -- Waiting below the minimum: `endsAt` is the solo start (MatchLifecycle)
}

export type Entry = {
	state: CurrentGame.State,
	matchId: string?, -- the round they are rostered in (nil when social or queued for the next)
	next: boolean, -- queued for the next round
	joiner: boolean, -- admitted after the loadout lock (quick loadout, then play)
	decideBy: number?, -- postmatch: when the automatic return to the Hub happens
	hold: boolean?, -- postmatch: the results lead back to the social space only (no Play Next)
}

-- A host's own rule on top of the shared flow (the Yard's; the Hub has none), asked on the server
-- only, from the server's own state (the loaded profile), never from a client.
--   holdAfter  asked through the player's results (until true): true when they must go back
--              to the social space before playing again (a progression moment to see)
export type Policy = {
	holdAfter: ((userId: number) -> boolean)?,
}

export type Config = { postmatchSeconds: number, policy: Policy? }

export type Session = {
	entries: { [number]: Entry },
	config: Config,
}

-- What the host must do for one player.
--   enroll        add to the current round's roster (as a joiner when `joiner`)
--   withdraw      take out of the current round's roster (before the lock only)
--   enterGameplay respawn as a gameplay body in the gameplay region
--   toSocial      respawn as a social body in the Hub
export type Move = {
	userId: number,
	kind: "enroll" | "withdraw" | "enterGameplay" | "toSocial",
	joiner: boolean?,
}

export type Decision = {
	ok: boolean,
	code: string?, -- ErrorCodes when refused
	state: CurrentGame.State,
	reason: string?, -- CurrentGame.REASONS when PLAY queued for the next round instead
	moves: { Move },
}

local PRE_LOCK: { [string]: boolean } = { Waiting = true, Loadout = true }
local IN_PLAY: { [string]: boolean } =
	{ Locked = true, Loading = true, Intro = true, Countdown = true, Live = true }
local RESULTS: { [string]: boolean } = {
	Ending = true,
	Outro = true,
	Podium = true,
	Scoreboard = true,
	Rewards = true,
	Closed = true,
}

function HubCasualSession.new(config: Config?): Session
	return {
		entries = {},
		config = config or { postmatchSeconds = HubCasualSession.POSTMATCH_SECONDS },
	}
end

local function social(): Entry
	return {
		state = "social",
		matchId = nil,
		next = false,
		joiner = false,
		decideBy = nil,
		hold = nil,
	}
end

local function entryOf(session: Session, userId: number): Entry
	local entry = session.entries[userId]
	if not entry then
		entry = social()
		session.entries[userId] = entry
	end
	return entry
end

function HubCasualSession.state(session: Session, userId: number): CurrentGame.State
	local entry = session.entries[userId]
	return if entry then entry.state else "social"
end

-- Whether this player's BODY is a simulation actor (can score, grab and be targeted, earns the
-- round's rewards) or a social body: actors only while PLAYING or in the POSTMATCH of a round they
-- pressed PLAY for. SOCIAL, QUEUED, LOADOUT and READY players are social bodies.
function HubCasualSession.bodyKind(state: CurrentGame.State): "actor" | "social"
	return if state == "playing" or state == "postmatch" then "actor" else "social"
end

function HubCasualSession.entry(session: Session, userId: number): Entry?
	return session.entries[userId]
end

-- Whether a SOCIAL player pressing PLAY now joins this round, and why not when they cannot.
function HubCasualSession.admission(round: Round?): (CurrentGame.Admission, string?)
	local reasons = CurrentGame.REASONS
	if not round then
		return "unavailable", reasons.CASUAL_UNAVAILABLE
	end
	if RESULTS[round.phase] then
		return "closed", reasons.ROUND_ENDING
	end
	if (round.roundParticipants or round.participants) >= round.capacity then
		return "full", reasons.ROUND_FULL
	end
	if PRE_LOCK[round.phase] then
		return "open", nil
	end
	if not round.joinInProgress then
		return "closed", reasons.JOIN_CLOSED
	end
	if round.phase == "Live" and (round.liveLeft or 0) < round.joinCutoff then
		return "closing", reasons.ROUND_CLOSING
	end
	return "joinInProgress", nil
end

local function toSocial(entry: Entry)
	entry.state = "social"
	entry.matchId = nil
	entry.next = false
	entry.joiner = false
	entry.decideBy = nil
	entry.hold = nil
end

local function queueNext(entry: Entry)
	entry.state = "queued"
	entry.matchId = nil
	entry.next = true
	entry.joiner = false
	entry.decideBy = nil
	entry.hold = nil
end

-- PLAY: "join this Hub server's game". Never a travel; never a silent failure.
function HubCasualSession.play(session: Session, userId: number, round: Round?): Decision
	local entry = entryOf(session, userId)
	if entry.state ~= "social" then
		-- Already taking part: PLAY only reopens what they are in.
		return { ok = true, state = entry.state, moves = {} }
	end
	local admission, reason = HubCasualSession.admission(round)
	if admission == "unavailable" or not round then
		return { ok = false, code = "QUEUE_MODE_UNAVAILABLE", state = "social", moves = {} }
	end
	if admission == "open" then
		entry.state = if round.phase == "Loadout" then "loadout" else "queued"
		entry.matchId = round.matchId
		entry.next = false
		entry.joiner = false
		return {
			ok = true,
			state = entry.state,
			moves = { { userId = userId, kind = "enroll" } },
		}
	elseif admission == "joinInProgress" then
		entry.state = "playing"
		entry.matchId = round.matchId
		entry.next = false
		entry.joiner = true
		return {
			ok = true,
			state = "playing",
			moves = {
				{ userId = userId, kind = "enroll", joiner = true },
				{ userId = userId, kind = "enterGameplay" },
			},
		}
	end
	queueNext(entry)
	return { ok = true, state = "queued", reason = reason, moves = {} }
end

-- Play Next from the results: queued for the next round, back in the Hub while it forms. From the
-- Hub it is simply PLAY.
function HubCasualSession.playNext(session: Session, userId: number, round: Round?): Decision
	local entry = entryOf(session, userId)
	if entry.state == "postmatch" and entry.hold then
		-- A progression moment waits in the social space first: back there, not queued.
		return HubCasualSession.returnToSocial(session, userId, round)
	end
	if entry.state == "postmatch" then
		local stillHere = round ~= nil and entry.matchId == round.matchId
		queueNext(entry)
		return {
			ok = true,
			state = "queued",
			moves = if stillHere then { { userId = userId, kind = "toSocial" } } else {},
		}
	elseif entry.state == "social" then
		return HubCasualSession.play(session, userId, round)
	end
	return { ok = true, state = entry.state, moves = {} }
end

-- Return to Hub: SOCIAL again, never enrolled. Refused mid-match (the round has them until it ends).
function HubCasualSession.returnToSocial(session: Session, userId: number, round: Round?): Decision
	local entry = entryOf(session, userId)
	local state = entry.state
	if state == "playing" then
		return { ok = false, code = "CASUAL_IN_MATCH", state = state, moves = {} }
	end
	local inRound = round ~= nil and entry.matchId == round.matchId
	local moves: { Move } = {}
	if state == "postmatch" and inRound then
		table.insert(moves, { userId = userId, kind = "toSocial" })
	elseif (state == "queued" or state == "loadout" or state == "ready") and inRound then
		table.insert(moves, { userId = userId, kind = "withdraw" })
	end
	toSocial(entry)
	return { ok = true, state = "social", moves = moves }
end

-- Follows the round: loadout opens, the lock takes everyone in, the results start, the choice
-- times out. Returns what the host must do.
function HubCasualSession.update(session: Session, round: Round, now: number): { Move }
	local moves: { Move } = {}
	local phase = round.phase
	for userId, entry in session.entries do
		if entry.state == "social" or entry.next or entry.matchId ~= round.matchId then
			continue
		end
		local state = entry.state
		if phase == "Waiting" then
			if state == "loadout" or state == "ready" then
				entry.state = "queued" -- the lobby emptied back to Waiting before the lock
			end
		elseif phase == "Loadout" then
			if state == "queued" then
				entry.state = "loadout"
			elseif state == "loadout" and round.ready[userId] then
				entry.state = "ready"
			end
		elseif IN_PLAY[phase] then
			if state == "queued" or state == "loadout" or state == "ready" then
				entry.state = "playing"
				table.insert(moves, { userId = userId, kind = "enterGameplay" })
			end
		elseif RESULTS[phase] then
			if state == "playing" then
				entry.state = "postmatch"
			end
			if entry.state == "postmatch" and not entry.hold then
				-- Asked through the results: the round's settlement (the level it earned) lands
				-- during them. Once held, held until the player is back in the social space.
				local policy = session.config.policy
				local holdAfter = policy and policy.holdAfter
				if holdAfter and holdAfter(userId) then
					entry.hold = true
				end
			end
			if entry.state == "postmatch" and phase == "Closed" then
				if not entry.decideBy then
					entry.decideBy = now + session.config.postmatchSeconds
				elseif now >= entry.decideBy then
					-- No choice in time: back to the Hub, not enrolled (the safe default).
					toSocial(entry)
					table.insert(moves, { userId = userId, kind = "toSocial" })
				end
			end
		end
	end
	return moves
end

-- The next round may start once this one is settled and every result choice is made (or timed
-- out), so nobody is still standing in the gameplay region when it begins.
function HubCasualSession.canStartNextRound(session: Session, round: Round): boolean
	if round.phase ~= "Closed" or not round.settled then
		return false
	end
	for _, entry in session.entries do
		if entry.matchId == round.matchId and entry.state == "postmatch" then
			return false
		end
	end
	return true
end

-- A new round began (fresh matchId): everyone queued for it is enrolled. Anyone still tied to an
-- old round is sent back to the Hub (cannot normally happen: see canStartNextRound).
function HubCasualSession.startRound(session: Session, round: Round): { Move }
	local moves: { Move } = {}
	for userId, entry in session.entries do
		if entry.next then
			entry.next = false
			entry.matchId = round.matchId
			entry.state = if round.phase == "Loadout" then "loadout" else "queued"
			table.insert(moves, { userId = userId, kind = "enroll" })
		elseif entry.state ~= "social" and entry.matchId ~= round.matchId then
			local wasInGame = CurrentGame.inGame(entry.state)
			toSocial(entry)
			if wasInGame then
				table.insert(moves, { userId = userId, kind = "toSocial" })
			end
		end
	end
	return moves
end

-- The `match_joined` analytics payload for an enrollment the host carried out (CasualJoined on a
-- Hub: same server, no travel). Nil for any other move, or when the player is not rostered.
function HubCasualSession.joinedEvent(session: Session, move: Move): { [string]: any }?
	local entry = session.entries[move.userId]
	if move.kind ~= "enroll" or not entry or not entry.matchId then
		return nil
	end
	return {
		matchId = entry.matchId,
		userId = move.userId,
		matchType = "Casual",
		joinInProgress = move.joiner == true,
	}
end

-- The client's answer for a decision (an ErrorCodes result): the new state, and why PLAY queued
-- for the next round when it did. Never a destination: nothing here travels.
function HubCasualSession.result(decision: Decision): { ok: boolean, code: string?, data: any? }
	if not decision.ok then
		return { ok = false, code = decision.code }
	end
	return { ok = true, data = { state = decision.state, reason = decision.reason } }
end

-- The host could not carry out an enrollment (the round filled first, or the profile cannot play):
-- the player is SOCIAL again. Returns whether they were in the gameplay region (body to move back).
function HubCasualSession.forceSocial(session: Session, userId: number): boolean
	local entry = session.entries[userId]
	if not entry then
		return false
	end
	local wasInGame = CurrentGame.inGame(entry.state)
	toSocial(entry)
	return wasInGame
end

-- The player left the server.
function HubCasualSession.leave(session: Session, userId: number)
	session.entries[userId] = nil
end

-- What the Current Game shows this player (CurrentGame.View).
function HubCasualSession.view(
	session: Session,
	userId: number,
	round: Round?,
	upcoming: { modeId: string, mapId: string }?
): CurrentGame.View
	local entry: Entry = session.entries[userId] or social()
	local admission: CurrentGame.Admission, reason: string? = HubCasualSession.admission(round)
	local state: CurrentGame.State = entry.state
	local inThisRound = round ~= nil and entry.matchId == round.matchId
	local primary: CurrentGame.ActionId, secondary: CurrentGame.ActionId? =
		CurrentGame.actions(state, admission, if round then round.phase else nil)
	if state == "postmatch" and entry.hold then
		primary, secondary = "RETURN_SOCIAL", nil -- the moment waits in the social space
	end
	return {
		v = CurrentGame.VERSION,
		matchId = if round then round.matchId else nil,
		modeId = if round then round.modeId else nil,
		mapId = if round then round.mapId else nil,
		nextModeId = if upcoming then upcoming.modeId else nil,
		nextMapId = if upcoming then upcoming.mapId else nil,
		phase = if round then round.phase else nil,
		endsAt = if round then round.endsAt else nil,
		participants = if round then round.participants else 0,
		capacity = if round then round.capacity else 0,
		minPlayers = if round then round.minPlayers else 0,
		soloStart = if round then round.soloStart == true else nil,
		admission = admission,
		state = state,
		queuedNext = entry.next,
		ready = inThisRound and round ~= nil and round.ready[userId] == true,
		action = CurrentGame.action(state, admission),
		primary = primary,
		secondary = secondary,
		reason = if state == "social" or entry.next then reason else nil,
		decideBy = entry.decideBy,
	}
end

return table.freeze(HubCasualSession)
