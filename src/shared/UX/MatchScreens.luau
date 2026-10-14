--!strict
-- Which player-slice screen a client shows on a place that runs a match (a Match server or the
-- Beginner place), and what the post-match decision offers. Derived only from server facts the
-- client already receives: `ReplicatedStorage.MatchState` (`Phase`, `Completion`), the `staging`
-- push on configured Match servers (Platform/StagingPublisher), and the graduation push.
-- Screen ids are the ones in docs/ux/overnight-player-slice (SCREENS_2 and SCREENS_3).
--
-- Pure: it decides nothing the server owns. A local skip can move a player's results view
-- ahead, but never past Rewards before the server reaches `Closed`, because the server only
-- accepts post-match choices then.

local Shared = script.Parent.Parent
local MatchTypes = require(Shared.Match.MatchTypes)
local Staging = require(Shared.Platform.Staging)

local MatchScreens = {}

export type Place = "match" | "beginner"

export type ScreenId =
	"LS-01" -- Monster + Attack select (also while Waiting)
	| "JIP-01" -- quick loadout for a joiner
	| "LS-05" -- locked
	| "MT-01" -- Loading → Intro → Countdown
	| "HUD-K" -- Keep HUD
	| "PM-01" -- Ending stamp
	| "PM-05" -- Outro placement chip
	| "PM-10" -- Top 3
	| "PM-20" -- Scoreboard
	| "PM-30" -- Rewards
	| "PM-37" -- Aborted
	| "PM-40" -- Play Again / Back to Hub
	| "BEG-04" -- Beginner post-match
	| "GRAD-00" -- Leaving First Haunt
	| "LD-04" -- Heading back to the Hub

-- Facts about a player taking part in this place's match (Beginner learners still in the Yard
-- use the Beginner HUD instead).
export type Facts = {
	place: Place,
	phase: MatchTypes.Phase,
	completion: string?, -- MatchState.Completion: "", "scoreTarget", "timer", "aborted"
	stage: Staging.Stage?, -- latest staging push (configured Match servers only)
	flow: Staging.Flow?, -- from the staging push; nil on the Beginner place
	joinedAfterLock: boolean?, -- admitted after the loadout lock (join in progress)
	sinceArrival: number?, -- seconds since admission (for the quick loadout window)
	graduationPending: boolean?, -- Beginner: graduation push with `leaving`, or Level ≥ 5
	skippedTo: ScreenId?, -- furthest results screen this player skipped to locally
}

-- Results screens in reveal order. A local skip may move forward through these only.
MatchScreens.RESULTS_ORDER = table.freeze({ "PM-01", "PM-05", "PM-10", "PM-20", "PM-30" })

local RESULTS_INDEX: { [string]: number } = {}
for index, id in MatchScreens.RESULTS_ORDER do
	RESULTS_INDEX[id] = index
end

local RESULTS_BY_PHASE: { [string]: ScreenId } = {
	Ending = "PM-01",
	Outro = "PM-05",
	Podium = "PM-10",
	Scoreboard = "PM-20",
	Rewards = "PM-30",
}

local STAGE_SCREEN: { [string]: ScreenId } = {
	arriving = "LS-01",
	loadoutSelect = "LS-01",
	quickLoadout = "JIP-01",
	locked = "LS-05",
	transition = "MT-01",
	playing = "HUD-K",
	returning = "LD-04",
}

-- The results screen for the server's phase, moved forward to the player's local skip.
local function resultsScreen(phase: MatchTypes.Phase, skippedTo: ScreenId?): ScreenId
	local server: ScreenId = (RESULTS_BY_PHASE[phase] or "PM-30") :: ScreenId
	local skipped = if skippedTo then RESULTS_INDEX[skippedTo] else nil
	if skipped and skipped > RESULTS_INDEX[server] then
		return skippedTo :: ScreenId
	end
	return server
end

local function closedScreen(facts: Facts): ScreenId
	if facts.graduationPending then
		return "GRAD-00"
	end
	return if facts.place == "beginner" then "BEG-04" else "PM-40"
end

