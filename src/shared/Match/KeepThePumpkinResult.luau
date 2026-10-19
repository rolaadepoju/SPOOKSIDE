--!strict
-- Builds the frozen MatchResult for a Keep the Pumpkin match from the server's own state: the
-- roster the match layer kept (who played which monster and attack, when they joined or left) and
-- the PossessionTracker the gameplay rules filled (Gameplay/KeepThePumpkinRules). Pure; nothing
-- here comes from a client.

local PossessionTracker = require(script.Parent.Parent.Pumpkin.PossessionTracker)
local Attendance = require(script.Parent.Attendance)
local MatchResult = require(script.Parent.MatchResult)
local MatchTypes = require(script.Parent.MatchTypes)
local Participation = require(script.Parent.Participation)

export type RosterEntry = {
	userId: number,
	actorId: number, -- the gameplay actor id the tracker keys on
	monster: string,
	attack: string,
	team: number?,
	joinedAt: number,
	leftAt: number?, -- set when the player left before the end
	priorSeconds: number?, -- play time from earlier stints (reconnects), Match/Attendance
	-- Final attendance (Match/Attendance). Nil: finished unless `leftAt` is set.
	status: Attendance.Status?,
}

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
	tracker: PossessionTracker.State,
}

local KeepThePumpkinResult = {}

function KeepThePumpkinResult.build(input: Input): MatchResult.Result
	PossessionTracker.finish(input.tracker, input.endedAt)
	local matchSeconds = math.max(0, input.endedAt - input.startedAt)
	local entries: { MatchResult.Entry } = {}
	for _, member in input.roster do
		local stats = input.tracker.players[member.actorId]
			or PossessionTracker.stats(PossessionTracker.new(), member.actorId)
		local played = Attendance.playedSeconds(member, input.startedAt, input.endedAt)
		local participation: MatchResult.Participation = Participation.evaluate({
			playedSeconds = played,
			grabs = stats.grabs,
			possession = stats.possession,
			steals = stats.steals,
			forcedDrops = stats.forcedDrops,
			throws = stats.throws,
			impacts = stats.impacts,
		}, matchSeconds)
		table.insert(entries, {
			userId = member.userId,
			placement = 0,
			score = math.floor(stats.score * 10 + 0.5) / 10,
			team = member.team or 0,
			monster = member.monster,
			attack = member.attack,
			playedSeconds = played,
			possession = stats.possession,
			longestPossession = stats.longestPossession,
			grabs = stats.grabs,
			steals = stats.steals,
			recoveries = stats.recoveries,
			forcedDrops = stats.forcedDrops,
			chargedThrows = stats.chargedThrows,
			bursts = stats.bursts,
			modeStats = {
				impacts = stats.impacts,
				abilityUses = stats.abilityUses,
			} :: { [string]: number },
			participation = participation,
			participated = participation == "active",
			finished = if member.status then member.status == "finished" else member.leftAt == nil,
		})
	end
	return MatchResult.freeze({
		matchId = input.matchId,
		matchType = input.matchType,
		beginner = input.beginner,
		mode = "keep_the_pumpkin",
		map = input.map,
		seasonId = input.seasonId,
		startedAt = input.startedAt,
		endedAt = input.endedAt,
		completion = input.completion,
		entries = MatchResult.place(entries),
	})
end

return table.freeze(KeepThePumpkinResult)
