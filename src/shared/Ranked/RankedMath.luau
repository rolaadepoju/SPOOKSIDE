--!strict
-- Ranked rating and the visible ladder (docs/architecture/RANKED_SYSTEM.md §2-§3). Pure; the
-- server is the only caller that moves a rating (Profile/MatchSettlement).
--
-- One hidden continuous rating per player (profile `Ranked.MMR`, starts at 1000). After every
-- rated Ranked match it moves by a pairwise Elo-style free-for-all update:
--
--   for each opponent j:  actual   = 1 above j, 0.5 tied, 0 below j (final placement)
--                         expected = 1 / (1 + 10 ^ ((Rj - Ri) / 400))
--   delta = clamp(round(K * Σ(actual - expected) / (N - 1)), ±MAX_DELTA)
--
-- K is 64 during the 5 placement matches and 32 after. Dividing by N - 1 keeps one match worth
-- the same whatever the lobby size. An abandon or disconnect is last place (below every finisher,
-- tied with other leavers). A player who did not take part can never gain. Fewer than MIN_LOBBY
-- players: the match is unrated (no change, no placement progress). Raw Pumpkin score is not an
-- input: only placement is.
--
-- The visible rank is derived from the rating with fixed thresholds: UNRANKED until the 5
-- placements are done, then Bronze I (lowest) .. Diamond III in 50-point divisions, then the
-- Haunted (100-point) and Crowned (open) bands. Division I is the lowest within a tier.

local CONFIG = table.freeze({
	START_RATING = 1000,
	RATING_FLOOR = 0,
	PLACEMENTS = 5, -- rated matches before a rank is shown
	K = 32,
	K_PLACEMENT = 64,
	MAX_DELTA = 30, -- per-match clamp after placements
	MAX_DELTA_PLACEMENT = 60,
	MIN_LOBBY = 4, -- fewer players: unrated
	ELO_SCALE = 400,
	-- Ladder: tiers in ascending order. Divided tiers have 3 divisions of DIVISION points from
	-- `floor`; bands (Haunted, Crowned) have none. Bronze I has no lower bound. The start rating
	-- is Gold I. 50-point divisions because a converged season spreads ratings over ~±200 around
	-- the start (balance sim: P10 ~790, P90 ~1220, top ~1570), so 100-point divisions would leave
	-- Diamond and above empty. TUNABLE, NEEDS TELEMETRY: ranks are re-derived from the rating.
	DIVISION = 50,
	TIERS = table.freeze({
		table.freeze({ name = "Bronze", floor = 700, divisions = 3 }),
		table.freeze({ name = "Silver", floor = 850, divisions = 3 }),
		table.freeze({ name = "Gold", floor = 1000, divisions = 3 }),
		table.freeze({ name = "Platinum", floor = 1150, divisions = 3 }),
		table.freeze({ name = "Diamond", floor = 1300, divisions = 3 }),
		table.freeze({ name = "Haunted", floor = 1450, divisions = 0 }),
		table.freeze({ name = "Crowned", floor = 1550, divisions = 0 }),
	}),
	UNRANKED = "Unranked",
})

export type Tier = typeof(CONFIG.TIERS[1])

-- A rank moment for results: up a rung, down a rung, or the first rank after placements.
export type Change = "promoted" | "demoted" | "placed"

-- One player in a finished Ranked lobby, as the server froze it.
export type Seat = {
	userId: number,
	rating: number,
	placement: number,
	abandoned: boolean, -- left, disconnected past the window, or never arrived
	participated: boolean,
}

export type Outcome = {
	rated: boolean,
	reason: string?, -- "smallLobby" when unrated
	delta: number,
	k: number,
	actual: number, -- Σ actual over opponents
	expected: number, -- Σ expected over opponents
	opponents: number,
}

-- One rung of the visible ladder: its name and the rating range it covers ([floor, ceiling)).
export type Rung = { name: string, tier: string, floor: number, ceiling: number }

local RankedMath = {}

RankedMath.CONFIG = CONFIG

local function buildLadder(): { Rung }
	local rungs: { Rung } = {}
	for index, tier in CONFIG.TIERS do
		local nextTier = CONFIG.TIERS[index + 1]
		if tier.divisions > 0 then
			for division = 1, tier.divisions do
				local floor = tier.floor + (division - 1) * CONFIG.DIVISION
				table.insert(rungs, {
					name = tier.name .. " " .. string.rep("I", division),
					tier = tier.name,
					floor = floor,
					ceiling = floor + CONFIG.DIVISION,
				})
			end
		else
			table.insert(rungs, {
				name = tier.name,
				tier = tier.name,
				floor = tier.floor,
				ceiling = if nextTier then nextTier.floor else math.huge,
			})
		end
	end
	rungs[1].floor = -math.huge -- Bronze I catches everything below
	for _, rung in rungs do
		table.freeze(rung)
	end
	return table.freeze(rungs)
end

-- Every visible rank, lowest first (Bronze I .. Crowned). UNRANKED is not a rung.
RankedMath.LADDER = buildLadder()

