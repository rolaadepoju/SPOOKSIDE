--!strict
-- Which music the client wants right now (docs/audio/AUDIO_RUNTIME.md "Music", brief in
-- docs/audio/MUSIC_DESIGN.md). Pure: the one client music owner (Presentation/Audio/MusicDirector)
-- samples the real facts on change, asks `resolve`, and plays the named cue through AudioPlayer.
--
-- The facts are the ones the client already has, the UI Router's own (UX/UiRoute: the PlaceRole,
-- this player's CasualState on a Hub or in the Yard, MatchState.Phase, the local select / skip
-- choices) plus: whether the Curiosity Shop is open, MatchState.MatchType, the seconds left in the
-- phase (MatchState.PhaseEndsAt against the server clock) and the HOT latch. The music therefore
-- follows exactly the screens the Router shows, and never a pumpkin hand-off.
--
--   Hub / Yard social space   SOCIAL_HUB / YARD (SHOP while the shop is open)
--   monster select            MONSTER_SELECT (Casual and Custom; a Ranked match keeps its theme)
--   Live (Casual)             KEEP_NORMAL, then KEEP_HOT for the last HOT_SECONDS; once hot it
--                             stays hot for the match (the latch) however the clock or the
--                             pumpkin moves
--   Live (Custom)             CUSTOM_GAME: the same two Keep beds
--   Ranked staging / game     RANKED_STAGING (waiting, select, the pre-live cinematic) /
--                             RANKED_GAME (Live): one Ranked theme
--   results                   RESULTS: one outcome sting, then quiet until the player is back
--   The First Knock           FIRST_KNOCK (the Yard theme until it has its own)
--   Router, the TIME! beat,   SILENT
--   the pre-live cinematic (Casual / Custom)

local UiRoute = require(script.Parent.Parent.UX.UiRoute)

local MusicState = {}

export type State =
	"SOCIAL_HUB"
	| "YARD"
	| "SHOP"
	| "MONSTER_SELECT"
	| "KEEP_NORMAL"
	| "KEEP_HOT"
	| "RESULTS"
	| "RANKED_STAGING"
	| "RANKED_GAME"
	| "CUSTOM_GAME"
	| "FIRST_KNOCK"
	| "SILENT"

export type Outcome = "top" | "finish" | "practice"

export type Facts = {
	role: string, -- PlaceRole: "Router" | "Tutorial" | "Beginner" | "Hub" | "Match" | "" (test places)
	casual: string?, -- this player's CurrentGame state (Hub and Yard)
	phase: string?, -- MatchState.Phase
	quickLoadout: boolean?,
	selectHidden: boolean?,
	skippedTo: UiRoute.MatchView?,
	shopOpen: boolean?, -- the Curiosity Shop is on screen
	matchType: string?, -- MatchState.MatchType: "Casual" | "Ranked" | "Custom"
	timeLeft: number?, -- seconds left in the phase (server clock), nil when unknown or untimed
	hotLatched: boolean?, -- the match already went HOT (the director keeps this per match)
}

export type Desired = {
	state: State,
	hot: boolean, -- Keep music: the HOT bed (KEEP_HOT, or CUSTOM_GAME in its last minute)
	cue: string?, -- the loop cue to play (nil: no loop; RESULTS and SILENT)
}

-- The LocalPlayer attribute the Curiosity Shop (Screens/Hub/ShopV2) sets while it is open.
MusicState.SHOP_ATTRIBUTE = "UiShopOpen"

MusicState.HOT_SECONDS = 60 -- the final minute of the live phase
MusicState.FADE = 1.5 -- seconds: loop to loop
MusicState.STING_FADE = 0.6 -- seconds: into a sting (the loop gets out of its way)
MusicState.PRELOAD_LIMIT = 2 -- ContentProvider: the current loop plus the next likely one

-- State -> loop cue (SoundRegistry). KEEP_NORMAL and KEEP_HOT are the same length and bar grid, so
-- a switch between them keeps the time position (the director uses SYNCED).
local LOOP: { [string]: string } = {
	SOCIAL_HUB = "Music_Hub",
	YARD = "Music_Yard",
	SHOP = "Music_Shop",
	MONSTER_SELECT = "Music_MonsterSelect",
	KEEP_NORMAL = "Music_KeepNormal",
	KEEP_HOT = "Music_KeepHot",
	RANKED_STAGING = "Music_Ranked",
	RANKED_GAME = "Music_Ranked",
	CUSTOM_GAME = "Music_KeepNormal", -- Music_KeepHot while hot (see resolve)
	FIRST_KNOCK = "Music_Yard",
}
MusicState.LOOP = table.freeze(LOOP)

-- The cues a switch between keeps the time position (same length, same bar grid).
MusicState.SYNCED = table.freeze({
	Music_KeepNormal = "Music_KeepHot",
	Music_KeepHot = "Music_KeepNormal",
} :: { [string]: string })

