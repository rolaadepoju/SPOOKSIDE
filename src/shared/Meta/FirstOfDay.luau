--!strict
-- The first-of-the-day match bonuses (docs/architecture/ECONOMY.md §9.7): a small Coins + XP bonus
-- for the FIRST KEEP of the UTC day (the first official match the player finished as an active
-- participant) and another for the FIRST TOP FINISH of the day. Values: Economy/
-- RetentionRewardConfig FIRST_OF_DAY. Server-authoritative and pure (tested headless).
--
-- Exactly once:
--   * Profile/MatchSettlement calls `apply` inside its base grant, which already runs once per
--     match per profile (`match:<MatchId>:base`), so a retried or relayed settlement never reaches
--     it twice.
--   * The profile records the UTC day and the match that earned each bonus (`FirstOfDay`, schema
--     v5), so a second match that day earns nothing, on any server (the session lock serialises
--     every write to one profile).
--   * The day is the MATCH's day (`endedAt`), not the settling server's clock: a result relayed
--     after midnight belongs to the day it was played, and one older than the day already on
--     the profile pays nothing (that day's chance has closed).
--   * The bonus is also written to the ledger under the match-scoped key
--     `match:<MatchId>:first_<kind>` (source "match"): provenance, and a second guard.
--
-- Who earns it is Match/Eligibility's answer, never decided here: Customs, aborted matches,
-- abandons and passive/absent (AFK) players get no XP or Coins grant, so they get no bonus.

local Shared = script.Parent.Parent
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)
local ProgressionPolicy = require(script.Parent.ProgressionPolicy)

export type Kind = "keep" | "top"

-- One bonus paid by a settlement (what the postmatch shows).
export type Bonus = { kind: Kind, xp: number, coins: number }

-- Today's state for the Hub (query.hub `retention.firstOfDay`).
export type Status = {
	day: number,
	resetsAt: number, -- next UTC midnight
	keep: { earned: boolean, xp: number, coins: number },
	top: { earned: boolean, xp: number, coins: number },
}

local FirstOfDay = {}

FirstOfDay.KINDS = table.freeze({ "keep", "top" } :: { Kind })

-- Placements that count as a top finish in a lobby of `players`: the top TOP_PLACES, or the top
-- half of a smaller lobby (so a 2-player round needs the win), never fewer than 1.
function FirstOfDay.topPlaces(players: number): number
	return math.max(1, math.min(RetentionRewardConfig.TOP_PLACES, players // 2))
end

function FirstOfDay.isTopFinish(entry: MatchResult.Entry, players: number): boolean
	return entry.finished and entry.placement <= FirstOfDay.topPlaces(players)
end

function FirstOfDay.key(matchId: string, kind: Kind): string
	return "match:" .. matchId .. ":first_" .. kind
end

local function rewardsOf(kind: Kind): RewardLedger.Rewards
	return (RetentionRewardConfig.FIRST_OF_DAY :: any)[kind]
end

-- Pays the bonuses this settled match earns. Call only from settlement's base grant (once per
-- match). Returns what was paid (empty when nothing was).
function FirstOfDay.apply(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result,
	entry: MatchResult.Entry,
	grants: Eligibility.Grants,
	now: number
): { Bonus }
	local paid: { Bonus } = {}
	if not grants.official or not (grants.xp or grants.coins) or grants.practice then
		-- Custom, aborted, abandoned, passive/absent, or an uncontested practice round
		return paid
	end
	if not ProgressionPolicy.allowsMatch(result.matchType, "XP") then
		return paid -- defence in depth: Custom never pays, whatever the grants say
	end
	if not entry.finished or entry.participation ~= "active" then
		return paid
	end
	local day = RewardClaim.day(result.endedAt)
	local record = profile.FirstOfDay
	if day < record.Day then
		return paid -- a late result from a day that has already closed on this profile
	end
	if day > record.Day then
		record.Day = day
		record.Keep = ""
		record.Top = ""
	end
	local function pay(kind: Kind)
		local rewards = rewardsOf(kind)
		local xp = if grants.xp then rewards.xp or 0 else 0
		local coins = if grants.coins then rewards.coins or 0 else 0
		local key = FirstOfDay.key(result.matchId, kind)
		if not RewardLedger.grant(profile, key, "match", { xp = xp, coins = coins }, now) then
			return
		end
		if kind == "keep" then
			record.Keep = result.matchId
		else
			record.Top = result.matchId
		end
		table.insert(paid, { kind = kind, xp = xp, coins = coins })
	end
	if record.Keep == "" then
		pay("keep")
	end
	if record.Top == "" and FirstOfDay.isTopFinish(entry, #result.entries) then
		pay("top")
	end
	return paid
end

-- Totals of a list of paid bonuses.
function FirstOfDay.totals(bonuses: { Bonus }?): (number, number)
	local xp, coins = 0, 0
	for _, bonus in bonuses or ({} :: { Bonus }) do
		xp += bonus.xp
		coins += bonus.coins
	end
	return xp, coins
end

-- Whether each bonus is still on offer today (UTC), for the Hub.
function FirstOfDay.status(profile: ProfileSchema.Profile, now: number): Status
	local today = RewardClaim.day(now)
	local record = profile.FirstOfDay
	local current = record.Day == today
	local keep, top = rewardsOf("keep"), rewardsOf("top")
	return {
		day = today,
		resetsAt = (today + 1) * 86400,
		keep = {
			earned = current and record.Keep ~= "",
			xp = keep.xp or 0,
			coins = keep.coins or 0,
		},
		top = {
			earned = current and record.Top ~= "",
			xp = top.xp or 0,
			coins = top.coins or 0,
		},
	}
end

return table.freeze(FirstOfDay)
