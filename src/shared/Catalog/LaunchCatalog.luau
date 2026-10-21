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
--   * A LEVEL item (an account-level milestone reward, Economy/RetentionRewardConfig) is the same:
--     earned only, and a universal profile item (titles are text only). So is a RANKED item (a
--     Ranked accomplishment, Meta/IdentityGrants) and a FIRST_NIGHT item (the free First Night).
--   * A FINAL item must be finished (Catalog/CosmeticReadiness): its runtime reference resolves.
--   * A Coin price must sit inside its kind's band; Robux productId stays 0 until the final
--     economy review; every crate item has a direct-purchase alternative; only crate-eligible
--     kinds may be rolled; ids are unique and saved in player data (never renamed).
--
-- Cosmetics never change gameplay: there is no field here that could carry a stat.
--
-- COSMETIC SCOPE (docs/design/CRATE_AND_COSMETICS_RULES.md, "Cosmetic scope"). Every item declares
-- a `scope`, and the rules live HERE (validate, usableBy, canEquip, scopeLabel), never scattered:
--
--   UNIVERSAL         usable by every compatible owned monster (profile items, titles, nameplates,
--                     compatible emotes, generic social animations). No `monsterId`. An optional
--                     `compatibility` list names the monsters whose rig is proven for it; animation
--                     kinds MUST declare it.
--   MONSTER_SPECIFIC  requires `monsterId`: skins, Inkwork, ability VFX, body-specific idles,
--                     Select and Top Keepers poses, anatomy-dependent READY animations, personality
--                     emotes, every Mastery reward.
--   THEME_SET         `themeId` groups pieces across monsters. Each piece is itself universal (no
--                     `monsterId`) or monster-specific (`monsterId`) with its own fitted
--                     implementation. A mesh or material is never universally wearable.
--
-- Field map: equippableSlot = `kind` (slot via slotKind), previewAsset = `previewRef`.

local Shared = script.Parent.Parent
local CosmeticPricing = require(Shared.Economy.CosmeticPricing)
local CosmeticReadiness = require(script.Parent.CosmeticReadiness)
local CollectionArt = require(script.Parent.CollectionArt)
local MasteryArt = require(script.Parent.MasteryArt)
local MasteryVfx = require(script.Parent.MasteryVfx)
local PassArt = require(script.Parent.PassArt)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)

export type Acquisition =
	"COINS"
	| "ROBUX"
	| "MASTERY"
	| "CRATE"
	| "EVENT"
	| "GAMEPASS"
	| "BUNDLE"
	| "LEVEL"
	| "RANKED"
	| "FIRST_NIGHT"
	| "PASS"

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
	| "pumpkinSkin"

export type RobuxOffer = {
	productId: number, -- stays 0 until the final economy review; nothing calls MarketplaceService
	price: number, -- Robux price; a premium skin sits in LaunchCatalogPricing.PREMIUM_SKIN_ROBUX
}

export type Scope = "UNIVERSAL" | "MONSTER_SPECIFIC" | "THEME_SET"

-- What a player owns, as far as the scope rules care (Meta/Crate.Facts has the same shape).
export type Ownership = { ownedMonsters: { [string]: boolean } }

