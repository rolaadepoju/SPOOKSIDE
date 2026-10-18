--!strict
-- A Ranked season for a whole population, settled by the REAL MatchSettlement (RankedMath: the
-- pairwise Elo-style rating, placements, the AFK guard). Players have a hidden true skill; the
-- queue groups them by rating with noise standing in for widening search windows; results come
-- from sim/MatchModel. Reports what the ladder converges to: does rank follow skill, how much does
-- sheer volume matter, how fast do the best climb, where the population sits on the ladder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedMath = require(Shared.Ranked.RankedMath)
local MatchModel = require(script.Parent.MatchModel)
local Rng = require(script.Parent.Rng)
local Stats = require(script.Parent.Stats)

local RankedSim = {}

local PLAYER = { level = 20, graduated = true }
local MONSTERS = { "werewolf", "witch", "ghost", "skeleton" }
local ATTACKS =
	{ werewolf = "pounce", witch = "hex_gust", ghost = "phase_glide", skeleton = "rattle_apart" }

type Player = {
	userId: number,
	z: number,
	activity: number, -- relative chance to queue each round
	profile: any,
	matches: number,
	behaviour: string,
	reached: { [string]: number }, -- tier -> matches played when first reached
}

-- Tier names in ladder order, Unranked first (index 0 in reports).
local TIERS: { string } = {}
for _, tier in RankedMath.CONFIG.TIERS do
	table.insert(TIERS, tier.name)
end
RankedSim.TIERS = table.freeze(TIERS)

local function tierIndex(rank: string): number
	local tier = RankedMath.tierOf(rank)
	return table.find(TIERS, tier) or 0
end

-- The rating delta by placement in an even lobby (everyone at the start rating) after placements:
-- the shape the RANKED_SYSTEM rules talk about, for a full lobby and the launch minimum.
function RankedSim.placementTable(): { [string]: { number } }
	local out = {}
	for _, size in { 16, 8, RankedMath.CONFIG.MIN_LOBBY } do
		local seats = {}
		for i = 1, size do
			table.insert(seats, {
				userId = i,
				rating = RankedMath.CONFIG.START_RATING,
				placement = i,
				abandoned = false,
				participated = true,
			})
		end
		local row = {}
		for i = 1, size do
			table.insert(
				row,
				RankedMath.outcome(seats[i], seats, RankedMath.CONFIG.PLACEMENTS).delta
			)
		end
		out[tostring(size)] = row
	end
	return out
end

local function newPlayer(rng: Rng.Rng, userId: number, behaviour: string?): Player
	return {
		userId = userId,
		z = Rng.normal(rng),
		-- Lognormal activity: most players queue a little, a few queue a lot.
		activity = math.exp(Rng.normal(rng, 0, 0.6)),
		profile = ProfileSchema.default(),
		matches = 0,
		behaviour = behaviour or "normal",
		reached = {},
	}
end

