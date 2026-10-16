--!strict
-- The unified LAUNCH catalog of everything a player can own: the ten monsters and every cosmetic
-- (docs/architecture/LAUNCH_STORE.md, docs/design/CRATE_AND_COSMETICS_RULES.md). One item says
-- HOW it can be acquired (one or several of COINS / ROBUX / MASTERY / CRATE / EVENT / GAMEPASS /
-- BUNDLE), so the store, the crate and the Mastery ladder all read the same data.
--
-- This is DATA with art status "PLANNED": no asset ids, no preview models. The pricing numbers
-- come from Economy/LaunchCatalogPricing and Economy/CosmeticPricing (this file adds none), and
-- `validate` enforces the OWNER-LOCKED rules so a bad row cannot ship:
--
--   * Monsters 1-4 are progression unlocks and never sold; monsters 5-10 cost exactly the flat
--     600 Coins and open at Level 5.
--   * A MASTERY item is earned only: no Coin price, no Robux, no crate, no other acquisition.
--   * A Coin price must sit inside its kind's band; Robux productId stays 0 until the final
--     economy review; every crate item has a direct-purchase alternative; only crate-eligible
--     kinds may be rolled; ids are unique and saved in player data (never renamed).
--
-- Cosmetics never change gameplay: there is no field here that could carry a stat.

local Shared = script.Parent.Parent
local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)

export type Acquisition = "COINS" | "ROBUX" | "MASTERY" | "CRATE" | "EVENT" | "GAMEPASS" | "BUNDLE"

export type Kind =
	"skin"
	| "inkwork"
	| "socialIdle"
	| "selectAnim"
	| "readyAnim"
	| "resultPose"
	| "emote"
	| "abilityVfx"
	| "stamp"
	| "nameplate"
	| "title"
	| "badge"
	| "banner"

export type RobuxOffer = {
	productId: number, -- stays 0 until the final economy review; nothing calls MarketplaceService
	price: number, -- concept price in Robux (not approved)
}

export type Item = {
	id: string,
	kind: Kind,
	monsterId: string?, -- nil for profile cosmetics available to every owner
	displayName: string,
	acquisition: { Acquisition },
	coins: number?, -- direct Coin price (needs COINS)
	robux: RobuxOffer?, -- direct Robux offer (needs ROBUX)
	candle: number?, -- Mastery candle 1-10 that earns it (needs MASTERY)
	crateEligible: boolean,
	art: "PLANNED" | "IN_PROGRESS" | "FINAL",
	previewRef: string?, -- a planned preview key; never an asset id while art is PLANNED
}

export type MonsterEntry = {
	id: string,
	order: number, -- 1-10
	acquisition: "LEVEL" | "COINS",
	coins: number?, -- 600 for monsters 5-10, nil for 1-4
	minLevel: number?, -- 5 for monsters 5-10
}

export type Definition = { monsters: { MonsterEntry }, items: { Item } }

export type Catalog = {
	monsters: { MonsterEntry },
	monsterById: { [string]: MonsterEntry },
	items: { Item },
	byId: { [string]: Item },
}

local LaunchCatalog = {}

LaunchCatalog.ACQUISITIONS = table.freeze({
	"COINS",
	"ROBUX",
	"MASTERY",
	"CRATE",
	"EVENT",
	"GAMEPASS",
	"BUNDLE",
})

-- Item kind -> the CosmeticPricing band it is priced by (nil: never has a Coin price).
local BAND_OF: { [string]: string? } = {
	skin = "SkinStandard",
	inkwork = "SkinRecolor",
	socialIdle = "AnimationCosmetic",
	selectAnim = "AnimationCosmetic",
	readyAnim = "AnimationCosmetic",
	resultPose = "VictoryPose",
	emote = "Emote",
	abilityVfx = "AttackVFX",
	stamp = nil,
	nameplate = "Title",
	title = "Title",
	badge = "ProfileBadge",
	banner = "Banner",
}

