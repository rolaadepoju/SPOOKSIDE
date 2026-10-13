--!strict
-- Applies one frozen MatchResult to one player's profile: stats, history, XP, Coins, Mastery,
-- Battle Pass XP and (Ranked) RP and MMR. Server-only in practice; pure so it is tested
-- headless. Idempotent: every part is guarded by a stable RewardLedger key, so a retried save or a
-- duplicated settlement never double-counts. Eligibility comes only from Match/Eligibility.
--
-- Ledger keys (per profile):
--   match:<MatchId>:base        XP and Coins (and the stats/history written with it)
--   match:<MatchId>:progress    Mastery and Battle Pass XP
--   ranked:<MatchId>:rp         RP and MMR

local Shared = script.Parent.Parent
local Contribution = require(Shared.Ranked.Contribution)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewards = require(Shared.Match.MatchRewards)
local RankedMath = require(Shared.Ranked.RankedMath)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Progression = require(script.Parent.Progression)
local RewardLedger = require(script.Parent.RewardLedger)
local StatsRecorder = require(script.Parent.StatsRecorder)

export type RankedLine = {
	placement: number,
	objective: number,
	impact: number,
	lobby: number,
	fare: number,
	penalties: number,
	total: number,
	oldRank: string,
	newRank: string,
}

export type Summary = {
	grants: Eligibility.Grants,
	alreadySettled: boolean,
	rewards: MatchRewards.Breakdown?,
	statsWritten: { string },
	ranked: RankedLine?,
	levels: Progression.LevelResult?,
	mastery: Progression.MasteryResult?,
}

-- What the server knows about the lobby for Ranked math (hidden MMR by userId).
export type RankedContext = { mmrByUser: { [number]: number } }

local MatchSettlement = {}

function MatchSettlement.keys(matchId: string)
	return {
		base = "match:" .. matchId .. ":base",
		progress = "match:" .. matchId .. ":progress",
		rp = "ranked:" .. matchId .. ":rp",
	}
end

local function settleRanked(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result,
	entry: MatchResult.Entry,
	context: RankedContext
): RankedLine
	local ranked = profile.Ranked
	local contribution = Contribution.compute(entry, result.entries)
	local opponents = {}
	for _, other in result.entries do
		if other.userId ~= entry.userId then
			table.insert(opponents, context.mmrByUser[other.userId] or 1000)
		end
	end
	local lobby = Contribution.lobbyAdjustment(ranked.MMR, opponents, entry.placement)
	local tierName = RankedMath.tierOf(ranked.Rank)
	local breakdown = RankedMath.compute({
		placement = entry.placement,
		lobbySize = #result.entries,
		tier = tierName,
		performance = contribution.objective + contribution.impact,
		lobbyAdjustment = lobby,
		participated = entry.participated,
		abandoned = not entry.finished,
	})
	local oldRank = ranked.Rank
	ranked.RP = math.max(0, ranked.RP + breakdown.total)
	ranked.MMR += Contribution.mmrDelta(ranked.MMR, opponents, entry.placement)
	ranked.Rank = RankedMath.rankFor(ranked.RP)
	ranked.SeasonId = result.seasonId or ranked.SeasonId
	ranked.PlacementsPlayed += 1
	if RankedMath.rankOrder(ranked.Rank) > RankedMath.rankOrder(ranked.PeakRank) then
		ranked.PeakRank = ranked.Rank
	end
	-- Objective (±10) and Impact (±5) stay inside RankedMath's ±15 performance cap, so the split
	-- shown to the player adds up to the performance that was applied.
	return {
		placement = breakdown.placement,
		objective = contribution.objective,
		impact = contribution.impact,
		lobby = breakdown.lobby,
		fare = breakdown.fare,
		penalties = breakdown.penalties,
		total = breakdown.total,
		oldRank = oldRank,
		newRank = ranked.Rank,
	}
end

function MatchSettlement.settle(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result,
	userId: number,
	player: Eligibility.PlayerContext,
	ranked: RankedContext?,
	now: number
): Summary
	assert(table.isfrozen(result), "settle only frozen match results")
	local entry = MatchResult.entryFor(result, userId)
	assert(entry, "player not in this match")
	local grants = Eligibility.evaluate(result, entry, player)
	local keys = MatchSettlement.keys(result.matchId)
	local summary: Summary = {
		grants = grants,
		alreadySettled = RewardLedger.has(profile, keys.base),
		rewards = nil,
		statsWritten = {},
		ranked = nil,
	}
	if not grants.official or summary.alreadySettled then
		return summary
	end

	local rewards = MatchRewards.compute(result, entry)
	-- Base grant first: it is the idempotency anchor for the stats and history written with it.
	RewardLedger.grant(profile, keys.base, "match", {
		xp = if grants.xp then rewards.xp else 0,
		coins = if grants.coins then rewards.coins else 0,
	}, now)
	summary.statsWritten = StatsRecorder.record(profile, result, userId, nil)
	if grants.xp then
		summary.levels = Progression.applyLevels(profile, now)
	end

	if grants.mastery or grants.battlePassXp then
		local granted = RewardLedger.grant(profile, keys.progress, "match", {}, now)
		if granted then
			if grants.mastery then
				summary.mastery = Progression.addMastery(profile, entry.monster, rewards.masteryXp)
			end
			if grants.battlePassXp then
				profile.BattlePass.XP += rewards.passXp
			end
		end
	end
	if grants.xp or grants.coins then
		summary.rewards = rewards
	end

	if grants.rp and ranked and RewardLedger.grant(profile, keys.rp, "match", {}, now) then
		local line = settleRanked(profile, result, entry, ranked)
		summary.ranked = line
		local latest = profile.MatchHistory[1]
		if latest and latest.MatchId == result.matchId then
			latest.RPDelta = line.total
		end
	end
	return summary
end

return table.freeze(MatchSettlement)
