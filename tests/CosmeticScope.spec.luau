--!strict
-- Cosmetic scope architecture (docs/design/CRATE_AND_COSMETICS_RULES.md, "Cosmetic scope"):
-- UNIVERSAL / MONSTER_SPECIFIC / THEME_SET declared on every catalog item, validated in one place,
-- equipped through LaunchCatalog.canEquip, rolled by the crate only for what the player can use.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Crate = require(Shared.Meta.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = Fakes.finishedLaunchCatalog() -- the crate rolls only finished art
local FOUR = { "werewolf", "witch", "ghost", "skeleton" }

local function fresh(): LaunchCatalog.Definition
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if item.crateEligible then
			Fakes.finish(item) -- the crate rolls only finished art
		end
	end
	return def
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
	error(`expected a problem containing "{fragment}", got: {table.concat(problems, "; ")}`)
end

local function owning(monsters: { string }): LaunchCatalog.Ownership
	local owned = {}
	for _, id in monsters do
		owned[id] = true
	end
	return { ownedMonsters = owned }
end

local function item(id: string): LaunchCatalog.Item
	return CATALOG.byId[id] :: LaunchCatalog.Item
end

local function profile(monsters: { string }, coins: number?): any
	local p: any = ProfileSchema.default()
	for _, id in monsters do
		p.Inventory.Monsters[id] = true
	end
	p.Wallet.Coins = coins or 0
	p.Progression.Level = 5
	return p
end

-- A catalog with universal items added: a title, an animation proven for two rigs, a plain emote.
local function withUniversals(): LaunchCatalog.Catalog
	local def = fresh()
	table.insert(
		def.items,
		{
			id = "emote_wave_universal",
			kind = "emote",
			scope = "UNIVERSAL",
			compatibility = { "werewolf", "witch" },
			displayName = "Wave",
			acquisition = { "COINS", "CRATE" },
			coins = (find(def, "werewolf_emote_coin") :: any).coins,
			crateEligible = true,
			art = "FINAL",
		} :: LaunchCatalog.Item
	)
	table.insert(
		def.items,
		{
			id = "stamp_open_universal",
			kind = "stamp",
			scope = "UNIVERSAL",
			displayName = "Open Stamp",
			acquisition = { "EVENT" },
			crateEligible = false,
			art = "FINAL",
			previewRef = "style:paper_moth",
		} :: LaunchCatalog.Item
	)
	return LaunchCatalog.new(def)
end

return {
	["every seed item declares a valid scope and the seed validates"] = function()
		Expect.deepEqual(LaunchCatalog.validate(fresh()), {})
		for _, entry in CATALOG.items do
			Expect.truthy(table.find(LaunchCatalog.SCOPES, entry.scope), entry.id)
		end
	end,

	["seed migration: the Mastery ladder, Coin skins and emotes are MONSTER_SPECIFIC; profile items UNIVERSAL"] = function()
		for _, entry in CATALOG.items do
			if LaunchCatalog.has(entry, "MASTERY") then
				Expect.equal(entry.scope, "MONSTER_SPECIFIC", entry.id)
				Expect.truthy(entry.monsterId, entry.id)
			end
			if entry.kind == "skin" and entry.themeId == nil then
				Expect.equal(entry.scope, "MONSTER_SPECIFIC", entry.id)
			end
		end
		for _, id in
			{
				"title_gravedigger",
				"badge_first_candle",
				"banner_midnight_paper",
				"nameplate_ink_stain",
				"nameplate_harvest_event",
			}
		do
			Expect.equal(item(id).scope, "UNIVERSAL", id)
			Expect.equal(item(id).monsterId, nil, id)
		end
		Expect.equal(item("vampire_emote_coin").scope, "MONSTER_SPECIFIC")
	end,

	["MOONLIT FORMAL is a PLANNED THEME_SET: two skins, a pose, a universal nameplate and frame"] = function()
		local pieces = {}
		for _, entry in LaunchCatalog.DEFAULT.items do
			if entry.themeId == "moonlit_formal" then
				table.insert(pieces, entry)
				Expect.equal(entry.scope, "THEME_SET", entry.id)
				Expect.equal(entry.art, "PLANNED", entry.id)
			end
		end
		Expect.equal(#pieces, 5)
		Expect.equal(item("moonlit_vampire_skin").monsterId, "vampire")
		Expect.equal(item("moonlit_witch_skin").monsterId, "witch")
		Expect.equal(item("moonlit_skeleton_pose").monsterId, "skeleton")
		Expect.equal(item("moonlit_skeleton_pose").kind, "resultPose")
		Expect.equal(item("moonlit_nameplate").monsterId, nil)
		Expect.equal(item("moonlit_frame").monsterId, nil)
	end,

	["validate rejects a MONSTER_SPECIFIC item without a monsterId"] = function()
		local def = fresh()
		find(def, "werewolf_emote_coin").monsterId = nil
		rejects(def, "MONSTER_SPECIFIC item needs a monsterId")
	end,

	["validate rejects a UNIVERSAL item with a monsterId"] = function()
		local def = fresh()
		find(def, "title_gravedigger").monsterId = "ghost"
		rejects(def, "UNIVERSAL item cannot have a monsterId")
	end,

	["validate rejects a THEME_SET piece without a themeId, and a themeId without THEME_SET"] = function()
		local def = fresh()
		find(def, "moonlit_nameplate").themeId = nil
		rejects(def, "THEME_SET piece needs a themeId")
		def = fresh()
		find(def, "title_gravedigger").themeId = "moonlit_formal"
		rejects(def, "themeId needs the THEME_SET scope")
		def = fresh()
		find(def, "moonlit_frame").scope = "BOGUS"
		rejects(def, "unknown scope")
	end,

	["validate rejects a skin, Inkwork or ability VFX marked UNIVERSAL, and a universal theme mesh"] = function()
		for _, kind in { "skin", "inkwork", "abilityVfx" } do
			local def = fresh()
			local entry = find(def, "werewolf_emote_coin")
			entry.kind = kind
			entry.scope = "UNIVERSAL"
			entry.monsterId = nil
			rejects(def, "fitted to one monster, never universal")
		end
		-- A theme piece that is a mesh must still name its monster.
		local def = fresh()
		find(def, "moonlit_vampire_skin").monsterId = nil
		rejects(def, "fitted to one monster, never universal")
	end,

	["validate rejects a Mastery item with a price, a crate flag or a non-specific scope"] = function()
		local def = fresh()
		find(def, "vampire_stamp").coins = 100
		rejects(def, "Mastery reward cannot have a price")
		def = fresh()
		find(def, "vampire_title_mastery").crateEligible = true
		rejects(def, "Mastery reward cannot be in a crate")
		def = fresh()
		local entry = find(def, "vampire_badge_mastery")
		entry.scope = "UNIVERSAL"
		entry.monsterId = nil
		rejects(def, "Mastery reward is MONSTER_SPECIFIC")
	end,

	["validate: a universal animation must declare compatibility, and compatibility must be sane"] = function()
		local def = fresh()
		local entry = find(def, "werewolf_emote_coin")
		entry.scope = "UNIVERSAL"
		entry.monsterId = nil
		rejects(def, "universal emote must declare its compatibility")
		entry.compatibility = {}
		rejects(def, "compatibility cannot be empty")
		entry.compatibility = { "dragon" }
		rejects(def, "unknown monster dragon")
		entry.compatibility = { "witch", "witch" }
		rejects(def, "lists witch twice")
		-- A monster item names its monster, not a compatibility list.
		def = fresh()
		find(def, "werewolf_emote_coin").compatibility = { "witch" }
		rejects(def, "compatibility belongs on a universal item")
		-- Declared compatibility makes it valid.
		def = fresh()
		entry = find(def, "werewolf_emote_coin")
		entry.scope = "UNIVERSAL"
		entry.monsterId = nil
		entry.compatibility = { "werewolf", "witch" }
		Expect.deepEqual(LaunchCatalog.validate(def), {})
	end,

	["canEquip: a universal item on any compatible owned monster, never on an incompatible or unowned one"] = function()
		local catalog = withUniversals()
		local wave = catalog.byId["emote_wave_universal"]
		local open = catalog.byId["stamp_open_universal"]
		local four = owning(FOUR)
		Expect.truthy((LaunchCatalog.canEquip(wave, "werewolf", four)))
		Expect.truthy((LaunchCatalog.canEquip(wave, "witch", four)))
		local fit, why = LaunchCatalog.canEquip(wave, "ghost", four)
		Expect.falsy(fit)
		Expect.equal(why, "INCOMPATIBLE")
		fit, why = LaunchCatalog.canEquip(wave, "vampire", four)
		Expect.falsy(fit)
		Expect.equal(why, "MONSTER_NOT_OWNED")
		-- No compatibility list: every owned monster.
		Expect.truthy((LaunchCatalog.canEquip(open, "ghost", four)))
		Expect.truthy((LaunchCatalog.canEquip(open, "skeleton", four)))
		Expect.falsy((LaunchCatalog.canEquip(open, "slime", four)))
	end,

	["canEquip: a monster-specific item (and a monster-fitted theme piece) only on its own monster"] = function()
		local four = owning(FOUR)
		local skin = item("witch_skin_alt")
		Expect.truthy((LaunchCatalog.canEquip(skin, "witch", four)))
		local fit, why = LaunchCatalog.canEquip(skin, "ghost", four)
		Expect.falsy(fit)
		Expect.equal(why, "WRONG_MONSTER")
		local pose = item("moonlit_skeleton_pose")
		Expect.truthy((LaunchCatalog.canEquip(pose, "skeleton", four)))
		Expect.falsy((LaunchCatalog.canEquip(pose, "werewolf", four)))
		-- The Vampire skin needs the Vampire.
		local vamp = item("moonlit_vampire_skin")
		fit, why = LaunchCatalog.canEquip(vamp, "vampire", four)
		Expect.falsy(fit)
		Expect.equal(why, "MONSTER_NOT_OWNED")
		Expect.truthy((LaunchCatalog.canEquip(vamp, "vampire", owning({ "vampire" }))))
		-- A universal theme piece fits any owned monster, and a profile slot (nil monster).
		Expect.truthy((LaunchCatalog.canEquip(item("moonlit_nameplate"), "ghost", four)))
		Expect.truthy((LaunchCatalog.canEquip(item("moonlit_nameplate"), nil, four)))
		Expect.truthy((LaunchCatalog.canEquip(item("title_gravedigger"), nil, four)))
	end,

	["scopeLabel: UNIVERSAL, VAMPIRE ONLY, and the THEME SET label"] = function()
		Expect.equal(LaunchCatalog.scopeLabel(item("title_gravedigger")), "UNIVERSAL")
		Expect.equal(LaunchCatalog.scopeLabel(item("vampire_skin_alt")), "VAMPIRE ONLY")
		Expect.equal(
			LaunchCatalog.scopeLabel(item("moonlit_vampire_skin")),
			"MOONLIT FORMAL SET \u{00B7} VAMPIRE"
		)
		Expect.equal(
			LaunchCatalog.scopeLabel(item("moonlit_skeleton_pose")),
			"MOONLIT FORMAL SET \u{00B7} SKELETON"
		)
		Expect.equal(
			LaunchCatalog.scopeLabel(item("moonlit_frame")),
			"MOONLIT FORMAL SET \u{00B7} UNIVERSAL"
		)
	end,

	["the crate pool: universal + specific for OWNED monsters + theme pieces that fit"] = function()
		-- The lineup's crates together (the Curio Trunk holds the monster cosmetics and titles, the
		-- Parcel the nameplates and banners; the scope rules are the same for both).
		local function lineupPool(facts: Crate.Facts): { [string]: boolean }
			local out = {}
			for _, crateType in { "curio", "parcel" } do
				for _, entry in Crate.pools(facts, CATALOG, { crateType = crateType }) do
					out[entry.id] = true
				end
			end
			return out
		end
		local four = owning(FOUR)
		local pool = lineupPool({ ownedMonsters = four.ownedMonsters, ownedItems = {} })
		Expect.truthy(pool["title_gravedigger"], "universal")
		Expect.truthy(pool["witch_skin_alt"], "specific, owned monster")
		Expect.truthy(pool["moonlit_witch_skin"], "theme piece for an owned monster")
		Expect.truthy(pool["moonlit_skeleton_pose"])
		Expect.truthy(pool["moonlit_nameplate"], "universal theme piece")
		Expect.falsy(pool["vampire_skin_alt"], "specific, unowned monster")
		Expect.falsy(pool["moonlit_vampire_skin"], "theme piece for an unowned monster")
		-- Owning the Vampire brings its pieces in.
		local five = owning({ "werewolf", "witch", "ghost", "skeleton", "vampire" })
		pool = lineupPool({ ownedMonsters = five.ownedMonsters, ownedItems = {} })
		Expect.truthy(pool["vampire_skin_alt"])
		Expect.truthy(pool["moonlit_vampire_skin"])
	end,

	["the crate honours compatibility: a universal item needs an owned compatible monster"] = function()
		local catalog = withUniversals()
		local wave = catalog.byId["emote_wave_universal"]
		Expect.truthy(Crate.isEligible(owning({ "werewolf" }) :: any, wave))
		Expect.falsy(Crate.isEligible(owning({ "ghost", "skeleton" }) :: any, wave))
		Expect.falsy(Crate.isEligible(owning({ "slime" }) :: any, wave))
		Expect.truthy(Crate.isEligible(owning({ "ghost", "witch" }) :: any, wave))
	end,

	["the crate never rolls a monster-specific item for an unowned monster"] = function()
		local facts: Crate.Facts = { ownedMonsters = owning(FOUR).ownedMonsters, ownedItems = {} }
		for seed = 1, 400 do
			local id = Crate.roll(facts, CATALOG, Random.new(seed))
			local rolled = CATALOG.byId[id :: string]
			Expect.truthy(rolled, "rolled something")
			if rolled.monsterId ~= nil then
				Expect.truthy(
					table.find(FOUR, rolled.monsterId),
					rolled.id .. " belongs to an unowned monster"
				)
			end
			Expect.falsy(LaunchCatalog.has(rolled, "MASTERY"), rolled.id)
		end
		-- Through the store too, over a whole run of openings.
		local p = profile(FOUR, 300 * 40)
		for index = 1, 40 do
			local result =
				LaunchStore.openCrate(p, CATALOG, "scope" .. index, Random.new(index), index)
			if not result.ok then
				break
			end
			local rolled = CATALOG.byId[result.ref :: string]
			if rolled.monsterId ~= nil then
				Expect.truthy(table.find(FOUR, rolled.monsterId), rolled.id)
			end
		end
	end,

	["crate odds are computed over the same scoped pool and prefer unowned"] = function()
		local facts: Crate.Facts = { ownedMonsters = owning(FOUR).ownedMonsters, ownedItems = {} }
		local unowned = Crate.pools(facts, CATALOG)
		local odds = Crate.odds(facts, CATALOG)
		Expect.equal(odds.pool, #unowned)
		for index, entry in odds.entries do
			Expect.equal(entry.id, unowned[index].id)
		end
		-- Owning a piece takes it out of the pool and the odds.
		facts.ownedItems["title_gravedigger"] = true
		local after = Crate.odds(facts, CATALOG)
		Expect.equal(after.pool, #unowned - 1)
		Expect.equal(after.skippedOwned, 1)
		for _, entry in after.entries do
			Expect.truthy(entry.id ~= "title_gravedigger")
		end
		-- The Parcel (identity) holds the frame (a banner): its own pool, the same rule.
		local parcel: Crate.Selection = { crateType = "parcel" }
		local parcelBefore = Crate.odds(facts, CATALOG, parcel)
		facts.ownedItems["moonlit_frame"] = true
		local parcelAfter = Crate.odds(facts, CATALOG, parcel)
		Expect.equal(parcelAfter.pool, parcelBefore.pool - 1)
	end,

	["equip: a universal item equips on any compatible owned monster, a specific one only on its own"] = function()
		local catalog = withUniversals()
		local p = profile(FOUR)
		p.Inventory.Cosmetics["emote_wave_universal"] = true
		p.Inventory.Cosmetics["witch_skin_alt"] = true
		Expect.truthy(
			LaunchStore.equip(p, catalog, "emote1", "emote_wave_universal", "werewolf").ok
		)
		Expect.truthy(LaunchStore.equip(p, catalog, "emote2", "emote_wave_universal", "witch").ok)
		local blocked = LaunchStore.equip(p, catalog, "emote1", "emote_wave_universal", "ghost")
		Expect.falsy(blocked.ok, "ghost's rig is not proven for it")
		Expect.truthy(LaunchStore.equip(p, catalog, "skin", "witch_skin_alt", "witch").ok)
		local wrong = LaunchStore.equip(p, catalog, "skin", "witch_skin_alt", "ghost")
		Expect.falsy(wrong.ok)
		Expect.equal(wrong.reason, "WRONG_SLOT")
		-- An unowned monster cannot wear anything.
		local unowned = LaunchStore.equip(p, catalog, "emote1", "emote_wave_universal", "slime")
		Expect.equal(unowned.reason, "MONSTER_NOT_OWNED")
	end,

	["the shop view carries the scope, the label and what the buyer owns"] = function()
		local p = profile(FOUR, 5000)
		local view = LaunchStore.view(p, CATALOG)
		local byId = {}
		for _, row in view.items do
			byId[row.id] = row
		end
		Expect.equal(byId["moonlit_vampire_skin"].scope, "THEME_SET")
		Expect.equal(byId["moonlit_vampire_skin"].scopeLabel, "MOONLIT FORMAL SET \u{00B7} VAMPIRE")
		Expect.equal(byId["moonlit_vampire_skin"].reason, "MONSTER_NOT_OWNED")
		Expect.equal(byId["moonlit_witch_skin"].canBuy, true)
		Expect.equal(byId["title_gravedigger"].scopeLabel, "UNIVERSAL")
		Expect.equal(byId["moonlit_frame"].canBuy, true)
		-- Buying the Vampire skin before owning the Vampire is refused.
		local refused = LaunchStore.buyCosmetic(p, CATALOG, "buy1", "moonlit_vampire_skin", 1)
		Expect.falsy(refused.ok)
		Expect.equal(refused.reason, "MONSTER_NOT_OWNED")
	end,
}
