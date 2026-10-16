--!strict
-- Shape and range checks for the PROPOSED launch pricing (Economy/LaunchCatalogPricing). They
-- bound the proposal's structure, not its tuned numbers, so retuning a price needs no spec change
-- unless it breaks a product rule (launch four never priced, escalating ladder, no Robux monster).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)
local Tuning = require(Shared.Economy.Tuning)

local Pricing: any = LaunchCatalogPricing

return {
	["every value carries a tuning status and the tuned ones are PROPOSED"] = function()
		Expect.equal(#Tuning.checkStatus(Pricing), 0, "status map complete")
		for key, status in Pricing.STATUS do
			if key ~= "COIN_MONSTERS" then
				Expect.equal(status, "PROPOSED", key)
			end
		end
	end,

	["the table is deeply frozen"] = function()
		Expect.truthy(table.isfrozen(Pricing))
		Expect.truthy(table.isfrozen(Pricing.MONSTER_LADDER))
		Expect.truthy(table.isfrozen(Pricing.COIN_PACKS))
		Expect.truthy(table.isfrozen(Pricing.COIN_PACKS[1]))
		Expect.truthy(table.isfrozen(Pricing.COSMETIC_COINS))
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

	["the monster ladder escalates, one rung per Coin monster, within the price ceiling"] = function()
		Expect.equal(#Pricing.MONSTER_LADDER, #Pricing.COIN_MONSTERS)
		local previous = 0
		for index, price in Pricing.MONSTER_LADDER do
			Expect.truthy(price > previous, "rung " .. index .. " must exceed the one before")
			Expect.equal(price, math.floor(price), "whole Coins")
			Expect.truthy(price <= CosmeticPricing.MAX_COIN_PRICE)
			previous = price
		end
	end,

	["cosmetic prices stay inside the CosmeticPricing bands"] = function()
		for kind, price in Pricing.COSMETIC_COINS do
			Expect.equal(price, math.floor(price), kind)
			local band = CosmeticPricing.BANDS[kind]
			if band then
				Expect.truthy(price >= band.min and price <= band.max, kind .. " outside its band")
			end
			Expect.truthy(price <= CosmeticPricing.MAX_COIN_PRICE)
		end
	end,

	["Mastery-only kinds have no Coin price"] = function()
		for _, kind in Pricing.MASTERY_ONLY do
			Expect.equal(Pricing.COSMETIC_COINS[kind], nil, kind)
		end
	end,

	["a crate is cheaper than the first Coin monster"] = function()
		Expect.truthy(Pricing.CRATE_COINS > 0)
		Expect.truthy(Pricing.CRATE_COINS <= Pricing.MONSTER_LADDER[1])
	end,

	["Coin packs: bigger packs cost more, give more per Robux, bonus never negative"] = function()
		local previousRobux, previousBonus, previousRate = 0, -1, 0
		for _, pack in Pricing.COIN_PACKS do
			Expect.equal(pack.baseCoins, pack.robux * Pricing.BASE_COINS_PER_ROBUX, pack.id)
			Expect.truthy(pack.robux > previousRobux, pack.id .. " robux")
			Expect.truthy(pack.bonusPct > previousBonus or pack.bonusPct == 0, pack.id .. " bonus")
			local total = pack.baseCoins * (1 + pack.bonusPct / 100)
			local rate = total / pack.robux
			Expect.truthy(rate >= previousRate, pack.id .. " coins per Robux")
			previousRobux, previousBonus, previousRate = pack.robux, pack.bonusPct, rate
		end
		Expect.equal(Pricing.COIN_PACKS[1].id, "SMALL", "pack order is SMALL, MEDIUM, LARGE, HUGE")
		Expect.equal(Pricing.COIN_PACKS[4].id, "HUGE")
	end,

	["the proposal is not wired into the production economy"] = function()
		for _, domain in EconomyConfig.DOMAINS do
			Expect.truthy(domain ~= LaunchCatalogPricing, "must not be a production domain yet")
		end
	end,
}
