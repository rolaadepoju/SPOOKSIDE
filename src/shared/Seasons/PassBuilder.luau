--!strict
-- Builds a season's Battle Pass from Economy/PassConfig, so every season shares one progression
-- curve and only its reward CONTENT differs. Cosmetic rewards come from the caller (content is
-- designed per season); the Free track's Coin tiers come from the config. The result still goes
-- through Seasons/BattlePass.validate, which refuses attacks and anything competitive.

local Shared = script.Parent.Parent
local PassConfig = require(Shared.Economy.PassConfig)
local RewardLedger = require(Shared.Profile.RewardLedger)
local BattlePass = require(script.Parent.BattlePass)

-- Season content: cosmetic rewards per tier and track (nil = nothing on that track).
export type Content = (tier: number, track: BattlePass.Track) -> RewardLedger.Rewards?

local PassBuilder = {}

-- Cumulative Pass XP to reach `tier`.
function PassBuilder.xpFor(tier: number): number
	return tier * PassConfig.XP_PER_TIER
end

function PassBuilder.build(passId: string, seasonId: string, content: Content?): BattlePass.Pass
	local tiers: { BattlePass.Tier } = {}
	local coins = PassConfig.FREE_TRACK_COINS
	for tier = 1, PassConfig.TIERS do
		local free: RewardLedger.Rewards? = if content then content(tier, "free") else nil
		if coins.every > 0 and tier % coins.every == 0 and coins.coins > 0 then
			local merged: RewardLedger.Rewards = table.clone(free or {})
			merged.coins = (merged.coins or 0) + coins.coins
			free = merged
		end
		table.insert(tiers, {
			tier = tier,
			xp = PassBuilder.xpFor(tier),
			free = free,
			premium = if content then content(tier, "premium") else nil,
		})
	end
	return { id = passId, seasonId = seasonId, tiers = tiers }
end

-- Free-track Coins over a whole pass.
function PassBuilder.freeCoins(pass: BattlePass.Pass): number
	local total = 0
	for _, tier in pass.tiers do
		total += if tier.free then tier.free.coins or 0 else 0
	end
	return total
end

return table.freeze(PassBuilder)