export type Item = {
	id: string,
	kind: Kind,
	scope: Scope,
	monsterId: string?, -- the one monster it fits; nil for universal items and universal theme pieces
	themeId: string?, -- THEME_SET only: the set this piece belongs to, e.g. "moonlit_formal"
	compatibility: { string }?, -- universal item / universal theme piece: monsters it is proven for (nil: every monster)
	displayName: string,
	acquisition: { Acquisition },
	coins: number?, -- direct Coin price (needs COINS)
	robux: RobuxOffer?, -- direct Robux offer (needs ROBUX)
	candle: number?, -- Mastery candle 1-10 that earns it (needs MASTERY)
	crateEligible: boolean,
	-- PLANNED: data only. AUTHORED: the art exists in Blender (source, FBX and textures are in the
	-- repo) but is NOT uploaded to Roblox yet, so there are no asset ids. IN_PROGRESS: uploaded and
	-- being integrated. FINAL: shipped.
	art: "PLANNED" | "AUTHORED" | "IN_PROGRESS" | "FINAL",
	previewRef: string?, -- a preview/template key; never an asset id while art is PLANNED or AUTHORED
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

LaunchCatalog.SCOPES = table.freeze({ "UNIVERSAL", "MONSTER_SPECIFIC", "THEME_SET" })

-- Kinds that are a mesh, a material or a body-fitted effect: NEVER universally wearable.
local FITTED_KINDS: { [string]: boolean } = { skin = true, inkwork = true, abilityVfx = true }
-- Animation kinds: a universal one must name the monsters whose rig it is proven for.
local ANIMATION_KINDS: { [string]: boolean } = {
	socialIdle = true,
	selectAnim = true,
	readyAnim = true,
	resultPose = true,
	emote = true,
}

LaunchCatalog.ACQUISITIONS = table.freeze({
	"COINS",
	"ROBUX",
	"MASTERY",
	"CRATE",
	"EVENT",
	"GAMEPASS",
	"BUNDLE",
	"LEVEL",
	"RANKED",
	"FIRST_NIGHT",
	"PASS",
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
	pumpkinSkin = "PumpkinSkin",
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
	pumpkinSkin = "PumpkinSkin",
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
	-- emote5 and emote6 are EMOTE WHEEL+ slots (Entitlements/GamePassEntitlements.limits): the
	-- server refuses to equip into them without the pass. Convenience only.
	"emote5",
	"emote6",
	"abilityVfx",
	"stamp",
})
-- pumpkinSkin is account-wide too (the objective's coat, Shared/Pumpkin/PumpkinSkins).
LaunchCatalog.PROFILE_SLOTS =
	table.freeze({ "nameplate", "title", "badge", "banner", "pumpkinSkin" })

local PROFILE_KINDS: { [string]: boolean } = {
	nameplate = true,
	title = true,
	badge = true,
	banner = true,
	pumpkinSkin = true,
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

-- Whether a monster can wear/use the item at all (ignores ownership of the item itself).
function LaunchCatalog.fitsMonster(item: Item, monsterId: string): boolean
	if item.monsterId ~= nil then
		return item.monsterId == monsterId
	end
	local compat = item.compatibility
	return compat == nil or table.find(compat, monsterId) ~= nil
end

-- Whether the player owns at least one monster the item fits. This is the ONE "is this item
-- relevant to me" test: the shop, buying and the crate pool all use it.
function LaunchCatalog.usableBy(item: Item, owned: Ownership): boolean
	if item.monsterId ~= nil then
		return owned.ownedMonsters[item.monsterId] == true
	end
	local compat = item.compatibility
	if compat == nil then
		return true
	end
	for _, monsterId in compat do
		if owned.ownedMonsters[monsterId] == true then
			return true
		end
	end
	return false
end

-- Whether `item` may be equipped on `monsterId` (nil: a profile slot, not tied to a monster).
-- A universal item fits any compatible OWNED monster; a specific item only its own monster.
-- Returns false plus a reason: "MONSTER_NOT_OWNED", "WRONG_MONSTER" (a specific item on another
-- monster) or "INCOMPATIBLE" (a universal item whose compatibility excludes the monster).
function LaunchCatalog.canEquip(
	item: Item,
	monsterId: string?,
	owned: Ownership
): (boolean, string?)
	if monsterId == nil then
		if item.monsterId ~= nil and owned.ownedMonsters[item.monsterId] ~= true then
			return false, "MONSTER_NOT_OWNED"
		end
		return true, nil
	end
	if owned.ownedMonsters[monsterId] ~= true then
		return false, "MONSTER_NOT_OWNED"
	end
	if item.monsterId ~= nil then
		if item.monsterId ~= monsterId then
			return false, "WRONG_MONSTER"
		end
		return true, nil
	end
	if not LaunchCatalog.fitsMonster(item, monsterId) then
		return false, "INCOMPATIBLE"
	end
	return true, nil
end

-- The shop label: "UNIVERSAL", "VAMPIRE ONLY", or "<THEME> SET · VAMPIRE" (a universal
-- theme piece reads "<THEME> SET · UNIVERSAL"). Pure.
function LaunchCatalog.scopeLabel(item: Item): string
	local monster = if item.monsterId then string.upper(item.monsterId) else nil
	if item.scope == "THEME_SET" then
		local theme = string.upper((string.gsub(item.themeId or "", "_", " ")))
		return theme .. " SET · " .. (monster or "UNIVERSAL")
	end
	if item.scope == "MONSTER_SPECIFIC" then
		return (monster or "?") .. " ONLY"
	end
	return "UNIVERSAL"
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
		-- Scope (the cosmetic scope rules; all of them live here).
		local scope = item.scope
		if not table.find(LaunchCatalog.SCOPES, scope) then
			bad(label .. ": unknown scope " .. tostring(scope))
		else
			if scope == "MONSTER_SPECIFIC" and item.monsterId == nil then
				bad(label .. ": a MONSTER_SPECIFIC item needs a monsterId")
			end
			if scope == "UNIVERSAL" and item.monsterId ~= nil then
				bad(label .. ": a UNIVERSAL item cannot have a monsterId")
			end
			if scope == "THEME_SET" then
				if
					typeof(item.themeId) ~= "string"
					or not string.match(item.themeId, "^[%l%d_]+$")
				then
					bad(label .. ": a THEME_SET piece needs a themeId")
				end
			elseif item.themeId ~= nil then
				bad(label .. ": a themeId needs the THEME_SET scope")
			end
			if FITTED_KINDS[item.kind] and item.monsterId == nil then
				bad(label .. ": a " .. item.kind .. " is fitted to one monster, never universal")
			end
			local compat = item.compatibility
			if compat ~= nil then
				if item.monsterId ~= nil then
					bad(label .. ": compatibility belongs on a universal item, not a monster item")
				end
				if #compat == 0 then
					bad(label .. ": compatibility cannot be empty")
				end
				local listed: { [string]: boolean } = {}
				for _, monsterId in compat do
					if not known[monsterId] then
						bad(
							label .. ": compatibility lists unknown monster " .. tostring(monsterId)
						)
					end
					if listed[monsterId] then
						bad(label .. ": compatibility lists " .. tostring(monsterId) .. " twice")
					end
					listed[monsterId] = true
				end
			elseif item.monsterId == nil and ANIMATION_KINDS[item.kind] then
				bad(label .. ": a universal " .. item.kind .. " must declare its compatibility")
			end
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
			if item.monsterId == nil or item.scope ~= "MONSTER_SPECIFIC" then
				bad(label .. ": a Mastery reward is MONSTER_SPECIFIC and belongs to a monster")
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
		if has.PASS then
			-- A pass reward is earned on its pass only: never sold alone, rolled or bundled.
			if item.coins ~= nil or item.robux ~= nil then
				bad(label .. ": a pass reward cannot have a price")
			end
			if item.crateEligible or #item.acquisition ~= 1 then
				bad(label .. ": a pass reward is earned on the pass only")
			end
		end
		for _, earned in { "LEVEL", "RANKED", "FIRST_NIGHT", "GAMEPASS" } do
			if not has[earned] then
				continue
			end
			-- Account-level, Ranked, First Night and Game Pass identities are earned (a Game
			-- Pass is owned through Roblox, never bought with Coins), never rolled, never
			-- bundled, and sit on the profile.
			if item.coins ~= nil or item.robux ~= nil then
				bad(label .. ": an earned " .. earned .. " reward cannot have a price")
			end
			if item.crateEligible or #item.acquisition ~= 1 then
				bad(label .. ": an earned " .. earned .. " reward has that one source only")
			end
			if not PROFILE_KINDS[item.kind] or item.scope ~= "UNIVERSAL" then
				bad(label .. ": an earned " .. earned .. " reward is a universal profile item")
			end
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
				elseif item.kind == "skin" then
					local band = LaunchCatalogPricing.PREMIUM_SKIN_ROBUX
					if offer.price < band.min or offer.price > band.max then
						bad(
							string.format(
								"%s: %d Robux is outside the premium skin band %d-%d",
								label,
								offer.price,
								band.min,
								band.max
							)
						)
					end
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

		-- A pumpkin skin is the objective's account-wide coat: universal, and never rolled (the
		-- content doc sells them for Coins; a crate would make the most-watched object a lottery).
		if item.kind == "pumpkinSkin" then
			if item.scope ~= "UNIVERSAL" or item.monsterId ~= nil then
				bad(label .. ": a pumpkin skin is universal, never fitted to a monster")
			end
			if item.crateEligible or has.CRATE == true then
				bad(label .. ": a pumpkin skin is never in a crate")
			end
		end

		-- Art status: a planned item carries no asset id.
		if (item.art == "PLANNED" or item.art == "AUTHORED") and item.previewRef ~= nil then
			if
				string.find(item.previewRef, "rbxasset", 1, true)
				or string.match(item.previewRef, "%d%d%d%d%d")
			then
				bad(label .. ": a " .. item.art .. " item has no asset id")
			end
		end
		if item.art == "AUTHORED" and item.kind ~= "skin" then
			bad(label .. ": only skins have authored Blender art so far")
		end
		-- FINAL is a promise that the item renders: its reference must resolve.
		if item.art == "FINAL" then
			local finished, why = CosmeticReadiness.check(item)
			if not finished then
				bad(label .. ": FINAL but not finished (" .. tostring(why) .. ")")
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

-- Finished Mastery rungs: the candle-1 stamp, the candle-3 title, the candle-4 Inkwork and the
-- candle-7 seal are text and Paper & Ink recipes (Catalog/IdentityStyles); the candle-8 ability
-- VFX is a data-driven recolour of the monster's attack effect (Catalog/MasteryVfx). All are real
-- for every monster. Earned only; the identity ones carry the Mastery candle device that no shop
-- item may use.
local MASTERY_TITLES: { [string]: string } = {
	werewolf = "Moon Chaser",
	witch = "Hex Scholar",
	ghost = "Drifting Lantern",
	skeleton = "Rattle Maestro",
	vampire = "Night Curtain",
	mummy = "Bound Keeper",
	patchwork = "Stitched Spark",
	scarecrow = "Crow Caller",
	gargoyle = "Stone Sentry",
	slime = "Sludge Surfer",
}
-- Candle-4 Inkwork names (the recipes are IdentityStyles.INKWORKS "mastery_inkwork_<monster>").
local INKWORK_NAMES: { [string]: string } = {
	werewolf = "Moonlit Claw Study",
	witch = "Grimoire Margin Plate",
	ghost = "Lantern Wisp Wash",
	skeleton = "Rattled Bone Etching",
	vampire = "Velvet Nocturne Plate",
	mummy = "Linen Wrap Rubbing",
	patchwork = "Mended Quilt Sketch",
	scarecrow = "Straw Hat Woodcut",
	gargoyle = "Belfry Rubbing",
	slime = "Inkwell Slick Wash",
}
-- Rungs whose finished name stands alone (a title is its text; an inkwork and an ability effect
-- are named for the work, not "<Monster> ..."): the row is already this monster's.
local NAME_STANDS_ALONE: { [string]: boolean } = { title = true, inkwork = true, abilityVfx = true }
local FINISHED_RUNGS: { [string]: (monsterId: string) -> (string, string?) } = {
	stamp = function(monsterId: string)
		return "Mastery Stamp", "style:mastery_stamp_" .. monsterId
	end,
	title_mastery = function(monsterId: string)
		return MASTERY_TITLES[monsterId], nil
	end,
	inkwork_mastery = function(monsterId: string)
		return INKWORK_NAMES[monsterId], "style:mastery_inkwork_" .. monsterId
	end,
	-- candle 10: the MASTERED night-gold finish (texture-only on the base mesh; 30 RolaWorks Images,
	-- assets/skin_manifests/mastered_skins_ids_2026-10-20.json, templates by
	-- tools/skins/build-finish-templates.mjs --kind mastered).
	skin_mastered = function(monsterId: string)
		local cap = string.upper(string.sub(monsterId, 1, 1)) .. string.sub(monsterId, 2)
		return "Night-Gold", "SS_" .. cap .. "_Skin_Mastered_FBX"
	end,
	badge_mastery = function(monsterId: string)
		return "Mastery Seal", "style:mastery_seal_" .. monsterId
	end,
	vfx_mastery = function(monsterId: string)
		local variant = MasteryVfx.get(monsterId)
		assert(variant, "no Mastery ability VFX for " .. monsterId)
		return variant.name, MasteryVfx.ref(monsterId)
	end,
}

-- Monsters whose personality emote (`<monster>_emote_coin`) is a real authored clip.
local REAL_EMOTES: { [string]: { name: string, art: "PLANNED" | "IN_PROGRESS" | "FINAL" } } = {
	vampire = { name = "Cape Flourish", art = "FINAL" }, -- uploaded (RolaWorks) and seen in the Hub, 2026-10-16
	-- RolaWorks clips uploaded 2026-10-20 (assets/skin_manifests/presentation_clips_upload.json)
	werewolf = { name = "Moonward Howl", art = "FINAL" },
	witch = { name = "Hat-Tip Flourish", art = "FINAL" },
	ghost = { name = "Almost-Scary Bow", art = "FINAL" },
	skeleton = { name = "Bone Rattle Dance", art = "FINAL" },
	mummy = { name = "Unwind Wave", art = "FINAL" },
	patchwork = { name = "Proud Bow", art = "FINAL" },
	scarecrow = { name = "Crow Courtesy", art = "FINAL" },
	gargoyle = { name = "Grumpy Salute", art = "FINAL" },
	slime = { name = "Jelly Wobble", art = "FINAL" },
}

-- The Monster Collection clips (Catalog/CollectionArt): three Coin animation cosmetics per monster, sold directly and rolled by
-- THE MONSTER TRUNK. Everyday personality moments authored for that monster's rig, never the Mastery candle-flame pride. The ids
-- (`<monster>_idle_coin`, `_ready_coin`, `_pose_coin`) are saved in player data: never renamed.
local COLLECTION_NAMES: { [string]: { idle: string, ready: string, result: string } } = {
	werewolf = { idle = "Paw Warmer", ready = "Scent Check", result = "Top Dog" },
	witch = { idle = "Cauldron Stir", ready = "Sleeves Up", result = "Crooked Curtsy" },
	ghost = { idle = "Boo Rehearsal", ready = "Peekaboo", result = "Midair Lounge" },
	skeleton = { idle = "Loose Skull", ready = "Knuckle Crack", result = "Bone Flex" },
	vampire = { idle = "Midnight Yawn", ready = "Cuffs & Collar", result = "Brooding Lean" },
	mummy = { idle = "Loose Thread", ready = "Wrap Snap", result = "Shy Peace" },
	patchwork = { idle = "Seam Check", ready = "Wind-Up", result = "Mended & Mighty" },
	scarecrow = { idle = "Straw Itch", ready = "Field Guard", result = "Fence-Post Lean" },
	gargoyle = { idle = "Pigeon Shoo", ready = "Knuckle Down", result = "Rooftop Perch" },
	slime = { idle = "Puddle Nap", ready = "Warm-Up Stretch", result = "Blob Throne" },
}

type AuthoredSkins = {
	altName: string,
	altTemplate: string,
	altArt: "AUTHORED" | "FINAL", -- AUTHORED until uploaded and its template assembled, then FINAL
	premiumName: string,
	premiumTemplate: string,
	premiumArt: "AUTHORED" | "FINAL",
}

-- A monster whose Coin finish and premium skin are both uploaded and in assets/skins (the template
-- names follow Catalog/SkinTemplates' one naming rule).
local function authoredSkins(monsterId: string, altName: string, premiumName: string): AuthoredSkins
	local cap = string.upper(string.sub(monsterId, 1, 1)) .. string.sub(monsterId, 2)
	return {
		altName = altName,
		altTemplate = "SS_" .. cap .. "_Skin_Alt_FBX",
		altArt = "FINAL",
		premiumName = premiumName,
		premiumTemplate = "SS_" .. cap .. "_Skin_Premium_FBX",
		premiumArt = "FINAL",
	}
end

-- Monsters whose two launch skins already exist as Blender art (docs/art/vampire/skins/README.md).
-- The template keys name the MonsterSkins template to assemble after the lead uploads the files
-- (Catalog/SkinTemplates.templateName of the item id, the one naming rule); never asset ids.
local AUTHORED_SKINS: { [string]: AuthoredSkins } = {
	vampire = {
		altName = "Velvet Moth",
		altTemplate = "SS_Vampire_Skin_Alt_FBX",
		-- uploaded under RolaWorks, template assets/skins/SS_Vampire_Skin_Alt_FBX.rbxmx, seen
		-- worn in the private-dev Hub (2026-10-16)
		altArt = "FINAL",
		premiumName = "Curtain Call",
		premiumTemplate = "SS_Vampire_Skin_Premium_FBX",
		-- uploaded under RolaWorks, template assets/skins/SS_Vampire_Skin_Premium_FBX.rbxmx,
		-- worn in the private-dev Hub via /spk test-vampire-premium (2026-10-16); not for sale
		premiumArt = "FINAL",
	},
	-- The other nine: Coin finishes (docs/art/skins/COIN_FINISHES.md, textures uploaded under
	-- RolaWorks 2026-10-20, templates built by tools/skins/build-finish-templates.mjs) and premium
	-- skins (imported under RolaWorks 2026-10-20, assets/skin_manifests/premium_skins_upload.json).
	werewolf = authoredSkins("werewolf", "Rainwalker", "Moonlit Inspector"),
	witch = authoredSkins("witch", "Tea & Ink", "Candlewick Archivist"),
	ghost = authoredSkins("ghost", "Moonwash", "Bottled Moonlight"),
	skeleton = authoredSkins("skeleton", "Aged Ivory", "Crooked Clockwork Curator"),
	mummy = authoredSkins("mummy", "Tea-Stained Linen", "Midnight Bellhop"),
	patchwork = authoredSkins("patchwork", "Sunday Stitch", "Stormcoat"),
	scarecrow = authoredSkins("scarecrow", "Blue Harvest", "Harvest Host"),
	gargoyle = authoredSkins("gargoyle", "Mossed Slate", "Bell-Tower Custodian"),
	slime = authoredSkins("slime", "Blackberry", "Glassy Night Parcel"),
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
		local authored = AUTHORED_SKINS[monsterId]
		for _, rung in LADDER do
			local finish = FINISHED_RUNGS[rung.suffix]
			local display, ref = name .. " " .. rung.name, nil
			if finish then
				local finishedName, finishedRef = finish(monsterId)
				display = if NAME_STANDS_ALONE[rung.kind]
					then finishedName
					else name .. " " .. finishedName
				ref = finishedRef
			end
			add({
				id = monsterId .. "_" .. rung.suffix,
				kind = rung.kind,
				scope = "MONSTER_SPECIFIC",
				monsterId = monsterId,
				displayName = display,
				acquisition = { "MASTERY" },
				candle = rung.candle,
				crateEligible = false,
				-- The animated rungs (emote, result pose, social idle, READY animation) are FINAL exactly
				-- when Catalog/MasteryArt registers their uploaded Animation id.
				art = if finish or MasteryArt.finished(monsterId .. "_" .. rung.suffix)
					then "FINAL"
					else "PLANNED",
				previewRef = ref,
			})
		end
		-- Two Coin cosmetics per monster, both also in the crate (with the Coin price as the
		-- direct-purchase alternative).
		-- The personality emote. The id never changes (it is saved in player data); a monster whose
		-- real clip exists names it and carries that clip's art status (REAL_EMOTES; the clip id is
		-- in Presentation/EmoteClips).
		local real = REAL_EMOTES[monsterId]
		add({
			id = monsterId .. "_emote_coin",
			kind = "emote",
			scope = "MONSTER_SPECIFIC", -- a personality emote
			monsterId = monsterId,
			displayName = if real then real.name else name .. " Emote",
			acquisition = { "COINS", "CRATE" },
			coins = coinsFor("emote"),
			crateEligible = true,
			art = if real then real.art else "PLANNED",
		})
		add({
			id = monsterId .. "_skin_alt",
			kind = "skin",
			scope = "MONSTER_SPECIFIC",
			monsterId = monsterId,
			displayName = if authored then authored.altName else name .. " Alternate Skin",
			acquisition = { "COINS", "CRATE" },
			coins = coinsFor("skin"),
			crateEligible = true,
			art = if authored then authored.altArt else "PLANNED",
			previewRef = if authored then authored.altTemplate else nil,
		})
		-- The Monster Collection clips: a social idle, a READY animation and a result pose, each a Coin cosmetic that is also in the
		-- crates. FINAL exactly when Catalog/CollectionArt registers its uploaded Animation id (until then PLANNED: not sold, never
		-- rolled).
		local names = COLLECTION_NAMES[monsterId]
		for _, role: CollectionArt.ClipRole in CollectionArt.ROLES do
			local itemId = CollectionArt.itemId(monsterId, role)
			local kind: Kind = (CollectionArt.KIND_OF_ROLE[role] :: any) :: Kind
			add({
				id = itemId,
				kind = kind,
				scope = "MONSTER_SPECIFIC", -- authored for this monster's rig
				monsterId = monsterId,
				displayName = if names then (names :: any)[role] else name .. " " .. role,
				acquisition = { "COINS", "CRATE" },
				coins = coinsFor(kind),
				crateEligible = true,
				art = if CollectionArt.finished(itemId) then "FINAL" else "PLANNED",
			})
		end
		-- One premium (Robux) concept per monster: a cosmetic skin, never power. productId 0 here
		-- always (the live id per universe is Economy/ProductIds); the price sits in the premium
		-- skin band (LaunchCatalogPricing.PREMIUM_SKIN_ROBUX, 99-199; Curtain Call is 149).
		add({
			id = monsterId .. "_skin_premium",
			kind = "skin",
			scope = "MONSTER_SPECIFIC",
			monsterId = monsterId,
			displayName = if authored then authored.premiumName else name .. " Premium Skin",
			acquisition = { "ROBUX" },
			robux = {
				productId = 0,
				price = LaunchCatalogPricing.CURTAIN_CALL_ROBUX,
			},
			crateEligible = false,
			art = if authored then authored.premiumArt else "PLANNED",
			previewRef = if authored then authored.premiumTemplate else nil,
		})
	end

	-- The universal identity collection (Paper & Ink recipes in Catalog/IdentityStyles; a title is
	-- its text). FINAL when the recipe exists: they render through UI/Ink/Identity in the Locker,
	-- the profile card, the overhead nameplate and the results. Ids are saved: never renamed.
	local function profileItem(
		id: string,
		kind: Kind,
		display: string,
		how: { Acquisition },
		style: string?,
		tier: string?
	)
		local coins: number? = nil
		if table.find(how, "COINS") then
			coins = if tier
				then (LaunchCatalogPricing.IDENTITY_TIERS :: any)[tier]
				else coinsFor(kind)
		end
		add({
			id = id,
			kind = kind,
			scope = "UNIVERSAL",
			monsterId = nil,
			displayName = display,
			acquisition = how,
			coins = coins,
			crateEligible = table.find(how, "CRATE") ~= nil,
			art = "FINAL",
			previewRef = if style then "style:" .. style else nil,
		})
	end
	local BUY: { Acquisition } = { "COINS", "CRATE" }
	-- The Curio Shop collection: Coins alone (direct purchase, never rolled), priced by tier
	-- (Economy/LaunchCatalogPricing.IDENTITY_TIERS). Original, themed looks; none names a rank, a
	-- tier or Mastery, and none uses the Mastery candle device.
	local DIRECT: { Acquisition } = { "COINS" }
	-- Titles (Coins; a purchased title never names a rank, a tier or Mastery).
	profileItem("title_gravedigger", "title", "Gravedigger", BUY)
	profileItem("title_lantern_bearer", "title", "Lantern Bearer", BUY)
	profileItem("title_night_owl", "title", "Night Owl", BUY)
	profileItem("title_candle_snuffer", "title", "Candle Snuffer", BUY)
	profileItem("title_pumpkin_whisperer", "title", "Pumpkin Whisperer", BUY, "whisper")
	profileItem("title_moth_collector", "title", "Moth Collector", BUY)
	profileItem("title_ink_smudger", "title", "Ink Smudger", BUY)
	profileItem("title_crooked_neighbor", "title", "Crooked Neighbour", BUY)
	-- Badges (the saved id badge_first_candle keeps its id; its look is a lantern, never a candle).
	profileItem("badge_first_candle", "badge", "Ink Lantern", BUY, "ink_lantern")
	profileItem("badge_paper_moth", "badge", "Paper Moth", BUY, "paper_moth")
	profileItem("badge_crooked_key", "badge", "Crooked Key", BUY, "crooked_key")
	profileItem("badge_pumpkin_seed", "badge", "Pumpkin Seed", BUY, "pumpkin_seed")
	-- Banners / profile frames.
	profileItem("banner_midnight_paper", "banner", "Midnight Paper", BUY, "midnight_paper")
	profileItem("banner_lantern_row", "banner", "Lantern Row", BUY, "lantern_row")
	profileItem("banner_crooked_fence", "banner", "Crooked Fence", BUY, "crooked_fence")
	profileItem("banner_moth_ledger", "banner", "Moth Ledger", BUY, "moth_ledger")
	profileItem("banner_tea_stain", "banner", "Tea Stain", BUY, "tea_stain")
	-- Nameplates.
	profileItem("nameplate_ink_stain", "nameplate", "Ink Stain", BUY, "ink_stain")
	profileItem("nameplate_candlelit", "nameplate", "Candlelit", BUY, "candlelit")
	profileItem("nameplate_moth_wing", "nameplate", "Moth Wing", BUY, "moth_wing")
	profileItem("nameplate_paper_slip", "nameplate", "Paper Slip", BUY, "paper_slip")

	-- CURIO SHOP COLLECTION (Coins, direct purchase).
	-- Titles: street and household characters, plain words.
	profileItem("title_porch_light_tender", "title", "Porch Light Tender", DIRECT, nil, "text")
	profileItem("title_hedge_whisperer", "title", "Hedge Whisperer", DIRECT, nil, "text")
	profileItem("title_mailbox_regular", "title", "Mailbox Regular", DIRECT, nil, "text")
	profileItem("title_cellar_door_knocker", "title", "Cellar Door Knocker", DIRECT, nil, "text")
	profileItem("title_lost_button", "title", "Lost Button", DIRECT, "whisper", "plain")
	profileItem("title_crooked_chimney", "title", "Crooked Chimney", DIRECT, nil, "text")
	profileItem("title_attic_dweller", "title", "Attic Dweller", DIRECT, nil, "text")
	profileItem("title_moonlit_stroller", "title", "Moonlit Stroller", DIRECT, nil, "text")
	profileItem("title_ticket_collector", "title", "Ticket Collector", DIRECT, nil, "text")
	profileItem("title_pie_thief", "title", "Pie Thief", DIRECT, "whisper", "plain")
	profileItem("title_weather_vane", "title", "Weather Vane", DIRECT, nil, "text")
	profileItem("title_scrap_collector", "title", "Scrap Collector", DIRECT, nil, "text")
	-- Nameplates.
	profileItem("nameplate_hedgerow", "nameplate", "Hedgerow", DIRECT, "hedgerow", "plain")
	profileItem(
		"nameplate_porch_light",
		"nameplate",
		"Porch Light",
		DIRECT,
		"porch_light",
		"ornate"
	)
	profileItem("nameplate_wax_letter", "nameplate", "Wax Letter", DIRECT, "wax_letter", "plain")
	profileItem(
		"nameplate_cellar_door",
		"nameplate",
		"Cellar Door",
		DIRECT,
		"cellar_door",
		"ornate"
	)
	profileItem("nameplate_ticket_stub", "nameplate", "Ticket Stub", DIRECT, "ticket_stub", "plain")
	profileItem(
		"nameplate_weather_vane",
		"nameplate",
		"Weather Vane",
		DIRECT,
		"weather_vane",
		"plain"
	)
	profileItem("nameplate_belfry", "nameplate", "Belfry", DIRECT, "belfry", "ornate")
	profileItem(
		"nameplate_cobweb_corner",
		"nameplate",
		"Cobweb Corner",
		DIRECT,
		"cobweb_corner",
		"plain"
	)
	-- Banners / profile frames and backgrounds.
	profileItem("banner_belfry_bats", "banner", "Belfry Bats", DIRECT, "belfry_bats", "showpiece")
	profileItem(
		"banner_crooked_windows",
		"banner",
		"Crooked Windows",
		DIRECT,
		"crooked_windows",
		"ornate"
	)
	profileItem(
		"banner_cobweb_corner",
		"banner",
		"Cobweb Corner",
		DIRECT,
		"cobweb_corner",
		"ornate"
	)
	profileItem(
		"banner_patchwork_quilt",
		"banner",
		"Patchwork Quilt",
		DIRECT,
		"patchwork_quilt",
		"ornate"
	)
	profileItem("banner_drizzle", "banner", "Drizzle", DIRECT, "drizzle", "ornate")
	profileItem(
		"banner_porch_lanterns",
		"banner",
		"Porch Lanterns",
		DIRECT,
		"porch_lanterns",
		"showpiece"
	)
	profileItem(
		"banner_rooftop_stars",
		"banner",
		"Rooftop Stars",
		DIRECT,
		"rooftop_stars",
		"showpiece"
	)
	profileItem(
		"banner_harvest_fence",
		"banner",
		"Harvest Fence",
		DIRECT,
		"harvest_fence",
		"ornate"
	)
	-- Badges, stamps and seals.
	profileItem("badge_crooked_house", "badge", "Crooked House", DIRECT, "crooked_house", "ornate")
	profileItem("badge_belfry_bat", "badge", "Belfry Bat", DIRECT, "belfry_bat", "plain")
	profileItem("badge_brass_bell", "badge", "Brass Bell", DIRECT, "brass_bell", "ornate")
	profileItem("badge_cobweb_stamp", "badge", "Cobweb Stamp", DIRECT, "cobweb_stamp", "plain")
	profileItem("badge_raindrop", "badge", "Raindrop", DIRECT, "raindrop", "plain")
	profileItem("badge_cellar_key", "badge", "Cellar Key", DIRECT, "cellar_key", "ornate")
	profileItem("badge_hedge_leaf", "badge", "Hedge Leaf", DIRECT, "hedge_leaf", "plain")
	profileItem("badge_mended_stitch", "badge", "Mended Stitch", DIRECT, "mended_stitch", "plain")
	profileItem("badge_lamp_moth", "badge", "Lamp Moth", DIRECT, "lamp_moth", "ornate")
	profileItem("badge_welcome_mat", "badge", "Welcome Mat", DIRECT, "welcome_mat", "plain")
	-- An event reward no running event grants yet: a finished look, not obtainable today.
	profileItem("nameplate_harvest_event", "nameplate", "Harvest Moon", { "EVENT" }, "harvest_moon")

	-- Membership extras (Economy/MetaRewardConfig GROUP / PREMIUM, claimed in the Rewards book):
	-- earned by membership, never sold, never rolled, never bundled.
	profileItem(
		"nameplate_rolaworks_neighbour",
		"nameplate",
		"RolaWorks Neighbour",
		{ "EVENT" },
		"rolaworks_neighbour"
	)
	profileItem(
		"banner_premium_moonglow",
		"banner",
		"Moonglow Accent",
		{ "EVENT" },
		"premium_moonglow"
	)

	-- Earned identities (Meta/IdentityGrants): Ranked accomplishments and the free First Night.
	profileItem("title_ranked_placed", "title", "Placed Keeper", { "RANKED" })
	profileItem("title_ranked_gold", "title", "Gilded Keeper", { "RANKED" })
	profileItem("title_ranked_diamond", "title", "Diamond Lantern", { "RANKED" })
	profileItem("title_ranked_master", "title", "Master of the Night", { "RANKED" })
	profileItem("title_first_night", "title", "First Night Guest", { "FIRST_NIGHT" })

	-- NIGHT PATRON (Catalog/GamePassCatalog): permanent supporter status marks, granted while the
	-- player owns the Game Pass (Entitlements/GamePassOwnership). Earned-only for validation:
	-- never sold for Coins, never rolled, never in a bundle or on the pass track. Not the
	-- Candlelight Patron BUNDLE (a fixed cosmetic collection); these are the marks of the pass.
	local GAMEPASS: { Acquisition } = { "GAMEPASS" }
	profileItem("title_night_patron", "title", "Night Patron", GAMEPASS)
	profileItem("nameplate_night_patron", "nameplate", "Night Patron", GAMEPASS, "night_patron")
	profileItem("banner_night_patron", "banner", "Night Patron Frame", GAMEPASS, "night_patron")
	profileItem("badge_night_patron", "badge", "Patron Mark", GAMEPASS, "night_patron")

	-- Bundle-only pieces (Catalog/BundleCatalog): sold only inside their bundle, never alone, never
	-- rolled. Original content; none imitates rank or Mastery.
	--
	-- CANDLELIGHT COLLECTION (bundle id `candlelight_patron`, kept: it is the saved key and the
	-- Creator Hub product's). A fixed hearth-themed cosmetic collection (lit windows, the crooked
	-- house). The ids keep their old "patron" spelling because ids are saved and never renamed, but
	-- nothing the player reads says "Patron": that word, and the supporter status it stands for,
	-- belongs to the Night Patron Game Pass alone (no item is on both).
	local BUNDLE_ONLY: { Acquisition } = { "BUNDLE" }
	profileItem("title_candlelight_patron", "title", "Hearthkeeper", BUNDLE_ONLY)
	profileItem(
		"banner_candlelight_patron",
		"banner",
		"Lit Windows",
		BUNDLE_ONLY,
		"candlelight_patron"
	)
	profileItem(
		"nameplate_candlelight_patron",
		"nameplate",
		"Hearth Lantern",
		BUNDLE_ONLY,
		"candlelight_patron"
	)
	profileItem(
		"badge_candlelight_patron",
		"badge",
		"Hearth Seal",
		BUNDLE_ONLY,
		"candlelight_patron"
	)
	profileItem(
		"badge_candlelight_hearth_stamp",
		"badge",
		"Hearth Stamp",
		BUNDLE_ONLY,
		"hearth_stamp"
	)
	-- VAMPIRE SPOTLIGHT: the skin, the emote and the title, plus the house they play in.
	profileItem("title_spotlight_curtain_call", "title", "Curtain Call", BUNDLE_ONLY, "whisper")
	profileItem(
		"banner_spotlight_curtain_call",
		"banner",
		"Curtain Call Frame",
		BUNDLE_ONLY,
		"spotlight_curtain_call"
	)
	profileItem(
		"badge_spotlight_curtain_call",
		"badge",
		"Curtain Call Seal",
		BUNDLE_ONLY,
		"spotlight_curtain_call"
	)

	-- MIDNIGHT MAIL, the launch pass's own content (Seasons/PassCatalog). Earned on the pass only.
	-- Identity pieces are finished Paper & Ink recipes; the fitted skins, emotes and poses stay
	-- PLANNED until their art exists, and the premium track cannot go on sale before every premium
	-- row is finished (PassCatalog.premiumSellable).
	local PASS: { Acquisition } = { "PASS" }
	profileItem("title_mm_postmarked", "title", "Postmarked", PASS)
	profileItem("title_mm_pen_pal", "title", "Pen Pal", PASS)
	profileItem("title_mm_first_class", "title", "First Class", PASS)
	profileItem("title_mm_wrong_address", "title", "Wrong Address", PASS, "whisper")
	profileItem("title_mm_letter_opener", "title", "Letter Opener", PASS)
	profileItem("title_mm_express_post", "title", "Express Post", PASS)
	profileItem("title_mm_night_post", "title", "Night Post", PASS)
	profileItem("title_mm_night_service", "title", "Night Service", PASS)
	profileItem("title_mm_mail_carrier", "title", "Midnight Mail Carrier", PASS)
	profileItem("badge_mm_wax_seal", "badge", "Wax Seal", PASS, "mm_wax_seal")
	profileItem("badge_mm_mailroom", "badge", "Mailroom", PASS, "mm_mailroom")
	profileItem("badge_mm_crooked_parcel", "badge", "Crooked Parcel", PASS, "mm_crooked_parcel")
	profileItem(
		"badge_mm_opening_postmark",
		"badge",
		"Opening Postmark",
		PASS,
		"mm_opening_postmark"
	)
	profileItem("badge_mm_moth_dispatch", "badge", "Moth Dispatch", PASS, "mm_moth_dispatch")
	profileItem("badge_mm_night_route", "badge", "Night Route", PASS, "mm_night_route")
	profileItem("badge_mm_sealed_envelope", "badge", "Sealed Envelope", PASS, "mm_sealed_envelope")
	profileItem("badge_mm_returned_letter", "badge", "Returned Letter", PASS, "mm_returned_letter")
	profileItem("banner_mm_airmail_border", "banner", "Airmail Border", PASS, "mm_airmail_border")
	profileItem("banner_mm_sorting_office", "banner", "Sorting Office", PASS, "mm_sorting_office")
	profileItem("banner_mm_moth_mail", "banner", "Moth Mail Frame", PASS, "mm_moth_mail")
	profileItem("banner_mm_wax_and_wick", "banner", "Wax and Wick", PASS, "mm_wax_and_wick")
	profileItem("banner_mm_midnight_route", "banner", "Midnight Route", PASS, "mm_midnight_route")
	profileItem(
		"banner_mm_lantern_dispatch",
		"banner",
		"Lantern Dispatch",
		PASS,
		"mm_lantern_dispatch"
	)
	profileItem(
		"banner_mm_dead_letter_drawer",
		"banner",
		"Dead Letter Drawer",
		PASS,
		"mm_dead_letter_drawer"
	)
	profileItem("banner_mm_postmark", "banner", "Postmark", PASS, "mm_postmark")
	profileItem("banner_mm_paper_border", "banner", "Paper Border", PASS, "mm_paper_border")
	profileItem("banner_mm_midnight_mail", "banner", "Midnight Mail", PASS, "mm_midnight_mail")
	profileItem("nameplate_mm_twine_knot", "nameplate", "Twine Knot", PASS, "mm_twine_knot")
	profileItem("nameplate_mm_moth_mail", "nameplate", "Moth Mail", PASS, "mm_moth_mail")
	-- Fitted pass pieces (each fits exactly one monster). Their art state comes from Catalog/PassArt, the one registry the
	-- lead fills in: a skin is AUTHORED (Blender, not uploaded) with its template name until its template ships, then FINAL;
	-- a clip is PLANNED until its Animation id is recorded, then FINAL. Never FINAL without the registered art.
	local function passPiece(id: string, kind: Kind, monsterId: string, display: string)
		local art: "PLANNED" | "AUTHORED" | "FINAL" = "PLANNED"
		local previewRef: string? = nil
		local skin = PassArt.skin(id)
		if skin then
			art = if skin.final then "FINAL" else "AUTHORED"
			previewRef = skin.template
		elseif PassArt.finished(id) then
			art = "FINAL"
		end
		add({
			id = id,
			kind = kind,
			scope = "MONSTER_SPECIFIC",
			monsterId = monsterId,
			displayName = display,
			acquisition = { "PASS" },
			crateEligible = false,
			art = art,
			previewRef = previewRef,
		})
	end
	passPiece("mm_skin_dead_letter_clerk", "skin", "witch", "Dead Letter Clerk")
	passPiece("mm_skin_parcel_post", "skin", "skeleton", "Parcel Post")
	passPiece("mm_skin_lost_letter", "skin", "ghost", "Lost Letter")
	passPiece("mm_skin_night_courier", "skin", "werewolf", "Night Courier")
	passPiece("mm_skin_special_handling", "skin", "vampire", "Special Handling")
	passPiece("mm_skin_airmail", "skin", "mummy", "Airmail")
	passPiece("mm_skin_postage_paid", "skin", "werewolf", "Postage Paid")
	passPiece("mm_emote_lick_and_stamp", "emote", "witch", "Lick and Stamp")
	passPiece("mm_emote_return_to_sender", "emote", "skeleton", "Return to Sender")
	passPiece("mm_emote_couriers_courtesy", "emote", "werewolf", "Courier's Courtesy")
	passPiece("mm_emote_special_delivery", "emote", "ghost", "Special Delivery")
	passPiece("mm_pose_signed_receipt", "resultPose", "witch", "Signed Receipt")
	passPiece("mm_pose_signed_sealed", "resultPose", "ghost", "Signed, Sealed")
	passPiece("mm_pose_parcel_presented", "resultPose", "skeleton", "Parcel Presented")
	passPiece("mm_ready_night_sorting", "readyAnim", "skeleton", "Night Sorting")
	passPiece("mm_ready_final_delivery", "readyAnim", "werewolf", "Final Delivery")

	-- Account-level titles (Economy/RetentionRewardConfig LEVEL_MILESTONES, granted by
	-- Meta/Milestones). Text only: the title is its display name, so there is no art to upload.
	local function levelTitle(id: string, display: string)
		add({
			id = id,
			kind = "title",
			scope = "UNIVERSAL",
			monsterId = nil,
			displayName = display,
			acquisition = { "LEVEL" },
			crateEligible = false,
			art = "FINAL", -- a title is its text: the Ink title renderer draws it
		})
	end
	levelTitle("title_level_yard_graduate", "Yard Graduate")
	levelTitle("title_level_lamplighter", "Lamplighter")
	levelTitle("title_level_night_warden", "Night Warden")
	levelTitle("title_level_pumpkin_keeper", "Pumpkin Keeper")
	levelTitle("title_level_hollow_lantern", "Hollow Lantern")
	levelTitle("title_level_midnight_legend", "Midnight Legend")

	-- MOONLIT FORMAL: a small THEME_SET example (PLANNED). Each piece is fitted on its own: a
	-- Vampire skin, a Witch skin and a Skeleton pose are monster-specific; the nameplate and the
	-- profile frame are universal. Nothing here makes a mesh wearable by another monster.
	local function themePiece(
		id: string,
		kind: Kind,
		monsterId: string?,
		display: string,
		ref: string?
	)
		add({
			id = id,
			kind = kind,
			scope = "THEME_SET",
			themeId = "moonlit_formal",
			monsterId = monsterId,
			displayName = display,
			acquisition = { "COINS", "CRATE" },
			coins = coinsFor(kind),
			crateEligible = true,
			art = "PLANNED",
			previewRef = ref,
		})
	end
	themePiece("moonlit_vampire_skin", "skin", "vampire", "Moonlit Formal Vampire")
	themePiece("moonlit_witch_skin", "skin", "witch", "Moonlit Formal Witch")
	themePiece("moonlit_skeleton_pose", "resultPose", "skeleton", "Moonlit Formal Skeleton Pose")
	themePiece(
		"moonlit_nameplate",
		"nameplate",
		nil,
		"Moonlit Formal Nameplate",
		"style:moonlit_formal"
	)
	themePiece("moonlit_frame", "banner", nil, "Moonlit Formal Frame", "style:moonlit_frame")

	-- PUMPKIN SKINS v1 (docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md section 1.3; Blender source
	-- tools/blender/objective/build_pumpkin_skins.py, FBX in art/blender/objective/export). Coin shop
	-- only, never a crate. IN_PROGRESS: authored and exported, waiting for the lead to upload the meshes
	-- and assemble ObjectiveArt.<previewRef>; the runtime falls back to the default pumpkin until then,
	-- and the shop shelves nothing that is not FINAL. When the template exists in the art container,
	-- flip art to FINAL (the previewRef is the template name, never an asset id).
	-- `art`: FINAL once the template's Images are uploaded (assets/objective/pumpkin_skin_images.json,
	-- templates built by tools/roblox/build-pumpkin-skin-templates.mjs).
	local function pumpkinSkin(
		id: string,
		display: string,
		template: string,
		art: "IN_PROGRESS" | "FINAL"
	)
		add({
			id = id,
			kind = "pumpkinSkin",
			scope = "UNIVERSAL",
			monsterId = nil,
			displayName = display,
			acquisition = { "COINS" },
			coins = coinsFor("pumpkinSkin"),
			crateEligible = false,
			art = art,
			previewRef = template,
		})
	end
	pumpkinSkin("pumpkin_skin_tallow", "Tallow Pumpkin", "PumpkinSkin_Tallow", "FINAL")
	pumpkinSkin("pumpkin_skin_inkwell", "Inkwell Pumpkin", "PumpkinSkin_Inkwell", "FINAL")
	pumpkinSkin("pumpkin_skin_patchwork", "Patchwork Pumpkin", "PumpkinSkin_Patchwork", "FINAL")

	return { monsters = monsters, items = items }
end

LaunchCatalog.seed = seed
LaunchCatalog.DEFAULT = LaunchCatalog.new(seed())

return table.freeze(LaunchCatalog)
