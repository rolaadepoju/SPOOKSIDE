--!strict
-- XP, Coins, Mastery and Battle Pass XP for one official match entry. Pure; every number is
-- TUNABLE config. Rewards reward playing well and playing the objective, not grinding: placement
-- and objective bonuses are capped, and raw attack counts are never an input.

local MatchResult = require(script.Parent.MatchResult)

local CONFIG = table.freeze({
	BASE_XP = 60,
	BASE_COINS = 20,
	-- Placement bonus for the top three, then a share for the upper half.
	PLACEMENT_XP = table.freeze({ 60, 40, 25 }),
	UPPER_HALF_XP = 10,
	PLACEMENT_COINS = table.freeze({ 25, 15, 10 }),
	-- Objective: possession seconds, steals and forced drops, capped per match.
	XP_PER_POSSESSION_SECOND = 1,
	XP_PER_STEAL = 6,
	XP_PER_FORCED_DROP = 4,
	OBJECTIVE_XP_CAP = 80,
	MASTERY_SHARE = 1.0, -- Mastery XP for the monster played, as a share of match XP
	PASS_SHARE = 0.5, -- Battle Pass XP as a share of match XP
	RANKED_XP_MULT = 1.15, -- Ranked plays a little longer and harder
})

export type Breakdown = {
	baseXp: number,
	placementXp: number,
	objectiveXp: number,
	xp: number,
	coins: number,
	masteryXp: number,
	passXp: number,
}

local MatchRewards = {}

MatchRewards.CONFIG = CONFIG

function MatchRewards.compute(result: MatchResult.Result, entry: MatchResult.Entry): Breakdown
	local count = #result.entries
	local placement = entry.placement
	local placementXp = CONFIG.PLACEMENT_XP[placement]
		or (if placement <= math.ceil(count / 2) then CONFIG.UPPER_HALF_XP else 0)
	local objectiveXp = math.min(
		CONFIG.OBJECTIVE_XP_CAP,
		math.floor(
			entry.possession * CONFIG.XP_PER_POSSESSION_SECOND
				+ entry.steals * CONFIG.XP_PER_STEAL
				+ entry.forcedDrops * CONFIG.XP_PER_FORCED_DROP
		)
	)
	local mult = if result.matchType == "Ranked" then CONFIG.RANKED_XP_MULT else 1
	local xp = math.floor((CONFIG.BASE_XP + placementXp + objectiveXp) * mult)
	local coins = CONFIG.BASE_COINS + (CONFIG.PLACEMENT_COINS[placement] or 0)
	return {
		baseXp = CONFIG.BASE_XP,
		placementXp = placementXp,
		objectiveXp = objectiveXp,
		xp = xp,
		coins = coins,
		masteryXp = math.floor(xp * CONFIG.MASTERY_SHARE),
		passXp = math.floor(xp * CONFIG.PASS_SHARE),
	}
end

return table.freeze(MatchRewards)
