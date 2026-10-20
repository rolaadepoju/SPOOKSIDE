--!strict
-- The cosmetic crate core (docs/design/CRATE_AND_COSMETICS_RULES.md, docs/design/CRATE_FAMILY.md,
-- docs/architecture/LAUNCH_STORE.md). Pure and deterministic: the random source is injected, so a
-- spec fixes every roll.
--
-- THE LINEUP (owner decision 2026-10-20). Four crates exist, three are for sale:
--   curio     THE CURIO TRUNK, 300 Coins: broad cosmetics (skins, Inkwork, emotes, poses, titles,
--             badges) the player can use with an owned monster.
--   monster   THE MONSTER TRUNK, 350 Coins: the player picks ONE OWNED monster; only cosmetics that
--             fit that monster can come out. It never unlocks a monster. It is disabled with a
--             reason while that monster has fewer than LaunchCatalogPricing.CRATE_MONSTER_MIN_POOL
--             unowned eligible cosmetics.
--   parcel    THE PAPER & INK PARCEL, 200 Coins: identity (titles, nameplates, banners, badges,
--             stamps).
--   seasonal  THE SEASONAL PARCEL: not for sale (COMING SOON) until a genuine launch-season pool
--             exists OUTSIDE the Battle Pass. Its pool is always empty today.
--   wardrobe  THE WARDROBE TRUNK: RETIRED from sale. Its model stays as the reveal fallback; its
--             old pool/odds snapshot (manifest v1, "v1-<n>-<hash>") can never match a lineup
--             snapshot, so an in-flight slip fails safe (uncharged ODDS_CHANGED).
--
-- Rules every crate keeps (owner-locked):
--   * a crate holds COSMETICS only: crate-eligible catalog items, never a monster, Coins, XP or
--     anything with a gameplay number, never a Mastery, Ranked, Level, First Night, Game Pass or
--     Battle Pass (PASS) reward;
--   * only FINISHED art can come out (Catalog/CosmeticReadiness);
--   * filtered to OWNED monsters by cosmetic scope (LaunchCatalog.usableBy);
--   * duplicate protection prefers unowned: only items the player does NOT own can roll. When
--     nothing is left the crate cannot be opened and nothing is charged;
--   * the odds are exact and disclosed: every eligible unowned item is equally likely, there are
--     no hidden tiers and no fake rarity, and the disclosed list sums to exactly 1 (and to exactly
--     10000 basis points);
--   * each crate has its OWN pool filter, price, manifest version and snapshot. The snapshot names
--     the crate type (and, for the Monster Trunk, the chosen monster), so a slip for one crate can
--     never open another.
--
-- Whether a player may open a crate at all is the paid-random policy (`Crate.restrictedFromPolicy`,
-- fed by PolicyService on the server); that is checked by the handler before anything is charged.

local Shared = script.Parent.Parent
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchCatalogPricing = require(Shared.Economy.LaunchCatalogPricing)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

export type Facts = {
	ownedMonsters: { [string]: boolean },
	ownedItems: { [string]: boolean },
}

export type Rng = { NextInteger: (any, number, number) -> number }

-- Which crate and, for the Monster Trunk, which of the player's monsters it is aimed at.
export type Selection = { crateType: string, monsterId: string? }

export type OddsEntry = {
	id: string,
	probability: number, -- exact fraction, all entries sum to 1
	bps: number, -- basis points, all entries sum to exactly 10000
}

export type Odds = {
	crateType: string,
	monsterId: string?,
	manifestVersion: number,
	priceCoins: number,
	duplicatePolicy: string,
	pool: number, -- how many items can be rolled right now
	skippedOwned: number, -- eligible items skipped because the player owns them
	entries: { OddsEntry },
	-- A fingerprint of exactly what these odds promise (crate type, chosen monster, manifest
	-- version, price, policy, every eligible item id and its basis points). The client sends it back
	-- with OPEN; any change, even one item swapped for another at the same pool size, or a slip of
	-- another crate, refuses the roll before charging.
	snapshot: string,
}

export type Status = "FOR_SALE" | "COMING_SOON" | "RETIRED"

