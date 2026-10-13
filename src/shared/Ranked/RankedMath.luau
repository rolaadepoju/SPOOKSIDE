--!strict
-- Ranked RP math (docs/architecture/RANKED_SYSTEM.md §3). Pure and server-side in practice:
--
--   Final RP = Placement + Performance (Objective + Impact, capped) + Lobby Adjustment
--              − Night Fare − Penalties
--
-- Every number lives in CONFIG and is TUNABLE. The structure is LOCKED: placement dominates,
-- performance is capped, the entry tax rises with rank, insufficient participation can never
-- earn positive RP, and at every tier a win stays strongly positive (tests/Ranked.spec.luau).

local CONFIG = table.freeze({
	-- Gross placement points for a full 16-player lobby, 1st..16th.
	PLACEMENT = table.freeze({ 70, 58, 50, 42, 34, 28, 22, 16, 10, 5, 0, -6, -12, -18, -24, -30 }),
	PERFORMANCE_CAP = 15, -- |Objective + Impact|
	LOBBY_CAP = 10, -- |Lobby Adjustment|
	ABANDON_PENALTY = 20,
	DIVISION_RP = 100,
	-- Tiers in ladder order. `fare` is the Night Fare; `floor` the RP where the tier starts.
	TIERS = table.freeze({
		table.freeze({ name = "Bronze", fare = 0, floor = 0, divisions = 3 }),
		table.freeze({ name = "Silver", fare = 4, floor = 300, divisions = 3 }),
		table.freeze({ name = "Gold", fare = 8, floor = 600, divisions = 3 }),
		table.freeze({ name = "Platinum", fare = 12, floor = 900, divisions = 3 }),
		table.freeze({ name = "Diamond", fare = 16, floor = 1200, divisions = 3 }),
		table.freeze({ name = "Master", fare = 20, floor = 1500, divisions = 0 }),
		table.freeze({ name = "Nightmare", fare = 24, floor = 2000, divisions = 0 }),
		-- Spookside Legend (top-N of the season above a minimum RP) is decided by the
		-- leaderboard, not by RP alone; its fare applies once a player holds it.
		table.freeze({ name = "Spookside Legend", fare = 28, floor = math.huge, divisions = 0 }),
	}),
})

export type Tier = typeof(CONFIG.TIERS[1])

export type MatchInput = {
	placement: number,
	lobbySize: number,
	tier: string,
	performance: number, -- objective + impact, already normalized against the lobby
	lobbyAdjustment: number,
	participated: boolean,
	abandoned: boolean,
}

export type Breakdown = {
	placement: number,
	performance: number,
	lobby: number,
	fare: number,
	penalties: number,
	total: number,
}

local RankedMath = {}

RankedMath.CONFIG = CONFIG

function RankedMath.tier(name: string): Tier
	for _, tier in CONFIG.TIERS do
		if tier.name == name then
			return tier
		end
	end
	error("unknown ranked tier " .. name)
end

-- Placement points with smaller lobbies mapped onto the 16-slot curve by relative position, so
-- 1st is always the top value and last the bottom value.
function RankedMath.placementPoints(placement: number, lobbySize: number): number
	local curve = CONFIG.PLACEMENT
	local size = math.clamp(math.floor(lobbySize), 2, #curve)
	local place = math.clamp(math.floor(placement), 1, size)
	local slot = 1 + (place - 1) * (#curve - 1) / (size - 1)
	local low = math.floor(slot)
	local high = math.min(low + 1, #curve)
	local t = slot - low
	return math.floor(curve[low] + (curve[high] - curve[low]) * t + 0.5)
end

function RankedMath.compute(input: MatchInput): Breakdown
	local fare = RankedMath.tier(input.tier).fare
	if input.abandoned then
		local worst = RankedMath.placementPoints(input.lobbySize, input.lobbySize)
		return {
			placement = worst,
			performance = 0,
			lobby = 0,
			fare = fare,
			penalties = CONFIG.ABANDON_PENALTY,
			total = worst - fare - CONFIG.ABANDON_PENALTY,
		}
	end
	local placement = RankedMath.placementPoints(input.placement, input.lobbySize)
	local performance = math.clamp(
		math.floor(input.performance + 0.5),
		-CONFIG.PERFORMANCE_CAP,
		CONFIG.PERFORMANCE_CAP
	)
	local lobby =
		math.clamp(math.floor(input.lobbyAdjustment + 0.5), -CONFIG.LOBBY_CAP, CONFIG.LOBBY_CAP)
	local total = placement + performance + lobby - fare
	-- AFK / carry protection: no positive RP without real participation; the fare still applies.
	if not input.participated then
		total = math.min(total, 0)
	end
	return {
		placement = placement,
		performance = performance,
		lobby = lobby,
		fare = fare,
		penalties = 0,
		total = total,
	}
end

-- The tier a displayed rank belongs to ("Gold II" -> "Gold", "Spookside Legend" -> itself).
function RankedMath.tierOf(rank: string): string
	local best: string? = nil
	for _, tier in CONFIG.TIERS do
		if string.sub(rank, 1, #tier.name) == tier.name and (best == nil or #tier.name > #best) then
			best = tier.name
		end
	end
	return best or CONFIG.TIERS[1].name
end

-- Ladder position of a displayed rank, for peak tracking (higher is better).
function RankedMath.rankOrder(rank: string): number
	local tierName = RankedMath.tierOf(rank)
	for index, tier in CONFIG.TIERS do
		if tier.name == tierName then
			local numerals = string.match(rank, " (I+)$")
			local division = if numerals and tier.divisions > 0
				then tier.divisions - #numerals
				else 0
			return index * 10 + division
		end
	end
	return 0
end

-- Display rank for an RP value below the leaderboard-gated Legend tier.
function RankedMath.rankFor(rp: number): string
	local current = CONFIG.TIERS[1]
	for _, tier in CONFIG.TIERS do
		if rp >= tier.floor then
			current = tier
		end
	end
	if current.divisions == 0 then
		return current.name
	end
	local index = math.floor((rp - current.floor) / CONFIG.DIVISION_RP)
	local division = current.divisions - math.clamp(index, 0, current.divisions - 1)
	return current.name .. " " .. string.rep("I", division)
end

return table.freeze(RankedMath)
