--!strict
-- The postmatch sequence (docs/ui/FINAL_PASS_V1_1.md §4): Top 3 → Scoreboard → Rewards → the
-- choice. Built only from the server's frozen board (MatchState.Results: placement, userId,
-- monster, score, possession, left) and this player's own settled result
-- (PlayerGui.SpkData.Rewards, UX/ResultsViews.forPlayer). Reading these never settles or grants
-- anything, so re-rendering can never pay twice. Pure.

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local RetentionView = require(script.Parent.RetentionView)
local SliceViews = require(script.Parent.SliceViews)

local PostmatchView = {}

PostmatchView.TOP3_AUTO_SECONDS = 6 -- auto-continue with visible progress; skip any time
PostmatchView.WINNER_SCALE = 1.6 -- the winner's plinth and ribbon relative to 2nd/3rd
PostmatchView.REVEAL_ORDER = table.freeze({ 3, 2, 1 })
-- A practice round (an uncontested Casual round, Match/Eligibility).
PostmatchView.PRACTICE_TITLE = "Practice round"
PostmatchView.PRACTICE_NOTE = "Play with someone to earn."
PostmatchView.ONBOARDING_NOTE = "Yard practice: XP toward graduation only."

function PostmatchView.ordinal(n: number): string
	local suffix = if n % 10 == 1 and n % 100 ~= 11
		then "st"
		elseif n % 10 == 2 and n % 100 ~= 12 then "nd"
		elseif n % 10 == 3 and n % 100 ~= 13 then "rd"
		else "th"
	return tostring(n) .. suffix
end

-- A frozen score as printed: whole numbers plain, otherwise one decimal.
function PostmatchView.points(value: number?): string
	local v = value or 0
	if math.abs(v - math.floor(v)) < 0.05 then
		return tostring(math.floor(v + 0.5))
	end
	return string.format("%.1f", v)
end

-- Time held as "0:31" (elapsed time rounds down; a countdown clock rounds up).
function PostmatchView.held(seconds: number?): string
	local whole = math.max(0, math.floor(seconds or 0))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Shared ranks for equal final scores (Keep is timer-based: the highest score when time runs out
-- wins). The server still orders ties deterministically for settlement and Ranked
-- (MatchResult.place); that order is presentation, never a claim that one tied player won more.
local function sharedRanks(entries: { any }): ({ [any]: number }, { [any]: boolean })
	local rank: { [any]: number } = {}
	local tied: { [any]: boolean } = {}
	for _, a in entries do
		if typeof(a) == "table" and a.left ~= true and typeof(a.score) == "number" then
			local above, same = 0, 0
			for _, b in entries do
				if typeof(b) == "table" and b.left ~= true and typeof(b.score) == "number" then
					if b.score > a.score then
						above += 1
					elseif b.score == a.score and b ~= a then
						same += 1
					end
				end
			end
			rank[a] = above + 1
			tied[a] = same > 0
		end
	end
	return rank, tied
end

local function monsterName(id: string?): string
	local def = id and MonsterCatalog.get(id)
	return if def then def.displayName else "Monster"
end

export type Slot = {
	placement: number,
	userId: number,
	name: string,
	monster: string,
	monsterName: string,
	score: string,
	isMe: boolean,
	rank: number, -- the shared rank: equal final scores stand on the same step
	plinth: string, -- the number on the stand ("=1" for a shared first)
	scale: number, -- plinth height relative to 2nd/3rd, by shared rank
	tied: boolean, -- the same final score as another player on the podium
}

