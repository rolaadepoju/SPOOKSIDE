--!strict
-- The postmatch sequence (docs/ui/FINAL_PASS_V1_1.md §4): Top 3 → Scoreboard → Rewards → the
-- choice. Built only from the server's frozen board (MatchState.Results: placement, userId,
-- monster, score, possession, left) and this player's own settled result
-- (PlayerGui.SpkData.Rewards, UX/ResultsViews.forPlayer). Reading these never settles or grants
-- anything, so re-rendering can never pay twice. Pure.

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SliceViews = require(script.Parent.SliceViews)

local PostmatchView = {}

PostmatchView.TOP3_AUTO_SECONDS = 6 -- auto-continue with visible progress; skip any time
PostmatchView.WINNER_SCALE = 1.6 -- the winner's plinth and ribbon relative to 2nd/3rd
PostmatchView.REVEAL_ORDER = table.freeze({ 3, 2, 1 })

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
}

local TILE_LABELS: { [string]: string } = {
	xp = "XP",
	coins = "COINS",
	mastery = "MASTERY",
	passXp = "PASS XP",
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
	end
	-- An empty or withheld haul never celebrates: the title and margin note say so honestly.
	local haul = #tiles > 0
	return {
		state = result.state,
		kicker = kicker,
		title = if haul then "Nice haunting!" else "No haul this time",
		marginNote = if haul then "Here's your haul." else nil,
		tiles = tiles,
		levelUp = if result.state == "saved" and typeof(result.levelTo) == "number"
			then result.levelTo
			else nil,
		notes = notes,
	}
end

export type Choice = {
	primary: string, -- CurrentGame.ActionId
	primaryLabel: string,
	secondary: string,
	secondaryLabel: string,
}

-- The choice after the results. Hub (same server): PLAY NEXT queues this Hub's next round and
-- BACK TO TOWN is social again; neither travels. A Match server's choice leaves that server.
function PostmatchView.choice(role: string): Choice?
	if role == "Hub" then
		return {
			primary = "PLAY_NEXT",
			primaryLabel = "PLAY NEXT",
			secondary = "RETURN_SOCIAL",
			secondaryLabel = "BACK TO TOWN",
		}
	elseif role == "Match" then
		return {
			primary = "PLAY_NEXT",
			primaryLabel = "PLAY AGAIN",
			secondary = "RETURN_SOCIAL",
			secondaryLabel = "BACK TO SPOOKSIDE",
		}
	end
	return nil -- Beginner and test places: the next round starts by itself
end

return table.freeze(PostmatchView)
