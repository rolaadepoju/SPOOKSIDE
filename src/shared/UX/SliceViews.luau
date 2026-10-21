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
	MATCH_DECLINED = "That game couldn't start. PLAY to try another.",
	-- A Custom session closed while this player was in it (idle closeout): back in town.
	CUSTOM_CLOSED = "That custom game closed after sitting idle.",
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
	QUEUE_ALREADY_JOINED = "You're in the Ranked queue. Cancel it to play here.",
	QUEUE_NOT_JOINED = "You're not in a queue.",
	QUEUE_PARTY_NOT_ALLOWED = "Ranked is solo for now. Leave your party to queue.",
	QUEUE_PARTY_TOO_LARGE = "Your party is too big for that queue.",
	BUSY = "One sec, still working on your last request.",
	INTERNAL = "That didn't work. Try again.",
	GRADUATION_NOT_PENDING = "Nothing to do here right now.",
	RECONNECT_EXPIRED = "That game has finished.",
	RECONNECT_NOT_FOUND = "That game has finished.",
	RECONNECT_DENIED = "You can't rejoin that game.",
	REWARD_ALREADY_CLAIMED = "Already claimed.",
	REWARD_NOT_ELIGIBLE = "Not ready to claim yet.",
	REWARD_NOT_READY = "Not ready to claim yet.",
	REWARD_UNKNOWN = "That reward isn't available.",
	QUEUE_MODE_UNAVAILABLE = "That mode isn't open right now.",
	CASUAL_IN_MATCH = "You're in a game right now.",
	WATCH_UNAVAILABLE = "Nothing to watch right now.",
	GRADUATION_IN_PROGRESS = "The town is waiting. Walk through the gate.",
	MATCH_IN_PROGRESS = "Your monster is set for this game. Change it after.",
	-- The launch roster (Meta/MonsterRoster).
	MONSTER_NOT_OWNED = "That monster is still locked.",
	ROSTER_NO_CHOICE = "No new monster to choose right now.",
	ALREADY_OWNED = "You already have that one.",
	-- Cosmetics and emotes (Meta/CosmeticLook).
	COSMETIC_NOT_OWNED = "You don't have that one yet.",
	COSMETIC_NOT_EQUIPPED = "Equip that emote first.",
	COSMETIC_INVALID = "That one doesn't fit your monster.",
	-- Player feedback (docs/platform/PLAYER_FEEDBACK_SYSTEM.md). A failed send is never "received".
	FEEDBACK_INVALID = "That didn't send. Pick a category and try again.",
	FEEDBACK_EMPTY = "Tell us a little more first.",
	FEEDBACK_TOO_LONG = "That's a bit long. Keep it under 750 characters.",
	FEEDBACK_COOLDOWN = "Thanks! You can send more feedback in a moment.",
	FEEDBACK_LIMIT = "Thanks for all the feedback! That's the limit for this session.",
	FEEDBACK_UNAVAILABLE = "Couldn't send that right now. Try again in a bit.",
}

function SliceViews.errorText(code: string?): string
	return (code and ERRORS[code]) or "Something went sideways. Try again."
end

-- Why PLAY queued for this Hub's next game instead (Shared/Platform/CurrentGame.REASONS).
local NEXT_GAME: { [string]: string } = {
	ROUND_ENDING = "This game is wrapping up. You're in the next one.",
	ROUND_CLOSING = "This game is nearly over. You're in the next one.",
	ROUND_FULL = "This game is full. You're in the next one.",
	JOIN_CLOSED = "This game is underway. You're in the next one.",
}
-- The notice after PLAY queued for the next game (the reason code from casual.join).
function SliceViews.queuedText(reason: string?): string
	return (reason and NEXT_GAME[reason]) or "You're in the next game."
end

-- Feedback categories in the order the panel shows them. The ids are the feedback.submit contract
-- (Platform/FeedbackPolicy.CATEGORY_IDS); the labels are the player's words.
SliceViews.FEEDBACK_CATEGORIES = table.freeze({
	table.freeze({ id = "bug", label = "Bug" }),
	table.freeze({ id = "suggestion", label = "Suggestion" }),
	table.freeze({ id = "feature", label = "Feature idea" }),
	table.freeze({ id = "balance", label = "Balance" }),
	table.freeze({ id = "uiux", label = "UI / UX" }),
	table.freeze({ id = "other", label = "Other" }),
})
SliceViews.FEEDBACK_MAX_CHARACTERS = 750 -- the server limit (FeedbackPolicy.MAX_CHARACTERS)
SliceViews.FEEDBACK_PRIVACY = "Basic game and device info (your username, level, where you "
	.. "are in the game, input type) is attached so we can look into it. "
	.. "Please don't include personal details."

