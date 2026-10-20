--!strict
-- Pumpkin skins v1 (docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md section 1): the application rule
-- (viewer's own, server-published), the three Coin items, ownership and equip, "never in a crate",
-- the price, and "nothing unfinished on a shelf or in the published attribute".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local IdentityFlair = require(ServerScriptService.Server.Platform.IdentityFlair)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local PumpkinSkins = require(Shared.Pumpkin.PumpkinSkins)
local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)

local SKINS = {
	-- Inkwell and Patchwork: Images uploaded under RolaWorks 2026-10-20 (FINAL). Tallow: held back.
	{
		id = "pumpkin_skin_tallow",
		name = "Tallow Pumpkin",
		template = "PumpkinSkin_Tallow",
		art = "IN_PROGRESS",
	},
	{
		id = "pumpkin_skin_inkwell",
		name = "Inkwell Pumpkin",
		template = "PumpkinSkin_Inkwell",
		art = "FINAL",
	},
	{
		id = "pumpkin_skin_patchwork",
		name = "Patchwork Pumpkin",
		template = "PumpkinSkin_Patchwork",
		art = "FINAL",
	},
}

-- The shipped catalog with the three pumpkin skins marked FINAL (as after the lead's upload).
local function finishedCatalog(): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if item.kind == "pumpkinSkin" then
			item.art = "FINAL"
		end
	end
	return LaunchCatalog.new(def)
end

local FINISHED = finishedCatalog()

-- The shipped catalog with every pumpkin skin taken back to IN_PROGRESS (the unfinished-art rules).
local function unfinishedCatalog(): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if item.kind == "pumpkinSkin" then
			item.art = "IN_PROGRESS"
		end
	end
	return LaunchCatalog.new(def)
end

local UNFINISHED = unfinishedCatalog()

local function profileWith(coins: number, owned: { string }): any
	local profile: any = ProfileSchema.default()
	profile.Wallet.Coins = coins
	for _, id in owned do
		profile.Inventory.Cosmetics[id] = true
	end
	return profile
end

local function fakeHost(): any
	local host: any = { attributes = {} }
	function host.SetAttribute(self: any, name: string, value: any)
		self.attributes[name] = value
	end
	return host
end

return {
	["the application rule is the viewer's own skin, named once"] = function()
		Expect.equal(PumpkinSkins.RULE, "VIEWER_OWN")
		Expect.equal(PumpkinSkins.SLOT, "pumpkinSkin")
		Expect.equal(PumpkinSkins.ATTR, "SS_PumpkinSkin")
	end,

	["three Coin pumpkin skins ship: universal, Coin-only, never rolled, art as uploaded"] = function()
		local seen: { [string]: boolean } = {}
		for _, skin in SKINS do
			local item = LaunchCatalog.get(LaunchCatalog.DEFAULT, skin.id)
			Expect.truthy(item, skin.id)
			local row = item :: LaunchCatalog.Item
			Expect.equal(row.kind, "pumpkinSkin", skin.id)
			Expect.equal(row.displayName, skin.name, skin.id)
			Expect.equal(row.scope, "UNIVERSAL", skin.id)
			Expect.equal(row.monsterId, nil, skin.id)
			Expect.deepEqual(row.acquisition, { "COINS" }, skin.id)
			Expect.equal(row.crateEligible, false, skin.id)
			Expect.equal(row.robux, nil, skin.id)
			Expect.equal(row.art, skin.art, skin.id)
			Expect.equal(row.previewRef, skin.template, skin.id)
			Expect.truthy(PumpkinSkins.isTemplateName(row.previewRef), skin.id)
			Expect.falsy(string.find(row.previewRef :: string, "%d%d%d%d%d"), "no asset id")
			Expect.falsy(seen[skin.template], "templates are distinct")
			seen[skin.template] = true
		end
	end,

	["the price is present, tunable, and inside the locked PumpkinSkin band"] = function()
		local band = CosmeticPricing.BANDS.PumpkinSkin
		Expect.equal(LaunchCatalogPricing.STATUS.PUMPKIN_SKIN_COINS, "TUNABLE")
		Expect.equal(
			LaunchCatalogPricing.COSMETIC_COINS.PumpkinSkin,
			LaunchCatalogPricing.PUMPKIN_SKIN_COINS
		)
		for _, skin in SKINS do
			local item = LaunchCatalog.get(LaunchCatalog.DEFAULT, skin.id) :: LaunchCatalog.Item
			Expect.equal(item.coins, LaunchCatalogPricing.PUMPKIN_SKIN_COINS, skin.id)
			Expect.truthy(
				(item.coins :: number) >= band.min and (item.coins :: number) <= band.max,
				skin.id
			)
		end
	end,

	["a pumpkin skin is never in a crate: the catalog refuses the row"] = function()
		local def = LaunchCatalog.seed()
		for _, item in def.items do
			if item.id == "pumpkin_skin_tallow" then
				item.crateEligible = true
				item.acquisition = { "COINS", "CRATE" }
			end
		end
		local problems = LaunchCatalog.validate(def)
		local found = false
		for _, problem in problems do
			if string.find(problem, "pumpkin skin is never in a crate", 1, true) then
				found = true
			end
		end
		Expect.truthy(found, table.concat(problems, "; "))
	end,

	["a pumpkin skin cannot be fitted to a monster or earned as a pass or level reward row"] = function()
		local def = LaunchCatalog.seed()
		for _, item in def.items do
			if item.id == "pumpkin_skin_inkwell" then
				item.scope = "MONSTER_SPECIFIC"
				item.monsterId = "vampire"
			end
		end
		local joined = table.concat(LaunchCatalog.validate(def), "; ")
		Expect.truthy(string.find(joined, "universal, never fitted to a monster", 1, true), joined)
	end,

	["unfinished art sells nothing, shelves nothing and publishes nothing"] = function()
		for _, skin in SKINS do
			local item = LaunchCatalog.get(UNFINISHED, skin.id) :: LaunchCatalog.Item
			Expect.falsy(CosmeticReadiness.isFinished(item), skin.id)
			Expect.equal(LaunchStore.coinPrice(item), nil, skin.id)
		end
		local profile = profileWith(5000, { "pumpkin_skin_tallow" })
		profile.Store.ProfileEquipped.pumpkinSkin = "pumpkin_skin_tallow"
		Expect.equal(IdentityFlair.pumpkinSkin(profile, UNFINISHED), nil)
		local view = ShopCosmeticsView.build(LaunchStore.view(profile, UNFINISHED))
		for _, entry in view.flair do
			Expect.falsy(entry.kind == "pumpkinSkin", "no unfinished skin on the flair shelf")
		end
		for _, entry in view.featured do
			Expect.falsy(entry.kind == "pumpkinSkin", "nor in featured")
		end
	end,

	["finished skins stand on the flair shelf, bought for Coins, never as a placeholder"] = function()
		local view = ShopCosmeticsView.build(LaunchStore.view(profileWith(1000, {}), FINISHED))
		local found: { [string]: boolean } = {}
		for _, entry in view.flair do
			found[entry.id] = entry.kind == "pumpkinSkin" and entry.coins == 400
		end
		for _, skin in SKINS do
			Expect.truthy(found[skin.id], skin.id .. " is on the flair shelf at 400 Coins")
		end
		Expect.truthy(ShopCosmeticsView.isIdentityKind("pumpkinSkin"))
	end,

	["buy, own and equip: only an owned pumpkinSkin fits the pumpkinSkin slot"] = function()
		local profile = profileWith(1000, {})
		-- Not owned: refused.
		local early =
			LaunchStore.equip(profile, FINISHED, "pumpkinSkin", "pumpkin_skin_tallow", nil)
		Expect.falsy(early.ok)
		Expect.equal(early.reason, "NOT_OWNED")
		-- Buy with Coins, then equip.
		local bought = LaunchStore.buyCosmetic(profile, FINISHED, "buy1", "pumpkin_skin_tallow", 1)
		Expect.truthy(bought.ok, tostring(bought.reason))
		Expect.equal(profile.Wallet.Coins, 1000 - LaunchCatalogPricing.PUMPKIN_SKIN_COINS)
		local equipped =
			LaunchStore.equip(profile, FINISHED, "pumpkinSkin", "pumpkin_skin_tallow", nil)
		Expect.truthy(equipped.ok, tostring(equipped.reason))
		Expect.equal(profile.Store.ProfileEquipped.pumpkinSkin, "pumpkin_skin_tallow")
		-- The slot takes nothing else; a pumpkin skin fits no other slot.
		local wrong = LaunchStore.equip(profile, FINISHED, "pumpkinSkin", "title_gravedigger", nil)
		Expect.equal(wrong.reason, "WRONG_SLOT")
		profile.Inventory.Cosmetics.pumpkin_skin_inkwell = true
		local badSlot = LaunchStore.equip(profile, FINISHED, "title", "pumpkin_skin_inkwell", nil)
		Expect.equal(badSlot.reason, "WRONG_SLOT")
		-- Clearing the slot is always allowed.
		Expect.truthy(LaunchStore.equip(profile, FINISHED, "pumpkinSkin", nil, nil).ok)
		Expect.equal(profile.Store.ProfileEquipped.pumpkinSkin, nil)
	end,

	["the server publishes the equipped, owned, finished skin's template and nothing else"] = function()
		local profile = profileWith(0, { "pumpkin_skin_inkwell" })
		Expect.equal(IdentityFlair.pumpkinSkin(profile, FINISHED), nil, "nothing equipped")
		profile.Store.ProfileEquipped.pumpkinSkin = "pumpkin_skin_inkwell"
		Expect.equal(IdentityFlair.pumpkinSkin(profile, FINISHED), "PumpkinSkin_Inkwell")
		-- An equipped id the profile does not own is never published.
		profile.Inventory.Cosmetics.pumpkin_skin_inkwell = nil
		Expect.equal(IdentityFlair.pumpkinSkin(profile, FINISHED), nil)
		-- Neither is a made-up id, nor an item of another kind in the slot.
		profile.Store.ProfileEquipped.pumpkinSkin = "pumpkin_skin_made_up"
		Expect.equal(IdentityFlair.pumpkinSkin(profile, FINISHED), nil)
		profile.Inventory.Cosmetics.title_gravedigger = true
		profile.Store.ProfileEquipped.pumpkinSkin = "title_gravedigger"
		Expect.equal(IdentityFlair.pumpkinSkin(profile, FINISHED), nil)
	end,

	["each viewer is published their own skin: two owners of different skins never share"] = function()
		local a = profileWith(0, { "pumpkin_skin_tallow" })
		a.Store.ProfileEquipped.pumpkinSkin = "pumpkin_skin_tallow"
		local b = profileWith(0, { "pumpkin_skin_patchwork" })
		b.Store.ProfileEquipped.pumpkinSkin = "pumpkin_skin_patchwork"
		local c = profileWith(0, {}) -- no skin: the default pumpkin
		local hostA, hostB, hostC = fakeHost(), fakeHost(), fakeHost()
		IdentityFlair.apply(hostA, IdentityFlair.values(a, FINISHED))
		IdentityFlair.apply(hostB, IdentityFlair.values(b, FINISHED))
		IdentityFlair.apply(hostC, IdentityFlair.values(c, FINISHED))
		Expect.equal(hostA.attributes.SS_PumpkinSkin, "PumpkinSkin_Tallow")
		Expect.equal(hostB.attributes.SS_PumpkinSkin, "PumpkinSkin_Patchwork")
		Expect.equal(hostC.attributes.SS_PumpkinSkin, nil)
		-- Clearing clears the attribute.
		IdentityFlair.apply(hostA, {})
		Expect.equal(hostA.attributes.SS_PumpkinSkin, nil)
		Expect.truthy(IdentityFlair.SLOTS.pumpkinSkin)
	end,

	["the client wears its own published skin only when the art exists, else the default"] = function()
		local have = function(name: string): boolean
			return name == "PumpkinSkin_Tallow"
		end
		Expect.equal(PumpkinSkins.choose("PumpkinSkin_Tallow", have), "PumpkinSkin_Tallow")
		Expect.equal(PumpkinSkins.choose("PumpkinSkin_Inkwell", have), nil, "not imported yet")
		Expect.equal(PumpkinSkins.choose(nil, have), nil, "no choice")
		Expect.equal(PumpkinSkins.choose("HeroPumpkin", have), nil, "not a skin name")
		Expect.equal(PumpkinSkins.choose("PumpkinSkin_../x", have), nil, "malformed")
		Expect.equal(PumpkinSkins.choose(42, have), nil)
		Expect.equal(PumpkinSkins.choose(string.rep("a", 80), have), nil)
	end,

	["equipping through the real store.equip intent republishes the flair with the skin"] = function()
		local hub = Fakes.platform({
			role = "Hub",
			flags = { launchStore = true },
			launchCatalog = FINISHED,
		})
		hub.ctx.players.join(1)
		local profile = profileWith(0, { "pumpkin_skin_patchwork" })
		hub.ctx.profiles.loaded[1] = profile
		local answer = hub.request(
			1,
			"store.equip",
			{ slot = "pumpkinSkin", itemId = "pumpkin_skin_patchwork" }
		)
		Expect.truthy(answer.ok, tostring(answer.code))
		Expect.equal(profile.Store.ProfileEquipped.pumpkinSkin, "pumpkin_skin_patchwork")
		local flair = hub.ctx.bodies.flair
		Expect.equal(#flair, 1)
		Expect.equal(flair[1].pumpkinSkin, "PumpkinSkin_Patchwork")
		-- An unowned skin is refused and publishes nothing new.
		hub.ctx.clock.advance(60)
		local refused =
			hub.request(1, "store.equip", { slot = "pumpkinSkin", itemId = "pumpkin_skin_tallow" })
		Expect.falsy(refused.ok)
		Expect.equal(#flair, 1)
	end,
}
