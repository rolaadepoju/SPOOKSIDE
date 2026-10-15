--!strict
-- Which match-lifecycle sounds the published MatchState asks for (Match/MatchLifecycle cues,
-- Phase, PhaseEndsAt, Ready, Present). Pure: the client (Audio/GameAudio) samples the state and
-- plays the named cues (Audio/SoundRegistry).
--
-- Timer beats (the loadout's last 5 s, the 3 / 2 / 1 countdown, the final 30 / 10 s) are derived
-- from the server deadline: a beat plays when the remaining time crosses its mark between two
-- samples. The first sample never plays (joining mid-countdown is silent), and
-- when one step crosses several marks (a hitch, a snap forward) only the latest one plays, so
-- nothing is ever replayed in a burst.

local MatchAudioCues = {}

-- MatchLifecycle.CUES -> sound cue. "Countdown" has none: its 3 / 2 / 1 come from the timer.
local BY_CUE: { [string]: string } = {
	LoadoutSelect = "Match_LoadoutOpen",
	MatchStart = "Match_LiveStart",
	MatchEnding = "Match_End",
	TopThree = "Match_Top3",
	Scoreboard = "Match_Scoreboard",
	Rewards = "Match_Rewards",
	ReturnOrRequeue = "Match_Return",
}
MatchAudioCues.BY_CUE = table.freeze(BY_CUE)

type Mark = { at: number, cue: string }

local COUNTDOWN: { Mark } = {
	{ at = 3, cue = "Match_Countdown3" },
	{ at = 2, cue = "Match_Countdown2" },
	{ at = 1, cue = "Match_Countdown1" },
}

-- The loadout timer's last seconds (UI timer ticks; the final second has its own beat).
local LOADOUT: { Mark } = {
	{ at = 5, cue = "Match_LoadoutTick" },
	{ at = 4, cue = "Match_LoadoutTick" },
	{ at = 3, cue = "Match_LoadoutTick" },
	{ at = 2, cue = "Match_LoadoutTick" },
	{ at = 1, cue = "Match_LoadoutFinal" },
}

local LIVE: { Mark } = { { at = 30, cue = "Match_Final30" }, { at = 10, cue = "Match_Final10" } }
for second = 9, 1, -1 do
	table.insert(LIVE, { at = second, cue = "Match_Final10Tick" })
end

function MatchAudioCues.forCue(cue: any): string?
	return if typeof(cue) == "string" then BY_CUE[cue] else nil
end

-- The timer beat for `phase` when the remaining seconds go from `before` to `after`, or nil.
function MatchAudioCues.timer(phase: any, before: number?, after: number): string?
	if before == nil or after >= before then
		return nil
	end
	local marks: { Mark }? = if phase == "Countdown"
		then COUNTDOWN
		elseif phase == "Live" then LIVE
		elseif phase == "Loadout" then LOADOUT
		else nil
	if not marks then
		return nil
	end
	local latest: string? = nil
	for _, mark in marks do
		if before > mark.at and after <= mark.at then
			latest = mark.cue -- marks run high to low: the last match is the latest crossing
		end
	end
	return latest
end

-- The sound for a live phase change (nil = none): a new round's intermission (back to Waiting).
function MatchAudioCues.forPhase(before: any, after: any): string?
	if after == "Waiting" and typeof(before) == "string" and before ~= "Waiting" then
		return "Match_Intermission"
	end
	return nil
end

-- Which phases run a timer with beats (GameAudio samples PhaseEndsAt in these).
MatchAudioCues.TIMED = table.freeze({ Loadout = true, Countdown = true, Live = true })

-- Everyone present is ready during loadout (fires once per rising edge).
function MatchAudioCues.allReady(phase: any, ready: any, present: any): boolean
	return phase == "Loadout"
		and typeof(ready) == "number"
		and typeof(present) == "number"
		and present > 0
		and ready >= present
end

return table.freeze(MatchAudioCues)
