--!strict
-- One claim path for every non-match reward (daily, playtime, Premium, group, promo, Battle
-- Pass, challenges, Mastery). Wraps Profile/RewardLedger so every claim has the same shape:
-- a stable key for the real-world event, a provenance source, idempotency (a replay is
-- "alreadyClaimed", never a second payout), and a non-competitive reward check.
--
-- Rewards from Premium, group membership, promotions and the Battle Pass are cosmetic or modest
-- Coins/XP only (PRODUCT_BLUEPRINT.md §11): they can never grant attacks, and the reward shape
-- has no field for RP, multipliers or stats, so those cannot be expressed at all.

local Shared = script.Parent.Parent
local MetaRewardConfig = require(Shared.Economy.MetaRewardConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local Progression = require(Shared.Profile.Progression)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type ClaimResult = {
	ok: boolean,
	reason: string?, -- why not; "alreadyClaimed" for a replay
	key: string,
	source: RewardLedger.Source,
	rewards: RewardLedger.Rewards?,
	passXp: number?, -- Battle Pass XP paid with the claim (challenges)
	-- Set when the claim paid XP: the level change it caused. Claim XP levels the account at once
	-- (a claim can make a player "graduation pending" or reach the Ranked level target); routing
	-- never moves anyone mid-match because of it (Routing/PlayerRouting.duringBeginnerMatch).
	levels: Progression.LevelResult?,
}

local RewardClaim = {}

-- Ceiling on Coins from a single non-match claim (Economy/MetaRewardConfig). Keeps a
-- misconfigured promo or Premium payout from becoming an economy event.
RewardClaim.MAX_COINS = MetaRewardConfig.CLAIM_MAX_COINS
RewardClaim.MAX_XP = MetaRewardConfig.CLAIM_MAX_XP

local ALLOWED_FIELDS: { [string]: boolean } = {
	xp = true,
	coins = true,
	attacks = true,
	skins = true,
	cosmetics = true,
}

-- Problems that make `rewards` unacceptable for this kind of grant. `allowAttacks` is only true
-- for progression sources (Mastery, challenges); never for purchases, Premium, group or promos.
function RewardClaim.problems(rewards: RewardLedger.Rewards, allowAttacks: boolean): { string }
	local problems = {}
	for field in rewards :: any do
		if not ALLOWED_FIELDS[field] then
			table.insert(problems, "forbidden reward field " .. tostring(field))
		end
	end
	local coins, xp = rewards.coins or 0, rewards.xp or 0
	if coins < 0 or coins > RewardClaim.MAX_COINS or math.floor(coins) ~= coins then
		table.insert(problems, "coins out of range")
	end
	if xp < 0 or xp > RewardClaim.MAX_XP or math.floor(xp) ~= xp then
		table.insert(problems, "xp out of range")
	end
	if not allowAttacks and rewards.attacks and #rewards.attacks > 0 then
		table.insert(problems, "this source cannot grant attacks")
	end
	return problems
end

function RewardClaim.denied(key: string, source: RewardLedger.Source, reason: string): ClaimResult
	return { ok = false, reason = reason, key = key, source = source }
end

-- Grants `rewards` once under `key`. Fails closed on an invalid reward definition.
function RewardClaim.grant(
	profile: ProfileSchema.Profile,
	key: string,
	source: RewardLedger.Source,
	rewards: RewardLedger.Rewards,
	now: number,
	allowAttacks: boolean?
): ClaimResult
	if #RewardClaim.problems(rewards, allowAttacks == true) > 0 then
		return RewardClaim.denied(key, source, "invalidReward")
	end
	if RewardLedger.has(profile, key) then
		return RewardClaim.denied(key, source, "alreadyClaimed")
	end
	RewardLedger.grant(profile, key, source, rewards, now)
	local levels = if (rewards.xp or 0) > 0 then Progression.applyLevels(profile) else nil
	return { ok = true, key = key, source = source, rewards = rewards, levels = levels }
end

-- The `reward_claimed` analytics payload for a successful claim.
function RewardClaim.analytics(userId: number, result: ClaimResult): { [string]: any }
	return { userId = userId, key = result.key, source = result.source }
end

-- UTC day number and ISO-ish period ids used in claim keys.
function RewardClaim.day(now: number): number
	return math.floor(now / 86400)
end

-- Monday-based UTC week number (day 0, 1970-01-01, was a Thursday).
function RewardClaim.week(now: number): number
	return math.floor((RewardClaim.day(now) + 3) / 7)
end

function RewardClaim.month(now: number): string
	return os.date("!%Y-%m", math.floor(now)) :: string
end

return table.freeze(RewardClaim)
