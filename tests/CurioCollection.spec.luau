--!strict
-- The Curio Shop identity collection (Catalog/LaunchCatalog seed, Catalog/IdentityStyles): the
-- Coin-priced titles, nameplates, banners and badges added for the Shop. Each is a FINISHED
-- cosmetic (a real style recipe), priced by an Economy tier inside the locked band, bought with
-- Coins alone (never rolled, never Robux), original, and never worded like a rank, a tier or a
-- supporter mark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local IdentityStyles = require(Shared.Catalog.IdentityStyles)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)

local IDENTITY_KINDS = { "title", "nameplate", "banner", "badge" }

-- Items that are Coin-only (not in the crate): the collection.
local function collection(): { LaunchCatalog.Item }
	local out = {}
	for _, item in LaunchCatalog.DEFAULT.items do
		if
			table.find(IDENTITY_KINDS, item.kind)
			and #item.acquisition == 1
			and item.acquisition[1] == "COINS"
		then
			table.insert(out, item)
		end
	end
	return out
end

local function countOf(kind: string): number
	local n = 0
	for _, item in collection() do
		if item.kind == kind then
			n += 1
		end
	end
	return n
end

return {
	["the catalog stays valid with the collection in it"] = function()
		Expect.deepEqual(LaunchCatalog.validate(LaunchCatalog.seed()), {})
	end,

	["the shop has a healthy Coin catalog of identity pieces"] = function()
		Expect.truthy(countOf("title") >= 12, "titles")
		Expect.truthy(countOf("nameplate") >= 8, "nameplates")
		Expect.truthy(countOf("banner") >= 8, "banners and frames")
		Expect.truthy(countOf("badge") >= 10, "badges and stamps")
		local total = #collection()
		Expect.truthy(total >= 38, "collection size " .. total)
	end,

	["every piece is finished: a real recipe, FINAL art"] = function()
		for _, item in collection() do
			Expect.equal(item.art, "FINAL", item.id)
			Expect.truthy(CosmeticReadiness.isFinished(item), item.id .. " is not finished")
			if item.kind ~= "title" then
				local key = IdentityStyles.keyOf(item.previewRef)
				Expect.truthy(key ~= nil, item.id .. " names a style")
				Expect.truthy(IdentityStyles.get(item.kind, key) ~= nil, item.id .. " recipe")
			end
		end
	end,

	["every piece is priced by an Economy tier inside its locked band"] = function()
		local tiers = {}
		for _, price in LaunchCatalogPricing.IDENTITY_TIERS :: any do
			tiers[price] = true
		end
		Expect.equal(LaunchCatalogPricing.STATUS.IDENTITY_TIERS, "PROPOSED")
		for _, item in collection() do
			local coins = item.coins :: number
			Expect.truthy(tiers[coins], item.id .. " price " .. tostring(coins) .. " is a tier")
			local band = CosmeticPricing.BANDS[LaunchCatalog.bandOf(item.kind) :: string]
			Expect.truthy(coins >= band.min and coins <= band.max, item.id .. " inside its band")
			Expect.falsy(item.crateEligible, item.id .. " is a direct purchase, never rolled")
			Expect.equal(item.robux, nil, item.id)
			Expect.equal(item.scope, "UNIVERSAL", item.id)
		end
	end,

	["the collection spreads over the tiers: not one flat price"] = function()
		local seen: { [number]: boolean } = {}
		for _, item in collection() do
			seen[item.coins :: number] = true
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		Expect.truthy(n >= 3, "at least three price points")
	end,

	["names are original, unique per kind and never rank, tier or supporter words"] = function()
		local seen: { [string]: boolean } = {}
		local banned =
			{ "rank", "tier", "mastery", "master", "patron", "legend", "champion", "vip" }
		for _, item in collection() do
			local key = item.kind .. ":" .. string.lower(item.displayName)
			Expect.falsy(seen[key], "duplicate " .. key)
			seen[key] = true
			for _, word in banned do
				Expect.falsy(
					string.find(string.lower(item.displayName), word, 1, true),
					item.id .. " says " .. word
				)
			end
		end
	end,

	["no purchasable badge borrows the Mastery candle device, no look borrows a pass look"] = function()
		for _, item in collection() do
			local style = IdentityStyles.get(item.kind, IdentityStyles.keyOf(item.previewRef))
			if item.kind == "badge" then
				Expect.truthy(style.mark ~= "candle", item.id)
			end
			if item.kind == "nameplate" then
				Expect.truthy(style.flourish ~= "candle", item.id)
			end
		end
		-- A recipe is shared by no two pieces of a kind apart from the bundle/pass families.
		local used: { [string]: string } = {}
		for _, item in collection() do
			local ref = item.previewRef
			if ref ~= nil and ref ~= "style:whisper" then
				Expect.falsy(used[item.kind .. ref], item.id .. " reuses " .. ref)
				used[item.kind .. ref] = item.id
			end
		end
	end,
}
