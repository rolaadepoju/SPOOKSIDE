--!strict
-- The Capture the Pumpkin results (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §7 Outro): the team
-- outcome banner, the team scores and each player's capture / return / stop counts, from the
-- published `MatchState.Results` (ResultsViews.topThree / scoreboard / teamOutcome). Pure.
--
-- Honest by construction: a WIN names the team the rules named, a DRAW names nobody and never shows
-- a "winner"; when the published result carries no team outcome (an older server, a Keep round) the
-- view says nothing about a winner instead of guessing from the board. Keep results pass through
-- untouched: `isCapture` is false and the Top Keepers / scoreboard stay as they are.
--
-- The outcome is read from `results.teamOutcome` (the server's ResultsViews.teamOutcome); while the
-- Results JSON does not carry it, the final `Capture` snapshot (phase ENDED, with its outcome and
-- scores) is the fallback, so the banner is right either way.

local CaptureTeamView = require(script.Parent.CaptureTeamView)

local CaptureResultsView = {}

export type Tone = string -- won | lost | draw | neutral

export type Banner = {
	kind: string, -- win | draw
	team: number?, -- the winning team (win only)
	word: string, -- "MOON WINS" / "DRAW"
	line: string, -- "Your team won" / "Neither team won"
	reason: string?, -- "Three captures", "Time ran out"...
	tone: Tone,
}

export type ScoreLine = {
	mine: number,
	theirs: number,
	mineTeam: number,
	theirTeam: number,
	text: string, -- "MOON 2 – 1 BONE", my side first
}

export type PlayerStats = {
	team: number,
	captures: number,
	returns: number,
	stops: number,
	hasStats: boolean,
}

export type View = {
	isCapture: boolean,
	banner: Banner?,
	score: ScoreLine?,
	stats: { [number]: PlayerStats }, -- by user id
}

local REASONS: { [string]: string } = {
	target = "Three captures",
	timer = "Time ran out",
	lastStand = "Last Stand held",
	overtime = "Sudden Death",
}

local function keyed(map: any, key: number): any
	if type(map) ~= "table" then
		return nil
	end
	local value = map[key]
	if value == nil then
		value = map[tostring(key)]
	end
	return value
end

local function numberOr(value: any, fallback: number): number
	return if type(value) == "number" then value else fallback
end

-- The team outcome: the published one, else the final Capture snapshot's.
local function outcomeOf(results: any, snapshot: any): (any, any)
	if type(results) == "table" and type(results.teamOutcome) == "table" then
		local outcome = results.teamOutcome
		if outcome.kind == "win" or outcome.kind == "draw" then
			return outcome, outcome.scores
		end
	end
	if
		type(snapshot) == "table"
		and snapshot.phase == "ENDED"
		and type(snapshot.outcome) == "table"
		and (snapshot.outcome.kind == "win" or snapshot.outcome.kind == "draw")
	then
		return snapshot.outcome, snapshot.scores
	end
	return nil, nil
end

-- True when the published result is a team-mode result.
function CaptureResultsView.isCapture(results: any, snapshot: any): boolean
	if type(results) == "table" then
		if results.mode == "capture_the_pumpkin" or type(results.teamOutcome) == "table" then
			return true
		end
		local board = results.board
		if type(board) == "table" then
			for _, row in board do
				if type(row) == "table" and CaptureTeamView.isTeam(row.team) then
					return true
				end
			end
		end
	end
	return type(snapshot) == "table" and snapshot.phase == "ENDED"
end

-- `results` is the decoded MatchState.Results, `snapshot` the decoded final MatchState.Capture
-- (either may be nil), `myTeam` the local player's team (0: none).
function CaptureResultsView.build(results: any, snapshot: any, myTeam: number): View
	local capture = CaptureResultsView.isCapture(results, snapshot)
	local view: View = { isCapture = capture, banner = nil, score = nil, stats = {} }
	if not capture then
		return view
	end
	local shown = if CaptureTeamView.isTeam(myTeam) then myTeam else 1
	local other = CaptureTeamView.other(shown)
	local outcome, scores = outcomeOf(results, snapshot)
	if outcome then
		local mine = numberOr(keyed(scores, shown), 0)
		local theirs = numberOr(keyed(scores, other), 0)
		local kitMine, kitTheirs = CaptureTeamView.kit(shown), CaptureTeamView.kit(other)
		view.score = {
			mine = mine,
			theirs = theirs,
			mineTeam = shown,
			theirTeam = other,
			text = string.format(
				"%s %d – %d %s",
				if kitMine then kitMine.word else "—",
				mine,
				theirs,
				if kitTheirs then kitTheirs.word else "—"
			),
		}
		local reason = if type(outcome.reason) == "string" then REASONS[outcome.reason] else nil
		if outcome.kind == "win" and CaptureTeamView.isTeam(outcome.team) then
			local kit = CaptureTeamView.kit(outcome.team) :: CaptureTeamView.Kit
			local mineTeam = CaptureTeamView.isTeam(myTeam)
			view.banner = {
				kind = "win",
				team = outcome.team,
				word = kit.word .. " WINS",
				line = if not mineTeam
					then kit.name .. " won"
					elseif outcome.team == myTeam then "Your team won"
					else "Your team lost",
				reason = reason,
				tone = if not mineTeam
					then "neutral"
					elseif outcome.team == myTeam then "won"
					else "lost",
			}
		elseif outcome.kind == "draw" then
			-- A draw is a draw: nobody wins it, whatever the individual scores say.
			view.banner = {
				kind = "draw",
				team = nil,
				word = "DRAW",
				line = "Neither team won",
				reason = reason,
				tone = "draw",
			}
		end
	end
	local board = if type(results) == "table" then results.board else nil
	if type(board) == "table" then
		for _, row in board do
			if type(row) == "table" and type(row.userId) == "number" then
				view.stats[row.userId] = {
					team = numberOr(row.team, 0),
					captures = numberOr(row.captures, 0),
					returns = numberOr(row.returns, 0),
					stops = numberOr(row.carrierStops, 0),
					hasStats = row.captures ~= nil,
				}
			end
		end
	end
	return view
end

-- The compact "C 1 · R 2 · S 0" stat line under a name, or nil when the row has no counters.
function CaptureResultsView.statLine(stats: PlayerStats?): string?
	if not stats or not stats.hasStats then
		return nil
	end
	return string.format(
		"Caps %d · Returns %d · Stops %d",
		stats.captures,
		stats.returns,
		stats.stops
	)
end

return table.freeze(CaptureResultsView)