export type Def = {
	id: string,
	name: string,
	tag: string, -- the short label on the shop row
	status: Status,
	targeted: boolean, -- the Monster Trunk: needs an owned monster
	priceCoins: number, -- 0 when not for sale
	manifestVersion: number,
	kinds: { string }, -- item kinds this crate may hold
	poolLine: string, -- the shop's plain description of the pool
	soonLine: string?, -- the shop's COMING SOON line
}

-- Why a crate cannot be opened right now (stable strings; the shop prints a calm line for each).
--   RETIRED / COMING_SOON   not for sale
--   NEEDS_MONSTER           the Monster Trunk with no monster chosen
--   MONSTER_NOT_OWNED       the chosen monster is not owned
--   POOL_TOO_SMALL          the chosen monster has fewer than the minimum unowned cosmetics left
--   NOTHING_TO_ROLL         every eligible item is already owned
export type Reason =
	"RETIRED"
	| "COMING_SOON"
	| "NEEDS_MONSTER"
	| "MONSTER_NOT_OWNED"
	| "POOL_TOO_SMALL"
	| "NOTHING_TO_ROLL"

export type Availability = {
	available: boolean,
	reason: Reason?,
	pool: number,
	skippedOwned: number,
}

local Crate = {}

Crate.DUPLICATE_POLICY = "preferUnowned"
Crate.MONSTER_MIN_POOL = LaunchCatalogPricing.CRATE_MONSTER_MIN_POOL

local function set(list: { string }): { [string]: boolean }
	local out = {}
	for _, value in list do
		out[value] = true
	end
	return out
end

local CURIO_KINDS = {
	"skin",
	"inkwork",
	"emote",
	"socialIdle",
	"selectAnim",
	"readyAnim",
	"resultPose",
	"title",
	"badge",
}
local MONSTER_KINDS = {
	"skin",
	"inkwork",
	"emote",
	"socialIdle",
	"selectAnim",
	"readyAnim",
	"resultPose",
	"abilityVfx",
}
local PARCEL_KINDS = { "title", "nameplate", "banner", "badge", "stamp" }

-- Bumped on ANY change to what that crate can hold or how it rolls. The Curio Trunk starts at 2:
-- version 1 was the retired Wardrobe Trunk's single pool.
local TYPES: { [string]: Def } = {
	curio = {
		id = "curio",
		name = "THE CURIO TRUNK",
		tag = "Curio Trunk",
		status = "FOR_SALE",
		targeted = false,
		priceCoins = LaunchCatalogPricing.CRATE_PRICES.curio,
		manifestVersion = 2,
		kinds = CURIO_KINDS,
		poolLine = "Skins, emotes, poses, titles and badges for the monsters you own.",
	},
	monster = {
		id = "monster",
		name = "THE MONSTER TRUNK",
		tag = "Monster Trunk",
		status = "FOR_SALE",
		targeted = true,
		priceCoins = LaunchCatalogPricing.CRATE_PRICES.monster,
		manifestVersion = 1,
		kinds = MONSTER_KINDS,
		poolLine = "Pick one monster you own. Only cosmetics made for that monster come out. It never unlocks a monster.",
	},
	parcel = {
		id = "parcel",
		name = "THE PAPER & INK PARCEL",
		tag = "Paper & Ink Parcel",
		status = "FOR_SALE",
		targeted = false,
		priceCoins = LaunchCatalogPricing.CRATE_PRICES.parcel,
		manifestVersion = 1,
		kinds = PARCEL_KINDS,
		poolLine = "Titles, nameplates, banners, badges and stamps for your profile.",
	},
	seasonal = {
		id = "seasonal",
		name = "THE SEASONAL PARCEL",
		tag = "Seasonal Parcel",
		status = "COMING_SOON",
		targeted = false,
		priceCoins = 0,
		manifestVersion = 1,
		kinds = {},
		poolLine = "Seasonal cosmetics, outside the Battle Pass.",
		soonLine = "Coming soon. Nothing is for sale yet.",
	},
	wardrobe = {
		id = "wardrobe",
		name = "THE WARDROBE TRUNK",
		tag = "Wardrobe Trunk",
		status = "RETIRED",
		targeted = false,
		priceCoins = 0,
		manifestVersion = 1,
		kinds = {},
		poolLine = "Retired.",
	},
}
for _, def in TYPES do
	table.freeze(def.kinds)
	table.freeze(def)
