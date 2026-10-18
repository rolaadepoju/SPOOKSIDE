--!strict
-- The Ranked rating and ladder (Ranked/RankedMath, docs/architecture/RANKED_SYSTEM.md): the
-- ladder mapping, placements, the pairwise Elo-style delta (symmetry, lobby-size normalization,
-- clamp, AFK, abandon), exactly-once settlement and the v5 profile migration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedMath = require(Shared.Ranked.RankedMath)
local RankedSummary = require(Shared.Ranked.RankedSummary)

local CONFIG = RankedMath.CONFIG
local PLAYER = { level = 20, graduated = true }

-- A lobby of `n` seats at `rating`, placed 1..n in seat order.
local function lobby(n: number, rating: number?): { RankedMath.Seat }
	local seats = {}
	for i = 1, n do
		table.insert(seats, {
			userId = i,
			rating = rating or 1000,
			placement = i,
			abandoned = false,
			participated = true,
		})
	end
	return seats
end

local function deltaOf(seats: { RankedMath.Seat }, index: number, played: number?): number
	return RankedMath.outcome(seats[index], seats, played or CONFIG.PLACEMENTS).delta
end

-- A frozen Ranked result: `n` players, user `i` places i-th by score.
local function rankedResult(n: number, matchId: string, overrides: { [number]: any }?)
	local entries = {}
	for userId = 1, n do
		local stats: { [string]: any } = { score = 100 - userId, possession = 50 - userId }
		for key, value in (overrides and overrides[userId]) or {} do
			stats[key] = value
		end
		table.insert(entries, Fixtures.entry(userId, stats))
	end
	return MatchResult.freeze(Fixtures.result("Ranked", entries, { matchId = matchId }))
end