-- Kind -> the COSMETIC_COINS point (LaunchCatalogPricing) used when seeding a row.
local SEED_POINT_OF: { [string]: string } = {
	skin = "SkinRecolor",
	inkwork = "SkinRecolor",
	socialIdle = "AnimationCosmetic",
	selectAnim = "AnimationCosmetic",
	readyAnim = "AnimationCosmetic",
	resultPose = "VictoryPose",
	emote = "Emote",
	abilityVfx = "AttackVFX",
	nameplate = "Title",
	title = "Title",
	badge = "ProfileBadge",
	banner = "Banner",
}

-- Which kinds a crate may roll (LaunchCatalogPricing.CRATE_ELIGIBLE names bands, so the kinds are
-- resolved through BAND_OF). Mastery-only kinds (stamp) can never be rolled.
local function crateKind(kind: string): boolean
	local band = BAND_OF[kind]
	if band == nil then
		return false
	end
	-- inkwork and skin recolors are the same band family as SkinRecolor / PumpkinSkin.
	return table.find(LaunchCatalogPricing.CRATE_ELIGIBLE, band) ~= nil
		or (
			band == "SkinStandard"
			and table.find(LaunchCatalogPricing.CRATE_ELIGIBLE, "SkinRecolor") ~= nil
		)
end

-- Slots. Per-monster slots are equipped in Store.Equipped[monsterId]; profile slots in
-- Store.ProfileEquipped. Several items of one kind may share a slot (only one is equipped).
LaunchCatalog.MONSTER_SLOTS = table.freeze({
	"skin",
	"inkwork",
	"socialIdle",
	"selectAnim",
	"readyAnim",
	"resultPose",
	"emote1",
	"emote2",
	"emote3",
	"emote4",
	"abilityVfx",
	"stamp",
})
LaunchCatalog.PROFILE_SLOTS = table.freeze({ "nameplate", "title", "badge", "banner" })

local PROFILE_KINDS: { [string]: boolean } = {
	nameplate = true,
	title = true,
	badge = true,
	banner = true,
}

function LaunchCatalog.isKind(kind: any): boolean
	return typeof(kind) == "string" and (BAND_OF[kind] ~= nil or kind == "stamp")
end

-- True for the kinds equipped on the player's profile rather than on a monster.
function LaunchCatalog.isProfileKind(kind: string): boolean
	return PROFILE_KINDS[kind] == true
end

-- The kind a slot accepts, and whether it is a profile slot. Nil for an unknown slot.
function LaunchCatalog.slotKind(slot: any): (Kind?, boolean)
	if typeof(slot) ~= "string" then
		return nil, false
	end
	if table.find(LaunchCatalog.PROFILE_SLOTS, slot) then
		return slot :: Kind, true
	end
	if table.find(LaunchCatalog.MONSTER_SLOTS, slot) then
		if string.sub(slot, 1, 5) == "emote" then
			return "emote", false
		end
		return slot :: Kind, false
	end
	return nil, false
end

function LaunchCatalog.bandOf(kind: string): string?
	return BAND_OF[kind]
end

function LaunchCatalog.has(item: Item, how: Acquisition): boolean
	return table.find(item.acquisition, how) ~= nil
end

-- The ten launch monster ids in order: the original four, then the six Coin monsters.
function LaunchCatalog.monsterIds(): { string }
	local ids = {}
	for _, id in RosterUnlockConfig.LAUNCH do
		table.insert(ids, id)
	end
	for _, id in LaunchCatalogPricing.COIN_MONSTERS do
		table.insert(ids, id)
	end
	return ids
end