end
table.freeze(TYPES)

local KIND_SETS: { [string]: { [string]: boolean } } = {}
for id, def in TYPES do
	KIND_SETS[id] = set(def.kinds)
end

Crate.TYPES = TYPES
-- The crates the shop shows, in order (the retired Wardrobe Trunk is not shown).
Crate.LINEUP = table.freeze({ "curio", "monster", "parcel", "seasonal" })
-- The Curio Trunk's price and version, for callers written when there was one crate.
Crate.PRICE_COINS = TYPES.curio.priceCoins
Crate.MANIFEST_VERSION = TYPES.curio.manifestVersion

function Crate.get(crateType: any): Def?
	if typeof(crateType) ~= "string" then
		return nil
	end
	return TYPES[crateType]
end

function Crate.priceOf(crateType: string): number
	local def = TYPES[crateType]
	return if def then def.priceCoins else 0
end

function Crate.factsFrom(profile: ProfileSchema.Profile): Facts
	return {
		ownedMonsters = profile.Inventory.Monsters,
		ownedItems = profile.Inventory.Cosmetics,
	}
end

-- The earned-only sources a crate must never hold, whatever else is true of the row.
local NEVER_IN_A_CRATE = { "MASTERY", "PASS", "RANKED", "LEVEL", "FIRST_NIGHT", "GAMEPASS" }

local function normalize(selection: Selection?): Selection
	return selection or { crateType = "curio" }
end

-- Whether an item may appear in `selection`'s crate for a player with these facts, ignoring
-- duplicates.
function Crate.isEligible(facts: Facts, item: LaunchCatalog.Item, selection: Selection?): boolean
	local pick = normalize(selection)
	local kindSet = KIND_SETS[pick.crateType]
	if kindSet == nil or kindSet[item.kind] ~= true then
		return false
	end
	if not item.crateEligible or not LaunchCatalog.has(item, "CRATE") then
		return false
	end
	-- Defense in depth: validate() already forbids these, a crate refuses them regardless.
	for _, source in NEVER_IN_A_CRATE do
		if LaunchCatalog.has(item, source :: LaunchCatalog.Acquisition) then
			return false
		end
	end
	if item.candle ~= nil then
		return false
	end
	-- A crate GRANTS what it rolls, so only finished art can come out: a PLANNED stub has nothing
	-- to show and an AUTHORED skin is not in the game yet (it would silently wear the default).
	if not CosmeticReadiness.isFinished(item) then
		return false
	end
	if TYPES[pick.crateType].targeted then
		-- The Monster Trunk: the chosen monster must be owned, and the item must be made for it
		-- (its own monster item, or a universal one that NAMES it in its compatibility list; a
		-- universal item with no list is not "for" any one monster).
		local monsterId = pick.monsterId
		if monsterId == nil or facts.ownedMonsters[monsterId] ~= true then
			return false
		end
		if item.monsterId ~= nil then
			return item.monsterId == monsterId
		end
		local compat = item.compatibility
		return compat ~= nil and table.find(compat, monsterId) ~= nil
	end
	-- Scope (LaunchCatalog.usableBy): a universal item needs an owned compatible monster, a
	-- monster-specific item (and a theme piece fitted to one monster) needs THAT monster owned.
	return LaunchCatalog.usableBy(item, facts)
end

-- The eligible items in catalog order, split by ownership.
function Crate.pools(
	facts: Facts,
	catalog: LaunchCatalog.Catalog,
	selection: Selection?
): ({ LaunchCatalog.Item }, { LaunchCatalog.Item })
	local unowned, owned = {}, {}
	for _, item in catalog.items do
		if Crate.isEligible(facts, item, selection) then
			table.insert(if facts.ownedItems[item.id] == true then owned else unowned, item)
		end
	end
	return unowned, owned
end