-- Top 3 in placement order (1, 2, 3); missing places are absent (a 2-player match has two).
-- Placement only orders the stage left to right; height, number and the winner's light follow
-- the shared rank, so tied players stand level (Studio review: a tie for first showed a "2").
function PostmatchView.top3(
	results: { [string]: any }?,
	myId: number,
	nameOf: (number) -> string
): { Slot }
	local slots = {}
	local rank, tied = sharedRanks((results and results.top) or {})
	for _, entry in (results and results.top) or {} do
		if
			typeof(entry) == "table"
			and typeof(entry.placement) == "number"
			and entry.placement <= 3
		then
			local shared = rank[entry] or entry.placement
			local isTied = tied[entry] == true
			table.insert(slots, {
				placement = entry.placement,
				userId = entry.userId,
				name = nameOf(entry.userId),
				monster = entry.monster,
				monsterName = monsterName(entry.monster),
				score = PostmatchView.points(entry.score),
				isMe = entry.userId == myId,
				rank = shared,
				plinth = (if isTied then "=" else "") .. tostring(shared),
				scale = if shared == 1 then PostmatchView.WINNER_SCALE else 1,
				tied = isTied,
			})
		end
	end
	table.sort(slots, function(a, b)
		return a.placement < b.placement
	end)
	return slots
end

export type BoardRow = {
	place: string, -- "1", or "–" for a player who left
	userId: number,
	name: string,
	monster: string,
	held: string, -- time holding the pumpkin, "0:31"
	steals: string?, -- nil when the board does not carry steals (older servers)
	score: string,
	isMe: boolean,
	left: boolean,
	podium: boolean, -- top 3 numerals in candle serif
}

export type Board = {
	rows: { BoardRow },
	youIndex: number?,
	header: string?, -- "You placed 2nd of 12"
}

