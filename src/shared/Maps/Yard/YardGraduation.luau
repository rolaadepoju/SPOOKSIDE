--!strict
-- The Yard's graduation beat (docs/architecture/THE_YARD.md §5). Pure and per player. A player who
-- reached Level 5 finishes their round (results and rewards included); only once the round is over
-- does the platform ask the Yard to release them (Platform/BeginnerRuntime.tick →
-- Ports.BeginnerYard.release). The first ask begins THEIR beat: the bell, every door lit, the
-- candles waking toward the exit, then the Graduation Gate opening for them alone. They are
-- released (and the platform sends them to the Hub through the existing graduation path) when they
-- walk through the open gate, or when the beat times out. Everyone else keeps playing.
--
--   begin ──OPEN_DELAY──▶ gate open ──walk through──▶ released
--                             └───────TIMEOUT (from begin)──▶ released
--
-- A round that starts (any in-play phase) cancels a beat that has not released yet: graduation
-- never happens mid-round, and the next round's end begins it again from the top.

local YardGraduation = {}

YardGraduation.OPEN_DELAY = 1.8 -- seconds: the bell, the doors and the candles before the gate
YardGraduation.TIMEOUT = 14 -- seconds from the beginning: well inside the 20 s gap between rounds
YardGraduation.LINE = "THE TOWN IS WAITING."

export type Beat = {
	startedAt: number,
	openAt: number,
	leaveBy: number,
	crossed: boolean,
	released: boolean,
}

export type State = { beats: { [number]: Beat } }

-- What the graduating player's client presents (PlayerGui.SpkData.YardGraduation). Server times.
export type View = {
	stage: "none" | "waking" | "open" | "leaving",
	startedAt: number?,
	openAt: number?,
	leaveBy: number?,
	line: string?,
}

-- Phases in which no round is in play: the gap between rounds (or before the first).
local OUTSIDE: { [string]: boolean } = { Waiting = true, Closed = true }

function YardGraduation.new(): State
	return { beats = {} }
end

function YardGraduation.outsideRound(phase: string?): boolean
	return phase == nil or OUTSIDE[phase] == true
end

-- Called while a player is graduation pending. Begins their beat on the first call outside a
-- round; true once they may leave (walked through the open gate, or timed out). Never true while
-- a round is in play: a running round cancels any unreleased beat.
function YardGraduation.release(state: State, userId: number, phase: string?, now: number): boolean
	return YardGraduation.releaseFor(state, userId, not YardGraduation.outsideRound(phase), now)
end

-- The same, from the player's own participation (THE YARD as a social space, §2): `inRound` is
-- true while THIS player takes part in a round (queued, choosing, playing or on its results).
-- Other players' rounds never hold a graduate: they walk out of the social Yard.
function YardGraduation.releaseFor(
	state: State,
	userId: number,
	inRound: boolean,
	now: number
): boolean
	local beat = state.beats[userId]
	if inRound then
		if beat and not beat.released then
			state.beats[userId] = nil
		end
		return false
	end
	if not beat then
		state.beats[userId] = {
			startedAt = now,
			openAt = now + YardGraduation.OPEN_DELAY,
			leaveBy = now + YardGraduation.TIMEOUT,
			crossed = false,
			released = false,
		}
		return false
	end
	if beat.released then
		return true
	end
	if (beat.crossed and now >= beat.openAt) or now >= beat.leaveBy then
		beat.released = true
		return true
	end
	return false
end

-- The player stepped into the gate's threshold. Counts only once THEIR gate is open.
function YardGraduation.cross(state: State, userId: number, now: number): boolean
	local beat = state.beats[userId]
	if not beat or beat.released or now < beat.openAt then
		return false
	end
	beat.crossed = true
	return true
end

-- Whether the player's gate is open for them now (their client lets them through).
function YardGraduation.gateOpen(state: State, userId: number, now: number): boolean
	local beat = state.beats[userId]
	return beat ~= nil and now >= beat.openAt
end

-- A round began: every unreleased beat is cancelled (it begins again after that round).
function YardGraduation.roundStarted(state: State)
	for userId, beat in state.beats do
		if not beat.released then
			state.beats[userId] = nil
		end
	end
end

function YardGraduation.leave(state: State, userId: number)
	state.beats[userId] = nil
end

function YardGraduation.view(state: State, userId: number, now: number): View
	local beat = state.beats[userId]
	if not beat then
		return { stage = "none" }
	end
	local stage: "waking" | "open" | "leaving" = if beat.released or beat.crossed
		then "leaving"
		elseif now >= beat.openAt then "open"
		else "waking"
	return {
		stage = stage,
		startedAt = beat.startedAt,
		openAt = beat.openAt,
		leaveBy = beat.leaveBy,
		line = YardGraduation.LINE,
	}
end

return table.freeze(YardGraduation)