function LaunchCatalog.validate(def: Definition): { string }
	local problems = {}
	local function bad(message: string)
		table.insert(problems, message)
	end
	local ids = LaunchCatalog.monsterIds()
	local known: { [string]: boolean } = {}
	for _, id in ids do
		known[id] = true
	end

	local seen: { [string]: boolean } = {}
	local function claimId(id: any): boolean
		if typeof(id) ~= "string" or not string.match(id, "^[%w_]+$") or #id > 64 then
			bad("bad id " .. tostring(id))
			return false
		end
		if seen[id] then
			bad("duplicate id " .. id)
			return false
		end
		seen[id] = true
		return true
	end

	-- Monsters.
	local monstersSeen: { [string]: boolean } = {}
	for _, monster in def.monsters do
		claimId(monster.id)
		monstersSeen[monster.id] = true
		if not known[monster.id] then
			bad(monster.id .. ": not a launch monster")
		end
		local isLaunchFour = table.find(RosterUnlockConfig.LAUNCH, monster.id) ~= nil
		if isLaunchFour then
			if monster.acquisition ~= "LEVEL" or monster.coins ~= nil then
				bad(monster.id .. ": monsters 1-4 are progression unlocks and are never sold")
			end
		elseif table.find(LaunchCatalogPricing.COIN_MONSTERS, monster.id) then
			if monster.acquisition ~= "COINS" then
				bad(monster.id .. ": monsters 5-10 are bought with Coins")
			end
			if monster.coins ~= LaunchCatalogPricing.MONSTER_COINS then
				bad(
					monster.id
						.. ": price must be the flat "
						.. LaunchCatalogPricing.MONSTER_COINS
						.. " Coins"
				)
			end
			if monster.minLevel ~= LaunchCatalogPricing.STORE_MIN_LEVEL then
				bad(monster.id .. ": opens at Level " .. LaunchCatalogPricing.STORE_MIN_LEVEL)
			end
		end
	end
	for _, id in ids do
		if not monstersSeen[id] then
			bad(id .. ": missing monster entry")
		end
	end

	-- Items.
	local candles = #MasteryConfig.LEVEL_XP
	for _, item in def.items do
		local id = item.id
		claimId(id)
		local label = tostring(id)
		if not LaunchCatalog.isKind(item.kind) then
			bad(label .. ": unknown kind " .. tostring(item.kind))
			continue
		end
		if item.monsterId ~= nil and not known[item.monsterId] then
			bad(label .. ": unknown monster " .. tostring(item.monsterId))
		end
		if item.monsterId == nil and not PROFILE_KINDS[item.kind] then
			bad(label .. ": a " .. item.kind .. " belongs to a monster")
		end
		if #item.acquisition == 0 then
			bad(label .. ": no way to obtain it")
		end
		local has: { [string]: boolean } = {}
		for _, how in item.acquisition do
			if not table.find(LaunchCatalog.ACQUISITIONS, how) then
				bad(label .. ": unknown acquisition " .. tostring(how))
			end
			has[how] = true
		end

		if has.MASTERY then
			-- Mastery rewards are earned, never bought, never rolled.
			if item.coins ~= nil or item.robux ~= nil then
				bad(label .. ": a Mastery reward cannot have a price")
			end
			if item.crateEligible or has.CRATE == true then
				bad(label .. ": a Mastery reward cannot be in a crate")
			end
			if #item.acquisition ~= 1 then
				bad(label .. ": a Mastery reward is earned by Mastery only")
			end
			if item.monsterId == nil then
				bad(label .. ": a Mastery reward belongs to a monster")
			end
			local candle = item.candle
			if
				typeof(candle) ~= "number"
				or math.floor(candle) ~= candle
				or candle < 1
				or candle > candles
			then
				bad(label .. ": Mastery candle must be 1-" .. candles)
			end
		elseif item.candle ~= nil then
			bad(label .. ": only a Mastery reward has a candle")
		end

		-- Coins.
		if has.COINS then
			local band = BAND_OF[item.kind]
			local price = item.coins
			if band == nil then
				bad(label .. ": a " .. item.kind .. " is never sold")
			elseif typeof(price) ~= "number" or math.floor(price) ~= price then
				bad(label .. ": COINS needs an integer price")
			else
				local range = CosmeticPricing.BANDS[band]
				if price < range.min or price > range.max then
					bad(
						string.format(
							"%s: %d Coins is outside the %s band %d-%d",
							label,
							price,
							band,
							range.min,
							range.max
						)
					)
				end
			end
		elseif item.coins ~= nil then
			bad(label .. ": a Coin price without COINS")
		end

		-- Robux.
		if has.ROBUX then
			local offer = item.robux
			if offer == nil then
				bad(label .. ": ROBUX needs an offer")
			else
				if offer.productId ~= 0 then
					bad(label .. ": productId stays 0 until the final economy review")
				end
				if
					typeof(offer.price) ~= "number"
					or offer.price < 1
					or math.floor(offer.price) ~= offer.price
				then
					bad(label .. ": Robux price must be a positive integer")
				end
			end
		elseif item.robux ~= nil then
			bad(label .. ": a Robux offer without ROBUX")
		end

		-- Crate.
		if item.crateEligible or has.CRATE == true then
			if item.crateEligible ~= (has.CRATE == true) then
				bad(label .. ": crateEligible and the CRATE acquisition must agree")
			end
			if not crateKind(item.kind) then
				bad(label .. ": a " .. item.kind .. " cannot be rolled")
			end
			if not (has.COINS or has.ROBUX) then
				bad(label .. ": every crate item needs a direct-purchase alternative")
			end
		end

		-- Art status: a planned item carries no asset id.
		if item.art == "PLANNED" and item.previewRef ~= nil then
			if
				string.find(item.previewRef, "rbxasset", 1, true)
				or string.match(item.previewRef, "%d%d%d%d%d")
			then
				bad(label .. ": a PLANNED item has no asset id")
			end
		end
	end
	return problems
