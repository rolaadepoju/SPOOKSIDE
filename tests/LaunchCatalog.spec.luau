--!strict
-- The unified launch catalog (Catalog/LaunchCatalog): the seeded PLAN content is valid, and
-- validate() rejects every owner-locked violation.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local CollectionArt = require(Shared.Catalog.CollectionArt)
local MasteryArt = require(Shared.Catalog.MasteryArt)
local PassArt = require(Shared.Catalog.PassArt)
local SkinTemplates = require(Shared.Catalog.SkinTemplates)

local function fresh(): LaunchCatalog.Definition
	return LaunchCatalog.seed()
end

local function find(def: LaunchCatalog.Definition, id: string): any
	for _, item in def.items do
		if item.id == id then
			return item
		end
	end
	error("no item " .. id)
end

local function rejects(def: LaunchCatalog.Definition, fragment: string)
	local problems = LaunchCatalog.validate(def)
	for _, problem in problems do
		if string.find(problem, fragment, 1, true) then
			return
		end
	end
	error(
		string.format(
			"expected a problem containing %q, got: %s",
			fragment,
			table.concat(problems, " | ")
		)
	)
end

return {
	["the seeded catalog is valid and frozen"] = function()
		Expect.deepEqual(LaunchCatalog.validate(fresh()), {})
		Expect.truthy(table.isfrozen(LaunchCatalog.DEFAULT))
		Expect.truthy(table.isfrozen(LaunchCatalog.DEFAULT.items[1]))
	end,

	["ten monsters: four earned, six at the flat 600 from Level 5"] = function()
		local catalog = LaunchCatalog.DEFAULT
		Expect.equal(#catalog.monsters, 10)
		for index, monster in catalog.monsters do
			Expect.equal(monster.order, index)
			if index <= 4 then
				Expect.equal(monster.acquisition, "LEVEL")
				Expect.equal(monster.coins, nil)
			else
				Expect.equal(monster.acquisition, "COINS")
				Expect.equal(monster.coins, 600)
				Expect.equal(monster.minLevel, 5)
			end
		end
	end,

	["every monster has the full ten-candle Mastery ladder, earned only"] = function()
		for _, monster in LaunchCatalog.DEFAULT.monsters do
			local byCandle: { [number]: number } = {}
			for _, item in LaunchCatalog.itemsFor(LaunchCatalog.DEFAULT, monster.id) do
				if LaunchCatalog.has(item, "MASTERY") then
					Expect.deepEqual(item.acquisition, { "MASTERY" })
					Expect.equal(item.coins, nil)
					Expect.equal(item.robux, nil)
					Expect.falsy(item.crateEligible)
					local candle = item.candle :: number
					byCandle[candle] = (byCandle[candle] or 0) + 1
				end
			end
			for candle = 1, 10 do
				Expect.truthy(byCandle[candle], monster.id .. " candle " .. candle)
			end
			Expect.equal(byCandle[10], 2, "MASTERED skin and pose")
		end
	end,

	["each monster has five Coin cosmetics and one premium Robux concept with productId 0"] = function()
		for _, monster in LaunchCatalog.DEFAULT.monsters do
			local coin, premium = 0, 0
			for _, item in LaunchCatalog.itemsFor(LaunchCatalog.DEFAULT, monster.id) do
				-- THEME_SET pieces (MOONLIT FORMAL) are extra Coin cosmetics on top of the pair.
				if LaunchCatalog.has(item, "COINS") and item.scope ~= "THEME_SET" then
					coin += 1
					Expect.truthy(item.crateEligible)
				end
				if LaunchCatalog.has(item, "ROBUX") then
					premium += 1
					Expect.equal((item.robux :: any).productId, 0)
				end
			end
			-- skin, personality emote and the three Monster Collection clips (idle, READY, result pose)
			Expect.equal(coin, 5, monster.id)
			Expect.equal(premium, 1, monster.id)
		end
		Expect.truthy(LaunchCatalog.get(LaunchCatalog.DEFAULT, "title_gravedigger"))
	end,

	["art is PLANNED with no asset ids, except the real skins, the Vampire emote and identity cosmetics"] = function()
		-- Every monster's Coin finish and premium skin is uploaded under RolaWorks (FINAL): the
		-- Vampire's since 2026-10-16, the other nine since 2026-10-20.
		local authored: { [string]: string } = {}
		for _, monsterId in LaunchCatalog.monsterIds() do
			authored[monsterId .. "_skin_alt"] = "FINAL"
			authored[monsterId .. "_skin_premium"] = "FINAL"
			-- the candle-10 MASTERED night-gold finish (RolaWorks Images, 2026-10-20)
			authored[monsterId .. "_skin_mastered"] = "FINAL"
		end
		for _, item in LaunchCatalog.DEFAULT.items do
			if authored[item.id] then
				Expect.equal(item.art, authored[item.id], item.id)
				Expect.equal(item.kind, "skin", item.id)
				-- a template key (Catalog/SkinTemplates' rule), never an uploaded asset id
				Expect.equal(item.previewRef, SkinTemplates.templateName(item.id), item.id)
				Expect.falsy(string.find(item.previewRef :: string, "%d%d%d%d%d"), item.id)
				Expect.falsy(string.find(item.previewRef :: string, "rbxasset", 1, true), item.id)
			elseif PassArt.skin(item.id) then
				-- Midnight Mail pass skins: AUTHORED in Blender (not uploaded) with the template name from the one registry
				-- (Catalog/PassArt); FINAL only once the registry says the template ships.
				local skin = PassArt.skin(item.id) :: PassArt.SkinArt
				Expect.equal(item.art, if skin.final then "FINAL" else "AUTHORED", item.id)
				Expect.equal(item.previewRef, SkinTemplates.templateName(item.id), item.id)
				Expect.equal(skin.template, SkinTemplates.templateName(item.id), item.id)
				Expect.falsy(string.find(item.previewRef :: string, "%d%d%d%d%d"), item.id)
			elseif PassArt.clip(item.id) then
				-- pass clips: PLANNED until an Animation id is recorded in the registry
				Expect.equal(
					item.art,
					if PassArt.finished(item.id) then "FINAL" else "PLANNED",
					item.id
				)
				Expect.equal(item.previewRef, nil, item.id)
			elseif CollectionArt.clip(item.id) then
				-- Monster Collection clips (Coin social idle, READY, result pose): FINAL exactly when Catalog/CollectionArt registers the id
				Expect.equal(
					item.art,
					if CollectionArt.finished(item.id) then "FINAL" else "PLANNED",
					item.id
				)
				Expect.equal(item.previewRef, nil, item.id)
			elseif MasteryArt.clip(item.id) then
				-- Mastery animated rungs (candles 2, 5, 6, 9): FINAL exactly when Catalog/MasteryArt registers the id
				Expect.equal(
					item.art,
					if MasteryArt.finished(item.id) then "FINAL" else "PLANNED",
					item.id
				)
				Expect.equal(item.previewRef, nil, item.id)
			elseif string.match(item.id, "^%a+_emote_coin$") then
				-- every personality emote is an uploaded RolaWorks clip (Presentation/EmoteClips)
				Expect.equal(item.art, "FINAL", item.id)
				Expect.equal(item.previewRef, nil, item.id)
			elseif item.kind == "pumpkinSkin" then
				-- Pumpkin skins: Blender-authored; FINAL once their Images are uploaded and the template
				-- ObjectiveArt.<previewRef> is built (all three, 2026-10-20). The ref is a template name,
				-- never an asset id.
				Expect.equal(item.art, "FINAL", item.id)
				Expect.truthy(string.match(item.previewRef, "^PumpkinSkin_%w+$"), item.id)
				Expect.falsy(string.find(item.previewRef :: string, "%d%d%d%d%d"), item.id)
			elseif LaunchCatalog.isProfileKind(item.kind) or item.kind == "stamp" then
				-- Identity cosmetics are Paper & Ink recipes or text: finished means the recipe
				-- resolves (Catalog/CosmeticReadiness), and they never carry an asset id.
				if item.art == "FINAL" then
					Expect.truthy((CosmeticReadiness.check(item)), item.id)
				end
				if item.previewRef ~= nil then
					Expect.truthy(string.match(item.previewRef, "^style:"), item.id)
				end
			elseif item.kind == "inkwork" or item.kind == "abilityVfx" then
				-- Mastery candle 4 (Paper & Ink recipe) and candle 8 (a data recolour of the
				-- attack effect, Catalog/MasteryVfx): FINAL only when the reference resolves.
				Expect.equal(item.art, "FINAL", item.id)
				Expect.truthy((CosmeticReadiness.check(item)), item.id)
				Expect.truthy(
					string.match(item.previewRef, "^style:")
						or string.match(item.previewRef, "^vfx:"),
					item.id
				)
				Expect.falsy(string.find(item.previewRef :: string, "%d%d%d%d%d"), item.id)
			else
				Expect.equal(item.art, "PLANNED", item.id)
				Expect.equal(item.previewRef, nil, item.id)
			end
		end
	end,

	["the first two real Vampire skins: Velvet Moth (Coins) and Curtain Call (Robux, no live product)"] = function()
		local alt = LaunchCatalog.get(LaunchCatalog.DEFAULT, "vampire_skin_alt")
		local premium = LaunchCatalog.get(LaunchCatalog.DEFAULT, "vampire_skin_premium")
		Expect.truthy(alt and premium)
		Expect.equal((alt :: any).displayName, "Velvet Moth")
		Expect.equal((alt :: any).previewRef, "SS_Vampire_Skin_Alt_FBX")
		Expect.truthy(table.find((alt :: any).acquisition, "COINS") ~= nil)
		Expect.truthy((alt :: any).crateEligible)
		Expect.equal((premium :: any).displayName, "Curtain Call")
		Expect.equal((premium :: any).previewRef, "SS_Vampire_Skin_Premium_FBX")
		Expect.equal((premium :: any).robux.productId, 0, "live paid products are not authorized")
		Expect.falsy((premium :: any).crateEligible)
		Expect.equal((premium :: any).coins, nil)
		-- every other monster has its own real pair too (Coin finish + premium skin)
		local witchAlt = LaunchCatalog.get(LaunchCatalog.DEFAULT, "witch_skin_alt") :: any
		Expect.equal(witchAlt.displayName, "Tea & Ink")
		Expect.equal(witchAlt.previewRef, "SS_Witch_Skin_Alt_FBX")
		local wolf = LaunchCatalog.get(LaunchCatalog.DEFAULT, "werewolf_skin_premium") :: any
		Expect.equal(wolf.displayName, "Moonlit Inspector")
		Expect.equal(wolf.previewRef, "SS_Werewolf_Skin_Premium_FBX")
		Expect.equal(wolf.art, "FINAL")
	end,

	["an AUTHORED item cannot carry an asset id or be anything but a skin"] = function()
		local def = fresh()
		find(def, "vampire_skin_premium").art = "AUTHORED"
		find(def, "vampire_skin_premium").previewRef = "rbxassetid://123456789"
		rejects(def, "AUTHORED item has no asset id")
		def = fresh()
		find(def, "vampire_skin_alt").art = "AUTHORED"
		find(def, "vampire_skin_alt").previewRef = "SS_Vampire_12345678"
		rejects(def, "AUTHORED item has no asset id")
		def = fresh()
		find(def, "vampire_emote_coin").art = "AUTHORED"
		rejects(def, "only skins have authored Blender art")
	end,

	["rejects a Mastery item with a price or crate eligibility"] = function()
		local def = fresh()
		find(def, "vampire_stamp").coins = 100
		rejects(def, "Mastery reward cannot have a price")
		def = fresh()
		find(def, "vampire_emote_mastery").robux = { productId = 0, price = 99 }
		rejects(def, "Mastery reward cannot have a price")
		def = fresh()
		find(def, "vampire_title_mastery").crateEligible = true
		rejects(def, "Mastery reward cannot be in a crate")
		def = fresh()
		find(def, "vampire_badge_mastery").acquisition = { "MASTERY", "COINS" }
		rejects(def, "earned by Mastery only")
		def = fresh()
		find(def, "vampire_vfx_mastery").candle = 11
		rejects(def, "Mastery candle")
	end,

	["rejects a monster sale for monsters 1-4 and a wrong monster price"] = function()
		local def = fresh()
		def.monsters[1].acquisition = "COINS"
		def.monsters[1].coins = 600
		rejects(def, "never sold")
		def = fresh()
		def.monsters[5].coins = 500
		rejects(def, "flat 600")
		def = fresh()
		def.monsters[6].minLevel = 4
		rejects(def, "opens at Level 5")
	end,

	["rejects a price out of band, a Coin price on a non-sold kind, and a stray price"] = function()
		local def = fresh()
		find(def, "witch_emote_coin").coins = 50
		rejects(def, "outside the Emote band")
		def = fresh()
		find(def, "witch_emote_coin").coins = 999
		rejects(def, "outside the Emote band")
		def = fresh()
		find(def, "witch_skin_premium").coins = 300
		rejects(def, "Coin price without COINS")
		def = fresh()
		local stamp = find(def, "witch_stamp")
		stamp.acquisition = { "COINS" }
		stamp.candle = nil
		stamp.coins = 100
		rejects(def, "never sold")
	end,

	["rejects duplicate ids"] = function()
		local def = fresh()
		table.insert(def.items, table.clone(def.items[1]))
		rejects(def, "duplicate id")
	end,

	["a premium skin is priced in the 99-199 R$ band; Curtain Call is 149"] = function()
		local premium = LaunchCatalog.get(LaunchCatalog.DEFAULT, "vampire_skin_premium") :: any
		Expect.equal(premium.robux.price, 149)
		Expect.equal(
			premium.robux.productId,
			0,
			"the live id is Economy/ProductIds, never the catalog"
		)
		for _, price in { 98, 200, 399 } do
			local def = fresh()
			find(def, "ghost_skin_premium").robux = { productId = 0, price = price }
			rejects(def, "premium skin band")
		end
		for _, price in { 99, 149, 199 } do
			local def = fresh()
			find(def, "ghost_skin_premium").robux = { productId = 0, price = price }
			Expect.equal(#LaunchCatalog.validate(def), 0)
		end
	end,

	["Robux productId must stay 0; crate items need a direct purchase"] = function()
		local def = fresh()
		find(def, "ghost_skin_premium").robux = { productId = 123456, price = 149 }
		rejects(def, "productId stays 0")
		def = fresh()
		local item = find(def, "ghost_emote_coin")
		item.acquisition = { "CRATE" }
		item.coins = nil
		rejects(def, "direct-purchase alternative")
		def = fresh()
		find(def, "ghost_skin_premium").crateEligible = true
		rejects(def, "must agree")
	end,

	["an unknown monster or kind is rejected"] = function()
		local def = fresh()
		find(def, "ghost_skin_alt").monsterId = "dragon"
		rejects(def, "unknown monster")
		def = fresh()
		find(def, "ghost_skin_alt").kind = "sword"
		rejects(def, "unknown kind")
	end,

	["slots resolve to a kind and scope"] = function()
		local kind, profile = LaunchCatalog.slotKind("emote3")
		Expect.equal(kind, "emote")
		Expect.falsy(profile)
		kind, profile = LaunchCatalog.slotKind("banner")
		Expect.equal(kind, "banner")
		Expect.truthy(profile)
		Expect.equal((LaunchCatalog.slotKind("emote9")), nil)
		Expect.equal((LaunchCatalog.slotKind(5)), nil)
		Expect.equal(LaunchCatalogPricing.CRATE_COINS, 300)
	end,
}
