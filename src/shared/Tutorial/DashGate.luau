--!strict
-- The First Knock's inner gate (lesson 3, Dash): open until the player comes close, then it swings
-- shut faster than anyone can walk through it, so the Dash is how you get past. Pure and
-- server-driven (Tutorial/FirstKnockService steps it with the player's position; the collider is
-- solid only while "shut"); the client animates the leaves from the published phase and times.
--
--   open     armed: the player coming within TRIGGER starts it closing
--   closing  for closeTime(attempts) seconds; crossing the line now is a pass
--   shut     solid for SHUT_HOLD seconds (an attempt), then it reopens
--   opening  OPEN_TIME seconds; re-arms once the player backs off past REARM (or REARM_SECONDS)
--   held     after GIVE_UP_AFTER shut attempts the gate stays open (no softlock)
--
-- Forgiving by design: every failed try slows the next close, and a crossing at any moment the
-- leaves are not shut counts. Walking 12 studs takes 0.75 s; the first close takes 0.5 s, while a
-- Dash (70 studs/s for 0.18 s) covers 12.6 studs.

export type Phase = "open" | "closing" | "shut" | "opening" | "held"

export type State = {
	phase: Phase,
	changedAt: number,
	closesAt: number, -- closing: when it is shut
	opensAt: number, -- shut: when it starts opening; opening: when it is fully open
	armed: boolean,
	attempts: number, -- times it shut on the player
	passed: boolean,
}

-- What a step changed, for the presentation and the prompts.
export type Event = "closing" | "shut" | "opening" | "opened" | "passed" | "held"

local DashGate = {}

DashGate.TRIGGER = 12 -- studs in front of the line that start the close
DashGate.REARM = 15 -- backing off this far re-arms an opened gate
DashGate.REARM_SECONDS = 2.5 -- or this long after it opened
DashGate.BASE_CLOSE = 0.5 -- seconds, first try
DashGate.CLOSE_STEP = 0.25 -- slower by this much after each failed try
DashGate.MAX_CLOSE = 1.5
DashGate.SHUT_HOLD = 1.2
DashGate.OPEN_TIME = 0.6
DashGate.GIVE_UP_AFTER = 4 -- shut attempts before it simply stays open

function DashGate.new(now: number): State
	return {
		phase = "open",
		changedAt = now,
		closesAt = 0,
		opensAt = 0,
		armed = true,
		attempts = 0,
		passed = false,
	}
end

function DashGate.closeTime(attempts: number): number
	return math.min(DashGate.MAX_CLOSE, DashGate.BASE_CLOSE + DashGate.CLOSE_STEP * attempts)
end

-- The collider blocks only while shut.
function DashGate.solid(state: State): boolean
	return state.phase == "shut"
end

local function set(state: State, phase: Phase, now: number)
	state.phase = phase
	state.changedAt = now
end

-- One step. `before` is the player's distance in front of the gate line (negative once past it).
function DashGate.step(state: State, now: number, before: number): Event?
	if state.passed then
		return nil
	end
	if before < 0 and state.phase ~= "shut" then
		state.passed = true
		return "passed"
	end
	local phase = state.phase
	if phase == "held" then
		return nil
	elseif phase == "open" then
		if not state.armed then
			if before > DashGate.REARM or now - state.changedAt >= DashGate.REARM_SECONDS then
				state.armed = true
			end
			return nil
		end
		if before <= DashGate.TRIGGER then
			set(state, "closing", now)
			state.closesAt = now + DashGate.closeTime(state.attempts)
			return "closing"
		end
	elseif phase == "closing" then
		if now >= state.closesAt then
			set(state, "shut", now)
			state.attempts += 1
			state.opensAt = now + DashGate.SHUT_HOLD
			return "shut"
		end
	elseif phase == "shut" then
		if now >= state.opensAt then
			set(state, "opening", now)
			state.opensAt = now + DashGate.OPEN_TIME
			return "opening"
		end
	elseif phase == "opening" then
		if now >= state.opensAt then
			if state.attempts >= DashGate.GIVE_UP_AFTER then
				set(state, "held", now)
				return "held"
			end
			set(state, "open", now)
			state.armed = false
			return "opened"
		end
	end
	return nil
end

return table.freeze(DashGate)
