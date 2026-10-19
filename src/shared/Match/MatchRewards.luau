--!strict
-- XP, Coins, Mastery and Battle Pass XP for one official match entry (docs/architecture/ECONOMY.md
-- §5). Pure; every number lives in Economy/MatchRewardConfig. The formula rewards taking part,
-- placing well and playing the objective, in that order of weight, and resists farming:
--
--   participation = BASE x time x engagement
--       time        share of the match actually played (late joins and early leaves earn less)
--       engagement  FLOOR..1 from distinct objective/impact actions, each capped, so one token
--                   grab (or attack spam alone) is not "taking part"
--   completion    a flat Coin floor for finishing an active round (time-scaled only)
--   placement     by relative position on a 16-slot curve, so every lobby size pays alike
--   objective     possession, steals, recoveries and forced drops, capped per match
--
-- Raw attack counts are never an input (hits only count once, inside engagement). Winning pays
-- clearly more, but first place never earns many times what a genuine last place earns
-- (tests/Economy.spec.luau bounds the ratio). Ranked pays a small fixed multiplier; nothing paid
-- (Premium, group) changes any of this. Optional `modifiers` (LiveOps/RewardModifiers: bounded
-- live scales and event bonuses, server-side) multiply the final amounts.

local Economy = script.Parent.Parent.Economy
local MasteryConfig = require(Economy.MasteryConfig)
local MatchRewardConfig = require(Economy.MatchRewardConfig)
local PassConfig = require(Economy.PassConfig)
local MatchResult = require(script.Parent.MatchResult)

local CONFIG = MatchRewardConfig

type Modifiers = { xp: number, coins: number, mastery: number, passXp: number }

export type Breakdown = {
	timeFactor: number, -- 0..1 share of the match played
	engagement: number, -- FLOOR..1
	baseXp: number,
	placementXp: number,
	objectiveXp: number,
	xp: number,
	roundCompleteCoins: number, -- completion floor (skill-blind, time-scaled)
	baseCoins: number,
	winCoins: number,
	placementCoins: number,
	objectiveCoins: number,
	coins: number,
	masteryXp: number,
	passXp: number,
	xpModifier: number, -- live scale x event bonus applied (1 = none)
	coinModifier: number,
}

local MatchRewards = {}

MatchRewards.CONFIG = CONFIG

-- Points on the 16-slot curve for a placement in a lobby of `count`, interpolated by relative
-- position (1st is always slot 1, last always slot 16), like Ranked placement points.
function MatchRewards.curve(curve: { number }, placement: number, count: number): number
	local size = math.clamp(math.floor(count), 1, #curve)
	if size == 1 then
		return curve[1]
	end
	local place = math.clamp(math.floor(placement), 1, size)
	local slot = 1 + (place - 1) * (#curve - 1) / (size - 1)
	local low = math.floor(slot)
	local high = math.min(low + 1, #curve)
	local t = slot - low
	return math.floor(curve[low] + (curve[high] - curve[low]) * t + 0.5)
end

-- Distinct meaningful actions, each counted up to its cap; `FULL` of them is full engagement.
function MatchRewards.engagement(entry: MatchResult.Entry): number
	local e = CONFIG.ENGAGEMENT
	local caps = e.CAPS
	local impacts = entry.modeStats.impacts or 0
	local points = math.min(caps.grabs, entry.grabs)
		+ math.min(caps.steals, entry.steals)
		+ math.min(caps.forcedDrops, entry.forcedDrops)
		+ math.min(caps.recoveries, entry.recoveries)
		+ math.min(caps.chargedThrows, entry.chargedThrows)
		+ math.min(caps.possession, math.floor(entry.possession / e.POSSESSION_PER_POINT))
		+ math.min(caps.impacts, impacts)
	return e.FLOOR + (1 - e.FLOOR) * math.min(1, points / math.max(e.FULL, 1))
end

-- Share of the match this entry actually played (1 when timing is unknown).
function MatchRewards.timeFactor(result: MatchResult.Result, entry: MatchResult.Entry): number
	local seconds = MatchResult.durationSeconds(result)
	if seconds <= 0 or CONFIG.TIME_SCALED == 0 then
		return 1
	end
	return math.clamp(entry.playedSeconds / seconds, 0, 1)
end

function MatchRewards.compute(
	result: MatchResult.Result,
	entry: MatchResult.Entry,
	modifiers: Modifiers?
): Breakdown
	local count = #result.entries
	local placement = entry.placement
	local time = MatchRewards.timeFactor(result, entry)
	local engagement = MatchRewards.engagement(entry)
	local participation = time * engagement
	local baseXp = math.floor(CONFIG.BASE_XP * participation + 0.5)
	local baseCoins = math.floor(CONFIG.BASE_COINS * participation + 0.5)
	local roundCompleteCoins = math.floor(CONFIG.ROUND_COMPLETE_COINS * time + 0.5)
	-- Free-for-all: 1st place. A team mode: every member of the winning team (the rules'
	-- outcome, never a placement), nobody on a draw.
	local outcome = result.teamOutcome
	local winCoins = if outcome
		then (if outcome.kind == "win"
				and outcome.team == entry.team
				and count > 1
			then CONFIG.WIN_BONUS_COINS
			else 0)
		elseif placement == 1 and count > 1 then CONFIG.WIN_BONUS_COINS
		else 0
	local placementXp = MatchRewards.curve(CONFIG.PLACEMENT_XP, placement, count)
	local placementCoins = MatchRewards.curve(CONFIG.PLACEMENT_COINS, placement, count)
	local objectiveXp = math.min(
		CONFIG.OBJECTIVE_XP_CAP,
		math.floor(
			entry.possession * CONFIG.XP_PER_POSSESSION_SECOND
				+ entry.steals * CONFIG.XP_PER_STEAL
				+ entry.recoveries * CONFIG.XP_PER_RECOVERY
				+ entry.forcedDrops * CONFIG.XP_PER_FORCED_DROP
				+ (entry.modeStats.captures or 0) * CONFIG.XP_PER_CAPTURE
				+ (entry.modeStats.assists or 0) * CONFIG.XP_PER_ASSIST
		)
	)
	local objectiveCoins = math.floor(objectiveXp * CONFIG.OBJECTIVE_COINS_PER_XP)
	local mult = if result.matchType == "Ranked" then CONFIG.RANKED_XP_MULT else 1
	local rawXp = (baseXp + placementXp + objectiveXp) * mult
	local m: Modifiers = modifiers or { xp = 1, coins = 1, mastery = 1, passXp = 1 }
	local xp = math.floor(rawXp * m.xp)
	local coins = math.floor(
		(roundCompleteCoins + baseCoins + placementCoins + winCoins + objectiveCoins) * m.coins
	)
	return {
		timeFactor = time,
		engagement = engagement,
		baseXp = baseXp,
		placementXp = placementXp,
		objectiveXp = objectiveXp,
		xp = xp,
		roundCompleteCoins = roundCompleteCoins,
		baseCoins = baseCoins,
		winCoins = winCoins,
		placementCoins = placementCoins,
		objectiveCoins = objectiveCoins,
		coins = coins,
		masteryXp = math.floor(rawXp * MasteryConfig.MATCH_SHARE * m.mastery),
		passXp = math.floor(rawXp * PassConfig.MATCH_SHARE * m.passXp),
		xpModifier = m.xp,
		coinModifier = m.coins,
	}
end

return table.freeze(MatchRewards)
