--!strict
-- Applies one frozen MatchResult to one player's profile: stats, history, XP, Coins, Mastery,
-- Battle Pass XP and (Ranked) the rating. Server-only in practice; pure so it is tested
-- headless. Idempotent: every part is guarded by a stable RewardLedger key, so a retried save or a
-- duplicated settlement never double-counts. Eligibility comes only from Match/Eligibility.
--
-- Ledger keys (per profile):
--   match:<MatchId>:base        XP and Coins (and the stats/history written with it)
--   match:<MatchId>:progress    Mastery and Battle Pass XP
--   ranked:<MatchId>:rp         the Ranked rating (key name kept from the RP model)

local Shared = script.Parent.Parent
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local MembershipBonus = require(Shared.Entitlements.MembershipBonus)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchRewards = require(Shared.Match.MatchRewards)
local FirstOfDay = require(Shared.Meta.FirstOfDay)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local RankedMath = require(Shared.Ranked.RankedMath)
local BattlePass = require(Shared.Seasons.BattlePass)
local RankedSeasonRollover = require(Shared.Seasons.RankedSeasonRollover)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Progression = require(script.Parent.Progression)
local RewardLedger = require(script.Parent.RewardLedger)
local StatsRecorder = require(script.Parent.StatsRecorder)

-- One player's Ranked result (RankedMath). `delta` is what the rating actually moved (0 when
-- unrated); ranks are display names ("Unranked", "Bronze III" .. "Spookside Legend").
export type RankedLine = {
	rated: boolean,
	reason: string?, -- why unrated ("smallLobby")
	delta: number,
	ratingBefore: number,
	ratingAfter: number,
	placement: number,
	lobbySize: number,
	abandoned: boolean,
	inPlacements: boolean, -- this match was a placement match
	placementsPlayed: number, -- after this match
	placementsTotal: number,
	oldRank: string,
	newRank: string,
	change: RankedMath.Change?,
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
	-- The Mastery reward ids a candle lit by this match granted (claimed here, once; nil when none).
	masteryRewards: { string }?,
	passXp: number?, -- Battle Pass XP added (nil when no pass is running)
	-- The match's Ranked season had already been closed on this profile (a relayed result applied
	-- after the season rollover): no rating moved, so the new season is never touched.
	seasonClosed: boolean?,
	-- The first-of-the-day bonuses this match paid (Meta/FirstOfDay; nil when none). Their XP is
	-- in `levels` and `account`; `rewards` stays the match formula's own breakdown.
	firstOfDay: { FirstOfDay.Bonus }?,
	-- The group (+Coins) / Premium (+Account XP) bonus paid with the base grant (nil when none).
	-- `rewards` stays the match formula's own breakdown; this is on top of it.
	membershipBonus: MembershipBonus.Bonus?,
}

-- What the server knows about the lobby for Ranked math: every seat's hidden rating by userId,
-- read once when the match settles.
export type RankedContext = { mmrByUser: { [number]: number } }

-- Live server facts settlement needs. `pass`: the current Battle Pass when the season and the
-- `battlePass` flag are live; without one, no Pass XP is banked (it would belong to no season).
-- `modifiers`: LiveOps/RewardModifiers for this match (live scales, event bonuses); never the rating.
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
	-- The group/Premium facts the match server verified fresh for this player before settling
	-- (Entitlements/MembershipBonus); nil pays no membership bonus.
	membership: MembershipBonus.Membership?,
	-- The launch catalog Mastery rewards are claimed from (default the shipped one; specs inject).
	catalog: LaunchCatalog.Catalog?,
}

local MatchSettlement = {}

function MatchSettlement.keys(matchId: string)
	return {
		base = "match:" .. matchId .. ":base",
		progress = "match:" .. matchId .. ":progress",
		rp = "ranked:" .. matchId .. ":rp",
	}
end

