--!strict
-- The cosmetic crate core (docs/design/CRATE_AND_COSMETICS_RULES.md, docs/architecture/LAUNCH_STORE.md).
-- Pure and deterministic: the random source is injected, so a spec fixes every roll.
--
-- Rules (owner-locked):
--   * a crate holds COSMETICS only: crate-eligible catalog items, never a monster, Coins, XP or
--     anything with a gameplay number, and never a Mastery reward;
--   * filtered to OWNED monsters by cosmetic scope (LaunchCatalog.usableBy): UNIVERSAL items whose
--     compatibility is met, MONSTER_SPECIFIC items only for monsters the player owns (a
--     four-monster player never rolls a Gargoyle skin) and THEME_SET pieces by their own fit;
--   * duplicate protection prefers unowned: only items the player does NOT own can roll. When
--     nothing is left the crate cannot be opened and nothing is charged;
--   * the odds are exact and disclosed: every eligible unowned item is equally likely, there are
--     no hidden tiers and no fake rarity, and the disclosed list sums to exactly 1 (and to exactly
--     10000 basis points, so a screen can print whole percentages that add up).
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

export type OddsEntry = {
	id: string,
	probability: number, -- exact fraction, all entries sum to 1
	bps: number, -- basis points, all entries sum to exactly 10000
}

export type Odds = {
	manifestVersion: number,
	priceCoins: number,
	duplicatePolicy: string,
	pool: number, -- how many items can be rolled right now
	skippedOwned: number, -- eligible items skipped because the player owns them
	entries: { OddsEntry },
	-- A fingerprint of exactly what these odds promise (manifest version, price, policy, every
	-- eligible item id and its basis points). The client sends it back with OPEN; any change, even
	-- one item swapped for another at the same pool size, refuses the roll before charging.
	snapshot: string,
}

local Crate = {}

-- Bumped on ANY change to what a crate can hold or how it rolls.
Crate.MANIFEST_VERSION = 1
Crate.PRICE_COINS = LaunchCatalogPricing.CRATE_COINS
Crate.DUPLICATE_POLICY = "preferUnowned"

function Crate.factsFrom(profile: ProfileSchema.Profile): Facts
	return {
		ownedMonsters = profile.Inventory.Monsters,
		ownedItems = profile.Inventory.Cosmetics,
	}
end

-- Whether an item may appear in a crate for a player with these facts, ignoring duplicates.
function Crate.isEligible(facts: Facts, item: LaunchCatalog.Item): boolean
	if not item.crateEligible or not LaunchCatalog.has(item, "CRATE") then
		return false
	end
	-- Defense in depth: validate() already forbids these, a crate refuses them regardless.
	if LaunchCatalog.has(item, "MASTERY") or item.candle ~= nil then
		return false
	end
	-- A crate GRANTS what it rolls, so only finished art can come out: a PLANNED stub has nothing
	-- to show and an AUTHORED skin is not in the game yet (it would silently wear the default).
	-- Studio review 2026-10-16: the odds slip listed 15 placeholder items at 300 Coins a roll.
	if not CosmeticReadiness.isFinished(item) then
		return false
	end
	-- Scope (LaunchCatalog.usableBy): a universal item needs an owned compatible monster, a
	-- monster-specific item (and a theme piece fitted to one monster) needs THAT monster owned.
	return LaunchCatalog.usableBy(item, facts)
end

-- The eligible items in catalog order, split by ownership.
function Crate.pools(
	facts: Facts,
	catalog: LaunchCatalog.Catalog
): ({ LaunchCatalog.Item }, { LaunchCatalog.Item })
	local unowned, owned = {}, {}
	for _, item in catalog.items do
		if Crate.isEligible(facts, item) then
			table.insert(if facts.ownedItems[item.id] == true then owned else unowned, item)
		end
	end
	return unowned, owned
end

function Crate.canOpen(facts: Facts, catalog: LaunchCatalog.Catalog): boolean
	local unowned = Crate.pools(facts, catalog)
	return #unowned > 0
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

-- The canonical snapshot of a set of odds (see Odds.snapshot).
function Crate.snapshotOf(
	manifestVersion: number,
	priceCoins: number,
	policy: string,
	entries: { OddsEntry }
): string
	local parts = { tostring(manifestVersion), tostring(priceCoins), policy }
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		return a.id < b.id
	end)
	for _, entry in sorted do
		table.insert(parts, entry.id .. "=" .. entry.bps)
	end
	local text = table.concat(parts, "|")
	return string.format("v%d-%d-%s", manifestVersion, #sorted, fingerprint(text))
end

-- Exact odds for the next opening: what the screen must disclose. Entries are empty when the
-- player owns everything the crate can give (it then cannot be opened).
function Crate.odds(facts: Facts, catalog: LaunchCatalog.Catalog): Odds
	local unowned, owned = Crate.pools(facts, catalog)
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
		manifestVersion = Crate.MANIFEST_VERSION,
		priceCoins = Crate.PRICE_COINS,
		duplicatePolicy = Crate.DUPLICATE_POLICY,
		pool = count,
		skippedOwned = #owned,
		entries = entries,
		snapshot = Crate.snapshotOf(
			Crate.MANIFEST_VERSION,
			Crate.PRICE_COINS,
			Crate.DUPLICATE_POLICY,
			entries
		),
	}
end

-- One roll. Returns the item id, or nil with "NOTHING_TO_ROLL" when the player owns everything
-- eligible. Never returns an owned item, a Mastery reward, a monster or an ineligible kind.
function Crate.roll(facts: Facts, catalog: LaunchCatalog.Catalog, rng: Rng): (string?, string?)
	local unowned = Crate.pools(facts, catalog)
	if #unowned == 0 then
		return nil, "NOTHING_TO_ROLL"
	end
	local index = rng:NextInteger(1, #unowned)
	if index < 1 or index > #unowned then
		index = math.clamp(index, 1, #unowned)
	end
	return unowned[index].id, nil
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
