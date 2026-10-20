--!strict
-- Which runtime layers a client shows, from server facts only (the PlaceRole, this player's
-- CasualState on a Hub, MatchState.Phase) plus two local presentation choices (monster select
-- tucked away with Back, a Top 3 skipped ahead). One route at a time: the Hub chrome (profile
-- corner, Settings seal, Gate Ticket and its tabs) and the match screens are never both up, and
-- only one match screen shows (no duplicate Keep HUD, no second scoreboard).
--
-- Hub-hosted Casual (docs/architecture/HUB_HOSTED_CASUAL.md): social and queued players stay in
-- the social Hub; the round's screens belong to its participants only. Pure, so every rule is
-- headless-tested; the client screens only follow it.

local UiRoute = {}

export type MatchView =
	"none" -- nothing from the match (social player, Router, or no match on this place)
	| "waiting" -- a match place still waiting for players
	| "select" -- monster select for the round
	| "quickSelect" -- join in progress: pick once, then jump in
	| "cinematic" -- Locked, Loading, Intro, Countdown, Outro: the cinematic layer owns these
	| "hud" -- the Keep HUD
	| "ending" -- TIME! stamp
	| "top3"
	| "scoreboard"
	| "rewards"
	| "choice" -- Play Next / Back to town (Hub), Play again / Back to Spookside (Match)
	| "watch" -- a public-match spectator: the compact Watching bar

export type Facts = {
	role: string, -- "Router" | "Tutorial" | "Beginner" | "Hub" | "Match" | "" (test places)
	casual: string?, -- Hub and Yard (Beginner role): CurrentGame.State
	phase: string?, -- MatchState.Phase (nil when this place runs no match)
	quickLoadout: boolean?, -- a join-in-progress player who has not picked yet this round
	selectHidden: boolean?, -- the player tucked monster select away (Hub, before the lock)
	skippedTo: MatchView?, -- the furthest results screen the player skipped to locally
	spectating: boolean?, -- the Match server seated this player as a spectator (Player attribute)
}

export type Route = {
	hubChrome: boolean,
	match: MatchView,
	settingsSeal: boolean, -- the match screens' own Settings seal (the Hub chrome carries one)
}

-- Results screens in reveal order; a local skip only moves forward and never past the server's
-- Closed (the choice is accepted by the server only then).
UiRoute.RESULTS_ORDER = table.freeze({ "top3", "scoreboard", "rewards" } :: { MatchView })

local RESULTS_INDEX: { [string]: number } = { top3 = 1, scoreboard = 2, rewards = 3 }

local CINEMATIC: { [string]: boolean } =
	{ Locked = true, Loading = true, Intro = true, Countdown = true, Outro = true }

local BY_PHASE: { [string]: MatchView } = {
	Ending = "ending",
	Podium = "top3",
	Scoreboard = "scoreboard",
	Rewards = "rewards",
	Closed = "choice",
}

-- Hub states whose players are in the social Hub (the round has not taken them in yet).
local SOCIAL_HUB: { [string]: boolean } = { social = true, queued = true }
local CHOOSING: { [string]: boolean } = { loadout = true, ready = true }
local IN_ROUND: { [string]: boolean } = { playing = true, postmatch = true }

local function matchView(facts: Facts): MatchView
	local phase = facts.phase
	if phase == nil then
		return "none"
	end
	if phase == "Waiting" then
		return "waiting"
	elseif phase == "Loadout" then
		return "select"
	elseif phase == "Live" then
		local live: MatchView = if facts.quickLoadout then "quickSelect" else "hud"
		return live
	elseif CINEMATIC[phase] then
		return "cinematic"
	end
	local view: MatchView? = BY_PHASE[phase]
	if view == nil then
		return "none"
	end
	local server = RESULTS_INDEX[view]
	local skipped = if facts.skippedTo then RESULTS_INDEX[facts.skippedTo] else nil
	if server and skipped and skipped > server then
		return facts.skippedTo :: MatchView
	end
	return view
end

-- Same-server social spaces: the Hub and THE YARD (the Beginner place, internal name; docs/
-- architecture/THE_YARD.md). Both follow the player's own CasualState, never the server's phase:
-- arriving there never shows a match screen, and only participants see the round.
local SOCIAL_HOSTS: { [string]: boolean } = { Hub = true, Beginner = true }

function UiRoute.socialHost(role: string?): boolean
	return role ~= nil and SOCIAL_HOSTS[role] == true
end

function UiRoute.route(facts: Facts): Route
	local role = facts.role
	if role == "Router" then
		return { hubChrome = false, match = "none", settingsSeal = false }
	end
	if not UiRoute.socialHost(role) then
		local view: MatchView = matchView(facts)
		if facts.spectating == true and view ~= "none" and view ~= "cinematic" then
			-- A spectator is on no roster: no select, HUD, results or rewards, only the Watching bar
			-- (it carries the way back to Spookside).
			view = "watch"
		end
		return { hubChrome = false, match = view, settingsSeal = view ~= "none" }
	end
	local casual = facts.casual or "social"
	if facts.spectating == true and SOCIAL_HUB[casual] then
		-- A Hub player watching this server's live round from the plaza (Shared/Match/HubSpectating):
		-- only the Watching bar, no Hub chrome. Never for a player the round has enrolled.
		return { hubChrome = false, match = "watch", settingsSeal = true }
	end
	if SOCIAL_HUB[casual] then
		return { hubChrome = true, match = "none", settingsSeal = false }
	end
	if CHOOSING[casual] then
		-- Before the lock the body is still in the Hub: monster select is an overlay the player
		-- may tuck away (the ticket then reads READY and reopens it).
		if facts.selectHidden or facts.phase ~= "Loadout" then
			return { hubChrome = true, match = "none", settingsSeal = false }
		end
		return { hubChrome = false, match = "select", settingsSeal = true }
	end
	if IN_ROUND[casual] then
		local view: MatchView = matchView(facts)
		if view == "waiting" or view == "select" then
			view = "cinematic" -- a stale phase from the round they just left: never re-open select
		end
		return { hubChrome = false, match = view, settingsSeal = true }
	end
	return { hubChrome = true, match = "none", settingsSeal = false }
end

-- Whether a results screen may be skipped locally to the next one (never into the choice).
function UiRoute.skipTarget(current: MatchView): MatchView?
	local index = RESULTS_INDEX[current]
	if index and index < #UiRoute.RESULTS_ORDER then
		return UiRoute.RESULTS_ORDER[index + 1]
	end
	return nil
end

return table.freeze(UiRoute)
