--!strict
-- Capture the Pumpkin objective state machine (pure, deterministic, no engine). The gameplay
-- runtime reports what physically happened (grabs, throws, hits, drops, who stands in a Hearth);
-- this module decides what it means (steals, returns, captures, Jostle/Fumble, the Candle,
-- Last Stand / overtime / draw, credit) and returns an ordered, sequence-numbered event list.
-- Spec: docs/modes/CAPTURE_DESIGN.md (T1-T15, section 5 pending capture, section 7 overtime)
-- and TEAM_MODE_SHARED_RULES.md (Fumble, pickup protection, event vocabulary), under the
-- owner's locks (see Modes/CaptureThePumpkin for the tunables):
--   * two teams, owners must GRAB a loose own pumpkin to return it, one carried pumpkin per
--     player, owners never carry their own pumpkin;
--   * own pumpkin must be HOME (rearming counts) to capture in regulation; a carrier standing
--     in their Hearth is PENDING and captures on the first step their pumpkin is home;
--   * friendly harm is off (friendly hits never Jostle or drop), Lit Fuse is off.
--
-- PUMPKINS are identified by their OWNER team id (`pumpkin = 2` is team 2's pumpkin).
-- Pumpkin status: HOME | HOME_REARMING (counts as home) | CARRIED | LOOSE (incl. in flight) |
-- RETURNING (counts as away). Match phase: REGULATION | LAST_STAND | OVERTIME | ENDED.
--
-- USAGE. Reporters (`grab`, `throw`, `hit`, `drop`, `outOfBounds`, `inHearth`, `moved`,
-- `landed`, `removePlayer`) only QUEUE a report; nothing changes until `step(state, now)`, which
-- resolves everything in this FIXED ORDER, whatever order the caller reported in:
--   1. disconnects (removePlayer), ascending userId. No credit to anyone.
--   2. hits, then self-drops, then out-of-bounds, i.e. drops and fumbles.
--      Hits sort by (report time, carrier, heavy before light, attacker): a heavy hit and a
--      light hit on one carrier in the same instant give the stop to the heavy hitter.
--   3. throws, then `landed` flags (so an interception needs the pumpkin in flight at the
--      start of the step).
--   4. grabs, one contest per pumpkin in ascending owner id. Several grabbers on one pumpkin:
--      lowest `rank` (caller's distance) wins, ties by lowest userId. A winner who cannot
--      legally grab (already carrying, protected state...) yields to the next candidate.
--   5. `moved` reports (steal credit distance gate).
--   6. timers per pumpkin in ascending owner id: RETURNING arrivals become HOME_REARMING at
--      their nominal arrival time (so arrivals precede zone checks), rearm expiry, Candle
--      warning and expiry, loose idle return.
--   7. zone checks: the carriers reported by `inHearth` this step, ascending (team, userId),
--      against a snapshot of "can this team capture" taken at the start of the sub-step.
--   8. end conditions (target, Last Stand and overtime resolution), then the clock. Regulation
--      end is evaluated AFTER the objective step, so a capture on the final step counts.
-- Events are appended to an internal list; `drainEvents` returns and clears it.
--
-- EVENTS (flat tables: seq, at, kind + fields). `pumpkin` is the owner team id.
--   PumpkinStolen{pumpkin,owner,userId,team}   PumpkinPickedUp{...,from="ground"|"catch"}
--   PumpkinThrown{pumpkin,userId,charge}       Jostled{pumpkin,carrier,by,count}
--   PumpkinDropped{pumpkin,carrier,cause="fumble"|"heavy"|"self"|"disconnect",by?}
--   PumpkinReturned{pumpkin,owner,reason="recovered"|"candle"|"idle"|"outOfBounds"|"noRest"|
--     "scored"|"correction",by?,interception?}  PumpkinHome{pumpkin,owner,rearmUntil}
--   CapturePending{team,carrier}  CaptureReleased{team,carrier,reason="captured"|"left"|"lost"|"ended"}
--   Captured{team,carrier,owner,assists={userId},phase,scores}   CandleWarning{pumpkin,secondsLeft}
--   Credit{userId,creditKind,pumpkin,reason?}  CreditDenied{userId,creditKind,gate}
--   PhaseChanged{phase,endsAt,scores}  MatchEnded{outcome,completion,scores}
--
-- HARD BOUND: regulation + LAST_STAND.duration + OVERTIME.duration (480 + 30 + 120 = 630 s).
-- Phase boundaries are anchored to their nominal times, not to a late step.
--
-- CREDIT (per-player counters = MatchResult modeStats keys captures, returns, steals,
-- carrierStops, assists, interceptions). Team score is never gated; only individual credit is.
-- Every gate that refuses a credit emits `CreditDenied{userId, creditKind, gate}`.
--   steal         G1 `distance`: the pumpkin must get STEAL_CREDIT_DISTANCE from its stand
--                    (`moved` reports). Credited to the run's stealer, once per away-run, so a
--                    re-steal inside one run is a pickup and never a second steal.
--                 G2 `cooldown`: at most one credited steal per player per STEAL_CREDIT_COOLDOWN
--                    (steal/return loops over the same pumpkin earn once).
--   return        G3 `distance`: grab-return needs `opts.distance` >= RETURN_CREDIT_DISTANCE
--                    (a missing distance is treated as too close, so a caller that does not
--                    report it earns no return credit).
--                 G4 `selfRelease`: no return (or interception) credit for a pumpkin released by a
--                    self-drop or a disconnect less than SELF_RELEASE_WINDOW ago (a friend feeding
--                    the returner). Idle, candle, out-of-bounds and scored returns are never credited.
--   interception  Grab-return of a pumpkin in flight from an enemy throw (G4 and G5 apply).
--   carrierStop   The attacker whose finishing Jostle or heavy hit dropped the carrier (G5).
--   assist        Stop assist: each OTHER distinct attacker with an unexpired Jostle when the
--                 carrier fumbled (G5). Capture assist: the run's stealer plus each other carrier
--                 who held >= ASSIST_MIN_HOLD or got the pumpkin ASSIST_MIN_DISTANCE from its stand,
--                 at most MAX_CAPTURE_ASSISTS, never the capturer (G6 applies).
--   capture       The carrier at the capture (G6).
--   G5 `pairLoop`: a (giver, taker) pair, e.g. carrier to stopper or carrier to returner, earns at
--      most PAIR_LIMIT credited events per PAIR_WINDOW (friends trading hits, drops and returns).
--   G6 `tooFast`: a capture on an away-run younger than CAPTURE_CREDIT_MIN_RUN scores for the team
--      but earns no capture or assist credit (friends handing their pumpkin over at home).
--
-- Legacy: `new(teamCount)`, `grab(state, owner, userId, team, rules)`, `drop`, `reachBase`,
-- `autoReturn`, `timeUp` keep working for the pre-rewrite specs through Modes/CaptureLegacy
-- (dispatch on the state). Remove with that file once those specs move to this API.

local CaptureFumble = require(script.Parent.CaptureFumble)
local CaptureLegacy = require(script.Parent.CaptureLegacy)

export type Rules = typeof(require(script.Parent.CaptureThePumpkin))

export type TeamId = number
export type Status = "HOME" | "HOME_REARMING" | "CARRIED" | "LOOSE" | "RETURNING"
export type Phase = "REGULATION" | "LAST_STAND" | "OVERTIME" | "ENDED"
export type GrabHow = "stand" | "loose" | "catch"

export type Outcome = {
	kind: "win" | "draw",
	team: TeamId?,
	-- win: "target" | "timer" | "lastStand" | "overtime"; draw: "overtime" | "timer"
	reason: string,
}

-- An event is a flat table: seq, at, kind plus the fields of that kind (see the event list in the header comment).
export type Event = { [string]: any }

export type Carry = {
	userId: number,
	team: TeamId,
	since: number,
	held: number, -- seconds held in earlier carries of this run
	active: boolean,
	farthest: number, -- farthest the pumpkin was from its stand while this player held it
}

export type Run = {
	stealer: number,
	stealerTeam: TeamId,
	startedAt: number,
	candleEndsAt: number?,
	warned: boolean,
	farthest: number,
	stealCreditSettled: boolean,
	carriers: { Carry },
}

export type Pumpkin = {
	owner: TeamId,
	status: Status,
	carrier: number?,
	carrierTeam: TeamId?,
	protectedUntil: number,
	run: Run?,
	rearmUntil: number?,
	looseUntil: number?,
	inFlight: boolean,
	thrownBy: number?,
	releaseCause: string?, -- thrown | self | disconnect | fumble | heavy
	releasedAt: number,
	releasedBy: number?, -- the carrier who lost it
	returnReason: string?,
	returnArriveAt: number?,
}

type GrabReq = {
	n: number,
	owner: TeamId,
	userId: number,
	team: TeamId,
	at: number,
	how: GrabHow,
	rank: number,
	distance: number?,
}
type HitReq = {
	n: number,
	carrier: number,
	attacker: number,
	attackerTeam: TeamId,
	heavy: boolean,
	immune: boolean,
	at: number,
}
type UserReq = { n: number, userId: number, at: number, charge: number? }
type OobReq = { n: number, owner: TeamId, reason: string, at: number }
type MovedReq = { n: number, owner: TeamId, distance: number }
type LandedReq = { n: number, owner: TeamId }

type Queue = {
	removed: { UserReq },
	hits: { HitReq },
	selfDrops: { UserReq },
	oob: { OobReq },
	throws: { UserReq },
	landed: { LandedReq },
	grabs: { GrabReq },
	moved: { MovedReq },
	hearth: { [number]: boolean },
}

export type ObjectiveState = {
	rules: Rules,
	teamCount: number,
	startedAt: number,
	regulationEndsAt: number,
	phase: Phase,
	phaseEndsAt: number?,
	now: number,
	pumpkins: { [TeamId]: Pumpkin },
	scores: { [TeamId]: number },
	stats: { [number]: { [string]: number } },
	outcome: Outcome?,
	endedAt: number?,
	seq: number,
	counter: number,
	events: { Event },
	queue: Queue,
	carrying: { [number]: TeamId }, -- userId -> owner of the pumpkin they carry
	jostles: CaptureFumble.Tracker,
	pending: { [number]: TeamId }, -- carrier userId -> team, standing in the Hearth
	pairLog: { [string]: { number } },
	stealCreditAt: { [number]: number },
}

export type GrabOpts = {
	rank: number?, -- the caller's grab-contest key (distance); lower wins
	distance: number?, -- how far the pumpkin is from its own stand (return credit gate)
}

export type PlayerResult = {
	captures: number,
	returns: number,
	steals: number,
	carrierStops: number,
	assists: number,
	interceptions: number,
}

export type Result = {
	outcome: Outcome?,
	phase: Phase,
	scores: { [TeamId]: number },
	modeStats: { [number]: PlayerResult },
}

local STAT_KEYS = { "captures", "returns", "steals", "carrierStops", "assists", "interceptions" }

-- creditKind -> stat key.
local STAT_OF: { [string]: string } = {
	captures = "captures",
	returns = "returns",
	steals = "steals",
	carrierStops = "carrierStops",
	assists = "assists",
	interceptions = "interceptions",
}

local CaptureObjective = {}

---------------------------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------------------------

local function newState(rules: Rules, teamCount: number, now: number): ObjectiveState
	local pumpkins: { [TeamId]: Pumpkin } = {}
	local scores: { [TeamId]: number } = {}
	for team = 1, teamCount do
		pumpkins[team] = {
			owner = team,
			status = "HOME",
			protectedUntil = 0,
			inFlight = false,
			releasedAt = 0,
		}
		scores[team] = 0
	end
	return {
		rules = rules,
		teamCount = teamCount,
		startedAt = now,
		regulationEndsAt = now + rules.MATCH_DURATION,
		phase = "REGULATION",
		phaseEndsAt = nil,
		now = now,
		pumpkins = pumpkins,
		scores = scores,
		stats = {},
		outcome = nil,
		endedAt = nil,
		seq = 0,
		counter = 0,
		events = {},
		queue = {
			removed = {},
			hits = {},
			selfDrops = {},
			oob = {},
			throws = {},
			landed = {},
			grabs = {},
			moved = {},
			hearth = {},
		},
		carrying = {},
		jostles = CaptureFumble.new(),
		pending = {},
		pairLog = {},
		stealCreditAt = {},
	}
end

-- New match. `rules` is the Modes/CaptureThePumpkin table (or a Custom Games clone of it);
-- `now` is the match clock start (default 0). The legacy form `new(teamCount)` returns the old
-- sketch state for the pre-rewrite specs.
local function newImpl(rules: any, teamCount: any, now: any): any
	if type(rules) == "number" then
		return CaptureLegacy.new(rules)
	end
	return newState(rules :: Rules, teamCount :: number, (now :: number?) or 0)
end

---------------------------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------------------------

local function emit(state: ObjectiveState, kind: string, fields: Event?): Event
	state.seq += 1
	local event: Event = { seq = state.seq, at = state.now, kind = kind }
	if fields then
		for key, value in fields do
			event[key] = value
		end
	end
	table.insert(state.events, event)
	return event
end

local function nextN(state: ObjectiveState): number
	state.counter += 1
	return state.counter
end

local function addStat(state: ObjectiveState, userId: number, key: string)
	local stats = state.stats[userId]
	if not stats then
		stats = {}
		state.stats[userId] = stats
	end
	stats[key] = (stats[key] or 0) + 1
end

local function pairCheck(state: ObjectiveState, giver: number?, taker: number, now: number): boolean
	if not giver then
		return true
	end
	local list = state.pairLog[giver .. ":" .. taker]
	if not list then
		return true
	end
	local live = 0
	for _, at in list do
		if now - at < state.rules.PAIR_WINDOW then
			live += 1
		end
	end
	return live < state.rules.PAIR_LIMIT
end

local function pairRecord(state: ObjectiveState, giver: number?, taker: number, now: number)
	if not giver then
		return
	end
	local key = giver .. ":" .. taker
	local list = state.pairLog[key]
	if not list then
		list = {}
		state.pairLog[key] = list
	end
	table.insert(list, now)
end

-- Grants one credit (counter + event).
local function grant(
	state: ObjectiveState,
	userId: number,
	creditKind: string,
	pumpkin: TeamId,
	reason: string?
)
	addStat(state, userId, STAT_OF[creditKind])
	emit(
		state,
		"Credit",
		{ userId = userId, creditKind = creditKind, pumpkin = pumpkin, reason = reason }
	)
end

local function deny(state: ObjectiveState, userId: number, creditKind: string, gate: string)
	emit(state, "CreditDenied", { userId = userId, creditKind = creditKind, gate = gate })
end

local function carryOf(run: Run?, userId: number): Carry?
	if run then
		for _, carry in run.carriers do
			if carry.userId == userId then
				return carry
			end
		end
	end
	return nil
end

-- Closes the active carry of a run (accumulates the hold time).
local function closeCarry(run: Run?, userId: number, now: number)
	local carry = carryOf(run, userId)
	if carry and carry.active then
		carry.held += math.max(0, now - carry.since)
		carry.active = false
	end
end

local function openCarry(run: Run, userId: number, team: TeamId, now: number)
	local carry = carryOf(run, userId)
	if carry then
		carry.since = now
		carry.active = true
		return
	end
	table.insert(
		run.carriers,
		{ userId = userId, team = team, since = now, held = 0, active = true, farthest = 0 }
	)
end

local function endPending(state: ObjectiveState, userId: number, reason: string)
	local team = state.pending[userId]
	if team then
		state.pending[userId] = nil
		emit(state, "CaptureReleased", { team = team, carrier = userId, reason = reason })
	end
end

-- The pumpkin stops being carried (any cause): clears carry bookkeeping.
local function releaseCarrier(state: ObjectiveState, pumpkin: Pumpkin, now: number)
	local carrier = pumpkin.carrier
	if carrier then
		closeCarry(pumpkin.run, carrier, now)
		state.carrying[carrier] = nil
		CaptureFumble.clear(state.jostles, carrier)
		endPending(state, carrier, "lost")
	end
	pumpkin.carrier = nil
	pumpkin.carrierTeam = nil
end

local function goLoose(
	state: ObjectiveState,
	pumpkin: Pumpkin,
	now: number,
	cause: string,
	thrown: boolean
)
	local carrier = pumpkin.carrier
	releaseCarrier(state, pumpkin, now)
	pumpkin.status = "LOOSE"
	pumpkin.looseUntil = now + state.rules.LOOSE_RETURN
	pumpkin.inFlight = thrown
	pumpkin.thrownBy = if thrown then carrier else nil
	pumpkin.releaseCause = cause
	pumpkin.releasedAt = now
	pumpkin.releasedBy = carrier
end

local function startReturning(
	state: ObjectiveState,
	pumpkin: Pumpkin,
	now: number,
	reason: string,
	by: number?
)
	releaseCarrier(state, pumpkin, now)
	pumpkin.status = "RETURNING"
	pumpkin.returnReason = reason
	pumpkin.returnArriveAt = now + state.rules.RETURN_TRAVEL
	pumpkin.run = nil
	pumpkin.looseUntil = nil
	pumpkin.inFlight = false
	pumpkin.thrownBy = nil
	emit(
		state,
		"PumpkinReturned",
		{ pumpkin = pumpkin.owner, owner = pumpkin.owner, reason = reason, by = by }
	)
end

local function teamValid(state: ObjectiveState, team: number): boolean
	return state.pumpkins[team] ~= nil
end

---------------------------------------------------------------------------------------------
-- Queries
---------------------------------------------------------------------------------------------

function CaptureObjective.pumpkinState(state: ObjectiveState, owner: TeamId): Status?
	local pumpkin = state.pumpkins[owner]
	return if pumpkin then pumpkin.status else nil
end

-- Which pumpkin (owner team id) `userId` carries, if any.
function CaptureObjective.carrying(state: ObjectiveState, userId: number): TeamId?
	return state.carrying[userId]
end

-- Can `userId` (on `userTeam`) grab `owner`'s pumpkin right now? true plus the action
-- ("steal" | "pickup" | "return"), or false plus the reason. Mirrors the grab resolution.
function CaptureObjective.canGrab(
	state: ObjectiveState,
	owner: TeamId,
	userId: number,
	userTeam: TeamId
): (boolean, string)
	local pumpkin = state.pumpkins[owner]
	if state.phase == "ENDED" then
		return false, "ended"
	end
	if not pumpkin or not teamValid(state, userTeam) then
		return false, "unknown"
	end
	if state.carrying[userId] then
		return false, "alreadyCarrying"
	end
	if pumpkin.status == "HOME" then
		if owner == userTeam then
			return false, "ownHome"
		end
		return true, "steal"
	elseif pumpkin.status == "LOOSE" then
		return true, if owner == userTeam then "return" else "pickup"
	elseif pumpkin.status == "HOME_REARMING" then
		return false, "rearming"
	elseif pumpkin.status == "CARRIED" then
		return false, "carried"
	end
	return false, "returning"
end

-- Can `team` capture right now (own pumpkin home, or the home rule relaxed in overtime)?
function CaptureObjective.canCapture(state: ObjectiveState, team: TeamId): boolean
	if state.phase == "ENDED" then
		return false
	end
	if state.phase == "OVERTIME" or not state.rules.REQUIRE_HOME_TO_CAPTURE then
		return true
	end
	local own = state.pumpkins[team]
	return own ~= nil and (own.status == "HOME" or own.status == "HOME_REARMING")
end

-- Leading team, or nil when tied.
function CaptureObjective.leader(state: { scores: { [number]: number } }): TeamId?
	return CaptureLegacy.leader(state :: any)
end

function CaptureObjective.isEnded(state: ObjectiveState): boolean
	return state.phase == "ENDED"
end

-- DEV ONLY (`/spk short`, MatchService.devShortenLive): brings regulation's end forward to `endsAt`.
-- Only during regulation and only ever earlier; Last Stand and overtime still follow as usual.
function CaptureObjective.shortenRegulation(state: ObjectiveState, endsAt: number): boolean
	if state.phase ~= "REGULATION" or endsAt >= state.regulationEndsAt then
		return false
	end
	state.regulationEndsAt = endsAt
	return true
end

-- A plain replicable table (no functions, no metatables).
function CaptureObjective.snapshot(state: ObjectiveState): { [string]: any }
	local pumpkins = {}
	for owner, pumpkin in state.pumpkins do
		local run = pumpkin.run
		pumpkins[owner] = {
			owner = owner,
			status = pumpkin.status,
			carrier = pumpkin.carrier,
			carrierTeam = pumpkin.carrierTeam,
			stealer = if run then run.stealer else nil,
			candleEndsAt = if run then run.candleEndsAt else nil,
			rearmUntil = pumpkin.rearmUntil,
			looseUntil = pumpkin.looseUntil,
			protectedUntil = pumpkin.protectedUntil,
			inFlight = pumpkin.inFlight,
			returnArriveAt = pumpkin.returnArriveAt,
			returnReason = pumpkin.returnReason,
			jostles = if pumpkin.carrier
				then CaptureFumble.count(
					state.jostles,
					pumpkin.carrier,
					state.now,
					state.rules.FUMBLE_WINDOW
				)
				else 0,
		}
	end
	local pending = {}
	for userId, team in state.pending do
		table.insert(pending, { carrier = userId, team = team })
	end
	table.sort(pending, function(a, b)
		return a.carrier < b.carrier
	end)
	local outcome = nil
	if state.outcome then
		outcome = {
			kind = state.outcome.kind,
			team = state.outcome.team,
			reason = state.outcome.reason,
		}
	end
	return {
		phase = state.phase,
		now = state.now,
		regulationEndsAt = state.regulationEndsAt,
		phaseEndsAt = state.phaseEndsAt,
		scores = table.clone(state.scores),
		pumpkins = pumpkins,
		pending = pending,
		outcome = outcome,
		endedAt = state.endedAt,
		seq = state.seq,
	}
end

-- Per-player modeStats (every key present, zero filled) and team scores for a result builder.
function CaptureObjective.result(state: ObjectiveState): Result
	local modeStats: { [number]: PlayerResult } = {}
	for userId, stats in state.stats do
		local row: any = {}
		for _, key in STAT_KEYS do
			row[key] = stats[key] or 0
		end
		modeStats[userId] = row :: PlayerResult
	end
	return {
		outcome = state.outcome,
		phase = state.phase,
		scores = table.clone(state.scores),
		modeStats = modeStats,
	}
end

function CaptureObjective.drainEvents(state: ObjectiveState): { Event }
	local events = state.events
	state.events = {}
	return events
end

---------------------------------------------------------------------------------------------
-- Reporters (queue only)
---------------------------------------------------------------------------------------------

local function live(state: ObjectiveState): boolean
	return state.phase ~= "ENDED"
end

-- `userId` (on `userTeam`) grabbed `owner`'s pumpkin. `how`: "stand" (at the home stand),
-- "loose" (from the ground), "catch" (in flight). `opts.rank` orders simultaneous grabbers,
-- `opts.distance` (pumpkin to its stand, studs) feeds the return credit gate.
-- Legacy form: grab(state, owner, userId, team, rules) -> (boolean, string?).
local function grabImpl(
	state: any,
	owner: any,
	userId: any,
	userTeam: any,
	nowOrRules: any,
	how: any,
	opts: any
): (boolean, string?)
	if state.legacy then
		return CaptureLegacy.grab(state, owner, userId, userTeam, nowOrRules)
	end
	local s = state :: ObjectiveState
	if not live(s) then
		return false, "ended"
	end
	if not teamValid(s, owner) or not teamValid(s, userTeam) then
		return false, "unknown"
	end
	local o = opts :: GrabOpts?
	table.insert(s.queue.grabs, {
		n = nextN(s),
		owner = owner,
		userId = userId,
		team = userTeam,
		at = nowOrRules,
		how = (how :: GrabHow?) or "loose",
		rank = (o and o.rank) or 0,
		distance = o and o.distance,
	})
	return true, "queued"
end

-- Carrier threw the pumpkin (quick or charged): it becomes LOOSE and in flight.
function CaptureObjective.throw(state: ObjectiveState, userId: number, now: number, charge: number?)
	if not live(state) then
		return false
	end
	table.insert(
		state.queue.throws,
		{ n = nextN(state), userId = userId, at = now, charge = charge }
	)
	return true
end

-- The thrown pumpkin came to rest (no longer in flight): interceptions need it in flight.
function CaptureObjective.landed(state: ObjectiveState, owner: TeamId, _now: number)
	if not live(state) or not teamValid(state, owner) then
		return false
	end
	table.insert(state.queue.landed, { n = nextN(state), owner = owner })
	return true
end

-- A hit landed on `carrier`. `heavy` = a qualified drop-level hit (the caller applies the
-- existing heavy rules); otherwise a light impact (Jostle). `immune` = the carrier's body
-- ignores it (phased Ghost, Bat Burst window). Friendly hits, hits during pickup protection and
-- hits while immune neither drop nor Jostle.
function CaptureObjective.hit(
	state: ObjectiveState,
	carrier: number,
	attacker: number,
	attackerTeam: TeamId,
	heavy: boolean,
	immune: boolean,
	now: number
)
	if not live(state) then
		return false
	end
	table.insert(state.queue.hits, {
		n = nextN(state),
		carrier = carrier,
		attacker = attacker,
		attackerTeam = attackerTeam,
		heavy = heavy,
		immune = immune,
		at = now,
	})
	return true
end

-- The carrier let go on their own (Rattle Apart, self-drop). No credit.
-- Legacy form: drop(state, owner, now, stoppedBy?) -> boolean.
local function dropImpl(state: any, a: any, now: any, b: any): boolean
	if state.legacy then
		return CaptureLegacy.drop(state, a, now, b)
	end
	local s = state :: ObjectiveState
	if not live(s) then
		return false
	end
	table.insert(s.queue.selfDrops, { n = nextN(s), userId = a, at = now })
	return true
end

-- A carried or loose pumpkin left the playspace (out of bounds, kill height, NoRest): it goes
-- home. `reason` "outOfBounds" (default) | "noRest" | "correction".
function CaptureObjective.outOfBounds(
	state: ObjectiveState,
	owner: TeamId,
	now: number,
	reason: string?
)
	if not live(state) or not teamValid(state, owner) then
		return false
	end
	table.insert(
		state.queue.oob,
		{ n = nextN(state), owner = owner, reason = reason or "outOfBounds", at = now }
	)
	return true
end

-- `userId` is inside their own Hearth circle THIS step (report every step they stay inside;
-- standing there with the pumpkin missing is the pending capture, leaving ends it).
function CaptureObjective.inHearth(state: ObjectiveState, userId: number, _now: number)
	if not live(state) then
		return false
	end
	state.queue.hearth[userId] = true
	return true
end

-- The pumpkin of `owner` is `distance` studs from its stand (report as it travels; steal credit,
-- return credit and assists use it).
function CaptureObjective.moved(
	state: ObjectiveState,
	owner: TeamId,
	distance: number,
	_now: number
)
	if not live(state) or not teamValid(state, owner) then
		return false
	end
	table.insert(state.queue.moved, { n = nextN(state), owner = owner, distance = distance })
	return true
end

-- The player left the match: a carried pumpkin drops loose where they stood. No credit. The team
-- assignment is not touched (the seat hold belongs to TeamAssignment).
function CaptureObjective.removePlayer(state: ObjectiveState, userId: number, now: number)
	table.insert(state.queue.removed, { n = nextN(state), userId = userId, at = now })
	return true
end

---------------------------------------------------------------------------------------------
-- Resolution
---------------------------------------------------------------------------------------------

local function byN(a: { n: number }, b: { n: number }): boolean
	return a.n < b.n
end

local function carrierPumpkin(state: ObjectiveState, userId: number): Pumpkin?
	local owner = state.carrying[userId]
	return if owner then state.pumpkins[owner] else nil
end

local function resolveHit(state: ObjectiveState, hit: HitReq)
	local pumpkin = carrierPumpkin(state, hit.carrier)
	if not pumpkin or pumpkin.status ~= "CARRIED" then
		return
	end
	local rules = state.rules
	if hit.attackerTeam == pumpkin.carrierTeam then
		return -- friendly harm is off
	end
	if hit.immune or hit.at < pumpkin.protectedUntil then
		return -- neither drops nor Jostles
	end
	local cause: string
	if hit.heavy then
		cause = "heavy"
	else
		local count, fumbles = CaptureFumble.add(
			state.jostles,
			hit.carrier,
			hit.attacker,
			hit.at,
			rules.FUMBLE_HITS,
			rules.FUMBLE_WINDOW
		)
		emit(state, "Jostled", {
			pumpkin = pumpkin.owner,
			carrier = hit.carrier,
			by = hit.attacker,
			count = count,
		})
		if not fumbles then
			return
		end
		cause = "fumble"
	end
	-- The carrier lost the pumpkin to a hit: credit the stop and the stop assists.
	local assists: { number } = if cause == "fumble"
		then CaptureFumble.contributors(
			state.jostles,
			hit.carrier,
			hit.at,
			rules.FUMBLE_WINDOW,
			hit.attacker
		)
		else {}
	goLoose(state, pumpkin, hit.at, cause, false)
	emit(state, "PumpkinDropped", {
		pumpkin = pumpkin.owner,
		carrier = hit.carrier,
		cause = cause,
		by = hit.attacker,
	})
	if pairCheck(state, hit.carrier, hit.attacker, hit.at) then
		pairRecord(state, hit.carrier, hit.attacker, hit.at)
		grant(state, hit.attacker, "carrierStops", pumpkin.owner, cause)
	else
		deny(state, hit.attacker, "carrierStops", "pairLoop")
	end
	for _, helper in assists do
		if pairCheck(state, hit.carrier, helper, hit.at) then
			pairRecord(state, hit.carrier, helper, hit.at)
			grant(state, helper, "assists", pumpkin.owner, "stop")
		else
			deny(state, helper, "assists", "pairLoop")
		end
	end
end

local function resolveThrow(state: ObjectiveState, req: UserReq)
	local pumpkin = carrierPumpkin(state, req.userId)
	if not pumpkin or pumpkin.status ~= "CARRIED" then
		return
	end
	goLoose(state, pumpkin, req.at, "thrown", true)
	emit(state, "PumpkinThrown", {
		pumpkin = pumpkin.owner,
		userId = req.userId,
		charge = req.charge,
	})
end

-- Returns true when the grab was legal and applied.
local function resolveGrab(state: ObjectiveState, req: GrabReq): boolean
	local ok, action = CaptureObjective.canGrab(state, req.owner, req.userId, req.team)
	if not ok then
		return false
	end
	local pumpkin = state.pumpkins[req.owner]
	local rules = state.rules
	local at = req.at
	if action == "return" then
		-- Owner grab-return (T8): the grabber never carries it.
		local wasInFlight = pumpkin.inFlight
		local thrower = pumpkin.thrownBy
		local giver = pumpkin.releasedBy
		local cause = pumpkin.releaseCause
		local selfRelease = (cause == "self" or cause == "disconnect")
			and at - pumpkin.releasedAt < rules.SELF_RELEASE_WINDOW
		startReturning(state, pumpkin, at, "recovered", req.userId)
		local returnEvent = state.events[#state.events]
		if wasInFlight then
			returnEvent.interception = true
		end
		local credited = false
		local pairOk = pairCheck(state, giver, req.userId, at)
		if selfRelease then
			deny(state, req.userId, "returns", "selfRelease")
		elseif not pairOk then
			deny(state, req.userId, "returns", "pairLoop")
		else
			if (req.distance or 0) >= rules.RETURN_CREDIT_DISTANCE then
				grant(state, req.userId, "returns", req.owner, nil)
				credited = true
			else
				deny(state, req.userId, "returns", "distance")
			end
			if wasInFlight and thrower then
				grant(state, req.userId, "interceptions", req.owner, nil)
				credited = true
			end
		end
		if credited then
			pairRecord(state, giver, req.userId, at)
		end
		return true
	end
	-- Steal (from the stand) or pickup (from the ground / a catch): the grabber carries it.
	local run = pumpkin.run
	if action == "steal" then
		local candle: number? = nil
		if rules.CANDLE_TIME > 0 then
			candle = at + rules.CANDLE_TIME
		end
		run = {
			stealer = req.userId,
			stealerTeam = req.team,
			startedAt = at,
			candleEndsAt = candle,
			warned = false,
			farthest = 0,
			stealCreditSettled = false,
			carriers = {},
		}
		pumpkin.run = run
		emit(state, "PumpkinStolen", {
			pumpkin = pumpkin.owner,
			owner = pumpkin.owner,
			userId = req.userId,
			team = req.team,
		})
	else
		emit(state, "PumpkinPickedUp", {
			pumpkin = pumpkin.owner,
			owner = pumpkin.owner,
			userId = req.userId,
			team = req.team,
			from = if pumpkin.inFlight or req.how == "catch" then "catch" else "ground",
		})
	end
	pumpkin.status = "CARRIED"
	pumpkin.carrier = req.userId
	pumpkin.carrierTeam = req.team
	pumpkin.protectedUntil = at + rules.PICKUP_PROTECTION
	pumpkin.looseUntil = nil
	pumpkin.inFlight = false
	pumpkin.thrownBy = nil
	state.carrying[req.userId] = pumpkin.owner
	if run then
		openCarry(run, req.userId, req.team, at)
	end
	return true
end

local function resolveGrabs(
	state: ObjectiveState,
	grabs: { GrabReq },
	removed: { [number]: boolean }
)
	local byPumpkin: { [TeamId]: { GrabReq } } = {}
	for _, req in grabs do
		if not removed[req.userId] then
			byPumpkin[req.owner] = byPumpkin[req.owner] or {}
			table.insert(byPumpkin[req.owner], req)
		end
	end
	for owner = 1, state.teamCount do
		local list = byPumpkin[owner]
		if list then
			table.sort(list, function(a, b)
				if a.rank ~= b.rank then
					return a.rank < b.rank
				end
				if a.userId ~= b.userId then
					return a.userId < b.userId
				end
				return a.n < b.n
			end)
			for _, req in list do
				if resolveGrab(state, req) then
					break
				end
			end
		end
	end
end

local function resolveMoved(state: ObjectiveState, req: MovedReq, now: number)
	local pumpkin = state.pumpkins[req.owner]
	local run = pumpkin.run
	if not run then
		return
	end
	run.farthest = math.max(run.farthest, req.distance)
	if pumpkin.carrier then
		local carry = carryOf(run, pumpkin.carrier)
		if carry then
			carry.farthest = math.max(carry.farthest, req.distance)
		end
	end
	if run.stealCreditSettled or run.farthest < state.rules.STEAL_CREDIT_DISTANCE then
		return
	end
	run.stealCreditSettled = true
	local last = state.stealCreditAt[run.stealer]
	if last and now - last < state.rules.STEAL_CREDIT_COOLDOWN then
		deny(state, run.stealer, "steals", "cooldown")
		return
	end
	state.stealCreditAt[run.stealer] = now
	grant(state, run.stealer, "steals", pumpkin.owner, nil)
end

local function resolveTimers(state: ObjectiveState, now: number)
	local rules = state.rules
	for owner = 1, state.teamCount do
		local pumpkin = state.pumpkins[owner]
		if pumpkin.status == "RETURNING" then
			local arrive = pumpkin.returnArriveAt or now
			if now >= arrive then
				local rearm = if pumpkin.returnReason == "scored"
					then rules.CAPTURE_REARM
					else rules.HOME_REARM
				pumpkin.status = "HOME_REARMING"
				pumpkin.rearmUntil = arrive + rearm
				pumpkin.returnReason = nil
				pumpkin.returnArriveAt = nil
				emit(state, "PumpkinHome", {
					pumpkin = owner,
					owner = owner,
					rearmUntil = pumpkin.rearmUntil,
				})
			end
		end
		if pumpkin.status == "HOME_REARMING" and now >= (pumpkin.rearmUntil or 0) then
			pumpkin.status = "HOME"
			pumpkin.rearmUntil = nil
		end
		if pumpkin.status == "CARRIED" or pumpkin.status == "LOOSE" then
			local run = pumpkin.run
			local candle = run and run.candleEndsAt
			if run and candle and now >= candle then
				startReturning(state, pumpkin, now, "candle", nil)
			elseif run and candle and not run.warned and candle - now <= rules.CANDLE_WARNING then
				run.warned = true
				emit(state, "CandleWarning", { pumpkin = owner, secondsLeft = candle - now })
			end
		end
		if pumpkin.status == "LOOSE" and now >= (pumpkin.looseUntil or math.huge) then
			startReturning(state, pumpkin, now, "idle", nil)
		end
	end
end

local function endMatch(state: ObjectiveState, now: number, outcome: Outcome)
	if state.phase == "ENDED" then
		return
	end
	state.phase = "ENDED"
	state.phaseEndsAt = nil
	state.outcome = outcome
	state.endedAt = now
	for userId in table.clone(state.pending) do
		endPending(state, userId, "ended")
	end
	local completion = if outcome.kind == "draw" then "draw" else outcome.reason
	emit(state, "MatchEnded", {
		outcome = outcome,
		completion = completion,
		scores = table.clone(state.scores),
	})
end

local function setPhase(state: ObjectiveState, phase: Phase, endsAt: number?)
	state.phase = phase
	state.phaseEndsAt = endsAt
	emit(
		state,
		"PhaseChanged",
		{ phase = phase, endsAt = endsAt, scores = table.clone(state.scores) }
	)
end

local function startOvertime(state: ObjectiveState, at: number)
	local overtime = state.rules.OVERTIME
	if not overtime.enabled then
		endMatch(state, at, { kind = "draw", reason = "timer" })
		return
	end
	setPhase(state, "OVERTIME", at + overtime.duration)
end

-- Distinct leader (strictly ahead) or nil.
local function leaderOf(state: ObjectiveState): (TeamId?, number)
	local best: TeamId? = nil
	local tied = false
	local second = 0
	for team = 1, state.teamCount do
		local score = state.scores[team]
		if best == nil or score > state.scores[best] then
			if best ~= nil then
				second = math.max(second, state.scores[best])
			end
			best = team
			tied = false
		elseif score == state.scores[best] then
			tied = true
			second = score
		else
			second = math.max(second, score)
		end
	end
	if tied or best == nil then
		return nil, 0
	end
	return best, state.scores[best] - second
end

local function creditCapture(
	state: ObjectiveState,
	pumpkin: Pumpkin,
	run: Run?,
	carrier: number,
	now: number
): { number }
	local assists: { number } = {}
	local rules = state.rules
	if not run then
		return assists
	end
	if now - run.startedAt < rules.CAPTURE_CREDIT_MIN_RUN then
		deny(state, carrier, "captures", "tooFast")
		return assists
	end
	grant(state, carrier, "captures", pumpkin.owner, nil)
	local candidates: { number } = {}
	if run.stealer ~= carrier then
		table.insert(candidates, run.stealer)
	end
	for _, carry in run.carriers do
		if carry.userId ~= carrier and carry.userId ~= run.stealer then
			if
				carry.held >= rules.ASSIST_MIN_HOLD
				or carry.farthest >= rules.ASSIST_MIN_DISTANCE
			then
				table.insert(candidates, carry.userId)
			end
		end
	end
	for _, userId in candidates do
		if #assists >= rules.MAX_CAPTURE_ASSISTS then
			break
		end
		table.insert(assists, userId)
		grant(state, userId, "assists", pumpkin.owner, "capture")
	end
	return assists
end

local function resolveZones(
	state: ObjectiveState,
	now: number,
	hearth: { [number]: boolean },
	removed: { [number]: boolean }
)
	local inside: { number } = {}
	for userId in hearth do
		if state.carrying[userId] and not removed[userId] then
			table.insert(inside, userId)
		end
	end
	table.sort(inside, function(a, b)
		local pa, pb = carrierPumpkin(state, a), carrierPumpkin(state, b)
		local ta = pa and pa.carrierTeam or 0
		local tb = pb and pb.carrierTeam or 0
		if ta ~= tb then
			return ta < tb
		end
		return a < b
	end)
	-- Snapshot of who may capture, taken before any capture this step changes pumpkin states.
	local can: { [TeamId]: boolean } = {}
	for team = 1, state.teamCount do
		can[team] = CaptureObjective.canCapture(state, team)
	end
	local atHearth: { [number]: boolean } = {}
	for _, userId in inside do
		atHearth[userId] = true
		local pumpkin = carrierPumpkin(state, userId)
		local team = pumpkin and pumpkin.carrierTeam
		if pumpkin and team and pumpkin.status == "CARRIED" and pumpkin.owner ~= team then
			if can[team] then
				endPending(state, userId, "captured")
				local run = pumpkin.run
				state.scores[team] += 1
				local phase = state.phase
				local assists = creditCapture(state, pumpkin, run, userId, now)
				startReturning(state, pumpkin, now, "scored", userId)
				emit(state, "Captured", {
					team = team,
					carrier = userId,
					owner = pumpkin.owner,
					pumpkin = pumpkin.owner,
					assists = assists,
					phase = phase,
					scores = table.clone(state.scores),
				})
			elseif not state.pending[userId] then
				state.pending[userId] = team
				emit(state, "CapturePending", { team = team, carrier = userId })
			end
		end
	end
	local stale: { number } = {}
	for userId in state.pending do
		if not atHearth[userId] then
			table.insert(stale, userId)
		end
	end
	table.sort(stale)
	for _, userId in stale do
		endPending(state, userId, "left")
	end
end

local function resolveEnd(state: ObjectiveState, now: number)
	if state.phase == "ENDED" then
		return
	end
	local rules = state.rules
	local leader = leaderOf(state)
	if state.phase == "OVERTIME" then
		if leader then
			endMatch(state, now, { kind = "win", team = leader, reason = "overtime" })
		end
		return
	end
	if leader and state.scores[leader] >= rules.CAPTURES_TO_WIN then
		endMatch(state, now, { kind = "win", team = leader, reason = "target" })
		return
	end
	if state.phase == "LAST_STAND" then
		if not leader then
			startOvertime(state, now) -- the trailing team equalised
		else
			-- ends the moment the leader's pumpkin stops being away (returning, home)
			local status = state.pumpkins[leader].status
			if status ~= "CARRIED" and status ~= "LOOSE" then
				endMatch(state, now, { kind = "win", team = leader, reason = "lastStand" })
			end
		end
	end
end

local function advanceClock(state: ObjectiveState, now: number)
	local rules = state.rules
	for _ = 1, 4 do
		if state.phase == "REGULATION" and now >= state.regulationEndsAt then
			local at = state.regulationEndsAt
			local leader, lead = leaderOf(state)
			if not leader then
				startOvertime(state, at)
			elseif lead >= 2 then
				endMatch(state, now, { kind = "win", team = leader, reason = "timer" })
			else
				local status = state.pumpkins[leader].status
				if rules.LAST_STAND.enabled and (status == "CARRIED" or status == "LOOSE") then
					setPhase(state, "LAST_STAND", at + rules.LAST_STAND.duration)
				else
					endMatch(state, now, { kind = "win", team = leader, reason = "timer" })
				end
			end
		elseif state.phase == "LAST_STAND" and now >= (state.phaseEndsAt or math.huge) then
			local leader = leaderOf(state)
			if leader then
				endMatch(state, now, { kind = "win", team = leader, reason = "lastStand" })
			else
				startOvertime(state, state.phaseEndsAt or now)
			end
		elseif state.phase == "OVERTIME" and now >= (state.phaseEndsAt or math.huge) then
			endMatch(state, now, { kind = "draw", reason = "overtime" })
		else
			return
		end
	end
end

-- Resolves everything reported since the last step in the documented fixed order.
function CaptureObjective.step(state: ObjectiveState, now: number)
	local queue = state.queue
	state.queue = {
		removed = {},
		hits = {},
		selfDrops = {},
		oob = {},
		throws = {},
		landed = {},
		grabs = {},
		moved = {},
		hearth = {},
	}
	state.now = math.max(state.now, now)
	now = state.now
	if state.phase == "ENDED" then
		return
	end

	-- 1. disconnects
	local removed: { [number]: boolean } = {}
	local gone: { UserReq } = queue.removed
	table.sort(gone, function(a, b)
		if a.userId ~= b.userId then
			return a.userId < b.userId
		end
		return a.n < b.n
	end)
	for _, req in gone do
		removed[req.userId] = true
		endPending(state, req.userId, "lost")
		local pumpkin = carrierPumpkin(state, req.userId)
		if pumpkin and pumpkin.status == "CARRIED" then
			goLoose(state, pumpkin, req.at, "disconnect", false)
			emit(state, "PumpkinDropped", {
				pumpkin = pumpkin.owner,
				carrier = req.userId,
				cause = "disconnect",
			})
		end
	end

	-- 2. hits, self-drops, out of bounds
	table.sort(queue.hits, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		if a.carrier ~= b.carrier then
			return a.carrier < b.carrier
		end
		if a.heavy ~= b.heavy then
			return a.heavy
		end
		if a.attacker ~= b.attacker then
			return a.attacker < b.attacker
		end
		return a.n < b.n
	end)
	for _, hit in queue.hits do
		resolveHit(state, hit)
	end
	table.sort(queue.selfDrops, function(a, b)
		if a.userId ~= b.userId then
			return a.userId < b.userId
		end
		return a.n < b.n
	end)
	for _, req in queue.selfDrops do
		local pumpkin = carrierPumpkin(state, req.userId)
		if pumpkin and pumpkin.status == "CARRIED" and not removed[req.userId] then
			goLoose(state, pumpkin, req.at, "self", false)
			emit(state, "PumpkinDropped", {
				pumpkin = pumpkin.owner,
				carrier = req.userId,
				cause = "self",
			})
		end
	end
	table.sort(queue.oob, function(a, b)
		if a.owner ~= b.owner then
			return a.owner < b.owner
		end
		return a.n < b.n
	end)
	for _, req in queue.oob do
		local pumpkin = state.pumpkins[req.owner]
		if pumpkin.status == "CARRIED" or pumpkin.status == "LOOSE" then
			startReturning(state, pumpkin, req.at, req.reason, nil)
		end
	end

	-- 3. throws, landings
	table.sort(queue.throws, function(a, b)
		if a.userId ~= b.userId then
			return a.userId < b.userId
		end
		return a.n < b.n
	end)
	for _, req in queue.throws do
		if not removed[req.userId] then
			resolveThrow(state, req)
		end
	end
	for _, req in queue.landed do
		local pumpkin = state.pumpkins[req.owner]
		if pumpkin.status == "LOOSE" then
			pumpkin.inFlight = false
		end
	end

	-- 4. grabs
	resolveGrabs(state, queue.grabs, removed)

	-- 5. moved reports
	table.sort(queue.moved, byN)
	for _, req in queue.moved do
		resolveMoved(state, req, now)
	end

	-- 6. timers
	resolveTimers(state, now)

	-- 7. zones
	resolveZones(state, now, queue.hearth, removed)

	-- 8. end conditions, then the clock
	resolveEnd(state, now)
	advanceClock(state, now)
	if state.phase == "LAST_STAND" or state.phase == "OVERTIME" then
		resolveEnd(state, now) -- a phase entered this step may already be decided
	end
end

---------------------------------------------------------------------------------------------
-- Exports (overloaded where the legacy shim shares a name)
---------------------------------------------------------------------------------------------

type NewFn =
	((rules: Rules, teamCount: number, now: number?) -> ObjectiveState)
	& ((teamCount: number) -> CaptureLegacy.ObjectiveState)
type GrabFn =
	((
		state: ObjectiveState,
		owner: TeamId,
		userId: number,
		userTeam: TeamId,
		now: number,
		how: GrabHow?,
		opts: GrabOpts?
	) -> (boolean, string?))
	& ((
		state: CaptureLegacy.ObjectiveState,
		owner: TeamId,
		userId: number,
		team: TeamId,
		rules: CaptureLegacy.Rules
	) -> (boolean, string?))
type DropFn =
	((state: ObjectiveState, userId: number, now: number) -> boolean)
	& ((
		state: CaptureLegacy.ObjectiveState,
		owner: TeamId,
		now: number,
		stoppedBy: number?
	) -> boolean)

CaptureObjective.new = (newImpl :: any) :: NewFn
CaptureObjective.grab = (grabImpl :: any) :: GrabFn
CaptureObjective.drop = (dropImpl :: any) :: DropFn
CaptureObjective.reachBase = CaptureLegacy.reachBase
CaptureObjective.autoReturn = CaptureLegacy.autoReturn
CaptureObjective.timeUp = CaptureLegacy.timeUp

return table.freeze(CaptureObjective)