-- What the Feedback panel says after feedback.submit: the text and whether it was sent. Only a
-- confirmed delivery reads as sent.
function SliceViews.feedbackResult(result: { [string]: any }?): (string, boolean)
	if result and result.ok and typeof(result.data) == "table" then
		local reportId = result.data.reportId
		if typeof(reportId) == "string" then
			return "Got it. Thanks for helping improve SPOOKSIDE. Report " .. reportId, true
		end
	end
	local code = if result then result.code else nil
	if code == "FEEDBACK_COOLDOWN" and result and typeof(result.data) == "table" then
		local wait = result.data.retryIn
		if typeof(wait) == "number" and wait > 0 then
			return string.format("Thanks! You can send more feedback in %d s.", math.ceil(wait)),
				false
		end
	end
	return SliceViews.errorText(code), false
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
	["match aborted"] = "The round ended early, so it didn't count.",
	["insufficient participation"] = "Grab the pumpkin to earn from a match!",
	["graduated players cannot earn in the Beginner experience"] = "You've graduated: earn in Spookside now!",
}

-- The reward step's lines from the player's own result (UX/ResultsViews.forPlayer).
function SliceViews.rewardLines(view: { [string]: any }?): { string }
	local lines = {}
	if not view or view.state == "pending" then
		return { "Saving your rewards…" }
	elseif view.state == "relayed" then
		return { "Your rewards were added to your profile." }
	elseif view.state == "failed" then
		return { "We couldn't save this match's rewards." }
	elseif view.state == "notInMatch" then
		return { "You joined after this match was decided." }
	end
	if view.official == false then
		-- an uncontested Casual round is practice, not a Custom game (Match/Eligibility)
		return {
			if view.practice == true
				then "Practice rounds don't award progress."
				else "Custom games don't award progress.",
		}
	end
	if typeof(view.levelTo) == "number" then
		table.insert(
			lines,
			if view.graduationReached
				then string.format("Level %d! Spookside is open.", view.levelTo)
				else string.format("Level %d!", view.levelTo)
		)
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

-- The one-line tutorial prompt for a stage (docs/ux/COPY_DECK.md §3.1). The Yard lines that
-- need Yard stations ("Follow the lanterns", "Pounce a scarecrow") wait for the Yard; until then
-- the prompts name the action in a real Beginner match.
local ATTACKS: { [string]: string } = {
	werewolf = "Pounce at someone!",
	witch = "Cast a Hex Gust!",
	ghost = "Phase Glide through them!",
	skeleton = "Rattle apart near them!",
}

local PROMPTS: { [string]: string } = {
	movement = "Walk around the yard",
	jump = "Jump!",
	dash = "Dash!",
	grab = "Grab the pumpkin",
	throw = "Throw it! Hold for power",
	possession = "Hold it to score",
	litFuse = "Keep holding… it heats up!",
	practice = "Finish your first match",
}

function SliceViews.tutorialPrompt(stage: string?, monster: string?): string?
	if not stage or stage == "intro" then
		return nil
	end
	if stage == "attack" then
		return (monster and ATTACKS[monster]) or "Use your monster attack!"
	end
	return PROMPTS[stage]
end

-- Ranked's honest locked state for the slice (HUB_MINIMUM_SLICE §3): the real checklist.
local REQUIREMENTS: { [string]: string } = {
	level = "Reach Level 10",
	tutorial = "Finish the First Knock",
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

-- "2nd of 6 · 12.5" for the rewards header (nil when they were not in the result).
function SliceViews.placementLine(view: { [string]: any }?): string?
	if not view or typeof(view.placement) ~= "number" then
		return nil
	end
	local n = view.placement
	local suffix = if n % 10 == 1 and n % 100 ~= 11
		then "st"
		elseif n % 10 == 2 and n % 100 ~= 12 then "nd"
		elseif n % 10 == 3 and n % 100 ~= 13 then "rd"
		else "th"
	return string.format("%d%s of %d · %.1f", n, suffix, view.players or n, view.score or 0)
end

return table.freeze(SliceViews)
