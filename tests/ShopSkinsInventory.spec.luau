--!strict
-- The launch skin inventory as shipped (2026-10-20): every monster has a FINAL Coin finish (Coins and
-- crates) and a FINAL premium skin (Robux only, a Developer Product in both universes, never in a
-- crate), each wearing its own template by the one naming rule. The shop behaviour specs use
-- Fixtures.vampireOnlySkins(); this spec pins the real catalog.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local ProductIds = require(Shared.Economy.ProductIds)
local SkinTemplates = require(Shared.Catalog.SkinTemplates)

return {
	["every monster ships a finished Coin finish and a finished premium skin"] = function()
		for _, monsterId in LaunchCatalog.monsterIds() do
			local alt = LaunchCatalog.get(LaunchCatalog.DEFAULT, monsterId .. "_skin_alt") :: any
			local premium =
				LaunchCatalog.get(LaunchCatalog.DEFAULT, monsterId .. "_skin_premium") :: any
			Expect.truthy(alt and premium, monsterId)
			for _, item in { alt, premium } do
				Expect.equal(item.art, "FINAL", item.id)
				Expect.truthy(CosmeticReadiness.isFinished(item), item.id)
				Expect.equal(item.previewRef, SkinTemplates.templateName(item.id), item.id)
			end
			Expect.truthy(LaunchCatalog.has(alt, "COINS"), alt.id)
			Expect.truthy(alt.crateEligible, alt.id)
			Expect.truthy(LaunchCatalog.has(premium, "ROBUX"), premium.id)
			Expect.falsy(premium.crateEligible, premium.id .. " is never in a crate")
			Expect.equal(premium.coins, nil, premium.id .. " is never sold for Coins")
		end
	end,

	["every premium skin has its own Developer Product in each shipped universe"] = function()
		local seen: { [number]: string } = {}
		for universe in ProductIds.UNIVERSES do
			for _, monsterId in LaunchCatalog.monsterIds() do
				local id = ProductIds.cosmetic(universe, monsterId .. "_skin_premium")
				Expect.truthy(id > 0, universe .. " " .. monsterId)
				Expect.equal(seen[id], nil, "product id reused: " .. id)
				seen[id] = monsterId
			end
		end
		Expect.deepEqual(ProductIds.validate(), {})
	end,
}
