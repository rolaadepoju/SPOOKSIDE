--!strict
-- Where a player goes (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §2). Pure policy over
-- server-owned facts: the level and graduation state come from the server-loaded profile and the
-- reconnect slot from the server's own registry. Nothing a client sends is an input, so a client
-- cannot fake its level, its graduation or its destination.
--
--   live Ranked reconnect slot                → Match (Ranked, original slot)
--   First Knock not completed (first-ever)   → Tutorial (the one-time tutorial place)
--   Level 1-4                                → Beginner
--   Level 5+                                 → Hub (with the graduation sequence if still pending)
--
-- The tutorial check reads Onboarding.TutorialVersionCompleted (Onboarding/Onboarding). Profiles
-- that existed before the tutorial shipped are grandfathered complete by migration, so only new
-- players see it. A read-only profile (newer schema) never goes to the tutorial: it could not save
-- the completion and would loop.
--
-- Graduation never interrupts a match. A player who reaches Level 5 in a Beginner match is
-- "graduation pending" (level ≥ 5, `Beginner.Graduated` still false) until the match has closed;
-- the graduation sequence then runs and `completeGraduation` marks it done. The pending state is
-- derived from the profile, so it survives disconnects without an extra field.

local Shared = script.Parent.Parent
local MatchTypes = require(Shared.Match.MatchTypes)
local Onboarding = require(Shared.Onboarding.Onboarding)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)

export type PlaceRole = "Router" | "Beginner" | "Hub" | "Match" | "Tutorial"

export type DestinationType = "Beginner" | "Hub" | "Tutorial" | "RankedReconnect" | "Stay"

export type RoutingReason =
	"beginnerLevel" -- levels 1-4 play in the Beginner place
	| "graduated" -- level 5+ and graduation already shown
	| "graduationPending" -- level 5+ and the graduation sequence still has to run
	| "rankedReconnect" -- a live Ranked slot is held for this user
	| "inMatch" -- never moved while a match is still running
	| "readOnlyProfile" -- newer profile than this server knows: safest place is the Hub
	| "notGraduated" -- a Beginner server keeps players below Level 5
	| "tutorialIncomplete" -- the one-time First Knock has not been completed
	| "tutorialComplete" -- a Tutorial server keeps only players who still need it

export type GraduationStatus = "beginner" | "pending" | "graduated"

-- Server facts about one player. Built with `factsFromProfile`, never from client input.
export type RoutingFacts = {
	level: number,
	graduated: boolean,
	readOnly: boolean,
	reconnectMatchId: string?, -- from the server-side Ranked slot lookup
	tutorialDone: boolean, -- Onboarding: the First Knock is completed (or grandfathered)
}

export type PlayerRoute = {
	destination: DestinationType,
	reason: RoutingReason,
	matchId: string?,
	-- The Hub plays the graduation sequence on arrival.
	runGraduation: boolean,
}

local PlayerRouting = {}

PlayerRouting.GRADUATION_LEVEL = Progression.CONFIG.GRADUATION_LEVEL -- LOCKED: Level 5

function PlayerRouting.factsFromProfile(
	profile: ProfileSchema.Profile,
	readOnly: boolean,
	reconnectMatchId: string?
): RoutingFacts
	return {
		level = profile.Progression.Level,
		graduated = profile.Beginner.Graduated,
		readOnly = readOnly,
		reconnectMatchId = if MatchTypes.isMatchId(reconnectMatchId) then reconnectMatchId else nil,
		tutorialDone = Onboarding.isComplete(profile),
	}
end

function PlayerRouting.graduationStatus(facts: RoutingFacts): GraduationStatus
	if facts.graduated then
		return "graduated"
	end
	return if facts.level >= PlayerRouting.GRADUATION_LEVEL then "pending" else "beginner"
end

local function route(
	destination: DestinationType,
	reason: RoutingReason,
	matchId: string?,
	runGraduation: boolean?
): PlayerRoute
	return {
		destination = destination,
		reason = reason,
		matchId = matchId,
		runGraduation = runGraduation == true,
	}
end

-- The Router's decision when a player joins the experience.
function PlayerRouting.onJoin(facts: RoutingFacts): PlayerRoute
	if facts.reconnectMatchId then
		return route("RankedReconnect", "rankedReconnect", facts.reconnectMatchId)
	end
	if facts.readOnly then
		return route("Hub", "readOnlyProfile")
	end
	if not facts.tutorialDone then
		return route("Tutorial", "tutorialIncomplete")
	end
	local status = PlayerRouting.graduationStatus(facts)
	if status == "beginner" then
		return route("Beginner", "beginnerLevel")
	elseif status == "pending" then
		return route("Hub", "graduationPending", nil, true)
	end
	return route("Hub", "graduated")
end

-- A Beginner server's admission check on join: graduated (or Level 5+) profiles are re-routed and
-- can never farm the Beginner experience.
function PlayerRouting.admitToBeginner(facts: RoutingFacts): PlayerRoute
	if not facts.tutorialDone and not facts.readOnly then
		return route("Tutorial", "tutorialIncomplete")
	end
	local status = PlayerRouting.graduationStatus(facts)
	if status == "beginner" and not facts.readOnly then
		return route("Stay", "notGraduated")
	end
	return route(
		"Hub",
		if status == "pending" then "graduationPending" else "graduated",
		nil,
		status == "pending"
	)
end

-- A Tutorial server's admission check on join: only players who still need the First Knock stay.
-- A completed (or grandfathered) player who joins the tutorial place directly is sent on as the
-- Router would send them (Beginner below Level 5, otherwise the Hub), so it can never be replayed
-- for its reward. A read-only profile leaves too: it could not save the completion.
function PlayerRouting.admitToTutorial(facts: RoutingFacts): PlayerRoute
	if not facts.tutorialDone and not facts.readOnly then
		return route("Stay", "tutorialIncomplete")
	end
	if facts.readOnly then
		return route("Hub", "readOnlyProfile")
	end
	local status = PlayerRouting.graduationStatus(facts)
	if status == "beginner" then
		return route("Beginner", "tutorialComplete")
	elseif status == "pending" then
		return route("Hub", "graduationPending", nil, true)
	end
	return route("Hub", "tutorialComplete")
end

-- Asked by a Beginner match server whenever the player's level changes, and again when the match
-- phase changes. While the match has not closed the answer is always Stay, even at Level 5.
function PlayerRouting.duringBeginnerMatch(
	facts: RoutingFacts,
	phase: MatchTypes.Phase
): PlayerRoute
	if phase ~= "Closed" then
		return route("Stay", "inMatch")
	end
	return PlayerRouting.admitToBeginner(facts)
end

-- Marks the graduation sequence as shown. Idempotent; refuses below Level 5.
function PlayerRouting.completeGraduation(profile: ProfileSchema.Profile, now: number): boolean
	if profile.Beginner.Graduated or profile.Progression.Level < PlayerRouting.GRADUATION_LEVEL then
		return false
	end
	profile.Beginner.Graduated = true
	profile.Beginner.GraduatedAt = now
	return true
end

-- Place roles resolve from the server's own PlaceId table, never from the client.
function PlayerRouting.roleForPlace(placeId: number, roles: { [number]: PlaceRole }): PlaceRole?
	return roles[placeId]
end

return table.freeze(PlayerRouting)
