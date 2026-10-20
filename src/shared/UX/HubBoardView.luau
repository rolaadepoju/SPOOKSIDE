--!strict
-- The notice boards in the Hub plaza (docs/launch/GAP_LEDGER_2026-10-20.md §8): the top few
-- entries of two Social-book leaderboards, printed on the authored CS_NoticeBoard kit mesh. Pure
-- and headless-tested. The server places the boards (Maps/HubPlaza) and answers
-- `query.leaderboard` (the same path, policy and cache as the Social book); this module only
-- decides which boards hang where and turns an answer into the words on the board.
--
-- A board that cannot be read says so quietly and tries again on the next slow refresh; it never
-- blocks anything and never prints an id (a person is a name or "A neighbour").

local SocialBookView = require(script.Parent.SocialBookView)

local HubBoardView = {}

HubBoardView.TAG = "HubBoard" -- on each board's face part (the text canvas)
HubBoardView.ATTRIBUTE = "BoardId" -- the Social book board id the face shows
HubBoardView.REFRESH_SECONDS = 90 -- TUNABLE: a slow timer; the server caches each page as well
HubBoardView.ROWS = 5

-- Which Social-book board hangs on which notice board (HubPlaza places both).
HubBoardView.PLACEMENTS = table.freeze({
	table.freeze({ boardId = "keepers", side = 1 }),
	table.freeze({ boardId = "week", side = -1 }),
})

export type Row = { rank: number, name: string, value: string, isYou: boolean }

export type Panel = {
	title: string,
	state: "loading" | "unavailable" | "empty" | "ready" | "noSeason",
	note: string, -- one quiet line under the title (empty when the rows speak)
	rows: { Row },
}

-- The words for one board. `reply`: the `query.leaderboard` answer (nil while it is unread).
-- `age`: seconds since it arrived.
function HubBoardView.panel(
	boardId: string,
	reply: any,
	nameOf: SocialBookView.NameOf?,
	myId: number,
	age: number?
): Panel
	local board = SocialBookView.board(boardId)
	local built = SocialBookView.leaderboard(reply, board, "global", nameOf, myId, age)
	local rows: { Row } = {}
	for _, row in built.rows do
		if #rows >= HubBoardView.ROWS then
			break
		end
		table.insert(rows, {
			rank = row.rank,
			name = row.name,
			value = row.valueText or "",
			isYou = row.isYou,
		})
	end
	local note = ""
	if built.state == "loading" then
		note = "Reading the board…"
	elseif built.state == "unavailable" then
		note = "Check back soon."
	elseif built.state == "empty" then
		note = "No names yet. Be the first."
	elseif built.state == "noSeason" then
		note = "Between seasons."
	end
	return { title = string.upper(board.label), state = built.state, note = note, rows = rows }
end

-- Every id the boards are asked for, once each, in placement order.
function HubBoardView.boardIds(): { string }
	local out: { string } = {}
	for _, placement in HubBoardView.PLACEMENTS do
		table.insert(out, placement.boardId)
	end
	return out
end

-- Whether a board id is one the plaza hangs (a face part with any other id stays blank).
function HubBoardView.known(boardId: string): boolean
	for _, placement in HubBoardView.PLACEMENTS do
		if placement.boardId == boardId then
			return true
		end
	end
	return false
end

return table.freeze(HubBoardView)