-- One season. `args.players`, `args.rounds` (queue rounds), `args.seed`.
function RankedSim.season(args: { [string]: any })
	local rng = Rng.new(args.seed or 11)
	local count = args.players or 960
	local rounds = args.rounds or 300
	local queueShare = args.queueShare or 0.35 -- share of an average player's rounds spent queued
	local players: { Player } = {}
	for index = 1, count do
		table.insert(players, newPlayer(Rng.fork(rng, "p" .. index), 90000 + index))
	end
	-- Bad-faith probe inside the same population.
	local afk = newPlayer(Rng.fork(rng, "afk"), 99001, "afk")
	afk.activity = 3
	table.insert(players, afk)
	local matchSeq = 0
	local drift: { { round: number, meanRating: number } } = {}
	for round = 1, rounds do
		local queued = {}
		for _, p in players do
			if Rng.chance(rng, math.min(1, queueShare * p.activity)) then
				table.insert(queued, { p = p, key = p.profile.Ranked.MMR + Rng.normal(rng, 0, 60) })
			end
		end
		table.sort(queued, function(a, b)
			return a.key < b.key
		end)
		local index = 1
		while index + 11 <= #queued do
			local size = math.min(16, #queued - index + 1)
			local lobby = {}
			for i = index, index + size - 1 do
				table.insert(lobby, queued[i].p)
			end
			index += size
			matchSeq += 1
			local seats = {}
			local mmr = {}
			for _, p in lobby do
				local monster = MONSTERS[1 + (p.userId + matchSeq) % 4]
				table.insert(seats, {
					userId = p.userId,
					z = p.z,
					monster = monster,
					attack = ATTACKS[monster],
					behaviour = if p.behaviour == "afk" then "afk" else nil,
				})
				mmr[p.userId] = p.profile.Ranked.MMR
			end
			local result = MatchModel.generate(rng, {
				matchId = string.format("rk%06d", matchSeq),
				matchType = "Ranked",
				beginner = false,
				startedAt = 1000 + matchSeq * 400,
				seats = seats :: any,
				seasonId = "S1",
			})
			for _, p in lobby do
				MatchSettlement.settle(
					p.profile,
					result,
					p.userId,
					PLAYER,
					{ mmrByUser = mmr },
					result.endedAt
				)
				p.matches += 1
				local tier = RankedMath.tierOf(p.profile.Ranked.Rank)
				if not p.reached[tier] then
					p.reached[tier] = p.matches
				end
			end
		end
		if round % 25 == 0 or round == rounds then
			local sum = 0
			for _, p in players do
				sum += p.profile.Ranked.MMR
			end
			table.insert(drift, { round = round, meanRating = math.floor(sum / #players) })
		end
	end

	-- Rank against skill: by skill decile.
	local legit = {}
	for _, p in players do
		if p.behaviour == "normal" then
			table.insert(legit, p)
		end
	end
	table.sort(legit, function(a, b)
		return a.z < b.z
	end)
	local deciles = {}
	for d = 1, 10 do
		local from = math.floor((d - 1) * #legit / 10) + 1
		local to = math.floor(d * #legit / 10)
		local rating, matches, tierIdx = {}, {}, {}
		for i = from, to do
			local p = legit[i]
			table.insert(rating, p.profile.Ranked.MMR)
			table.insert(matches, p.matches)
			table.insert(tierIdx, tierIndex(p.profile.Ranked.Rank))
		end
		table.insert(deciles, {
			decile = d,
			rating = Stats.summarize(rating),
			matches = Stats.summarize(matches),
			tier = Stats.summarize(tierIdx),
		})
	end
	-- Volume vs skill: average-skill players (deciles 4-7) split by matches played.
	local middle = {}
	for i = math.floor(0.3 * #legit) + 1, math.floor(0.7 * #legit) do
		table.insert(middle, legit[i])
	end
	table.sort(middle, function(a, b)
		return a.matches < b.matches
	end)
	local function ratingOf(list: { Player }, from: number, to: number)
		local rating, m = {}, {}
		for i = from, to do
			table.insert(rating, list[i].profile.Ranked.MMR)
			table.insert(m, list[i].matches)
		end
		return { rating = Stats.summarize(rating), matches = Stats.summarize(m) }
	end
	local third = math.floor(#middle / 3)
	local volume = {
		low = ratingOf(middle, 1, third),
		mid = ratingOf(middle, third + 1, 2 * third),
		high = ratingOf(middle, 2 * third + 1, #middle),
	}
	-- Rank correlation between skill and rating (Spearman).
	local byRating = table.clone(legit)
	table.sort(byRating, function(a, b)
		return a.profile.Ranked.MMR < b.profile.Ranked.MMR
	end)
	local rankOf: { [number]: number } = {}
	for i, p in byRating do
		rankOf[p.userId] = i
	end
	local n = #legit
	local d2 = 0
	for i, p in legit do
		d2 += (i - rankOf[p.userId]) ^ 2
	end
	local spearman = 1 - 6 * d2 / (n * (n * n - 1))
	-- Matches the top decile needed to first reach each tier.
	local climb = {}
	for _, tier in TIERS do
		local values = {}
		for i = math.floor(0.9 * n) + 1, n do
			local reached = legit[i].reached[tier]
			table.insert(values, if reached then reached else false)
		end
		climb[tier] = Stats.summarize(values, n - math.floor(0.9 * n))
	end
	local final = {}
	local ratings = {}
	for _, p in legit do
		local tier = RankedMath.tierOf(p.profile.Ranked.Rank)
		final[tier] = (final[tier] or 0) + 1
		table.insert(ratings, p.profile.Ranked.MMR)
	end
	return {
		players = n,
		rounds = rounds,
		matches = matchSeq,
		finalTiers = final,
		ratings = Stats.summarize(ratings),
		drift = drift,
		deciles = deciles,
		volumeAtAverageSkill = volume,
		spearman = math.floor(spearman * 1000) / 1000,
		topDecileMatchesToTier = climb,
		afkProbe = {
			matches = afk.matches,
			rating = afk.profile.Ranked.MMR,
			rank = afk.profile.Ranked.Rank,
		},
		placementTable = RankedSim.placementTable(),
	}
end

-- Fixed finishers at a given rating in an even lobby: what does always placing `place` net per
-- match, after placements?
function RankedSim.fixedPlacement(): { [string]: any }
	local out = {}
	for _, rating in { 1000, 1600, 2000 } do
		local seats = {}
		for i = 1, 16 do
			table.insert(seats, {
				userId = i,
				rating = rating,
				placement = i,
				abandoned = false,
				participated = true,
			})
		end
		local row = {}
		for _, place in { 1, 2, 3, 5, 8, 9, 12, 16 } do
			row[tostring(place)] =
				RankedMath.outcome(seats[place], seats, RankedMath.CONFIG.PLACEMENTS).delta
		end
		out[tostring(rating)] = row
	end
	return out
end

return table.freeze(RankedSim)
