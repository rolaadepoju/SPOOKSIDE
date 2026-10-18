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
local FirstOfDay = require(Shared.Meta.FirstOfDay)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local RankedMath = require(Shared.Ranked.RankedMath)
local BattlePass = require(Shared.Seasons.BattlePass)
local RankedSeasonRollover = require(Shared.Seasons.RankedSeasonRollover)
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
	-- The account's level and XP into that level after this grant (nil when no XP was granted):
	-- the postmatch shows account progress from it, separate from Mastery.
	account: { level: number, xp: number }?,
	-- The Mastery XP added to the monster played, with its XP and candles before and after (nil
	-- when no Mastery was granted). Separate from account XP: it never moves Progression.
	mastery: MonsterMastery.MasteryResult?,
	passXp: number?, -- Battle Pass XP added (nil when no pass is running)
	-- The match's Ranked season had already been closed on this profile (a relayed result applied
	-- after the season rollover): no RP or MMR moved, so the new season is never touched.
	seasonClosed: boolean?,
	-- The first-of-the-day bonuses this match paid (Meta/FirstOfDay; nil when none). Their XP is
	-- in `levels` and `account`; `rewards` stays the match formula's own breakdown.
	firstOfDay: { FirstOfDay.Bonus }?,
}

-- What the server knows about the lobby for Ranked math (hidden MMR by userId).
export type RankedContext = { mmrByUser: { [number]: number } }

-- Live server facts settlement needs. `pass`: the current Battle Pass when the season and the
-- `battlePass` flag are live; without one, no Pass XP is banked (it would belong to no season).
-- `modifiers`: LiveOps/RewardModifiers for this match (live scales, event bonuses); never RP.
export type Modifiers = { xp: number, coins: number, mastery: number, passXp: number }
-- `masteryTrack`: which monster ids have a Mastery track (default MonsterMastery.hasTrack, the
-- catalog). Only the balance simulation passes its own, for the future roster it models.
-- `firstOfDay`: pay the first-of-the-day bonuses (Meta/FirstOfDay) with the base grant; the
-- server passes it while the `firstOfDayBonus` flag is on (nil: none, e.g. older test callers).
export type Options = {
	pass: BattlePass.Pass?,
	modifiers: Modifiers?,
	masteryTrack: ((monsterId: string) -> boolean)?,
	firstOfDay: boolean?,
}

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
	now: number,
	options: Options?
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

	local rewards = MatchRewards.compute(result, entry, options and options.modifiers)
	-- Base grant first: it is the idempotency anchor for the stats and history written with it.
	RewardLedger.grant(profile, keys.base, "match", {
		xp = if grants.xp then rewards.xp else 0,
		coins = if grants.coins then rewards.coins else 0,
	}, now)
	summary.statsWritten = StatsRecorder.record(profile, result, userId, nil, grants)
	-- Finished Beginner matches (onboarding phase and graduation telemetry read the count). Behind
	-- the base grant, so a replayed settlement never counts twice.
	if result.beginner and entry.finished then
		profile.Beginner.MatchesPlayed += 1
	end
	-- First Keep / first top finish of the UTC day: inside the base grant, so once per match.
	if options and options.firstOfDay then
		local bonuses = FirstOfDay.apply(profile, result, entry, grants, now)
		if #bonuses > 0 then
			summary.firstOfDay = bonuses
		end
	end
	if grants.xp then
		summary.levels = Progression.applyLevels(profile)
		summary.account = { level = profile.Progression.Level, xp = profile.Progression.XP }
	end

	if grants.mastery or grants.battlePassXp then
		local granted = RewardLedger.grant(profile, keys.progress, "match", {}, now)
		if granted then
			-- Mastery goes to the monster this entry played (locked for the whole round), never
			-- to the saved loadout or another monster; only catalog monsters have a track.
			local hasTrack = (options and options.masteryTrack) or MonsterMastery.hasTrack
			if grants.mastery and hasTrack(entry.monster) then
				summary.mastery = MonsterMastery.addXp(profile, entry.monster, rewards.masteryXp)
			elseif grants.mastery then
				grants.mastery = false
				table.insert(grants.reasons, "no Mastery track for " .. entry.monster)
			end
			local pass = options and options.pass
			if grants.battlePassXp and pass then
				BattlePass.addXp(profile, pass, rewards.passXp)
				summary.passXp = math.floor(rewards.passXp)
			end
		end
	end
	if grants.xp or grants.coins then
		summary.rewards = rewards
	end

	if grants.rp and ranked and RewardLedger.grant(profile, keys.rp, "match", {}, now) then
		if MatchSettlement.seasonClosed(profile, result) then
			summary.seasonClosed = true
		else
			local line = settleRanked(profile, result, entry, ranked)
			summary.ranked = line
			local latest = profile.MatchHistory[1]
			if latest and latest.MatchId == result.matchId then
				latest.RPDelta = line.total
			end
		end
	end
	return summary
end

-- True when this profile has already rolled past the match's Ranked season (the season is in its
-- history and it now plays another one). Applying RP then would write the old season id back and
-- make the next load roll the profile over a second time.
function MatchSettlement.seasonClosed(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result
): boolean
	local seasonId = result.seasonId
	return seasonId ~= nil
		and profile.Ranked.SeasonId ~= seasonId
		and RankedSeasonRollover.history(profile, seasonId) ~= nil
end

return table.freeze(MatchSettlement)