-- Whether this selection can be opened right now, and if not, why. Never charges anything.
function Crate.availability(
	facts: Facts,
	catalog: LaunchCatalog.Catalog,
	selection: Selection?
): Availability
	local pick = normalize(selection)
	local def = TYPES[pick.crateType]
	if def == nil then
		return { available = false, reason = "RETIRED", pool = 0, skippedOwned = 0 }
	end
	if def.status == "RETIRED" then
		return { available = false, reason = "RETIRED", pool = 0, skippedOwned = 0 }
	elseif def.status == "COMING_SOON" then
		return { available = false, reason = "COMING_SOON", pool = 0, skippedOwned = 0 }
	end
	if def.targeted then
		if pick.monsterId == nil then
			return { available = false, reason = "NEEDS_MONSTER", pool = 0, skippedOwned = 0 }
		end
		if facts.ownedMonsters[pick.monsterId] ~= true then
			return { available = false, reason = "MONSTER_NOT_OWNED", pool = 0, skippedOwned = 0 }
		end
	elseif pick.monsterId ~= nil then
		-- A monster named for a crate that is not aimed: a malformed selection, never silently
		-- ignored (the snapshot could not honestly describe it).
		return { available = false, reason = "NEEDS_MONSTER", pool = 0, skippedOwned = 0 }
	end
	local unowned, owned = Crate.pools(facts, catalog, pick)
	local count = #unowned
	if count == 0 then
		-- A monster with nothing finished for it yet is "too few", not "you own everything".
		local reason: Reason = if def.targeted and #owned == 0
			then "POOL_TOO_SMALL"
			else "NOTHING_TO_ROLL"
		return { available = false, reason = reason, pool = 0, skippedOwned = #owned }
	end
	if def.targeted and count < Crate.MONSTER_MIN_POOL then
		return {
			available = false,
			reason = "POOL_TOO_SMALL",
			pool = count,
			skippedOwned = #owned,
		}
	end
	return { available = true, reason = nil, pool = count, skippedOwned = #owned }
end

function Crate.canOpen(facts: Facts, catalog: LaunchCatalog.Catalog, selection: Selection?): boolean
	return Crate.availability(facts, catalog, selection).available
end

-- FNV-1a (32-bit) over a canonical string: deterministic on every server and in specs.
local function fingerprint(text: string): string
	local hash = 2166136261
	for index = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, index))
		-- hash * 16777619 mod 2^32, split so the product stays exact in a double.
		local low = bit32.band(hash, 0xFFFF)
		local high = bit32.rshift(hash, 16)
		hash = (low * 16777619 + bit32.lshift(bit32.band(high * 16777619, 0xFFFF), 16)) % 4294967296
	end
	return string.format("%08x", hash)
end

-- The canonical snapshot of a set of odds (see Odds.snapshot). Shape "<type>[-<monster>]-vN-<n>-<hash>";
-- the crate type and the monster are also inside the hashed text, so no two crates share one.
function Crate.snapshotOf(
	selection: Selection,
	manifestVersion: number,
	priceCoins: number,
	policy: string,
	entries: { OddsEntry }
): string
	local parts = {
		selection.crateType,
		selection.monsterId or "-",
		tostring(manifestVersion),
		tostring(priceCoins),
		policy,
	}
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		return a.id < b.id
	end)
	for _, entry in sorted do
		table.insert(parts, entry.id .. "=" .. entry.bps)
	end
	local text = table.concat(parts, "|")
	return string.format(
		"%s-v%d-%d-%s",
		selection.crateType,
		manifestVersion,
		#sorted,
		fingerprint(text)
	)
end