return {
	["the ladder is Bronze III .. Diamond I, then Master, Nightmare and Spookside Legend"] = function()
		local names = {}
		for _, rung in RankedMath.LADDER do
			table.insert(names, rung.name)
		end
		Expect.deepEqual(names, {
			"Bronze III",
			"Bronze II",
			"Bronze I",
			"Silver III",
			"Silver II",
			"Silver I",
			"Gold III",
			"Gold II",
			"Gold I",
			"Platinum III",
			"Platinum II",
			"Platinum I",
			"Diamond III",
			"Diamond II",
			"Diamond I",
			"Master",
			"Nightmare",
			"Spookside Legend",
		})
		for _, gone in { "Haunted", "Crowned", "Wick", "Ember", "Lantern" } do
			Expect.equal(RankedMath.rankOrder(gone), 0, gone .. " is not a rank")
			Expect.falsy(RankedMath.isRank(gone))
		end
	end,

	["every rung has a badge key: rank_<tier>_<numeral> for divisions, rank_<tier> for bands"] = function()
		local keys = {}
		for _, rung in RankedMath.LADDER do
			Expect.equal(RankedMath.keyOf(rung.name), rung.key)
			Expect.falsy(keys[rung.key], "keys are unique: " .. rung.key)
			keys[rung.key] = true
		end
		Expect.equal(RankedMath.LADDER[1].key, "rank_bronze_3", "the entry division is III")
		Expect.equal(RankedMath.LADDER[3].key, "rank_bronze_1")
		Expect.equal(RankedMath.keyOf("Gold II"), "rank_gold_2")
		Expect.equal(RankedMath.keyOf("Master"), "rank_master")
		Expect.equal(RankedMath.keyOf("Spookside Legend"), "rank_spookside_legend")
		Expect.equal(RankedMath.keyOf("Unranked"), nil)
	end,

	["ladder mapping: fixed thresholds, division III is the entry, bands at the top"] = function()
		Expect.equal(RankedMath.rankFor(0), "Bronze III")
		Expect.equal(RankedMath.rankFor(749), "Bronze III")
		Expect.equal(RankedMath.rankFor(750), "Bronze II")
		Expect.equal(RankedMath.rankFor(800), "Bronze I")
		Expect.equal(RankedMath.rankFor(849), "Bronze I")
		Expect.equal(RankedMath.rankFor(850), "Silver III")
		Expect.equal(RankedMath.rankFor(999), "Silver I")
		Expect.equal(RankedMath.rankFor(1000), "Gold III", "the start rating sits at Gold III")
		Expect.equal(RankedMath.rankFor(1149), "Gold I")
		Expect.equal(RankedMath.rankFor(1150), "Platinum III")
		Expect.equal(RankedMath.rankFor(1300), "Diamond III")
		Expect.equal(RankedMath.rankFor(1449), "Diamond I")
		Expect.equal(RankedMath.rankFor(1450), "Master")
		Expect.equal(RankedMath.rankFor(1549), "Master")
		Expect.equal(RankedMath.rankFor(1550), "Nightmare")
		Expect.equal(RankedMath.rankFor(1699), "Nightmare")
		Expect.equal(RankedMath.rankFor(1700), "Spookside Legend")
		Expect.equal(RankedMath.rankFor(5000), "Spookside Legend")
		Expect.truthy(RankedMath.rankOrder("Gold II") > RankedMath.rankOrder("Gold III"))
		Expect.truthy(RankedMath.rankOrder("Gold I") > RankedMath.rankOrder("Gold II"))
		Expect.truthy(RankedMath.rankOrder("Silver III") > RankedMath.rankOrder("Bronze I"))
		Expect.truthy(RankedMath.rankOrder("Nightmare") > RankedMath.rankOrder("Master"))
		Expect.truthy(RankedMath.rankOrder("Spookside Legend") > RankedMath.rankOrder("Nightmare"))
		Expect.equal(RankedMath.rankOrder("Spookside Legend"), 18)
		Expect.equal(RankedMath.tierOf("Platinum II"), "Platinum")
		Expect.equal(RankedMath.tierOf("Spookside Legend"), "Spookside Legend")
		Expect.equal(RankedMath.tierOf("Unranked"), "Unranked")
		-- Monotonic: a higher rating is never a lower rank.
		local last = 0
		for rating = 0, 2600, 7 do
			local order = RankedMath.rankOrder(RankedMath.rankFor(rating))
			Expect.truthy(order >= last)
			last = order
		end
	end,

	["Spookside Legend sits above the whole simulated season spread"] = function()
		-- Balance sim spread (RankedMath CONFIG comment): P90 ~1220, top ~1570. Legend must be out of
		-- reach of that, and Master and Nightmare inside the tail.
		local legend = RankedMath.LADDER[#RankedMath.LADDER]
		Expect.truthy(legend.floor >= 1650, "Legend needs a floor well above the simulated top")
		Expect.truthy(RankedMath.rankOrder(RankedMath.rankFor(1570)) < 18)
		Expect.equal(legend.ceiling, math.huge)
	end,

	["division progress counts points into the current division"] = function()
		local p = RankedMath.progress(1062)
		Expect.equal(p.into, 12, "12 points into Gold II")
		Expect.equal(p.span, CONFIG.DIVISION)
		Expect.equal(RankedMath.progress(1450).span, 100, "Master is a 100-point band")
		Expect.equal(RankedMath.progress(1550).span, 150, "Nightmare runs up to the Legend floor")
		Expect.equal(RankedMath.progress(2500).fraction, 1, "Spookside Legend is open-ended")
		Expect.equal(RankedMath.progress(120).span, CONFIG.DIVISION, "Bronze III below its floor")
	end,

	["profile defaults agree with RankedMath"] = function()
		local ranked = ProfileSchema.newRanked()
		Expect.equal(ranked.MMR, CONFIG.START_RATING)
		Expect.equal(ranked.Rank, CONFIG.UNRANKED)
		Expect.equal(ranked.PeakRank, CONFIG.UNRANKED)
		Expect.equal(ranked.PlacementsPlayed, 0)
	end,

	["Unranked until 5 placements, then the rank comes from the rating"] = function()
		for played = 0, CONFIG.PLACEMENTS - 1 do
			Expect.equal(RankedMath.visibleRank(1210, played), "Unranked")
		end
		Expect.equal(RankedMath.visibleRank(1210, CONFIG.PLACEMENTS), "Platinum II")
		Expect.equal(RankedMath.change("Unranked", "Gold III"), "placed")
		Expect.equal(RankedMath.change("Gold III", "Gold II"), "promoted")
		Expect.equal(RankedMath.change("Silver III", "Bronze I"), "demoted")
		Expect.equal(RankedMath.change("Gold III", "Gold III"), nil)
	end,

	["placements use the larger K and the wider clamp"] = function()
		local seats = lobby(8)
		Expect.equal(RankedMath.kFor(0), CONFIG.K_PLACEMENT)
		Expect.equal(RankedMath.kFor(CONFIG.PLACEMENTS - 1), CONFIG.K_PLACEMENT)
		Expect.equal(RankedMath.kFor(CONFIG.PLACEMENTS), CONFIG.K)
		-- Winning an even lobby: K * (N-1 - (N-1)/2) / (N-1) = K / 2.
		Expect.equal(deltaOf(seats, 1, 0), CONFIG.K_PLACEMENT // 2)
		Expect.equal(deltaOf(seats, 1), CONFIG.K // 2)
	end,

	["pairwise delta is symmetric: an even lobby sums to (about) zero"] = function()
		for _, n in { 4, 7, 16 } do
			local seats = lobby(n)
			local sum = 0
			for i = 1, n do
				sum += deltaOf(seats, i)
			end
			Expect.truthy(math.abs(sum) <= n // 2, "rounding only, n=" .. n)
			Expect.equal(deltaOf(seats, 1), -deltaOf(seats, n), "first and last mirror")
		end
	end,

	["placement order decides: higher finish never earns less"] = function()
		local seats = lobby(16)
		for i = 2, 16 do
			Expect.truthy(deltaOf(seats, i - 1) >= deltaOf(seats, i))
		end
		Expect.truthy(deltaOf(seats, 1) > 0 and deltaOf(seats, 16) < 0)
	end,

	["lobby size is normalized: winning 4 or 16 even players is worth the same"] = function()
		Expect.equal(deltaOf(lobby(4), 1), deltaOf(lobby(16), 1))
		Expect.equal(deltaOf(lobby(4), 4), deltaOf(lobby(16), 16))
	end,

	["an upset pays more than an expected win"] = function()
		local seats = lobby(8)
		seats[1].rating = 800 -- the weakest player wins
		local upset = deltaOf(seats, 1)
		seats[1].rating = 1200 -- the strongest player wins
		local expected = deltaOf(seats, 1)
		Expect.truthy(upset > expected and expected > 0)
	end,

	["the per-match delta is clamped"] = function()
		local seats = lobby(16, 2400)
		seats[1].rating = 200 -- a huge upset
		Expect.equal(deltaOf(seats, 1), CONFIG.MAX_DELTA)
		Expect.equal(deltaOf(seats, 1, 0), CONFIG.MAX_DELTA_PLACEMENT)
		local fall = lobby(16, 200)
		fall[16].rating = 2400
		Expect.equal(deltaOf(fall, 16), -CONFIG.MAX_DELTA)
	end,

	["an AFK / non-participant can lose but never gain"] = function()
		local seats = lobby(8)
		seats[1].participated = false
		Expect.equal(deltaOf(seats, 1), 0, "first place without taking part")
		seats[8].participated = false
		Expect.truthy(deltaOf(seats, 8) < 0, "still loses at the bottom")
	end,

	["an abandon counts as last place whatever its placement field"] = function()
		local seats = lobby(8)
		seats[1].abandoned = true -- placement 1, but left
		local left = deltaOf(seats, 1)
		Expect.equal(left, deltaOf(lobby(8), 8), "same as finishing last")
		-- Two leavers tie each other and sit below every finisher.
		seats[2].abandoned = true
		Expect.equal(RankedMath.actual(seats[1], seats[2]), 0.5)
		Expect.equal(RankedMath.actual(seats[3], seats[1]), 1)
	end,

	["below the minimum lobby the match is unrated"] = function()
		local seats = lobby(CONFIG.MIN_LOBBY - 1)
		local outcome = RankedMath.outcome(seats[1], seats, 0)
		Expect.falsy(outcome.rated)
		Expect.equal(outcome.reason, "smallLobby")
		Expect.equal(outcome.delta, 0)
		Expect.truthy(RankedMath.outcome(lobby(4)[1], lobby(4), 0).rated)
	end,

	["raw Pumpkin score does not move the rating, only placement does"] = function()
		local a = ProfileSchema.default()
		local b = ProfileSchema.default()
		local ctx = { mmrByUser = {} }
		local low = rankedResult(8, "m-score-low")
		local high = rankedResult(8, "m-score-high", { [1] = { score = 400, possession = 300 } })
		MatchSettlement.settle(a, low, 1, PLAYER, ctx, 1)
		MatchSettlement.settle(b, high, 1, PLAYER, ctx, 1)
		Expect.equal(a.Ranked.MMR, b.Ranked.MMR)
	end,

	["settlement: 5 placements reveal the rank; exactly once per match id"] = function()
		local profile = ProfileSchema.default()
		local ctx = { mmrByUser = {} }
		for i = 1, CONFIG.PLACEMENTS do
			local result = rankedResult(8, "m-placement-" .. i)
			local line = (
				MatchSettlement.settle(profile, result, 1, PLAYER, ctx, i).ranked :: any
			) :: MatchSettlement.RankedLine
			Expect.truthy(line.inPlacements)
			Expect.equal(line.placementsPlayed, i)
			if i < CONFIG.PLACEMENTS then
				Expect.equal(line.newRank, "Unranked")
			else
				Expect.equal(line.change, "placed")
				Expect.equal(line.newRank, RankedMath.rankFor(profile.Ranked.MMR))
			end
			-- A retried settlement of the same match never applies twice.
			local before = profile.Ranked.MMR
			Expect.equal(
				MatchSettlement.settle(profile, result, 1, PLAYER, ctx, i + 100).ranked,
				nil
			)
			Expect.equal(profile.Ranked.MMR, before)
		end
		Expect.truthy(
			profile.Ranked.MMR > 1000 + CONFIG.K_PLACEMENT,
			"five wins at K 64 climb fast"
		)
		Expect.equal(profile.Ranked.PlacementsPlayed, CONFIG.PLACEMENTS)
		Expect.equal(profile.Ranked.Matches, CONFIG.PLACEMENTS)
		Expect.equal(profile.Ranked.Wins, CONFIG.PLACEMENTS)
		Expect.equal(profile.Ranked.PeakRank, profile.Ranked.Rank)
		-- After placements the normal K applies.
		local line = (
			MatchSettlement.settle(
				profile,
				rankedResult(8, "m-after-placements"),
				1,
				PLAYER,
				ctx,
				9
			).ranked :: any
		) :: MatchSettlement.RankedLine
		Expect.falsy(line.inPlacements)
		Expect.truthy(line.delta <= CONFIG.MAX_DELTA)
	end,

	["settlement: a small lobby is unrated and does not count as a placement"] = function()
		local profile = ProfileSchema.default()
		local summary = MatchSettlement.settle(
			profile,
			rankedResult(3, "m-small-lobby"),
			1,
			PLAYER,
			{ mmrByUser = {} },
			1
		)
		local line = summary.ranked :: MatchSettlement.RankedLine
		Expect.falsy(line.rated)
		Expect.equal(line.delta, 0)
		Expect.equal(profile.Ranked.PlacementsPlayed, 0)
		Expect.equal(profile.Ranked.Matches, 0)
		Expect.equal(profile.Ranked.MMR, 1000)
	end,

	["settlement: every seat is judged against the frozen lobby snapshot"] = function()
		local ctx = { mmrByUser = {} :: { [number]: number } }
		for userId = 1, 8 do
			ctx.mmrByUser[userId] = 1000 + userId * 50
		end
		local result = rankedResult(8, "m-snapshot")
		local total = 0
		for userId = 1, 8 do
			local profile = ProfileSchema.default()
			profile.Ranked.MMR = ctx.mmrByUser[userId]
			profile.Ranked.PlacementsPlayed = CONFIG.PLACEMENTS
			local line = (
				MatchSettlement.settle(profile, result, userId, PLAYER, ctx, 1).ranked :: any
			) :: MatchSettlement.RankedLine
			total += line.delta
		end
		Expect.truthy(math.abs(total) <= 4, "zero-sum up to rounding")
	end,

	["the Hub summary never carries the raw rating"] = function()
		local profile = ProfileSchema.default()
		profile.Ranked.MMR = 1234
		profile.Ranked.PlacementsPlayed = 2
		local unplaced = RankedSummary.forProfile(profile, "S1")
		Expect.equal(unplaced.rank, "Unranked")
		Expect.equal(unplaced.progress, nil)
		Expect.equal(unplaced.seasonName, "Haunted Harvest")
		profile.Ranked.PlacementsPlayed = 5
		local placed = RankedSummary.forProfile(profile, "S1")
		Expect.equal(placed.rank, "Platinum II")
		Expect.equal(placed.nextRank, "Platinum I")
		Expect.equal((placed.progress :: any).into, 34)
		for _, value in placed :: any do
			Expect.truthy(value ~= 1234, "no raw rating in the summary")
		end
	end,

	["migration v5: RP is removed, the rating kept, the rank re-derived"] = function()
		local v4 = ProfileSchema.default() :: any
		v4.Version = 4
		v4.Ranked = {
			SeasonId = nil,
			MMR = 1333,
			RP = 640,
			Rank = "Gold III",
			PlacementsPlayed = 22,
			PeakRank = "Platinum III",
			History = { { SeasonId = "S0", PeakRank = "Master", FinalRP = 1700 } },
		}
		v4.RankedStats.Matches = 22
		v4.RankedStats.Wins = 3
		v4.RankedStats.Top3 = 9
		v4.MatchHistory = { { MatchId = "m1", MatchType = "Ranked", RPDelta = 18 } }
		local loaded = ProfileMigrations.load(v4)
		local ranked = loaded.profile.Ranked :: any
		Expect.equal(loaded.profile.Version, ProfileSchema.VERSION)
		Expect.equal(ranked.RP, nil)
		Expect.equal(ranked.MMR, 1333)
		Expect.equal(ranked.PlacementsPlayed, CONFIG.PLACEMENTS)
		Expect.equal(ranked.Rank, "Diamond III", "1333 is the entry division of Diamond")
		Expect.equal(ranked.PeakRank, "Diamond III")
		Expect.equal(ranked.Matches, 22)
		Expect.equal(ranked.Wins, 3)
		Expect.equal(ranked.TopFinishes, 9)
		Expect.equal(ranked.History[1].FinalRating, 1333)
		Expect.equal(ranked.History[1].FinalRP, nil)
		Expect.equal((loaded.profile.MatchHistory[1] :: any).RPDelta, nil)
		Expect.deepEqual(ProfileMigrations.shapeProblems(loaded.profile :: any), {})
		-- A player who had not finished placements stays Unranked.
		local fresh = ProfileSchema.default() :: any
		fresh.Version = 4
		fresh.Ranked = {
			MMR = 1000,
			RP = 0,
			Rank = "Bronze III",
			PlacementsPlayed = 2,
			PeakRank = "Bronze III",
			History = {},
		}
		local migrated = ProfileMigrations.load(fresh).profile.Ranked
		Expect.equal(migrated.Rank, "Unranked")
		Expect.equal(migrated.PlacementsPlayed, 2)
	end,

	["migration v7: stored rank names move to the canonical ladder, rating untouched"] = function()
		-- (v6 name, rating) -> v7 name. The v6 ladder had division I lowest; Haunted and Crowned
		-- became Master and Nightmare, and Crowned at the Legend floor shows as Legend.
		local cases: { { string | number } } = {
			{ "Bronze I", 600, "Bronze III" },
			{ "Bronze II", 760, "Bronze II" },
			{ "Bronze III", 820, "Bronze I" },
			{ "Gold I", 1000, "Gold III" },
			{ "Gold III", 1120, "Gold I" },
			{ "Diamond I", 1310, "Diamond III" },
			{ "Diamond III", 1420, "Diamond I" },
			{ "Haunted", 1500, "Master" },
			{ "Crowned", 1600, "Nightmare" },
			{ "Crowned", 1700, "Spookside Legend" },
			{ "Crowned", 1950, "Spookside Legend" },
		}
		for _, case in cases do
			local v6 = ProfileSchema.default() :: any
			v6.Version = 6
			v6.Ranked.MMR = case[2]
			v6.Ranked.Rank = case[1]
			v6.Ranked.PeakRank = case[1]
			v6.Ranked.PlacementsPlayed = CONFIG.PLACEMENTS
			v6.Ranked.Matches = 12
			v6.Ranked.Wins = 3
			local loaded = ProfileMigrations.load(v6)
			local ranked = loaded.profile.Ranked
			Expect.equal(ranked.Rank, case[3], tostring(case[1]) .. " @ " .. tostring(case[2]))
			Expect.equal(ranked.PeakRank, case[3])
			Expect.equal(ranked.MMR, case[2], "the rating never moves")
			Expect.equal(ranked.Matches, 12)
			Expect.equal(ranked.Wins, 3)
			Expect.equal(ranked.PlacementsPlayed, CONFIG.PLACEMENTS)
			-- The migrated name is what the live ladder derives for that rating.
			Expect.equal(ranked.Rank, RankedMath.visibleRank(ranked.MMR, ranked.PlacementsPlayed))
			Expect.deepEqual(ProfileMigrations.shapeProblems(loaded.profile :: any), {})
		end
	end,

	["migration v7: peak and season history are renamed, a peak is never below the rank"] = function()
		local v6 = ProfileSchema.default() :: any
		v6.Version = 6
		v6.Ranked.MMR = 1250
		v6.Ranked.PlacementsPlayed = CONFIG.PLACEMENTS
		v6.Ranked.Rank = "Platinum III"
		v6.Ranked.PeakRank = "Diamond II" -- fell back from a higher peak
		v6.Ranked.History = {
			{ SeasonId = "S0", PeakRank = "Haunted", FinalRating = 1480 },
			{ SeasonId = "S00", PeakRank = "Silver I", FinalRating = 900 },
			{ SeasonId = "Sx", PeakRank = "Wick", FinalRating = 900 },
		}
		local ranked = ProfileMigrations.load(v6).profile.Ranked
		Expect.equal(ranked.Rank, "Platinum I")
		Expect.equal(ranked.PeakRank, "Diamond II")
		Expect.equal(ranked.History[1].PeakRank, "Master")
		Expect.equal(ranked.History[2].PeakRank, "Silver III")
		Expect.equal(ranked.History[3].PeakRank, "Wick", "a pre-v6 display name is left alone")
		Expect.equal(ranked.History[1].FinalRating, 1480)

		-- A peak below the (renamed) rank is lifted to it.
		local odd = ProfileSchema.default() :: any
		odd.Version = 6
		odd.Ranked.MMR = 1500
		odd.Ranked.PlacementsPlayed = CONFIG.PLACEMENTS
		odd.Ranked.Rank = "Haunted"
		odd.Ranked.PeakRank = "Gold I"
		local lifted = ProfileMigrations.load(odd).profile.Ranked
		Expect.equal(lifted.Rank, "Master")
		Expect.equal(lifted.PeakRank, "Master")

		-- Unranked and damaged values stay safe.
		local unranked = ProfileSchema.default() :: any
		unranked.Version = 6
		unranked.Ranked.Rank = "Unranked"
		unranked.Ranked.PeakRank = "Unranked"
		local plain = ProfileMigrations.load(unranked).profile.Ranked
		Expect.equal(plain.Rank, "Unranked")
		Expect.equal(plain.PeakRank, "Unranked")
		local damaged = ProfileSchema.default() :: any
		damaged.Version = 6
		damaged.Ranked.Rank = "Haunted Harvest"
		damaged.Ranked.PeakRank = 12
		local safe = ProfileMigrations.load(damaged).profile.Ranked
		Expect.equal(safe.Rank, "Unranked")
		Expect.equal(safe.PeakRank, "Unranked")
	end,

	["migration v7 chains from v5 without renaming twice"] = function()
		local v5 = ProfileSchema.default() :: any
		v5.Version = 5
		v5.Ranked = {
			MMR = 1010,
			RP = 100,
			Rank = "Silver III",
			PlacementsPlayed = 9,
			PeakRank = "Silver III",
			History = {},
		}
		v5.RankedStats.Matches = 9
		local loaded = ProfileMigrations.load(v5)
		Expect.equal(loaded.profile.Version, ProfileSchema.VERSION)
		-- 1010: Gold III on the canonical ladder (v6 named the same rung Gold I).
		Expect.equal(loaded.profile.Ranked.Rank, "Gold III")
		Expect.equal(loaded.profile.Ranked.PeakRank, "Gold III")
		-- Loading the migrated profile again changes nothing (idempotent at the current version).
		local again = ProfileMigrations.load(loaded.profile)
		Expect.equal(again.profile.Ranked.Rank, "Gold III")
		Expect.equal(again.migratedFrom, ProfileSchema.VERSION)
	end,
}
