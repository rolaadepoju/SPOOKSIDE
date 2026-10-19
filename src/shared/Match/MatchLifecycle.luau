--!strict
-- The server's match clock (MODES_AND_MATCH_FLOW.md §2, PRESENTATION_ARCHITECTURE.md §7). Pure:
-- the match service calls `advance` with the server time and the facts it knows; the lifecycle
-- returns the transitions to apply and the presentation cues to publish.
--
-- Presentation never gates gameplay: phases advance on server time alone, never on client
-- acknowledgements, so a client that fails to play an intro or outro cannot stall the match. The
-- result is frozen and settled on entering Ending, before any outro or reward screen plays.

local MatchTypes = require(script.Parent.MatchTypes)

type Phase = MatchTypes.Phase

export type Durations = { [string]: number } -- seconds per timed phase

export type State = {
	matchType: MatchTypes.MatchType,
	phase: Phase,
	phaseEndsAt: number, -- server time; math.huge while waiting on a condition
	startedAt: number?, -- when Live began
	endedAt: number?, -- when Live ended
	closedAt: number?, -- when Closed began
	completion: ("scoreTarget" | "timer" | "aborted")?,
	durations: Durations,
	soloSince: number?, -- Casual: when a lone player began waiting (the solo start clock)
}

-- What the match service knows this tick.
export type Facts = {
	players: number,
	minPlayers: number,
	allLoaded: boolean, -- Ranked: every expected player has loaded
	scoreTargetReached: boolean,
	-- Casual only: a lone player may start after SOLO_WAIT_SECONDS. The round is then a practice
	-- round unless a second player finishes it as an active participant (Match/Eligibility).
	soloStart: boolean?,
}

export type Transition = {
	from: Phase,
	to: Phase,
	at: number,
	cue: string?, -- presentation cue to publish (nil = none)
	settle: boolean, -- true exactly once: freeze the result and commit rewards now
}

local DEFAULT_DURATIONS: Durations = table.freeze({
	Loadout = 20,
	Locked = 1,
	Loading = 4,
	Intro = 8,
	Countdown = 3,
	Live = 240,
	Ending = 1,
	Outro = 5,
	Podium = 7,
	Scoreboard = 6,
	Rewards = 8,
	RankedLoadTimeout = 30,
})

-- Presentation cue published when a phase begins (PRESENTATION_ARCHITECTURE.md §2).
local CUES: { [string]: string } = {
	Loadout = "LoadoutSelect",
	Loading = "LoadingTransition",
	Intro = "MapIntro",
	Countdown = "Countdown",
	Live = "MatchStart",
	Ending = "MatchEnding",
	Outro = "MapOutro",
	Podium = "TopThree",
	Scoreboard = "Scoreboard",
	Rewards = "Rewards",
	Closed = "ReturnOrRequeue",
}

local MatchLifecycle = {}

MatchLifecycle.DEFAULT_DURATIONS = DEFAULT_DURATIONS
MatchLifecycle.CUES = table.freeze(CUES)
-- How long a lone Casual player waits for company before the round starts solo. TUNABLE.
MatchLifecycle.SOLO_WAIT_SECONDS = 20

-- Whether a Casual round below its minimum may start with the players it has.
local function soloAllowed(state: State, facts: Facts): boolean
	return facts.soloStart == true and state.matchType == "Casual" and facts.players >= 1
end

function MatchLifecycle.new(
	matchType: MatchTypes.MatchType,
	now: number,
	durations: Durations?
): State
	local merged = table.clone(DEFAULT_DURATIONS)
	local overrides: Durations = durations or {}
	for key, value in overrides do
		merged[key] = value
	end
	return {
		matchType = matchType,
		phase = "Waiting",
		phaseEndsAt = if matchType == "Ranked" then now + merged.RankedLoadTimeout else math.huge,
		startedAt = nil,
		endedAt = nil,
		completion = nil,
		durations = merged,
	}
end

local function enter(state: State, to: Phase, now: number, out: { Transition }, settle: boolean?)
	assert(MatchTypes.canTransition(state.phase, to), state.phase .. " -> " .. to)
	table.insert(
		out,
		{ from = state.phase, to = to, at = now, cue = CUES[to], settle = settle == true }
	)
	state.phase = to
	local duration = state.durations[to]
	state.phaseEndsAt = if duration then now + duration else math.huge
	if to == "Live" then
		state.startedAt = now
	elseif to == "Closed" then
		state.closedAt = now
	end
end

-- Ends the match early (server shutdown, everyone left). Settles nothing official.
function MatchLifecycle.abort(state: State, now: number): { Transition }
	local out = {}
	if state.phase ~= "Closed" then
		state.completion = "aborted"
		state.endedAt = state.endedAt or now
		enter(state, "Closed", now, out)
	end
	return out
end

-- Advances as far as server time and facts allow. Returns the transitions in order.
function MatchLifecycle.advance(state: State, now: number, facts: Facts): { Transition }
	local out: { Transition } = {}
	for _ = 1, 16 do -- bounded: at most one pass per phase
		local phase = state.phase
		if phase == "Waiting" then
			local enough = facts.players >= facts.minPlayers
			if not enough and soloAllowed(state, facts) then
				-- Alone: a short wait for company (published as the round's countdown), then go.
				if state.soloSince == nil then
					state.soloSince = now
					state.phaseEndsAt = now + MatchLifecycle.SOLO_WAIT_SECONDS
				end
				enough = now >= (state.soloSince :: number) + MatchLifecycle.SOLO_WAIT_SECONDS
			elseif not enough and state.soloSince ~= nil then
				state.soloSince = nil -- the lone player left: the clock starts over with the next
				state.phaseEndsAt = math.huge
			end
			local ready = enough
				and (state.matchType ~= "Ranked" or facts.allLoaded or now >= state.phaseEndsAt)
			if not ready then
				if state.matchType == "Ranked" and now >= state.phaseEndsAt then
					-- Load timeout with too few players: the match cannot start.
					for _, t in MatchLifecycle.abort(state, now) do
						table.insert(out, t)
					end
				end
				break
			end
			state.soloSince = nil
			enter(state, "Loadout", now, out)
		elseif
			phase == "Loadout"
			and facts.players < facts.minPlayers
			and state.matchType ~= "Ranked"
			and not soloAllowed(state, facts)
		then
			enter(state, "Waiting", now, out) -- Casual/Custom lobby emptied before the lock
			state.phaseEndsAt = math.huge
			break
		elseif phase == "Live" and facts.scoreTargetReached then
			state.completion = "scoreTarget"
			state.endedAt = now
			enter(state, "Ending", now, out, true)
		elseif now >= state.phaseEndsAt then
			if phase == "Live" then
				state.completion = "timer"
				state.endedAt = now
				enter(state, "Ending", now, out, true)
			elseif phase == "Rewards" then
				enter(state, "Closed", now, out)
				break
			else
				local index = table.find(MatchTypes.PHASES, phase) :: number
				enter(state, MatchTypes.PHASES[index + 1], now, out)
			end
		else
			break
		end
	end
	return out
end

-- Presentation for a player joining mid-match (Casual): no intro cinematic, a short personal
-- transition and an optional overlay; before Live the joiner takes the normal fresh-match path.
function MatchLifecycle.joinCues(state: State): { string }
	if state.phase == "Live" then
		return { "JoinTransition", "JoinInProgressOverlay" }
	elseif state.phase == "Waiting" or state.phase == "Loadout" then
		return { "LoadoutSelect" }
	end
	return {}
end

return table.freeze(MatchLifecycle)
