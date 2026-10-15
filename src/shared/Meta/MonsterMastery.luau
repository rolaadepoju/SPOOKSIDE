--!strict
-- Monster Mastery: ten candles per monster, lit from cumulative Mastery XP, and milestone claims.
-- Mastery XP is written by Profile/MatchSettlement (official matches only, the monster actually
-- played, once per match); this module turns it into candles and levels and pays milestone
-- rewards once. Mastery is the non-purchasable gate for attack unlocks (PRODUCT_BLUEPRINT.md §11),
-- so it is the one non-match source allowed to grant attacks, and only attacks of the same monster.
--
-- The ten-candle model (docs/architecture/ECONOMY.md §6, Economy/MasteryConfig):
--   candles lit  = thresholds passed, 0..CANDLES (what players see)
--   level        = candles lit + 1, 1..CANDLES + 1 (the stored `Level`, ledger keys
--                  `mastery:<monsterId>:<level>` and the AttackEconomy bands use it)
-- Mastery XP is per monster, cumulative and never spent, and separate from account XP.
--
-- Profile fields (schema v1): `MonsterMastery[monsterId] = { XP, Level, Claimed }`.

local Shared = script.Parent.Parent
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local AttackEconomy = require(Shared.Economy.AttackEconomy)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

-- Cumulative Mastery XP that lights candles 1..CANDLES (= levels 2..CANDLES + 1).
local LEVEL_XP: { number } = MasteryConfig.LEVEL_XP

local MonsterMastery = {}

MonsterMastery.LEVEL_XP = LEVEL_XP
MonsterMastery.CANDLES = #LEVEL_XP
MonsterMastery.MAX_LEVEL = #LEVEL_XP + 1

-- The internal level (1..MAX_LEVEL) for cumulative Mastery XP.
function MonsterMastery.levelFor(xp: number): number
	local level = 1
	for index, threshold in LEVEL_XP do
		if xp >= threshold then
			level = index + 1
		else
			break
		end
	end
	return level
end

-- Candles lit (0..CANDLES) for cumulative Mastery XP: the thresholds passed.
function MonsterMastery.candlesFor(xp: number): number
	return MonsterMastery.levelFor(xp) - 1
end

-- The cumulative Mastery XP that lights candle `candle` (1..CANDLES); 0 for candle 0 (nothing
-- lit); nil beyond the last candle.
function MonsterMastery.thresholdFor(candle: number): number?
	if candle <= 0 then
		return 0
	end
	return LEVEL_XP[candle]
end

-- Level ↔ candle (the only conversion; see the header).
function MonsterMastery.candleForLevel(level: number): number
	return math.clamp(level - 1, 0, MonsterMastery.CANDLES)
end

function MonsterMastery.levelForCandles(candles: number): number
	return math.clamp(candles, 0, MonsterMastery.CANDLES) + 1
end

-- The future attack hook: the candle whose lighting makes an attack of AttackEconomy band `band`
-- ("early", "mid", "specialist") ELIGIBLE for that monster. Eligibility is not ownership: the
-- attack still costs its band's Coins (Meta/AttackUnlocks). Launch has one starter attack per
-- monster, so nothing reads this to offer an attack yet. Nil for an unknown band.
function MonsterMastery.eligibilityCandle(band: string): number?
	local def = AttackEconomy.BANDS[band]
	return if def then MonsterMastery.candleForLevel(def.mastery) else nil
end

-- True when `monsterId` is a catalog monster with a Mastery track (not a "???" teaser). Match
-- settlement only writes Mastery for these, so a malformed result can never create a stray track.
-- A monster added to the catalog later gets its track on its first official match.
function MonsterMastery.hasTrack(monsterId: string): boolean
	local def = MonsterCatalog.get(monsterId)
	return def ~= nil and def.status ~= "comingSoon" and def.masteryTrack ~= ""
end

-- `from`/`to` are levels (analytics); `xpBefore`/`xpAfter` the monster's cumulative Mastery XP
-- around the grant and `candlesBefore`/`candlesAfter` the candles lit (postmatch presentation).
export type MasteryResult = {
	monster: string,
	from: number,
	to: number,
	xpBefore: number,
	xpAfter: number,
	candlesBefore: number,
	candlesAfter: number,
}

-- Adds official Mastery XP for one monster (MatchSettlement, behind the `match:<id>:progress`
-- ledger key) and recomputes its level. XP is cumulative and never spent, so the level is always
-- `levelFor(XP)` and milestone claims stay valid. Works for any monster id, including ones added
-- after the profile was created. Never touches account XP.
function MonsterMastery.addXp(
	profile: ProfileSchema.Profile,
	monsterId: string,
	xp: number
): MasteryResult
	local track = profile.MonsterMastery[monsterId]
	if not track then
		track = { XP = 0, Level = 1, Claimed = {} }
		profile.MonsterMastery[monsterId] = track
	end
	local before = track.XP
	local from = MonsterMastery.levelFor(before)
	track.XP += math.max(0, math.floor(xp))
	track.Level = MonsterMastery.levelFor(track.XP)
	return {
		monster = monsterId,
		from = from,
		to = track.Level,
		xpBefore = before,
		xpAfter = track.XP,
		candlesBefore = from - 1,
		candlesAfter = track.Level - 1,
	}
end

-- Recomputes the stored level from XP. Returns the new level.
function MonsterMastery.sync(profile: ProfileSchema.Profile, monsterId: string): number
	local track = profile.MonsterMastery[monsterId]
	if not track then
		return 1
	end
	track.Level = MonsterMastery.levelFor(track.XP)
	return track.Level
end

-- The cumulative Mastery XP of every playable monster (0 when it has no track yet): the small
-- read-only snapshot the server publishes for the player's own screens (Server/PlayerData value
-- DATA_NAME: on profile load, after each settlement this server applies, after a dev change). The
-- client turns it into candles with the same thresholds; the server never reads it back.
MonsterMastery.DATA_NAME = "Mastery"

function MonsterMastery.snapshot(profile: ProfileSchema.Profile): { [string]: number }
	local out: { [string]: number } = {}
	for _, def in MonsterCatalog.playable() do
		local track = profile.MonsterMastery[def.id]
		out[def.id] = if track then track.XP else 0
	end
	return out
end

function MonsterMastery.claimMilestone(
	profile: ProfileSchema.Profile,
	monsterId: string,
	level: number,
	rewards: RewardLedger.Rewards,
	now: number
): RewardClaim.ClaimResult
	local key = string.format("mastery:%s:%d", monsterId, level)
	if not MonsterCatalog.get(monsterId) then
		return RewardClaim.denied(key, "mastery", "unknownMonster")
	end
	local attacks: { string } = rewards.attacks or {}
	for _, attackId in attacks do
		local attack = AttackCatalog.get(attackId)
		if not attack or attack.monster ~= monsterId then
			return RewardClaim.denied(key, "mastery", "attackNotForMonster")
		end
	end
	local track = profile.MonsterMastery[monsterId]
	if not track or MonsterMastery.levelFor(track.XP) < level then
		return RewardClaim.denied(key, "mastery", "levelLocked")
	end
	local result = RewardClaim.grant(profile, key, "mastery", rewards, now, true)
	if result.ok then
		track.Claimed[tostring(level)] = true
	end
	return result
end

return table.freeze(MonsterMastery)
