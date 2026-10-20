--!strict
-- The Hub plaza's leaderboard notice boards (UX/HubBoardView): which Social-book boards hang where
-- and the words on them, from the same `query.leaderboard` answer the book reads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local HubBoardView = require(ReplicatedStorage.Shared.UX.HubBoardView)
local LeaderboardCatalog = require(ReplicatedStorage.Shared.Leaderboards.LeaderboardCatalog)
local SocialBookView = require(ReplicatedStorage.Shared.UX.SocialBookView)

local function reply(count: number): any
	local rows = {}
	for index = 1, count do
		table.insert(rows, { userId = 100 + index, value = 50 - index })
	end
	return { ok = true, data = { rows = rows } }
end

local function nameOf(userId: number): string?
	return "Neighbour" .. userId
end

return {
	["every placement is a real Social book board over a real leaderboard"] = function()
		Expect.truthy(#HubBoardView.PLACEMENTS >= 1 and #HubBoardView.PLACEMENTS <= 2)
		local sides: { [number]: boolean } = {}
		for _, placement in HubBoardView.PLACEMENTS do
			local board = SocialBookView.board(placement.boardId)
			Expect.equal(board.id, placement.boardId, "the book offers it")
			local def = LeaderboardCatalog.get(board.boardId)
			Expect.truthy(def ~= nil)
			Expect.truthy(
				LeaderboardCatalog.supports(def :: any, board.window :: any),
				"the window exists"
			)
			Expect.truthy(board.window ~= "season", "plaza boards need no season id")
			Expect.falsy(sides[placement.side], "one board per side")
			sides[placement.side] = true
			Expect.truthy(SocialBookView.request(board, "global", nil) ~= nil)
			Expect.truthy(HubBoardView.known(placement.boardId))
		end
		Expect.falsy(HubBoardView.known("nonsense"))
	end,

	["a ready board shows the top few entries by name and value"] = function()
		local panel = HubBoardView.panel("keepers", reply(9), nameOf, 1, 0)
		Expect.equal(panel.state, "ready")
		Expect.equal(#panel.rows, HubBoardView.ROWS)
		Expect.equal(panel.rows[1].rank, 1)
		Expect.equal(panel.rows[1].name, "Neighbour101")
		Expect.equal(panel.rows[1].value, "49 wins")
		Expect.equal(panel.title, "TOP KEEPERS")
		Expect.equal(panel.note, "")
	end,

	["a person is a name, never an id"] = function()
		local panel = HubBoardView.panel("keepers", reply(3), function()
			return nil
		end, 1, 0)
		for _, row in panel.rows do
			Expect.falsy(string.find(row.name, "%d"), "no id in the name")
		end
	end,

	["loading, empty and unreachable boards say so quietly and keep no rows"] = function()
		local loading = HubBoardView.panel("week", nil, nameOf, 1, nil)
		Expect.equal(loading.state, "loading")
		Expect.equal(#loading.rows, 0)
		local empty = HubBoardView.panel("week", reply(0), nameOf, 1, 0)
		Expect.equal(empty.state, "empty")
		Expect.truthy(empty.note ~= "")
		local down =
			HubBoardView.panel("week", { ok = false, code = "SERVICE_UNAVAILABLE" }, nameOf, 1, 0)
		Expect.equal(down.state, "unavailable")
		Expect.equal(down.note, "Check back soon.")
		Expect.equal(#down.rows, 0)
	end,

	["the refresh is slow"] = function()
		Expect.truthy(HubBoardView.REFRESH_SECONDS >= 60)
		Expect.equal(#HubBoardView.boardIds(), #HubBoardView.PLACEMENTS)
	end,
}
