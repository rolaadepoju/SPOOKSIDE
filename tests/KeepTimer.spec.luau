--!strict
-- Keep the Pumpkin is timer-based (decision 2026-10-14): hold the pumpkin to earn points; when
-- time runs out the highest score wins. No score ends the round. The engine side (the match
-- runtime always reports scoreTargetReached = false and publishes no ScoreTarget; no client copy
-- says "first to") is checked in tools/tests/ui-static-checks.mjs rule 9.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local KeepThePumpkinRules = require(Shared.Gameplay.KeepThePumpkinRules)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchResult = require(Shared.Match.MatchResult)
local PostmatchView = require(Shared.UX.PostmatchView)

-- The facts the Keep runtime feeds the lifecycle: never a reached score target.
local KEEP = { players = 4, minPlayers = 2, allLoaded = true, scoreTargetReached = false }

local function phaseAt(state: MatchLifecycle.State, from: number, to: number): string
	for t = from, to, 0.5 do
		MatchLifecycle.advance(state, t, KEEP)
	end
	return state.phase
end

local function entry(userId: number, score: number): MatchResult.Entry
	return {
		userId = userId,
		score = score,
		possession = score,
		forcedDrops = 0,
		finished = true,
		placement = 0,
	} :: any
end

return {
	["Keep has a duration and no score cap"] = function()
		Expect.equal(KeepThePumpkin.MATCH_DURATION, 240)
		Expect.equal((KeepThePumpkin :: any).SCORE_TARGET, nil)
		Expect.equal((KeepThePumpkinRules.state :: any).winner, nil, "no score-cap winner state")
		Expect.equal((KeepThePumpkinRules.state :: any).targetLogged, nil)
	end,

	["Live runs to the clock however high the scores go (45, 100, any)"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		Expect.equal(phaseAt(state, 0, 40), "Live")
		local liveEnds = state.phaseEndsAt
		-- A carrier reaching 45, 100 or 1,000 points changes none of the facts: still Live.
		Expect.equal(phaseAt(state, 40.5, liveEnds - 1), "Live")
		Expect.equal(state.completion, nil)
		-- The timer, and only the timer, ends it.
		phaseAt(state, liveEnds - 0.5, liveEnds + 1)
		Expect.truthy(state.phase ~= "Live")
		Expect.equal(state.completion, "timer")
		Expect.near(state.endedAt :: number, liveEnds, 0.6)
	end,

	["at the end of the clock the highest final score places first"] = function()
		local ranked = MatchResult.place({ entry(1, 12.5), entry(2, 140.2), entry(3, 61) })
		Expect.equal(ranked[1].userId, 2, "140 points: no cap, so it simply leads")
		Expect.equal(ranked[2].userId, 3)
		Expect.equal(ranked[3].userId, 1)
		-- Top 3 and the scoreboard show those final timed-round scores.
		local results = {
			top = {
				{ placement = 1, userId = 2, monster = "werewolf", score = 140.2 },
				{ placement = 2, userId = 3, monster = "witch", score = 61 },
				{ placement = 3, userId = 1, monster = "ghost", score = 12.5 },
			},
			board = {
				{
					placement = 1,
					userId = 2,
					monster = "werewolf",
					score = 140.2,
					possession = 140,
				},
				{ placement = 2, userId = 3, monster = "witch", score = 61, possession = 61 },
				{ placement = 3, userId = 1, monster = "ghost", score = 12.5, possession = 12 },
			},
		}
		local names = function(id: number): string
			return "P" .. id
		end
		local top = PostmatchView.top3(results, 1, names)
		Expect.equal(top[1].score, "140.2")
		local board = PostmatchView.scoreboard(results, 1, names)
		Expect.equal(board.rows[1].score, "140.2")
		Expect.equal(board.rows[3].place, "3")
	end,

	["equal final scores share a rank on screen; the server order is presentation only"] = function()
		local results = {
			top = {
				{ placement = 1, userId = 4, monster = "witch", score = 30 },
				{ placement = 2, userId = 5, monster = "ghost", score = 30 },
				{ placement = 3, userId = 6, monster = "skeleton", score = 9 },
			},
			board = {
				{ placement = 1, userId = 4, monster = "witch", score = 30, possession = 30 },
				{ placement = 2, userId = 5, monster = "ghost", score = 30, possession = 30 },
				{ placement = 3, userId = 6, monster = "skeleton", score = 9, possession = 9 },
			},
		}
		local names = function(id: number): string
			return "P" .. id
		end
		local board = PostmatchView.scoreboard(results, 5, names)
		Expect.equal(board.rows[1].place, "=1")
		Expect.equal(board.rows[2].place, "=1", "tied: the same rank, not a hidden 2nd")
		Expect.equal(board.rows[3].place, "3")
		Expect.equal(board.header, "You tied for 1st of 3")
		local top = PostmatchView.top3(results, 5, names)
		Expect.truthy(top[1].tied)
		Expect.truthy(top[2].tied)
		Expect.falsy(top[3].tied)
		-- Tied players stand level on the podium: the same step, number and height.
		Expect.equal(top[1].rank, 1)
		Expect.equal(top[2].rank, 1, "a tie for first is never shown as a 2nd step")
		Expect.equal(top[1].plinth, "=1")
		Expect.equal(top[2].plinth, "=1")
		Expect.equal(top[2].scale, PostmatchView.WINNER_SCALE)
		Expect.equal(top[3].rank, 3)
		Expect.equal(top[3].plinth, "3")
		Expect.equal(top[3].scale, 1)
	end,
}