function MatchScreens.screen(facts: Facts): ScreenId
	if facts.completion == "aborted" then
		return "PM-37"
	end
	local phase: MatchTypes.Phase = facts.phase
	if phase == "Closed" then
		if facts.stage == "returning" then
			return "LD-04"
		end
		return closedScreen(facts)
	end
	if RESULTS_BY_PHASE[phase] then
		return resultsScreen(phase :: MatchTypes.Phase, facts.skippedTo)
	end
	-- Before results the phase decides, through the same rule the server's staging uses
	-- (Staging.matchStage): `MatchState.Phase` changes at once, while staging pushes ride a 2 s
	-- tick and the Beginner place publishes none. Staging only adds what the phase cannot say:
	-- this player is inside a joiner's quick loadout window.
	if facts.stage == "quickLoadout" then
		return "JIP-01"
	end
	local flow: Staging.Flow = facts.flow
		or (if facts.place == "beginner" then "beginner" else "casualFresh")
	local stage = Staging.matchStage(
		flow,
		phase :: MatchTypes.Phase,
		facts.joinedAfterLock == true,
		facts.sinceArrival or math.huge
	)
	return (STAGE_SCREEN[stage] or "HUD-K") :: ScreenId
end

-- The next results screen a local skip moves to, or nil when the player must wait for the
-- server (Ending is never skippable; Rewards waits for `Closed`).
function MatchScreens.skipTarget(current: ScreenId): ScreenId?
	local index = RESULTS_INDEX[current]
	if index == nil or current == "PM-01" or index >= #MatchScreens.RESULTS_ORDER then
		return nil
	end
	return MatchScreens.RESULTS_ORDER[index + 1] :: ScreenId
end

export type Action =
	"playAgainViaHub" -- mark "play again" for the Hub, then `hub.return`
	| "rankedPlayAgain" -- `ranked.playAgain`
	| "returnHub" -- `hub.return`
	| "nextBeginner" -- `beginner.next`
	| "backToYard" -- close the results; stay in First Haunt
	| "leaveParty" -- `party.leave`

export type Button = { action: Action, copyKey: string }

export type Decision = {
	primary: Button?,
	secondary: Button?,
	waitingForLeader: boolean,
	graduation: boolean, -- the choice is replaced by GRAD-00
}

export type DecisionFacts = {
	place: Place,
	flow: Staging.Flow?, -- from the staging push (Match servers)
	options: { Staging.Option }?, -- `postMatch.options` (Match servers); nil on the Beginner place
	partyMember: boolean?, -- in a party and not its leader (Match servers cannot tell yet: OPS-40)
	graduationPending: boolean?,
}

local function has(options: { Staging.Option }?, option: Staging.Option): boolean
	return options ~= nil and table.find(options, option) ~= nil
end

-- What PM-40 / BEG-04 offers. Casual Play Again is "back to the Hub, then the Current Game
-- reopens": no direct rematch exists (Staging.options gives Casual only `returnHub`).
function MatchScreens.decision(facts: DecisionFacts): Decision
	local decision: Decision = { waitingForLeader = false, graduation = false }
	if facts.graduationPending then
		decision.graduation = true
		return decision
	end
	if facts.partyMember then
		decision.waitingForLeader = true
		decision.secondary = { action = "leaveParty", copyKey = "pa.leave" }
		return decision
	end
	if facts.place == "beginner" then
		decision.primary = { action = "nextBeginner", copyKey = "beg.playAgain" }
		decision.secondary = { action = "backToYard", copyKey = "beg.backToYard" }
		return decision
	end
	local options = facts.options
	if facts.flow == "ranked" and has(options, "playAgain") then
		decision.primary = { action = "rankedPlayAgain", copyKey = "pm.playAgain" }
	elseif
		(facts.flow == "casualFresh" or facts.flow == "casualJoinInProgress")
		and has(options, "returnHub")
	then
		decision.primary = { action = "playAgainViaHub", copyKey = "pm.playAgain" }
	end
	if has(options, "returnHub") then
		local back: Button = { action = "returnHub", copyKey = "pm.backHub" }
		if decision.primary then
			decision.secondary = back
		else
			decision.primary = back
		end
	end
	return decision
end

return table.freeze(MatchScreens)