-- Exact odds for the next opening: what the screen must disclose. Entries are empty when nothing
-- can roll. (A pool below the Monster Trunk's minimum still lists its odds so the shop can show
-- what is left; `availability` is what says it cannot be opened.)
function Crate.odds(facts: Facts, catalog: LaunchCatalog.Catalog, selection: Selection?): Odds
	local pick = normalize(selection)
	local def = TYPES[pick.crateType] or TYPES.wardrobe
	local unowned, owned = Crate.pools(facts, catalog, pick)
	local count = #unowned
	local entries: { OddsEntry } = {}
	if count > 0 then
		local base = math.floor(10000 / count)
		local extra = 10000 - base * count -- the first `extra` items carry one more basis point
		for index, item in unowned do
			table.insert(entries, {
				id = item.id,
				probability = 1 / count,
				bps = base + (if index <= extra then 1 else 0),
			})
		end
	end
	return {
		crateType = pick.crateType,
		monsterId = pick.monsterId,
		manifestVersion = def.manifestVersion,
		priceCoins = def.priceCoins,
		duplicatePolicy = Crate.DUPLICATE_POLICY,
		pool = count,
		skippedOwned = #owned,
		entries = entries,
		snapshot = Crate.snapshotOf(
			pick,
			def.manifestVersion,
			def.priceCoins,
			Crate.DUPLICATE_POLICY,
			entries
		),
	}
end

-- One roll. Returns the item id, or nil with "NOTHING_TO_ROLL" when the player owns everything
-- eligible. Never returns an owned item, a Mastery reward, a monster or an ineligible kind. The
-- CALLER has checked `availability` (sale status, owned monster, minimum pool) before charging.
function Crate.roll(
	facts: Facts,
	catalog: LaunchCatalog.Catalog,
	rng: Rng,
	selection: Selection?
): (string?, string?)
	local unowned = Crate.pools(facts, catalog, selection)
	if #unowned == 0 then
		return nil, "NOTHING_TO_ROLL"
	end
	local index = rng:NextInteger(1, #unowned)
	if index < 1 or index > #unowned then
		index = math.clamp(index, 1, #unowned)
	end
	return unowned[index].id, nil
end

-- The lineup the shop shows (the `crates` block of `store.catalog`), for one player. The server
-- sends it; the client never computes a pool. `restricted`: the paid-random policy keeps this
-- player out, so no odds and nothing can be opened (direct purchase only).
function Crate.lineupView(
	facts: Facts,
	catalog: LaunchCatalog.Catalog,
	restricted: boolean
): { { [string]: any } }
	local out = {}
	for _, id in Crate.LINEUP do
		local def = TYPES[id]
		local block: { [string]: any } = {
			id = def.id,
			name = def.name,
			tag = def.tag,
			status = def.status,
			targeted = def.targeted,
			priceCoins = def.priceCoins,
			manifestVersion = def.manifestVersion,
			poolLine = def.poolLine,
			soonLine = def.soonLine,
			minPool = if def.targeted then Crate.MONSTER_MIN_POOL else nil,
		}
		if def.status ~= "FOR_SALE" then
			block.canOpen = false
			block.reason = def.status
		elseif def.targeted then
			local monsters = {}
			for _, entry in catalog.monsters do
				if facts.ownedMonsters[entry.id] == true then
					local pick: Selection = { crateType = id, monsterId = entry.id }
					local avail = Crate.availability(facts, catalog, pick)
					table.insert(monsters, {
						id = entry.id,
						pool = avail.pool,
						skippedOwned = avail.skippedOwned,
						canOpen = not restricted and avail.available,
						reason = avail.reason,
						odds = if restricted then nil else Crate.odds(facts, catalog, pick),
					})
				end
			end
			block.monsters = monsters
			block.canOpen = false -- set by choosing a monster
		else
			local avail = Crate.availability(facts, catalog, { crateType = id })
			block.canOpen = not restricted and avail.available
			block.reason = avail.reason
			block.odds = if restricted then nil else Crate.odds(facts, catalog, { crateType = id })
		end
		out[#out + 1] = block
	end
	return out
end

-- Paid-random policy. `PolicyService:GetPolicyInfoForPlayerAsync(player)` returns a table whose
-- `ArePaidRandomItemsRestricted` says whether this player may buy random items. The decision FAILS
-- CLOSED: anything but a successful call with an explicit `false` counts as restricted.
function Crate.restrictedFromPolicy(callOk: boolean, info: unknown): boolean
	if not callOk or typeof(info) ~= "table" then
		return true
	end
	return (info :: any).ArePaidRandomItemsRestricted ~= false
end

return table.freeze(Crate)
