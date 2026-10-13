--!strict
-- The one way to spend Coins (docs/architecture/ECONOMY.md §11.2). An eligibility check, the
-- balance check, the entitlement grant and the debit happen in one call on the server's loaded
-- profile, recorded under one ledger key, so:
--
--   * a replayed request (double click, retried remote, duplicated message) is "alreadyOwned"
--     and never charges twice;
--   * the balance never goes negative;
--   * there is no state where the Coins left but the item never arrived, or the item arrived
--     but nothing was charged: everything is validated before anything is written, the ledger
--     grant (the only step that can refuse) runs first, and the debit after it cannot fail.
--
-- ProfilePort.update has no rollback, which is why the order matters. Callers (Meta/AttackUnlocks,
-- a future Coin shop) decide eligibility and the price from server data; the client only names
-- what it wants.

local Shared = script.Parent.Parent
local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

export type Rejection = "invalidPrice" | "invalidReward" | "alreadyOwned" | "insufficientCoins"

local CoinSpend = {}

function CoinSpend.validPrice(price: any): boolean
	return typeof(price) == "number"
		and price == price
		and price >= 0
		and math.floor(price) == price
		and price <= CosmeticPricing.MAX_COIN_PRICE
end

-- Spends `price` Coins for `rewards` under ledger `key`. `allowAttacks` only for attack unlocks
-- (Meta/AttackUnlocks); every other purchase is cosmetic. Returns nil on success.
function CoinSpend.spend(
	profile: ProfileSchema.Profile,
	key: string,
	source: RewardLedger.Source,
	price: number,
	rewards: RewardLedger.Rewards,
	now: number,
	allowAttacks: boolean?
): Rejection?
	if not CoinSpend.validPrice(price) then
		return "invalidPrice"
	end
	if #key == 0 or #key > 128 or #RewardClaim.problems(rewards, allowAttacks == true) > 0 then
		return "invalidReward"
	end
	if RewardLedger.has(profile, key) then
		return "alreadyOwned"
	end
	if profile.Wallet.Coins < price then
		return "insufficientCoins"
	end
	if not RewardLedger.grant(profile, key, source, rewards, now) then
		return "alreadyOwned"
	end
	profile.Wallet.Coins -= price
	return nil
end

return table.freeze(CoinSpend)
