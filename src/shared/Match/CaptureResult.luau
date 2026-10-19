--!strict
-- Builds the frozen MatchResult for a Capture the Pumpkin round from the server's own state: the
-- roster (team, monster, attendance) and the Capture rules' result (Modes/CaptureObjective.result:
-- team scores, the outcome and per-player credit) plus the adapter's activity counters
-- (Gameplay/CaptureRules: grabs, throws, impacts, seconds carried). Pure; nothing from a client.
--
-- Team wins are never inferred from individual possession placement: the outcome comes from the
-- rules. Placement keeps MatchResult's strict order (Ranked and rewards need one), but:
--   * a WIN puts the winning team first (TeamResult.place); every winner gets the win bonus
--     (MatchRewards reads `teamOutcome`);
--   * a DRAW never favours a team id: everyone is ordered by their own score only, and nobody
--     gets a win bonus.
-- Individual score = captures 5, returns 2, steals 2, carrier stops 2, interceptions 2, assists 1
-- (CAPTURE_DESIGN §6 proposal, credit already filtered by the rules' anti-farm gates).

local Attendance = require(script.Parent.Attendance)
local MatchResult = require(script.Parent.MatchResult)
local MatchTypes = require(script.Parent.MatchTypes)
local Participation = require(script.Parent.Participation)
local TeamResult = require(script.Parent.Parent.Modes.TeamResult)

export type RosterEntry = {
	userId: number,
	actorId: number,
	monster: string,
	attack: string,
	team: number?,
	joinedAt: number,
	leftAt: number?,
	priorSeconds: number?,
	status: Attendance.Status?,
}

export type Activity = {
	grabs: number,
	throws: number,
	impacts: number,
	abilityUses: number,
	carrySeconds: number,
	longestCarry: number,
}

export type Outcome = { kind: "win" | "draw", team: number?, reason: string? }

export type Input = {
	matchId: string,
	matchType: MatchTypes.MatchType,
	beginner: boolean,
	map: string,
	seasonId: string?,
	startedAt: number,
	endedAt: number,
	completion: MatchResult.Completion,
	roster: { RosterEntry },
	outcome: Outcome?,
	scores: { [number]: number },
	credit: { [number]: { [string]: number } }, -- CaptureObjective.result().modeStats
	activity: { [number]: Activity }, -- by actor id
}

local CaptureResult = {}

CaptureResult.POINTS = table.freeze({
	captures = 5,
	returns = 2,
	steals = 2,
	carrierStops = 2,
	interceptions = 2,
	assists = 1,
})

local CREDIT_KEYS = { "captures", "returns", "steals", "carrierStops", "assists", "interceptions" }

local NO_ACTIVITY: Activity = table.freeze({
	grabs = 0,
	throws = 0,
	impacts = 0,
	abilityUses = 0,
	carrySeconds = 0,
	longestCarry = 0,
})

function CaptureResult.build(input: Input): MatchResult.Result
	local matchSeconds = math.max(0, input.endedAt - input.startedAt)
	local rows = {}
	for _, member in input.roster do
		local credit = input.credit[member.userId] or {}
		local activity = input.activity[member.actorId] or NO_ACTIVITY
		local modeStats: { [string]: number } = {
			impacts = activity.impacts,
			abilityUses = activity.abilityUses,
		}
		local score = 0
		for _, key in CREDIT_KEYS do
			local value = credit[key] or 0
			modeStats[key] = value
			score += value * (CaptureResult.POINTS :: any)[key]
		end
		local played = Attendance.playedSeconds(member, input.startedAt, input.endedAt)
		local participation: MatchResult.Participation = Participation.evaluate({
			playedSeconds = played,
			grabs = activity.grabs,
			possession = activity.carrySeconds,
			steals = modeStats.steals,
			forcedDrops = modeStats.carrierStops,
			throws = activity.throws,
			impacts = activity.impacts,
		}, matchSeconds)
		table.insert(rows, {
			userId = member.userId,
			placement = 0,
			score = score,
			team = member.team or 0,
			monster = member.monster,
			attack = member.attack,
			playedSeconds = played,
			possession = math.floor(activity.carrySeconds * 10 + 0.5) / 10,
			longestPossession = math.floor(activity.longestCarry * 10 + 0.5) / 10,
			grabs = activity.grabs,
			steals = modeStats.steals,
			recoveries = modeStats.returns + modeStats.interceptions,
			forcedDrops = modeStats.carrierStops,
			chargedThrows = 0,
			bursts = 0,
			modeStats = modeStats,
			participation = participation,
			participated = participation == "active",
			finished = if member.status then member.status == "finished" else member.leftAt == nil,
		})
	end
	local outcome = input.outcome
	local placed: { MatchResult.Entry }
	if outcome and outcome.kind == "win" and outcome.team then
		-- The winning team first, whatever the score map says (a Last Stand or overtime win).
		local order: { [number]: number } = table.clone(input.scores)
		order[outcome.team] = math.huge
		placed = TeamResult.place(rows :: any, order) :: any
	else
		-- A draw (or no outcome): no team is ranked above the other.
		placed = MatchResult.place(rows :: any)
	end
	return MatchResult.freeze({
		matchId = input.matchId,
		matchType = input.matchType,
		beginner = input.beginner,
		mode = "capture_the_pumpkin",
		map = input.map,
		seasonId = input.seasonId,
		startedAt = input.startedAt,
		endedAt = input.endedAt,
		completion = input.completion,
		entries = placed,
		teamOutcome = {
			kind = if outcome then outcome.kind else "draw",
			team = if outcome and outcome.kind == "win" then outcome.team else nil,
			scores = table.clone(input.scores),
		},
	})
end

return table.freeze(CaptureResult)
