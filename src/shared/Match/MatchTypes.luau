--!strict
-- Match identity and lifecycle (docs/architecture/MODES_AND_MATCH_FLOW.md §2,
-- PLACE_AND_MATCH_ARCHITECTURE.md §4). The server owns every value here; clients only receive it.

-- Beginner matches are official Casual matches for rewards, played in the Beginner place.
export type MatchType = "Casual" | "Ranked" | "Custom"

export type Phase =
	"Waiting"
	| "Loadout"
	| "Locked"
	| "Loading"
	| "Intro"
	| "Countdown"
	| "Live"
	| "Ending"
	| "Outro"
	| "Podium"
	| "Scoreboard"
	| "Rewards"
	| "Closed"

export type JoinPolicy = "open" | "freshOnly" | "closed"

-- The cross-server match record (MemoryStore `match/<MatchId>`). Access codes never reach clients.
export type MatchRecord = {
	matchId: string,
	matchType: MatchType,
	mode: string,
	map: string,
	seasonId: string?,
	phase: Phase,
	players: number,
	capacity: number,
	joinPolicy: JoinPolicy,
	heartbeatAt: number,
}

local MatchTypes = {}

MatchTypes.PHASES = table.freeze({
	"Waiting",
	"Loadout",
	"Locked",
	"Loading",
	"Intro",
	"Countdown",
	"Live",
	"Ending",
	"Outro",
	"Podium",
	"Scoreboard",
	"Rewards",
	"Closed",
} :: { Phase })

local order: { [string]: number } = {}
for index, phase in MatchTypes.PHASES do
	order[phase] = index
end

-- Position in the match flow (Waiting = 1 … Closed = 13).
function MatchTypes.phaseIndex(phase: Phase): number
	return order[phase]
end

function MatchTypes.isMatchType(value: unknown): boolean
	return value == "Casual" or value == "Ranked" or value == "Custom"
end

-- Phases only move forward one step, except that any phase may jump to Closed (abort), and an
-- aborted pre-match lobby (Waiting/Loadout) may return to Waiting when players leave.
function MatchTypes.canTransition(from: Phase, to: Phase): boolean
	if to == "Closed" then
		return from ~= "Closed"
	end
	if to == "Waiting" then
		return from == "Loadout"
	end
	return order[to] == order[from] + 1
end

-- Gameplay input and scoring run only while Live.
function MatchTypes.isLive(phase: Phase): boolean
	return phase == "Live"
end

-- Who may join right now. Ranked never accepts random joiners (reconnects are handled separately).
function MatchTypes.acceptsJoiner(
	matchType: MatchType,
	phase: Phase,
	policy: JoinPolicy,
	players: number,
	capacity: number
): boolean
	if matchType == "Ranked" or policy == "closed" or players >= capacity then
		return false
	end
	if phase == "Waiting" or phase == "Loadout" then
		return true
	end
	return phase == "Live" and policy == "open"
end

-- MatchIds are generated on the server (HttpService:GenerateGUID in Roblox); this only checks
-- the shape of ids that come back from MemoryStore or teleport data.
function MatchTypes.isMatchId(value: unknown): boolean
	return typeof(value) == "string"
		and #value >= 8
		and #value <= 64
		and not string.find(value, "%s")
end

return table.freeze(MatchTypes)
