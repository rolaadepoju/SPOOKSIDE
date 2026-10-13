--!strict
-- Monster Mastery levels and milestone claims. Mastery XP is written by Profile/MatchSettlement
-- (official matches only); this module turns it into levels and pays milestone rewards once.
-- Mastery is the non-purchasable gate for attack unlocks (PRODUCT_BLUEPRINT.md §11), so it is the
-- one non-match source allowed to grant attacks, and only attacks of the same monster.
--
-- Profile fields (schema v1): `MonsterMastery[monsterId] = { XP, Level, Claimed }`.
-- Ledger key `mastery:<monsterId>:<level>`.

local Shared = script.Parent.Parent
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

-- Cumulative Mastery XP for levels 2..N (level 1 at 0); Economy/MasteryConfig.
local LEVEL_XP: { number } = MasteryConfig.LEVEL_XP

local MonsterMastery = {}

MonsterMastery.LEVEL_XP = LEVEL_XP
MonsterMastery.MAX_LEVEL = #LEVEL_XP + 1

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

export type MasteryResult = { monster: string, from: number, to: number }

-- Adds official Mastery XP for one monster (MatchSettlement, behind the `match:<id>:progress`
-- ledger key) and recomputes its level. XP is cumulative and never spent, so the level is always
-- `levelFor(XP)` and milestone claims stay valid. Works for any monster id, including ones added
-- after the profile was created.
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
	local from = MonsterMastery.levelFor(track.XP)
	track.XP += math.max(0, math.floor(xp))
	track.Level = MonsterMastery.levelFor(track.XP)
	return { monster = monsterId, from = from, to = track.Level }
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
