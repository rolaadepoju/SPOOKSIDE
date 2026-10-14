--!strict
-- Player-facing words and states for the first playable slice's runtime screens (Hub HUD, Current
-- Game, loadout select, Keep HUD, results, post-match). Pure: built from server view models
-- (query.hub, MatchState, staging pushes) so every string and state is headless-tested, and the
-- client screens only lay it out. Copy follows docs/ux/ERROR_STATES_UX.md: no backend vocabulary
-- (no codes, leases, servers, UserIds) ever reaches a player.

local SliceViews = {}

-- "2:10" from seconds (never negative, never raw seconds).
function SliceViews.clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Plain copy for the codes a slice screen can receive (ERROR_STATES_UX §2).
local ERRORS: { [string]: string } = {
	PROFILE_NOT_READY = "Loading your stuff…",
	MATCH_UNAVAILABLE = "Matches are resting. Back soon.",
	MATCH_FULL = "That game just filled up. Try again.",
	MATCH_ENDING = "That game is wrapping up. Try again.",
	MATCH_NOT_JOINABLE = "That game is wrapping up. Try again.",
	TELEPORT_FAILED = "Couldn't reach that game. Try again?",
	TELEPORT_IN_PROGRESS = "On your way…",
	RATE_LIMITED = "One sec…",
	SERVICE_UNAVAILABLE = "Couldn't reach the game right now. Try again.",
	MAINTENANCE = "Spookside is getting a fresh coat of paint. Back soon.",
	PARTY_NOT_LEADER = "Your party leader picks the next match.",
	PARTY_BUSY = "Your party is already on the move.",
	FEATURE_DISABLED = "Not in this test yet.",
	NOT_AVAILABLE_HERE = "Not available here.",
	REQUEST_INVALID = "That didn't work. Try again.",
	QUEUE_NOT_ELIGIBLE = "Not unlocked yet.",
}

function SliceViews.errorText(code: string?): string
	return (code and ERRORS[code]) or "Something went sideways. Try again."
end

export type PlayStatus = { enabled: boolean, label: string, detail: string }

-- The PLAY button and its status line from query.hub's `currentGame` and `actions["casual.join"]`.
function SliceViews.playStatus(
	portal: { [string]: any }?,
	action: { enabled: boolean, code: string? }?,
	serverNow: number?
): PlayStatus
	if action and not action.enabled then
		return { enabled = false, label = "PLAY", detail = SliceViews.errorText(action.code) }
	end
	local kind = portal and portal.kind
	if kind == "inProgress" then
		local left = if portal
				and portal.liveEndsAt
				and serverNow
			then " · " .. SliceViews.clock(portal.liveEndsAt - serverNow) .. " left"
			else ""
		return { enabled = true, label = "PLAY", detail = "Match in progress" .. left }
	elseif kind == "lobby" then
		local players = if portal
				and portal.players
				and portal.capacity
			then string.format(" · %d/%d", portal.players, portal.capacity)
			else ""
		return { enabled = true, label = "PLAY", detail = "Match starting" .. players }
	elseif kind == "newGame" then
		return { enabled = true, label = "PLAY", detail = "Start a new match" }
	end
	return { enabled = false, label = "PLAY", detail = SliceViews.errorText("MATCH_UNAVAILABLE") }
end

-- The staging stage (Platform/Staging) as one line on the travel card.
local STAGES: { [string]: string } = {
	teleporting = "Heading to the match…",
	arriving = "Waiting for players",
	loadoutSelect = "Pick your monster",
	quickLoadout = "Jumping in…",
	locked = "Locked in",
	transition = "Here we go…",
	returning = "Back to Spookside…",
}

function SliceViews.stageText(stage: string?): string?
	return stage and STAGES[stage] or nil
end

export type ScoreRow = { u: number, s: number }
export type KeepHud = {
	myScore: number,
	myPlace: number?,
	leaderScore: number,
	leaderIsMe: boolean,
	target: number,
	carrying: boolean,
	rows: { ScoreRow },
}

-- The Keep the Pumpkin HUD from the published scores (MatchState.Scores, sorted high to low).
function SliceViews.keepHud(
	rows: { ScoreRow },
	myId: number,
	target: number,
	carrier: number?
): KeepHud
	local mine, place = 0, nil
	for index, row in rows do
		if row.u == myId then
			mine = row.s
			place = index
		end
	end
	local leader = rows[1]
	return {
		myScore = mine,
		myPlace = place,
		leaderScore = if leader then leader.s else 0,
		leaderIsMe = leader ~= nil and leader.u == myId,
		target = target,
		carrying = carrier == myId,
		rows = rows,
	}
end

local REWARD_NAMES: { [string]: string } = {
	xp = "XP",
	coins = "Coins",
	mastery = "Mastery XP",
	passXp = "Pass XP",
}

-- Eligibility reasons (Match/Eligibility) in plain words.
local WITHHELD: { [string]: string } = {
	abandoned = "You left before the end, so this one didn't count.",
	["insufficient participation"] = "Grab the pumpkin to earn from a match!",
	["graduated players cannot earn in the Beginner experience"] = "You've graduated: earn in Spookside now!",
}

-- The reward step's lines from a player's SpkRewards (UX/ResultsViews.rewards + matchId/durable).
function SliceViews.rewardLines(view: { [string]: any }?): { string }
	local lines = {}
	if not view then
		return { "Saving your rewards…" }
	end
	if view.official == false then
		return { "Custom games don't award progress." }
	end
	for _, line in view.lines or {} do
		local name = REWARD_NAMES[line.kind]
		if name and typeof(line.amount) == "number" and line.amount > 0 then
			table.insert(lines, string.format("+%d %s", line.amount, name))
		end
	end
	for _, reason in view.withheld or {} do
		table.insert(lines, WITHHELD[reason] or "Some rewards didn't count this time.")
	end
	if #lines == 0 then
		table.insert(lines, "No progress this time.")
	end
	return lines
end

-- Ranked's honest locked state for the slice (HUB_MINIMUM_SLICE §3): the real checklist.
local REQUIREMENTS: { [string]: string } = {
	level = "Reach Level 10",
	tutorial = "Finish the First Haunt",
	casualMatches = "Play 10 Spookside matches",
}

function SliceViews.rankedChecklist(ranked: { [string]: any }?): { string }
	if not ranked then
		return {}
	end
	if ranked.eligible then
		return { "Ranked isn't open in this test yet." }
	end
	local lines = {}
	for _, failed in ranked.failed or {} do
		table.insert(lines, REQUIREMENTS[failed] or "Keep playing to unlock")
	end
	return lines
end

return table.freeze(SliceViews)
