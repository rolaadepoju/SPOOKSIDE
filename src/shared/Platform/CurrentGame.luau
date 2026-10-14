--!strict
-- The Current Game contract (docs/architecture/HUB_HOSTED_CASUAL.md): what THIS Hub server's public
-- Casual round looks like to one player. The server builds it (Platform/HubCasualSession) and the
-- Hub's Current Game / Gate Ticket renders it. Everything here is semantic: states, admission,
-- actions and reason codes are stable ids; player-facing copy is chosen by the UI and may change
-- without touching gameplay.
--
-- Public Casual runs on the Hub server itself. No value here ever means "find another server".

local CurrentGame = {}

CurrentGame.VERSION = 1

-- A player's participation in this Hub server's Casual rotation (server-authoritative).
--   social     in the Hub, not taking part (default; never auto-enrolled)
--   queued     enrolled and waiting: for this round to reach its loadout, or for the next round
--   loadout    choosing a monster for this round
--   ready      pressed Ready
--   playing    in the gameplay region for this round (including a join-in-progress player)
--   postmatch  the round is over: results, rewards, then Play Next or Return to Hub
export type State = "social" | "queued" | "loadout" | "ready" | "playing" | "postmatch"

-- Whether a SOCIAL player pressing PLAY now joins this round.
--   open            the round is forming or choosing loadouts: PLAY enrolls
--   joinInProgress  the round has started and still admits joiners: PLAY joins it now
--   closing         too little Live time left to earn: PLAY queues for the next round
--   closed          results are showing, or this mode has no join-in-progress: next round
--   full            the round is at capacity: next round
--   unavailable     no Casual round runs on this server right now
export type Admission = "open" | "joinInProgress" | "closing" | "closed" | "full" | "unavailable"

-- What the Current Game button means for this player (the UI picks the words).
export type Action =
	"play" -- join the forming round
	| "joinNow" -- join the round in progress
	| "nextGame" -- PLAY queues for the next round
	| "closing" -- the round is closing; PLAY queues for the next round
	| "youreIn" -- already enrolled (this round, or the next one when `queuedNext`)
	| "live" -- in the match or its results right now
	| "unavailable"

-- Why PLAY queued for the next round instead of joining now (never a silent failure).
CurrentGame.REASONS = table.freeze({
	ROUND_ENDING = "ROUND_ENDING", -- the round is in its results
	ROUND_CLOSING = "ROUND_CLOSING", -- past the join-in-progress cut-off
	ROUND_FULL = "ROUND_FULL",
	JOIN_CLOSED = "JOIN_CLOSED", -- this mode does not take join-in-progress players
	CASUAL_UNAVAILABLE = "CASUAL_UNAVAILABLE",
})

export type View = {
	v: number,
	matchId: string?,
	modeId: string?,
	mapId: string?,
	phase: string?,
	endsAt: number?, -- server time (workspace:GetServerTimeNow) the phase ends, where it counts down
	participants: number,
	capacity: number,
	minPlayers: number,
	admission: Admission,
	state: State,
	queuedNext: boolean,
	ready: boolean,
	action: Action,
	reason: string?,
	decideBy: number?, -- postmatch: server time the automatic return to the Hub happens
}

local IN_GAME: { [string]: boolean } = { playing = true, postmatch = true }
local ENROLLED: { [string]: boolean } =
	{ queued = true, loadout = true, ready = true, playing = true, postmatch = true }

-- In the gameplay region (gameplay body, match HUD and cinematics).
function CurrentGame.inGame(state: State?): boolean
	return state ~= nil and IN_GAME[state] == true
end

-- Taking part in the rotation in any way.
function CurrentGame.enrolled(state: State?): boolean
	return state ~= nil and ENROLLED[state] == true
end

-- The button meaning for `state` given the round's admission.
function CurrentGame.action(state: State, admission: Admission): Action
	if state == "playing" or state == "postmatch" then
		return "live"
	elseif state ~= "social" then
		return "youreIn"
	elseif admission == "open" then
		return "play"
	elseif admission == "joinInProgress" then
		return "joinNow"
	elseif admission == "closing" then
		return "closing"
	elseif admission == "unavailable" then
		return "unavailable"
	end
	return "nextGame"
end

return table.freeze(CurrentGame)