local function round(x: number): number
	return if x >= 0 then math.floor(x + 0.5) else -math.floor(-x + 0.5)
end

function RankedMath.kFor(placementsPlayed: number): number
	return if placementsPlayed < CONFIG.PLACEMENTS then CONFIG.K_PLACEMENT else CONFIG.K
end

function RankedMath.expected(rating: number, opponent: number): number
	return 1 / (1 + 10 ^ ((opponent - rating) / CONFIG.ELO_SCALE))
end

-- 1 when `me` finished above `other`, 0.5 tied, 0 below. Leavers are below every finisher.
function RankedMath.actual(me: Seat, other: Seat): number
	if me.abandoned or other.abandoned then
		if me.abandoned and other.abandoned then
			return 0.5
		end
		return if me.abandoned then 0 else 1
	end
	if me.placement == other.placement then
		return 0.5
	end
	return if me.placement < other.placement then 1 else 0
end

-- The rating change for `me` in `lobby` (every seat of the match, `me` included).
-- `placementsPlayed`: rated matches `me` had completed this season before this one.
function RankedMath.outcome(me: Seat, lobby: { Seat }, placementsPlayed: number): Outcome
	local inPlacements = placementsPlayed < CONFIG.PLACEMENTS
	local k = RankedMath.kFor(placementsPlayed)
	if #lobby < CONFIG.MIN_LOBBY then
		return {
			rated = false,
			reason = "smallLobby",
			delta = 0,
			k = k,
			actual = 0,
			expected = 0,
			opponents = #lobby - 1,
		}
	end
	local actual, expected, opponents = 0, 0, 0
	for _, other in lobby do
		if other.userId ~= me.userId then
			actual += RankedMath.actual(me, other)
			expected += RankedMath.expected(me.rating, other.rating)
			opponents += 1
		end
	end
	local cap = if inPlacements then CONFIG.MAX_DELTA_PLACEMENT else CONFIG.MAX_DELTA
	local delta = round(math.clamp(k * (actual - expected) / math.max(1, opponents), -cap, cap))
	-- No climbing by standing in a match: a non-participant may lose, never gain.
	if not me.participated and delta > 0 then
		delta = 0
	end
	return {
		rated = true,
		reason = nil,
		delta = delta,
		k = k,
		actual = actual,
		expected = expected,
		opponents = opponents,
	}
end

function RankedMath.applyDelta(rating: number, delta: number): number
	return math.max(CONFIG.RATING_FLOOR, rating + delta)
end

-- The ladder rung a rating sits on (ignores placements).
function RankedMath.rungFor(rating: number): Rung
	local ladder = RankedMath.LADDER
	for index = #ladder, 1, -1 do
		if rating >= ladder[index].floor then
			return ladder[index]
		end
	end
	return ladder[1]
end

-- Display rank for a rating once placements are done.
function RankedMath.rankFor(rating: number): string
	return RankedMath.rungFor(rating).name
end

-- The visible rank: UNRANKED until the placements are complete.
function RankedMath.visibleRank(rating: number, placementsPlayed: number): string
	if placementsPlayed < CONFIG.PLACEMENTS then
		return CONFIG.UNRANKED
	end
	return RankedMath.rankFor(rating)
end

function RankedMath.isRank(name: string): boolean
	return RankedMath.rankOrder(name) > 0 or name == CONFIG.UNRANKED
end

-- Ladder position of a displayed rank (1 = Bronze I .. 17 = Crowned; 0 = Unranked or unknown).
-- Higher is better; used for peak tracking and season reward thresholds.
function RankedMath.rankOrder(rank: string): number
	for index, rung in RankedMath.LADDER do
		if rung.name == rank then
			return index
		end
	end
	return 0
end

-- The tier a displayed rank belongs to ("Gold II" -> "Gold"); "Unranked" for anything else.
function RankedMath.tierOf(rank: string): string
	for _, rung in RankedMath.LADDER do
		if rung.name == rank then
			return rung.tier
		end
	end
	return CONFIG.UNRANKED
end

-- Progress through the current rung: how far into it (0..1), the points into it and the points it
-- spans. The open top band (Crowned) reports full progress.
function RankedMath.progress(rating: number): { fraction: number, into: number, span: number }
	local rung = RankedMath.rungFor(rating)
	if rung.ceiling == math.huge then
		return { fraction = 1, into = 0, span = 0 }
	end
	local floor = if rung.floor == -math.huge then rung.ceiling - CONFIG.DIVISION else rung.floor
	local span = rung.ceiling - floor
	local into = math.clamp(rating - floor, 0, span)
	return { fraction = into / span, into = math.floor(into), span = span }
end

-- "promoted" / "demoted" / "placed" (first rank after placements) / nil (same rank).
function RankedMath.change(oldRank: string, newRank: string): Change?
	if oldRank == newRank then
		return nil
	end
	local before, after = RankedMath.rankOrder(oldRank), RankedMath.rankOrder(newRank)
	if before == 0 and after > 0 then
		return "placed"
	end
	if after > before then
		return "promoted"
	elseif after < before then
		return "demoted"
	end
	return nil
end

return table.freeze(RankedMath)
