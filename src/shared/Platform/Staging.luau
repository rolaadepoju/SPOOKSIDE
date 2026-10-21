--!strict
-- The player-facing staging contract from pressing a Hub portal to leaving the results: one stage
-- at a time per player, pushed by the server on topic "staging" (Platform/StagingPublisher) and
-- rendered by the Figma loading, loadout, transition and results screens. Pure: the server derives
-- the stage from its own facts (queue state, admission, the match phase the match service
-- publishes); a client never reports one.
--
-- Flows (docs/architecture/MATCH_STAGING.md):
--   casualFresh           Hub → Current Game → teleport → arriving → loadoutSelect (Monster + Attack,
--                         timer) → locked → transition → playing → results → postMatch
--   casualJoinInProgress  Hub → Current Game → teleport → quickLoadout (saved or safe default,
--                         changeable once) → playing (safe spawn, no intro) → results → postMatch
--   ranked                Hub portal → searching → matchFound → teleport → arriving (expected
--                         roster loading) → loadoutSelect → locked → transition → playing →
--                         results → postMatch (Play Again | Return to Hub). Never join-in-progress.
--   custom                like casualFresh; join-in-progress only when the host allows it
--   beginner              the Beginner place's own match (no teleport in)

local MatchTypes = require(script.Parent.Parent.Match.MatchTypes)

export type Flow = "casualFresh" | "casualJoinInProgress" | "ranked" | "custom" | "beginner"

export type Stage =
	"idle"
	| "searching" -- Ranked queue
	| "matchFound" -- Ranked match reserved, about to teleport
	| "teleporting"
	| "arriving" -- on the Match server, waiting for players (Ranked: the expected roster)
	| "loadoutSelect"
	| "quickLoadout" -- joined after the lock: playing with the saved/default loadout
	| "locked"
	| "transition" -- loading transition, map intro, countdown
	| "playing"
	| "results" -- ending, outro, Top 3, scoreboard, rewards
	| "postMatch" -- choices: see `options`
	| "returning" -- teleporting back to the Hub

export type Option = "playAgain" | "returnHub" | "nextBeginner" | "changeMode" | "changeMap"

local Staging = {}

Staging.VERSION = 1
Staging.QUICK_LOADOUT_SECONDS = 8 -- TUNABLE: how long a joiner sees the quick loadout overlay

local TRANSITION: { [string]: boolean } = { Loading = true, Intro = true, Countdown = true }
local RESULTS: { [string]: boolean } =
	{ Ending = true, Outro = true, Podium = true, Scoreboard = true, Rewards = true }

-- The stage for a player on the match server. `joinedAfterLock`: admitted once loadouts were
-- already locked (join-in-progress); `sinceArrival`: seconds since they were admitted.
function Staging.matchStage(
	flow: Flow,
	phase: MatchTypes.Phase,
	joinedAfterLock: boolean,
	sinceArrival: number
): Stage
	if phase == "Waiting" then
		return "arriving"
	elseif phase == "Loadout" then
		return "loadoutSelect"
	elseif phase == "Closed" then
		return "postMatch"
	elseif RESULTS[phase] then
		return "results"
	end
	-- Locked → Live. A joiner after the lock skips the shared transition: quick loadout first.
	if joinedAfterLock and flow ~= "ranked" and sinceArrival < Staging.QUICK_LOADOUT_SECONDS then
		return "quickLoadout"
	end
	if phase == "Locked" then
		return if joinedAfterLock then "playing" else "locked"
	elseif TRANSITION[phase] then
		return if joinedAfterLock then "playing" else "transition"
	end
	return "playing"
end

-- Whether a player admitted in `phase` joined after the loadout lock.
function Staging.isAfterLock(phase: MatchTypes.Phase): boolean
	return MatchTypes.phaseIndex(phase) > MatchTypes.phaseIndex("Loadout")
end

function Staging.flowFor(matchType: MatchTypes.MatchType, joinInProgress: boolean): Flow
	if matchType == "Ranked" then
		return "ranked"
	elseif matchType == "Custom" then
		return "custom"
	end
	return if joinInProgress then "casualJoinInProgress" else "casualFresh"
end

-- What the post-match screen offers. Ranked: Play Again requeues straight from the Match server;
-- Casual and Custom return to the Hub (the next Current Game starts there).
function Staging.options(flow: Flow): { Option }
	if flow == "ranked" then
		return { "playAgain", "returnHub" }
	elseif flow == "beginner" then
		return { "nextBeginner" }
	end
	return { "returnHub" }
end

-- A Custom session's results (Shared/CustomGames/CustomLobby): the same lobby plays again. The
-- host may also change the mode or the map for the next round; everyone may go back on their own.
function Staging.customOptions(isHost: boolean): { Option }
	if isHost then
		return { "playAgain", "changeMode", "changeMap", "returnHub" }
	end
	return { "playAgain", "returnHub" }
end

-- Ready/timer policy for the loadout phase (seam for the match service): when every present
-- player has locked a choice, the remaining timer shrinks to `readyGrace` so nobody waits on an
-- idle clock; an AFK player never holds the lobby because the original deadline still applies.
function Staging.loadoutDeadline(
	phaseEndsAt: number,
	now: number,
	ready: number,
	present: number,
	readyGrace: number
): number
	if present > 0 and ready >= present then
		return math.min(phaseEndsAt, now + readyGrace)
	end
	return phaseEndsAt
end

return table.freeze(Staging)