-- The full scoreboard: one row per entry in server order, exactly one YOU row (or none for a
-- player who was not in the match).
function PostmatchView.scoreboard(
	results: { [string]: any }?,
	myId: number,
	nameOf: (number) -> string
): Board
	local rows: { BoardRow } = {}
	local youIndex: number? = nil
	local myPlacement: number? = nil
	local myTied = false
	local board = (results and results.board) or {}
	local rank, tied = sharedRanks(board)
	for _, entry in board do
		if typeof(entry) ~= "table" then
			continue
		end
		local isMe = entry.userId == myId and youIndex == nil
		local left = entry.left == true
		table.insert(rows, {
			place = if left
				then "–"
				elseif tied[entry] then "=" .. tostring(rank[entry])
				else tostring(rank[entry] or entry.placement),
			userId = entry.userId,
			name = nameOf(entry.userId),
			monster = monsterName(entry.monster),
			held = PostmatchView.held(entry.possession),
			steals = if typeof(entry.steals) == "number" then tostring(entry.steals) else nil,
			score = PostmatchView.points(entry.score),
			isMe = isMe,
			left = left,
			podium = not left and typeof(entry.placement) == "number" and entry.placement <= 3,
		})
		if isMe then
			youIndex = #rows
			myPlacement = if left then entry.placement else rank[entry] or entry.placement
			myTied = tied[entry] == true
		end
	end
	return {
		rows = rows,
		youIndex = youIndex,
		header = if myPlacement and myTied
			then string.format("You tied for %s of %d", PostmatchView.ordinal(myPlacement), #rows)
			elseif myPlacement then string.format(
				"You placed %s of %d",
				PostmatchView.ordinal(myPlacement),
				#rows
			)
			else nil,
	}
end

export type Tile = { kind: string, amount: number, label: string }

export type Rewards = {
	state: string, -- PlayerResult.state, or "waiting" before the server publishes it
	kicker: string?, -- "2ND OF 12 · KEEP THE PUMPKIN"
	title: string,
	marginNote: string?, -- "Here's your haul." only when there is a haul to show
	tiles: { Tile },
	levelUp: number?,
	notes: { string }, -- withheld reasons, saving states (plain words)
	-- The server saved this match and it paid nothing (withheld, or no progress): the sheet shows
	-- the inked empty-haul slip with its NO HAUL stamp. False while saving and on every other state.
	emptyHaul: boolean,
}

-- Account XP and Monster Mastery are separate progress and are labelled as such. There is no
-- Battle Pass at launch (FeatureFlags.battlePass is off, so settlement banks no Pass XP), and the
-- postmatch haul never shows a Pass XP tile.
local TILE_LABELS: { [string]: string } = {
	xp = "ACCOUNT XP",
	coins = "COINS",
	mastery = "MASTERY",
}

-- The reward tiles from THIS match's settled result only (`matchId` must match): amounts are the
-- server's, never estimated. Before the result arrives the sheet says it is saving.
function PostmatchView.rewards(
	view: { [string]: any }?,
	matchId: string?,
	modeName: string?
): Rewards
	local result = if typeof(view) == "table"
			and matchId ~= nil
			and view.matchId == matchId
		then view
		else nil
	if not result then
		return {
			state = "waiting",
			kicker = nil,
			title = "Nice haunting!",
			marginNote = nil,
			tiles = {},
			levelUp = nil,
			notes = { "Saving your haul…" },
			emptyHaul = false,
		}
	end
	local kicker: string? = nil
	if typeof(result.placement) == "number" then
		kicker = string.upper(
			string.format(
				"%s of %d",
				PostmatchView.ordinal(result.placement),
				result.players or result.placement
			) .. (if modeName then " · " .. modeName else "")
		)
	end
	local tiles: { Tile } = {}
	local notes: { string } = {}
	if result.state == "saved" and result.official ~= false then
		for _, line in result.lines or {} do
			local label = TILE_LABELS[line.kind]
			if label and typeof(line.amount) == "number" and line.amount > 0 then
				table.insert(tiles, { kind = line.kind, amount = line.amount, label = label })
			end
		end
	end
	for _, line in SliceViews.rewardLines(result) do
		if string.sub(line, 1, 1) ~= "+" and not string.match(line, "^Level %d+") then
			table.insert(notes, line)
		end
	end
	if #tiles > 0 then
		-- "No progress this time." is only for an empty haul.
		for index = #notes, 1, -1 do
			if notes[index] == "No progress this time." then
				table.remove(notes, index)
			end
		end
		-- First-of-the-day bonuses and challenge ticks (UX/RetentionView), a few short lines.
		for _, line in RetentionView.postmatchLines(result) do
			table.insert(notes, line)
		end
	end
	-- An empty or withheld haul never celebrates: the title and margin note say so honestly.
	local haul = #tiles > 0
	-- A round nobody else played to the end is practice (Match/Eligibility): it says so, and says
	-- how to earn. Yard practice may still carry its onboarding XP tile.
	local practice = result.state == "saved" and result.practice == true
	local title = if practice
		then PostmatchView.PRACTICE_TITLE
		elseif haul then "Nice haunting!"
		else "No haul this time"
	local marginNote = if practice
		then (if result.onboarding
			then PostmatchView.ONBOARDING_NOTE
			else PostmatchView.PRACTICE_NOTE)
		elseif haul then "Here's your haul."
		else nil
	return {
		state = result.state,
		kicker = kicker,
		title = title,
		marginNote = marginNote,
		tiles = tiles,
		levelUp = if result.state == "saved" and typeof(result.levelTo) == "number"
			then result.levelTo
			else nil,
		notes = notes,
		emptyHaul = result.state == "saved" and not haul,
	}
end

export type Account = {
	level: number,
	fraction: number, -- 0..1 into the level after this match
	startFraction: number, -- where this match started inside that level (0 after a level-up)
	added: number,
	levelUp: boolean, -- this match crossed into `level`
	addedText: string, -- "+180 XP"
	levelText: string, -- "Level 7"
}

-- Account progress after THIS match's saved result (SpkData.Rewards `account`), separate from
-- Mastery: the level, the way into it and the XP this match added. Nil when no XP was paid.
function PostmatchView.account(result: any, matchId: string?): Account?
	if typeof(result) ~= "table" or matchId == nil or result.matchId ~= matchId then
		return nil
	end
	local account = result.account
	if result.state ~= "saved" or typeof(account) ~= "table" then
		return nil
	end
	local level = if typeof(account.level) == "number" then account.level else 1
	local toNext = if typeof(account.xpToNext) == "number" then account.xpToNext else 0
	local xp = if typeof(account.xp) == "number" then account.xp else 0
	local added = if typeof(account.added) == "number" then math.max(0, account.added) else 0
	local levelUp = typeof(result.levelTo) == "number" and result.levelTo == level
	return {
		level = level,
		fraction = if toNext > 0 then math.clamp(xp / toNext, 0, 1) else 1,
		startFraction = if levelUp
				or toNext <= 0
				or xp < added
			then 0
			else math.clamp((xp - added) / toNext, 0, 1),
		added = added,
		levelUp = levelUp,
		addedText = string.format("+%d XP", math.floor(added)),
		levelText = string.format("Level %d", level),
	}
end

export type Choice = {
	primary: string, -- CurrentGame.ActionId
	primaryLabel: string,
	secondary: string?, -- nil: one way on (a progression moment waits in the Yard)
	secondaryLabel: string?,
	-- More buttons beside the two (a Custom host's CHANGE MODE / CHANGE MAP), in order.
	extra: { { action: string, label: string } }?,
}

-- A Custom session's results (Shared/CustomGames/CustomLobby): the same lobby plays again. PLAY
-- AGAIN reopens the lobby (the host) or says "I'm staying" (a guest); the host may also reopen it
-- straight onto the mode or map; BACK TO SPOOKSIDE is only this player's own trip.
PostmatchView.CUSTOM_ACTIONS = table.freeze({
	playAgain = "CUSTOM_PLAY_AGAIN",
	changeMode = "CUSTOM_CHANGE_MODE",
	changeMap = "CUSTOM_CHANGE_MAP",
	leave = "CUSTOM_LEAVE",
})

function PostmatchView.customChoice(isHost: boolean): Choice
	local actions = PostmatchView.CUSTOM_ACTIONS
	return {
		primary = actions.playAgain,
		primaryLabel = "PLAY AGAIN",
		secondary = actions.leave,
		secondaryLabel = "BACK TO SPOOKSIDE",
		extra = if isHost
			then {
				{ action = actions.changeMode, label = "CHANGE MODE" },
				{ action = actions.changeMap, label = "CHANGE MAP" },
			}
			else nil,
	}
end

-- The line under a Custom's results: the lobby reopening, or (a guest who said PLAY AGAIN) who it
-- waits for. `left` is seconds until the lobby reopens by itself (nil once unknown).
function PostmatchView.customCountdown(left: number?, staying: boolean, hostName: string): string
	local clock = if left then SliceViews.clock(left) else nil
	if staying then
		return if clock
			then string.format("You're in. Waiting for %s · lobby opens in %s", hostName, clock)
			else string.format("You're in. Waiting for %s", hostName)
	end
	return if clock then "Back to the lobby in " .. clock else ""
end

-- The choice after the results. Hub and THE YARD (same server): PLAY NEXT queues this server's
-- next round and BACK TO TOWN / BACK TO THE YARD is social again; neither travels and neither
-- happens by itself before the player presses (the 45 s fallback is the way back, never a round).
-- A Match server's choice leaves that server, except a Custom session's (customChoice). `current`
-- is the player's own CurrentGame view: when the server offers only the way back (a round that
-- earned a progression moment in the Yard), the choice is that one button.
function PostmatchView.choice(role: string, current: { [string]: any }?): Choice?
	local back = if role == "Beginner" then "BACK TO THE YARD" else "BACK TO TOWN"
	if role == "Hub" or role == "Beginner" then
		if
			typeof(current) == "table"
			and current.state == "postmatch"
			and current.primary == "RETURN_SOCIAL"
			and current.secondary == nil
		then
			return { primary = "RETURN_SOCIAL", primaryLabel = back }
		end
		return {
			primary = "PLAY_NEXT",
			primaryLabel = "PLAY NEXT",
			secondary = "RETURN_SOCIAL",
			secondaryLabel = back,
		}
	elseif role == "Match" then
		return {
			primary = "PLAY_NEXT",
			primaryLabel = "PLAY AGAIN",
			secondary = "RETURN_SOCIAL",
			secondaryLabel = "BACK TO SPOOKSIDE",
		}
	end
	return nil -- unconfigured test places: their local rounds repeat by themselves
end

return table.freeze(PostmatchView)
