--!strict
-- Earned identity cosmetics (Meta/IdentityGrants) and the finished identity collection
-- (Catalog/IdentityStyles, Catalog/CosmeticReadiness).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local FirstNight = require(Shared.Meta.FirstNight)
local IdentityGrants = require(Shared.Meta.IdentityGrants)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local Milestones = require(Shared.Meta.Milestones)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = LaunchCatalog.DEFAULT

local function count(filter: (LaunchCatalog.Item) -> boolean): number
	local n = 0
	for _, item in CATALOG.items do
		if filter(item) then
			n += 1
		end
	end
	return n
end

local function buyable(kind: string): number
	return count(function(item)
		return item.kind == kind
			and LaunchCatalog.has(item, "COINS")
			and CosmeticReadiness.isFinished(item)
	end)
end

return {
	["the launch identity collection is finished and sized as the directive asks"] = function()
		Expect.truthy(buyable("title") >= 8, "at least eight selectable titles")
		Expect.truthy(buyable("nameplate") >= 4, "at least four nameplate treatments")
		Expect.truthy(buyable("banner") >= 4, "at least four profile banners")
		Expect.truthy(buyable("badge") >= 4, "a small badge collection")
	end,

	["purchased identity never imitates rank or Mastery"] = function()
		for _, item in CATALOG.items do
			if not (LaunchCatalog.has(item, "COINS") or LaunchCatalog.has(item, "ROBUX")) then
				continue
			end
			local text = string.lower(item.displayName)
			for _, word in { "bronze", "silver", "gold", "diamond", "master", "legend", "mastery" } do
				Expect.falsy(string.find(text, word, 1, true), item.id .. " says " .. word)
			end
		end
	end,

	["every monster has finished early and middle Mastery identity rewards"] = function()
		for _, monsterId in LaunchCatalog.monsterIds() do
			for _, suffix in { "stamp", "title_mastery", "badge_mastery" } do
				local item = CATALOG.byId[monsterId .. "_" .. suffix]
				Expect.truthy(item ~= nil, monsterId .. "_" .. suffix)
				Expect.truthy(CosmeticReadiness.isFinished(item :: any), (item :: any).id)
				Expect.deepEqual((item :: any).acquisition, { "MASTERY" })
			end
		end
	end,

	["Ranked titles follow the profile's peak, once, and stay"] = function()
		local profile = ProfileSchema.default()
		Expect.deepEqual(IdentityGrants.reconcile(profile, nil, 10), {})
		profile.Ranked.PlacementsPlayed = 5
		profile.Ranked.PeakRank = "Gold II"
		local granted = IdentityGrants.reconcile(profile, nil, 20)
		Expect.deepEqual(granted, { "title_ranked_placed", "title_ranked_gold" })
		Expect.truthy(LaunchStore.ownsItem(profile, "title_ranked_gold"))
		Expect.deepEqual(IdentityGrants.reconcile(profile, nil, 30), {}, "idempotent")
		profile.Ranked.PeakRank = "Unranked" -- a new season resets the visible rank
		Expect.truthy(LaunchStore.ownsItem(profile, "title_ranked_gold"), "never taken away")
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "title", "title_ranked_gold", nil).ok,
			true
		)
	end,

	["the First Night title comes with First Night, through the milestone hook"] = function()
		FirstNight.configureLaunch(0) -- not set: the window is open
		local profile = ProfileSchema.default()
		profile.Progression.Level = 2
		Milestones.grantReached(profile, Milestones.DEFAULT, 100)
		Expect.truthy(FirstNight.earned(profile))
		Expect.truthy(LaunchStore.ownsItem(profile, "title_first_night"))
		local item = CATALOG.byId["title_first_night"] :: any
		Expect.equal(LaunchStore.coinPrice(item), nil, "never for sale")
		Expect.falsy(item.crateEligible)
	end,

	["an unfinished item is never sold for Coins"] = function()
		local catalog = Fixtures.vampireOnlySkins() -- the Werewolf emote is PLANNED there
		local planned = catalog.byId["werewolf_emote_coin"] :: any
		Expect.equal(planned.art, "PLANNED")
		Expect.equal(LaunchStore.coinPrice(planned), nil)
		local profile = ProfileSchema.default()
		profile.Wallet.Coins = 5000
		profile.Inventory.Monsters.werewolf = true
		local result = LaunchStore.buyCosmetic(profile, catalog, "r1", "werewolf_emote_coin", 1)
		Expect.equal(result.reason, "NOT_FOR_SALE")
		Expect.equal(profile.Wallet.Coins, 5000)
	end,

	["every identity grant rule names a real earned catalog item"] = function()
		for _, rule in IdentityGrants.RULES do
			local item = CATALOG.byId[rule.itemId]
			Expect.truthy(item ~= nil, rule.itemId)
			Expect.equal((item :: any).coins, nil, rule.itemId)
		end
	end,
}
