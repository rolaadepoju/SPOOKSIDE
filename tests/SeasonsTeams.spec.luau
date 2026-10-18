--!strict
-- Ranked season rollover, Capture overtime and team-mode placements.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CaptureObjective = require(Shared.Modes.CaptureObjective)
local CaptureThePumpkin = require(Shared.Modes.CaptureThePumpkin)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedSeasonRollover = require(Shared.Seasons.RankedSeasonRollover)
local TeamResult = require(Shared.Modes.TeamResult)
local Fakes = require(script.Parent.Fakes)
local PlatformRuntime =
	require(game:GetService("ServerScriptService").Server.Platform.PlatformRuntime)

return {
	["season rollover archives the old season once and soft-resets"] = function()
		local profile = ProfileSchema.default()
		profile.Ranked.SeasonId = "S1"
		profile.Ranked.Rank = "Spookside Legend"
		profile.Ranked.PeakRank = "Spookside Legend"
		profile.Ranked.MMR = 2000
		profile.Ranked.PlacementsPlayed = 5
		profile.Ranked.Matches = 40
		profile.Ranked.Wins = 9
		profile.Ranked.TopFinishes = 20
		Expect.truthy(RankedSeasonRollover.rollover(profile, "S2"))
		Expect.falsy(RankedSeasonRollover.rollover(profile, "S2")) -- idempotent
		local ranked = profile.Ranked
		Expect.equal(ranked.SeasonId, "S2")
		Expect.equal(ranked.MMR, 1750, "compressed toward 1000 (75% of the distance kept)")
		Expect.equal(ranked.PlacementsPlayed, 0, "new placements every season")
		Expect.equal(ranked.Rank, "Unranked")
		Expect.equal(ranked.PeakRank, "Unranked")
		Expect.equal(ranked.Matches, 0)
		Expect.equal(ranked.Wins, 0)
		Expect.equal(ranked.TopFinishes, 0)
		local record = RankedSeasonRollover.history(profile, "S1") :: any
		Expect.equal(record.PeakRank, "Spookside Legend")
		Expect.equal(record.FinalRating, 2000)
		-- A brand-new player has nothing to archive and keeps the start rating.
		local fresh = ProfileSchema.default()
		RankedSeasonRollover.rollover(fresh, "S2")
		Expect.equal(#fresh.Ranked.History, 0)
		Expect.equal(fresh.Ranked.MMR, 1000)
	end,

	["Capture: time up with a leader wins; a tie goes to sudden death; next capture wins"] = function()
		local state = CaptureObjective.new(2)
		CaptureObjective.grab(state, 2, 1, 1, CaptureThePumpkin)
		CaptureObjective.reachBase(state, 2, CaptureThePumpkin)
		Expect.deepEqual({ CaptureObjective.timeUp(state, CaptureThePumpkin) }, { "winner", 1 })

		local tied = CaptureObjective.new(2)
		Expect.deepEqual({ CaptureObjective.timeUp(tied, CaptureThePumpkin) }, { "overtime" })
		Expect.truthy(tied.overtime)
		CaptureObjective.grab(tied, 1, 9, 2, CaptureThePumpkin)
		CaptureObjective.reachBase(tied, 1, CaptureThePumpkin)
		Expect.equal(tied.winner, 2) -- one capture in overtime ends it
		local draw = CaptureObjective.new(2)
		CaptureObjective.timeUp(draw, CaptureThePumpkin)
		Expect.deepEqual({ CaptureObjective.timeUp(draw, CaptureThePumpkin) }, { "draw" })
	end,

	["team placements: winning team first, then individual score; leavers last"] = function()
		local rows = {
			{ userId = 1, team = 1, score = 5, possession = 0, finished = true, placement = 0 },
			{ userId = 2, team = 2, score = 30, possession = 0, finished = true, placement = 0 },
			{ userId = 3, team = 2, score = 10, possession = 0, finished = true, placement = 0 },
			{ userId = 4, team = 1, score = 20, possession = 0, finished = true, placement = 0 },
			{ userId = 5, team = 2, score = 99, possession = 0, finished = false, placement = 0 },
		}
		local placed = TeamResult.place(rows, { [1] = 1, [2] = 3 })
		local order = {}
		for _, row in placed do
			table.insert(order, row.userId)
		end
		Expect.deepEqual(order, { 2, 3, 4, 1, 5 })
		Expect.equal(placed[1].placement, 1)
		Expect.equal(TeamResult.winner({ [1] = 2, [2] = 2 }), nil)
		Expect.equal(TeamResult.winner({ [1] = 1, [2] = 2, [3] = 0, [4] = 2 }), nil)
		Expect.equal(TeamResult.winner({ [1] = 3, [2] = 2, [3] = 0, [4] = 1 }), 1)
	end,

	["arrival applies the Ranked and Battle Pass season boundaries once"] = function()
		local env = Fakes.platform().server.env
		env.seasonId = "S2"
		env.currentPass = {
			id = "bp_S2",
			seasonId = "S2",
			tiers = { { tier = 1, xp = 0, free = { coins = 1 } } },
		} :: any
		local hub = Fakes.platform({ env = env })
		local profile = hub.join(1, function(p)
			Fakes.rankedReady(p)
			p.Ranked.SeasonId = "S1"
			p.Ranked.MMR = 1400
			p.Ranked.PlacementsPlayed = 5
			p.BattlePass.SeasonId = "S1"
			p.BattlePass.XP = 999
		end)
		PlatformRuntime.route(hub.server, 1)
		Expect.equal(profile.Ranked.SeasonId, "S2")
		Expect.equal(profile.Ranked.MMR, 1300)
		Expect.equal(profile.Ranked.PlacementsPlayed, 0)
		Expect.equal(profile.BattlePass.SeasonId, "S2")
		Expect.equal(profile.BattlePass.XP, 0)
		PlatformRuntime.route(hub.server, 1)
		Expect.equal(profile.Ranked.MMR, 1300, "applied once")
		Expect.equal(#profile.Ranked.History, 1)
	end,
}
