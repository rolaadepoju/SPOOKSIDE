--!strict
-- Shape and rule checks for the launch pricing (Economy/LaunchCatalogPricing, Economy/CoinPacks)
-- and the pure monster-store eligibility (Meta/MonsterStore). They bound the OWNER-LOCKED rules
-- (flat 600-Coin monsters at Level 5, 300-Coin crate, price bands, Mastery never sold) and the
-- structure of the prototype Coin packs, not the tuned cosmetic points.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CoinPacks = require(Shared.Economy.CoinPacks)
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local MonsterStore = require(Shared.Meta.MonsterStore)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)
local Tuning = require(Shared.Economy.Tuning)

local Pricing: any = LaunchCatalogPricing

local function facts(level: number, coins: number, owned: { string }?): MonsterStore.Facts
	local set: { [string]: boolean } = {}
	for _, id in owned or {} do
		set[id] = true
	end
	return { level = level, coins = coins, owned = set }
end

return {
	["every value carries a tuning status"] = function()
		Expect.equal(#Tuning.checkStatus(Pricing), 0, "pricing status map complete")
		Expect.equal(#Tuning.checkStatus(CoinPacks :: any), 0, "pack status map complete")
		Expect.equal(Pricing.STATUS.MONSTER_COINS, "LOCKED")
		Expect.equal(Pricing.STATUS.CRATE_COINS, "LOCKED")
		Expect.equal(Pricing.STATUS.COSMETIC_COINS, "PROPOSED")
		Expect.equal((CoinPacks :: any).STATUS.PACKS, "PROPOSED")
	end,

	["the tables are deeply frozen"] = function()
		Expect.truthy(table.isfrozen(Pricing))
		Expect.truthy(table.isfrozen(Pricing.COIN_MONSTERS))
		Expect.truthy(table.isfrozen(Pricing.COSMETIC_COINS))
		Expect.truthy(table.isfrozen((CoinPacks :: any).PACKS))
		Expect.truthy(table.isfrozen((CoinPacks :: any).PACKS[1]))
	end,

	["six Coin monsters, none of the launch four"] = function()
		Expect.equal(#Pricing.COIN_MONSTERS, 6)
		local seen = {}
		for _, id in Pricing.COIN_MONSTERS do
			Expect.falsy(seen[id], "duplicate " .. id)
			seen[id] = true
			Expect.falsy(table.find(RosterUnlockConfig.LAUNCH, id), id .. " is a launch monster")
		end
		Expect.equal(#RosterUnlockConfig.LAUNCH + #Pricing.COIN_MONSTERS, 10)
	end,

	["every Coin monster costs the same flat 600 Coins, with no purchase-order ladder"] = function()
		Expect.equal(Pricing.MONSTER_COINS, 600)
		Expect.equal(Pricing.MONSTER_LADDER, nil, "the escalating ladder is gone")
		Expect.truthy(Pricing.MONSTER_COINS <= CosmeticPricing.MAX_COIN_PRICE)
		for _, id in Pricing.COIN_MONSTERS do
			Expect.equal(MonsterStore.price(id), 600, id)
		end
		for _, id in RosterUnlockConfig.LAUNCH do
			Expect.equal(MonsterStore.price(id), nil, id .. " is never priced")
		end
	end,

	["the store opens at graduation, never at Level 4"] = function()
		Expect.equal(Pricing.STORE_MIN_LEVEL, 5)
		Expect.equal(Pricing.STORE_MIN_LEVEL, RosterUnlockConfig.COMPLETE_LEVEL)
		Expect.truthy(Pricing.STORE_MIN_LEVEL > RosterUnlockConfig.FINAL_LEVEL)
	end,

	["direct Coin cosmetics sit inside the locked bands"] = function()
		for kind, price in Pricing.COSMETIC_COINS do
			Expect.equal(price, math.floor(price), kind)
			local band = CosmeticPricing.BANDS[kind]
			Expect.truthy(band ~= nil, kind .. " has a band")
			Expect.truthy(price >= band.min and price <= band.max, kind .. " outside its band")
			Expect.truthy(price >= 100 and price <= 500, kind .. " outside the 100-500 Coin range")
		end
		local bands = CosmeticPricing.BANDS
		Expect.equal(bands.Title.min, 100)
		Expect.equal(bands.Title.max, 175)
		Expect.equal(bands.Emote.min, 175)
		Expect.equal(bands.Emote.max, 300)
		Expect.equal(bands.SkinStandard.min, 300)
		Expect.equal(bands.VictoryPose.max, 500)
	end,

	["Mastery rewards have no Coin price, no Robux price and no crate eligibility"] = function()
		Expect.truthy(#Pricing.MASTERY_ONLY > 0)
		for _, kind in Pricing.MASTERY_ONLY do
			Expect.equal(Pricing.COSMETIC_COINS[kind], nil, kind .. " has a Coin price")
			Expect.equal(CosmeticPricing.BANDS[kind], nil, kind .. " has a Coin band")
			Expect.equal(table.find(Pricing.CRATE_ELIGIBLE, kind), nil, kind .. " is in crates")
			Expect.equal(table.find(Pricing.COIN_MONSTERS, kind), nil, kind)
		end
		-- A crate never rolls a Coin monster either.
		for _, id in Pricing.COIN_MONSTERS do
			Expect.equal(table.find(Pricing.CRATE_ELIGIBLE, id), nil, id)
		end
		for _, kind in Pricing.CRATE_ELIGIBLE do
			Expect.truthy(Pricing.COSMETIC_COINS[kind] ~= nil, kind .. " is a priced cosmetic kind")
		end
	end,

	["a catalog entry with a mastery source cannot also be bought"] = function()
		local function def(sources: { string })
			return {
				id = "mastered_x",
				category = "PumpkinSkin",
				displayName = "X",
				status = "live",
				sources = sources,
			}
		end
		Expect.equal(#CosmeticCatalog.validate({ def({ "mastery" }) :: any }), 0)
		Expect.truthy(#CosmeticCatalog.validate({ def({ "mastery", "shop" }) :: any }) > 0)
		Expect.truthy(#CosmeticCatalog.validate({ def({ "mastery", "premium" }) :: any }) > 0)
	end,

	["a crate costs 300 Coins and is cheaper than a monster"] = function()
		Expect.equal(Pricing.CRATE_COINS, 300)
		Expect.truthy(Pricing.CRATE_COINS < Pricing.MONSTER_COINS)
	end,

	["Coin packs are prototype data with placeholder product ids"] = function()
		local expected = {
			POCKET = { 450, 49 },
			POUCH = { 1250, 129 },
			STASH = { 2750, 299 },
			HAUL = { 5000, 549 },
			VAULT = { 8000, 799 },
		}
		local packs = (CoinPacks :: any).PACKS
		Expect.equal(#packs, 5)
		local previousRobux, previousCoins = 0, 0
		for _, pack in packs do
			local want = expected[pack.id]
			Expect.truthy(want ~= nil, "unexpected pack " .. pack.id)
			Expect.equal(pack.coins, want[1], pack.id)
			Expect.equal(pack.robux, want[2], pack.id)
			Expect.truthy(
				pack.productId == 0 or pack.productId == nil,
				pack.id .. " real product id"
			)
			Expect.truthy(pack.robux > previousRobux and pack.coins > previousCoins, pack.id)
			Expect.equal((CoinPacks :: any).BY_ID[pack.id], pack)
			previousRobux, previousCoins = pack.robux, pack.coins
		end
	end,

	["the launch pricing is not wired into the production economy"] = function()
		for _, domain in EconomyConfig.DOMAINS do
			Expect.truthy(domain ~= LaunchCatalogPricing, "must not be a production domain yet")
			Expect.truthy(domain ~= (CoinPacks :: any), "must not be a production domain yet")
		end
	end,

	["MonsterStore: the original four are never for sale"] = function()
		for _, id in RosterUnlockConfig.LAUNCH do
			local ok, reason = MonsterStore.canBuyMonster(facts(5, 9999), id)
			Expect.falsy(ok)
			Expect.equal(reason, "NOT_FOR_SALE", id)
		end
		local ok, reason = MonsterStore.canBuyMonster(facts(9, 9999), "not_a_monster")
		Expect.falsy(ok)
		Expect.equal(reason, "NOT_FOR_SALE")
	end,

	["MonsterStore: locked below Level 5 whatever the wallet holds"] = function()
		for level = 1, 4 do
			local ok, reason = MonsterStore.canBuyMonster(facts(level, 99999), "vampire")
			Expect.falsy(ok)
			Expect.equal(reason, "LOCKED_UNTIL_GRADUATION", "level " .. level)
		end
	end,

	["MonsterStore: owned, insufficient and buyable"] = function()
		local ok, reason = MonsterStore.canBuyMonster(facts(5, 9999, { "mummy" }), "mummy")
		Expect.falsy(ok)
		Expect.equal(reason, "OWNED")

		ok, reason = MonsterStore.canBuyMonster(facts(5, 599), "slime")
		Expect.falsy(ok)
		Expect.equal(reason, "INSUFFICIENT_COINS")

		ok, reason = MonsterStore.canBuyMonster(facts(5, 600), "slime")
		Expect.truthy(ok)
		Expect.equal(reason, nil)

		-- Any of the six, in any order, at the same flat price.
		for _, id in Pricing.COIN_MONSTERS do
			ok = MonsterStore.canBuyMonster(facts(7, 600), id)
			Expect.truthy(ok, id)
		end
	end,
}