end

function LaunchCatalog.new(def: Definition): Catalog
	local problems = LaunchCatalog.validate(def)
	assert(#problems == 0, "invalid launch catalog: " .. table.concat(problems, "; "))
	local monsterById: { [string]: MonsterEntry } = {}
	for _, monster in def.monsters do
		monsterById[monster.id] = table.freeze(monster)
	end
	local byId: { [string]: Item } = {}
	for _, item in def.items do
		byId[item.id] = table.freeze(item)
	end
	return table.freeze({
		monsters = table.freeze(table.clone(def.monsters)),
		monsterById = table.freeze(monsterById),
		items = table.freeze(table.clone(def.items)),
		byId = table.freeze(byId),
	})
end

function LaunchCatalog.get(catalog: Catalog, id: string): Item?
	return catalog.byId[id]
end

function LaunchCatalog.itemsFor(catalog: Catalog, monsterId: string): { Item }
	local out = {}
	for _, item in catalog.items do
		if item.monsterId == monsterId then
			table.insert(out, item)
		end
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Seed content: the PLAN as data (art "PLANNED", no asset ids).
-- ---------------------------------------------------------------------------------------------

local MONSTER_NAMES: { [string]: string } = {
	werewolf = "Werewolf",
	witch = "Witch",
	ghost = "Ghost",
	skeleton = "Skeleton",
	vampire = "Vampire",
	mummy = "Mummy",
	patchwork = "Patchwork",
	scarecrow = "Scarecrow",
	gargoyle = "Gargoyle",
	slime = "Slime",
}

-- The ten-candle Mastery ladder (docs/design/CRATE_AND_COSMETICS_RULES.md): one reward per candle,
-- the tenth is the MASTERED skin with its pose.
local LADDER: { { candle: number, suffix: string, kind: Kind, name: string } } = {
	{ candle = 1, suffix = "stamp", kind = "stamp", name = "Mastery Stamp" },
	{ candle = 2, suffix = "emote_mastery", kind = "emote", name = "Mastery Emote" },
	{ candle = 3, suffix = "title_mastery", kind = "title", name = "Mastery Title" },
	{ candle = 4, suffix = "inkwork_mastery", kind = "inkwork", name = "Mastery Inkwork" },
	{ candle = 5, suffix = "pose_mastery", kind = "resultPose", name = "Mastery Result Pose" },
	{ candle = 6, suffix = "idle_mastery", kind = "socialIdle", name = "Mastery Social Idle" },
	{ candle = 7, suffix = "badge_mastery", kind = "badge", name = "Mastery Badge" },
	{ candle = 8, suffix = "vfx_mastery", kind = "abilityVfx", name = "Mastery Ability VFX" },
	{ candle = 9, suffix = "ready_mastery", kind = "readyAnim", name = "Mastery Ready Animation" },
	{ candle = 10, suffix = "skin_mastered", kind = "skin", name = "MASTERED Skin" },
	{ candle = 10, suffix = "pose_mastered", kind = "resultPose", name = "MASTERED Pose" },
}

local function coinsFor(kind: Kind): number
	return (LaunchCatalogPricing.COSMETIC_COINS :: any)[SEED_POINT_OF[kind]]
end

local function seed(): Definition
	local monsters: { MonsterEntry } = {}
	for index, id in LaunchCatalog.monsterIds() do
		local sold = table.find(LaunchCatalogPricing.COIN_MONSTERS, id) ~= nil
		table.insert(monsters, {
			id = id,
			order = index,
			acquisition = if sold then "COINS" else "LEVEL",
			coins = if sold then LaunchCatalogPricing.MONSTER_COINS else nil,
			minLevel = if sold then LaunchCatalogPricing.STORE_MIN_LEVEL else nil,
		})
	end

	local items: { Item } = {}
	local function add(item: Item)
		table.insert(items, item)
	end

	for _, monsterId in LaunchCatalog.monsterIds() do
		local name = MONSTER_NAMES[monsterId]
		for _, rung in LADDER do
			add({
				id = monsterId .. "_" .. rung.suffix,
				kind = rung.kind,
				monsterId = monsterId,
				displayName = name .. " " .. rung.name,
				acquisition = { "MASTERY" },
				candle = rung.candle,
				crateEligible = false,
				art = "PLANNED",
				previewRef = nil,
			})
		end
		-- Two Coin cosmetics per monster, both also in the crate (with the Coin price as the
		-- direct-purchase alternative).
		add({
			id = monsterId .. "_emote_coin",
			kind = "emote",
			monsterId = monsterId,
			displayName = name .. " Emote",
			acquisition = { "COINS", "CRATE" },
			coins = coinsFor("emote"),
			crateEligible = true,
			art = "PLANNED",
		})
		add({
			id = monsterId .. "_skin_alt",
			kind = "skin",
			monsterId = monsterId,
			displayName = name .. " Alternate Skin",
			acquisition = { "COINS", "CRATE" },
			coins = coinsFor("skin"),
			crateEligible = true,
			art = "PLANNED",
		})
		-- One premium (Robux) concept per monster: a cosmetic skin, never power. productId 0.
		add({
			id = monsterId .. "_skin_premium",
			kind = "skin",
			monsterId = monsterId,
			displayName = name .. " Premium Skin",
			acquisition = { "ROBUX" },
			robux = { productId = 0, price = 399 },
			crateEligible = false,
			art = "PLANNED",
		})
	end

	-- A few profile cosmetics.
	local function profileItem(id: string, kind: Kind, display: string, how: { Acquisition })
		add({
			id = id,
			kind = kind,
			monsterId = nil,
			displayName = display,
			acquisition = how,
			coins = if table.find(how, "COINS") then coinsFor(kind) else nil,
			crateEligible = table.find(how, "CRATE") ~= nil,
			art = "PLANNED",
		})
	end
	profileItem("title_gravedigger", "title", "Gravedigger", { "COINS", "CRATE" })
	profileItem("badge_first_candle", "badge", "First Candle", { "COINS", "CRATE" })
	profileItem("banner_midnight_paper", "banner", "Midnight Paper", { "COINS", "CRATE" })
	profileItem("nameplate_ink_stain", "nameplate", "Ink Stain", { "COINS", "CRATE" })
	profileItem("nameplate_harvest_event", "nameplate", "Harvest Moon", { "EVENT" })

	return { monsters = monsters, items = items }
end

LaunchCatalog.seed = seed
LaunchCatalog.DEFAULT = LaunchCatalog.new(seed())

return table.freeze(LaunchCatalog)
