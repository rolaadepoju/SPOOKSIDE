--!strict
-- Pure launch monster-store eligibility (docs/architecture/ECONOMY.md "Launch store rules"). Not
-- wired into any remote yet: the live store will call this on the server with facts read from
-- the profile, never with client-reported values.
--
--   NOT_FOR_SALE             the monster is not a Coin monster (the original four are earned by
--                            level and never sold; unknown ids are never for sale)
--   LOCKED_UNTIL_GRADUATION  level below 5: the store opens in the Hub, never in the Yard
--   OWNED                    already owned
--   INSUFFICIENT_COINS       the wallet cannot cover the flat price
--
-- Checked in that order, so a Level 3 player asking for a launch monster hears NOT_FOR_SALE and
-- asking for a Coin monster hears LOCKED_UNTIL_GRADUATION.

local Pricing = require(script.Parent.Parent.Economy.LaunchCatalogPricing)

export type Facts = {
	level: number,
	coins: number,
	owned: { [string]: boolean }, -- monster id -> true
}

export type Reason = "NOT_FOR_SALE" | "LOCKED_UNTIL_GRADUATION" | "OWNED" | "INSUFFICIENT_COINS"

local MonsterStore = {}

function MonsterStore.isForSale(monsterId: string): boolean
	return table.find(Pricing.COIN_MONSTERS, monsterId) ~= nil
end

-- The Coin price of a monster, nil when it is not for sale.
function MonsterStore.price(monsterId: string): number?
	return if MonsterStore.isForSale(monsterId) then Pricing.MONSTER_COINS else nil
end

function MonsterStore.canBuyMonster(facts: Facts, monsterId: string): (boolean, Reason?)
	if not MonsterStore.isForSale(monsterId) then
		return false, "NOT_FOR_SALE"
	end
	if facts.level < Pricing.STORE_MIN_LEVEL then
		return false, "LOCKED_UNTIL_GRADUATION"
	end
	if facts.owned[monsterId] == true then
		return false, "OWNED"
	end
	if facts.coins < Pricing.MONSTER_COINS then
		return false, "INSUFFICIENT_COINS"
	end
	return true, nil
end

return table.freeze(MonsterStore)