-- The rated result for one player (RankedMath.outcome over the frozen lobby). Every seat's rating
-- is the snapshot the Match server read at settlement (`context.mmrByUser`), so every player of
-- the lobby is judged against the same numbers wherever their profile is settled. The delta is
-- applied to the profile's own current rating.
local function settleRanked(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result,
	entry: MatchResult.Entry,
	context: RankedContext
): RankedLine
	local ranked = profile.Ranked
	local start = RankedMath.CONFIG.START_RATING
	local seats: { RankedMath.Seat } = {}
	local me: RankedMath.Seat? = nil
	for _, other in result.entries do
		local seat: RankedMath.Seat = {
			userId = other.userId,
			rating = if other.userId == entry.userId
				then context.mmrByUser[other.userId] or ranked.MMR
				else context.mmrByUser[other.userId] or start,
			placement = other.placement,
			abandoned = not other.finished,
			participated = other.participated,
		}
		table.insert(seats, seat)
		if other.userId == entry.userId then
			me = seat
		end
	end
	local outcome = RankedMath.outcome(me :: RankedMath.Seat, seats, ranked.PlacementsPlayed)
	local oldRank = ranked.Rank
	local before = ranked.MMR
	local inPlacements = ranked.PlacementsPlayed < RankedMath.CONFIG.PLACEMENTS
	if outcome.rated then
		ranked.MMR = RankedMath.applyDelta(ranked.MMR, outcome.delta)
		ranked.PlacementsPlayed =
			math.min(RankedMath.CONFIG.PLACEMENTS, ranked.PlacementsPlayed + 1)
		ranked.Matches += 1
		if entry.finished and entry.placement == 1 then
			ranked.Wins += 1
		end
		if entry.finished and entry.placement <= 3 then
			ranked.TopFinishes += 1
		end
		ranked.Rank = RankedMath.visibleRank(ranked.MMR, ranked.PlacementsPlayed)
		if RankedMath.rankOrder(ranked.Rank) > RankedMath.rankOrder(ranked.PeakRank) then
			ranked.PeakRank = ranked.Rank
		end
	end
	ranked.SeasonId = result.seasonId or ranked.SeasonId
	return {
		rated = outcome.rated,
		reason = outcome.reason,
		delta = ranked.MMR - before,
		ratingBefore = before,
		ratingAfter = ranked.MMR,
		placement = entry.placement,
		lobbySize = #result.entries,
		abandoned = not entry.finished,
		inPlacements = inPlacements,
		placementsPlayed = ranked.PlacementsPlayed,
		placementsTotal = RankedMath.CONFIG.PLACEMENTS,
		oldRank = oldRank,
		newRank = ranked.Rank,
		change = RankedMath.change(oldRank, ranked.Rank),
	}
end

-- Account XP still needed to reach the graduation level (0 at or past it): the most a Yard
-- onboarding practice round may grant.
function MatchSettlement.xpToGraduation(profile: ProfileSchema.Profile): number
	local progression = profile.Progression
	local target = Progression.totalXpFor(Progression.CONFIG.GRADUATION_LEVEL)
	local have = Progression.totalXpFor(progression.Level) + progression.XP
	return math.max(0, math.floor(target - have))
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
	if grants.onboarding then
		-- Yard onboarding practice (Match/Eligibility): Account XP toward graduation and nothing
		-- else. The XP stops at the graduation level; Coins, Mastery and pass XP are zero.
		rewards = table.clone(rewards)
		local capped = math.min(rewards.xp, MatchSettlement.xpToGraduation(profile))
		if capped < rewards.xp then
			-- The breakdown never shows XP that was not granted.
			rewards.baseXp, rewards.placementXp, rewards.objectiveXp = capped, 0, 0
		end
		rewards.xp = capped
		rewards.coins = 0
		rewards.roundCompleteCoins = 0
		rewards.baseCoins = 0
		rewards.winCoins = 0
		rewards.placementCoins = 0
		rewards.objectiveCoins = 0
		rewards.masteryXp = 0
		rewards.passXp = 0
	end
	-- Membership bonus: computed once from the round's own eligible XP and Coins and paid inside
	-- the base grant, so the base key makes it exactly-once (never multiplied again on a retry).
	local baseXp = if grants.xp then rewards.xp else 0
	local baseCoins = if grants.coins then rewards.coins else 0
	local bonus = MembershipBonus.compute(
		grants,
		{ xp = baseXp, coins = baseCoins },
		options and options.membership
	)
	-- Base grant first: it is the idempotency anchor for the stats and history written with it.
	RewardLedger.grant(profile, keys.base, "match", {
		xp = baseXp + (if bonus then bonus.xp else 0),
		coins = baseCoins + (if bonus then bonus.coins else 0),
	}, now)
	summary.membershipBonus = bonus
	summary.statsWritten = StatsRecorder.record(profile, result, userId, nil, grants)
	-- Finished Beginner matches (onboarding phase and graduation telemetry read the count). Behind
	-- the base grant, so a replayed settlement never counts twice.
	if result.beginner and entry.finished then
		profile.Beginner.MatchesPlayed += 1
	end
	-- First Keep / first top finish of the UTC day: inside the base grant, so once per match. A
	-- practice round never pays them.
	if options and options.firstOfDay and not grants.practice then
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
				-- A candle this match lit grants its rewards now (Meta/LaunchStore.claimLitMastery).
				local catalog = (options and options.catalog) or LaunchCatalog.DEFAULT
				local claimed = LaunchStore.claimLitMastery(profile, catalog, now)
				if #claimed > 0 then
					summary.masteryRewards = claimed
				end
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
				latest.RatingDelta = line.delta
			end
		end
	end
	return summary
end

-- True when this profile has already rolled past the match's Ranked season (the season is in its
-- history and it now plays another one). Applying a rating then would write the old season id back and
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
