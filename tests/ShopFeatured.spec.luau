--!strict
-- The Curiosity Shop's daily FEATURED rotation (UX/ShopFeatured + ShopSceneView): a pure UTC-day
-- pick over the real, buyable things only (the six Coin monsters, the Coin cosmetics and Premium
-- ones with a live product, one Coin pack); the same day gives the same pick, the next day moves
-- on, owned items are skipped, and when nothing qualifies the static choice stays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)
local ShopFeatured = require(Shared.UX.ShopFeatured)
local ShopSceneView = require(Shared.UX.ShopSceneView)

local STARTERS = { "werewolf", "witch", "ghost", "skeleton" }
local COIN_MONSTERS = { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" }

local function viewOf(
	owned: { string },
	day: number?,
	level: number?,
	productId: number?
): ShopSceneView.View
	local profile: any = ProfileSchema.default()
	for _, id in owned do
		profile.Inventory.Monsters[id] = true
	end
	profile.Wallet.Coins = 5000
	profile.Progression.Level = level or 5
	local catalog: any = LaunchStore.view(profile, LaunchCatalog.DEFAULT)
	for _, item in catalog.items do
		item.robuxProductId = if item.owned == true then 0 else productId or 0
	end
	local hub = { store = { preview = true, coins = true }, profile = { coins = 5000 } }
	return ShopSceneView.build(hub, { day = day, catalog = catalog })
end

local function allMonsters(): { string }
	local all = table.clone(STARTERS)
	for _, id in COIN_MONSTERS do
		table.insert(all, id)
	end
	return all
end

local function pickId(view: ShopSceneView.View): string
	local pick = view.featuredPick :: ShopSceneView.FeaturedPick
	return pick.kind .. ":" .. pick.id
end

local function cycle(owned: { string }, from: number, count: number, productId: number?): { string }
	local out = {}
	for day = from, from + count - 1 do
		table.insert(out, pickId(viewOf(owned, day, 5, productId)))
	end
	return out
end

return {
	["dayOf is the UTC day number"] = function()
		Expect.equal(ShopFeatured.dayOf(0), 0)
		Expect.equal(ShopFeatured.dayOf(86399), 0)
		Expect.equal(ShopFeatured.dayOf(86400), 1)
		Expect.equal(ShopFeatured.dayOf(1760832000), 20380)
	end,

	["pick: same day gives the same pick, the next day moves on"] = function()
		local list: { ShopFeatured.Candidate } = {
			{ key = "a", owned = false, purchasable = true },
			{ key = "b", owned = false, purchasable = true },
			{ key = "c", owned = false, purchasable = true },
		}
		Expect.equal(ShopFeatured.pick(list, 9), ShopFeatured.pick(list, 9))
		Expect.equal(ShopFeatured.pick(list, 9), 1)
		Expect.equal(ShopFeatured.pick(list, 10), 2)
		Expect.equal(ShopFeatured.pick(list, 11), 3)
		Expect.equal(ShopFeatured.pick(list, 12), 1)
	end,

	["pick: owned and unpurchasable candidates are skipped, nothing qualifying gives nil"] = function()
		local list: { ShopFeatured.Candidate } = {
			{ key = "a", owned = true, purchasable = true },
			{ key = "b", owned = false, purchasable = false },
			{ key = "c", owned = false, purchasable = true },
		}
		for day = 0, 5 do
			Expect.equal(ShopFeatured.pick(list, day), 3)
		end
		list[3].owned = true
		Expect.equal(ShopFeatured.pick(list, 4), nil)
		Expect.equal(ShopFeatured.pick({}, 4), nil)
	end,

	["the shop rotates daily over every real, buyable thing"] = function()
		-- Starters owned only: the six Coin monsters, the identity items and the Coin pack. The cycle
		-- is as long as the rotation (one step per day), so a full cycle meets every one of them.
		local length = #viewOf(STARTERS, 20000).cosmetics.rotation + 1
		local days = cycle(STARTERS, 20000, length)
		local seen: { [string]: boolean } = {}
		for _, id in days do
			seen[id] = true
		end
		-- Identity items (titles, tags, flair) are in the rotation too.
		local identityPicked = false
		for id in seen do
			local entry = ShopCosmeticsView.find(
				viewOf(STARTERS, 20000).cosmetics,
				(string.gsub(id, "^entry:", ""))
			)
			if entry and entry.identity then
				identityPicked = true
			end
		end
		Expect.truthy(identityPicked, "an identity item is featured within the cycle")
		for _, id in COIN_MONSTERS do
			Expect.truthy(seen["entry:" .. id], id .. " is featured within the cycle")
		end
		Expect.truthy(seen["pack:STASH"], "a Coin pack is in the rotation")
		Expect.deepEqual(cycle(STARTERS, 20000, 7), cycle(STARTERS, 20000, 7))
		-- A returning player sees a different pick on consecutive days.
		for day = 20000, 20012 do
			Expect.truthy(
				pickId(viewOf(STARTERS, day)) ~= pickId(viewOf(STARTERS, day + 1)),
				"day " .. day
			)
		end
	end,

	["owned items are never featured while an unowned alternative exists"] = function()
		local sets = {
			allMonsters(),
			{ "werewolf", "witch", "ghost", "skeleton", "vampire", "mummy", "patchwork" },
		}
		for _, owned in sets do
			for day = 30000, 30020 do
				local view = viewOf(owned, day)
				local pick = view.featuredPick :: ShopSceneView.FeaturedPick
				if pick.kind == "entry" then
					local entry = ShopCosmeticsView.find(view.cosmetics, pick.id)
					Expect.truthy(entry ~= nil and not entry.owned, pick.id)
				end
			end
		end
	end,

	["with every monster and cosmetic owned only the Coin pack is featured"] = function()
		local profile: any = ProfileSchema.default()
		for _, id in allMonsters() do
			profile.Inventory.Monsters[id] = true
		end
		profile.Wallet.Coins = 5000
		profile.Progression.Level = 5
		local catalog: any = LaunchStore.view(profile, LaunchCatalog.DEFAULT)
		for _, item in catalog.items do
			item.owned = true
		end
		local hub = { store = { preview = true, coins = true }, profile = { coins = 5000 } }
		for day = 0, 9 do
			local view = ShopSceneView.build(hub, { day = day, catalog = catalog })
			Expect.equal(pickId(view), "pack:STASH")
			local hero = ShopSceneView.hero(view, ShopSceneView.initial())
			Expect.equal(hero.kind, "pack")
			Expect.equal(hero.packId, "STASH")
		end
	end,

	["only purchasable things: a level-locked monster and a product-less premium skin never lead"] = function()
		-- Level 1: the Coin monsters are level-locked and the vampire is not owned. The pick is a
		-- buyable identity item or the Coin pack, never a monster.
		for day = 0, 40 do
			local view = viewOf(STARTERS, day, 1)
			local pick = view.featuredPick :: ShopSceneView.FeaturedPick
			if pick.kind == "entry" then
				local entry = ShopCosmeticsView.find(view.cosmetics, pick.id)
				Expect.truthy(entry ~= nil and entry.kind ~= "monster", "day " .. day)
			end
		end
		-- The Premium skin (no product in this universe) is never picked; with a product it can be.
		local length = #viewOf(allMonsters(), 0).cosmetics.rotation + 1
		for _, id in cycle(allMonsters(), 0, length) do
			Expect.truthy(id ~= "entry:vampire_skin_premium")
		end
		Expect.truthy(
			table.find(cycle(allMonsters(), 0, length, 9101), "entry:vampire_skin_premium") ~= nil
		)
	end,

	["no day keeps the static choice and a closed counter never features a pack"] = function()
		local plain = viewOf(allMonsters(), nil)
		Expect.equal(plain.featuredPick, nil)
		local hub = { store = { preview = true, coins = false }, profile = { coins = 0 } }
		local view = ShopSceneView.build(hub, { day = 3 })
		Expect.equal(view.featuredPick, nil)
		Expect.equal(ShopSceneView.hero(view, ShopSceneView.initial()).packId, "STASH")
	end,

	["the hero and slip follow the pick, say Featured today and never claim a timer"] = function()
		for day = 100, 112 do
			local view = viewOf(STARTERS, day)
			local st = ShopSceneView.initial()
			local pick = view.featuredPick :: ShopSceneView.FeaturedPick
			local hero = ShopSceneView.hero(view, st)
			local slip = ShopSceneView.slip(view, st, nil) :: ShopSceneView.Slip
			Expect.truthy(string.find(slip.kicker, "FEATURED TODAY", 1, true) ~= nil)
			if pick.kind == "pack" then
				Expect.equal(hero.kind, "pack")
				Expect.equal(hero.packId, pick.id)
			else
				local entry =
					ShopCosmeticsView.find(view.cosmetics, pick.id) :: ShopCosmeticsView.Entry
				if entry.identity then
					-- An identity item has no figure: an empty stage and a paper plate preview.
					Expect.equal(hero.kind, "none")
					Expect.equal(hero.identityItem, pick.id)
				else
					Expect.equal(hero.kind, "figure")
					Expect.equal(hero.monsterId, entry.monsterId)
				end
			end
			local text = string.lower(slip.kicker .. " " .. slip.name .. " " .. slip.line)
			for _, word in
				{ "limited", "only today", "ends", "hurry", "countdown", "% off", "discount" }
			do
				Expect.falsy(string.find(text, word, 1, true) ~= nil, word)
			end
		end
	end,
}