-- Outcome -> the one-shot sting cue.
MusicState.STING = table.freeze({
	top = "Sting_TopKeepers",
	finish = "Sting_Finish",
	practice = "Sting_Practice",
} :: { [string]: string })

MusicState.READY_STING = "Sting_Ready"

-- True from HOT_SECONDS before the live phase ends, and from then on for the match (`latched`).
-- A clock that is unknown (nil) never turns the music hot by itself.
function MusicState.isHot(phase: string?, timeLeft: number?, latched: boolean?): boolean
	if phase ~= "Live" then
		return false
	end
	if latched == true then
		return true
	end
	return typeof(timeLeft) == "number" and timeLeft >= 0 and timeLeft <= MusicState.HOT_SECONDS
end

local function desired(state: State, hot: boolean): Desired
	local cue = LOOP[state]
	if state == "CUSTOM_GAME" and hot then
		cue = "Music_KeepHot"
	end
	return { state = state, hot = hot, cue = cue }
end

-- The match is a Ranked one: it keeps one theme from staging to the final whistle.
local function ranked(facts: Facts): boolean
	return facts.matchType == "Ranked"
end

-- The music the facts ask for.
function MusicState.resolve(facts: Facts): Desired
	local role = facts.role
	if role == "Router" then
		return desired("SILENT", false)
	elseif role == "Tutorial" then
		return desired("FIRST_KNOCK", false)
	end

	local route = UiRoute.route(facts :: any)
	local view = route.match
	local social = UiRoute.socialHost(role)

	-- The social spaces: the Hub (shop included) and the Yard follow the player's own state.
	if view == "none" then
		if social then
			if facts.shopOpen == true then
				return desired("SHOP", false)
			end
			return desired(if role == "Beginner" then "YARD" else "SOCIAL_HUB", false)
		end
		return desired("SILENT", false) -- a place with no match yet (test places, loading)
	end

	if view == "waiting" then
		return desired(if ranked(facts) then "RANKED_STAGING" else "SOCIAL_HUB", false)
	elseif view == "select" or view == "quickSelect" then
		return desired(if ranked(facts) then "RANKED_STAGING" else "MONSTER_SELECT", false)
	elseif view == "cinematic" then
		-- Before the live phase a Ranked match keeps its theme; the outro (after the final
		-- whistle) and the Casual / Custom intro are quiet.
		if ranked(facts) and facts.phase ~= "Outro" then
			return desired("RANKED_STAGING", false)
		end
		return desired("SILENT", false)
	elseif view == "hud" then
		if ranked(facts) then
			return desired("RANKED_GAME", false)
		end
		local hot = MusicState.isHot(facts.phase, facts.timeLeft, facts.hotLatched)
		if facts.matchType == "Custom" then
			return desired("CUSTOM_GAME", hot)
		end
		return desired(if hot then "KEEP_HOT" else "KEEP_NORMAL", hot)
	elseif view == "ending" then
		return desired("SILENT", false)
	end
	-- top3, scoreboard, rewards, choice: the outcome sting, then quiet.
	return desired("RESULTS", false)
end

-- How this player's round ended, from MatchState.Results (the server's frozen board: `board`
-- entries with userId, placement and left). "practice": nobody else finished (Match/Eligibility
-- CONTESTED_FINISHERS). "top": on the podium in the better half of the field (so the last of two
-- never gets the fanfare). Everything else, and a player not on the board, "finish".
function MusicState.outcome(results: any, userId: number): Outcome
	local board: any = if typeof(results) == "table" then results.board else nil
	if typeof(board) ~= "table" then
		return "finish"
	end
	local active = 0
	local mine: any = nil
	for _, entry in board do
		if typeof(entry) == "table" and entry.left ~= true then
			active += 1
			if entry.userId == userId then
				mine = entry
			end
		end
	end
	if active < 2 then
		return "practice"
	end
	if mine and typeof(mine.placement) == "number" then
		if mine.placement <= math.min(3, math.ceil(active / 2)) then
			return "top"
		end
	end
	return "finish"
end

-- The loop to warm up after `state`, so the next likely switch starts instantly (nil: none).
local NEXT: { [string]: string } = {
	SOCIAL_HUB = "Music_Shop",
	YARD = "Music_MonsterSelect",
	SHOP = "Music_Hub",
	MONSTER_SELECT = "Music_KeepNormal",
	KEEP_NORMAL = "Music_KeepHot",
	CUSTOM_GAME = "Music_KeepHot",
	RESULTS = "Music_Hub",
	RANKED_STAGING = "Music_Ranked",
	FIRST_KNOCK = "Music_Hub",
}

function MusicState.nextLoop(state: State): string?
	return NEXT[state]
end

return table.freeze(MusicState)
