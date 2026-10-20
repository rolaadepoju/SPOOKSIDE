--!strict
-- Real bundles (owner launch directive 2026-10-19; replaces the old `bundlesDefined` placeholder).
-- A bundle is an IMMUTABLE manifest: id + version + the exact item ids it grants. A Robux product
-- maps to one (id, version) pair, so a receipt always grants the contents it was sold with, even
-- after a later version changes them. A new version gets a new product; old versions stay listed
-- here (retired) so their delayed receipts still resolve.
--
-- Rules:
--   * every item is a real catalog item that is FINISHED (Catalog/CosmeticReadiness) before the
--     bundle can be sold; earned-only identity (Mastery, account level, Ranked, First Night, pass
--     rewards) can never be in a bundle; First Night is never sold;
--   * PARTIAL OWNERSHIP (launch rule): a bundle cannot be bought while the player owns ANY of its
--     items (Roblox has no partial refund or dynamic price); the shop shows which pieces are owned
--     and offers the rest separately. A receipt that arrives after ownership changed still grants
--     every listed piece (owned ones are a harmless no-op) and is never discarded;
--   * a saving is shown ONLY when every piece is also sold on its own for Robux, as the sum of
--     those exact prices; otherwise no discount claim at all.

local LaunchCatalog = require(script.Parent.LaunchCatalog)
local CosmeticReadiness = require(script.Parent.CosmeticReadiness)

export type Bundle = {
	id: string,
	version: number,
	kind: "spotlight" | "theme" | "supporter",
	displayName: string,
	items: { string },
	robux: number, -- concept price; the live price is the product's own (Creator Hub)
	productKey: string, -- Economy/ProductIds bundles key for this (id, version)
	retired: boolean?, -- no longer sold; kept so old receipts resolve
}

local BundleCatalog = {}

-- Acquisitions that make an item earned-only: never in a bundle.
-- GAMEPASS is here so a pass's own marks (Night Patron) can never also be sold in a bundle: one
-- value is sold once.
local EARNED = { "MASTERY", "LEVEL", "RANKED", "FIRST_NIGHT", "PASS", "EVENT", "GAMEPASS" }

BundleCatalog.BUNDLES = table.freeze({
	-- CANDLELIGHT COLLECTION (id `candlelight_patron` is kept: it is the saved key and the Creator
	-- Hub product's): a fixed hearth-themed cosmetic collection, sold only in this bundle, for
	-- every monster. It is NOT a supporter mark: the permanent account/status pieces are the Night
	-- Patron Game Pass's (Catalog/GamePassCatalog), and `validate` refuses any pass item in a
	-- bundle, so the two never sell the same value. v1 was reconciled before any sale (the product
	-- exists in both universes but nothing was bought), so its contents changed in place; once a
	-- bundle has sold, a content change is a new version and a new product.
	table.freeze({
		id = "candlelight_patron",
		version = 1,
		kind = "theme" :: "theme",
		displayName = "Candlelight Collection",
		items = table.freeze({
			"title_candlelight_patron",
			"banner_candlelight_patron",
			"nameplate_candlelight_patron",
			"badge_candlelight_patron",
			"badge_candlelight_hearth_stamp",
		}),
		robux = 149,
		productKey = "bundle_candlelight_patron_v1",
	}),
	-- VAMPIRE SPOTLIGHT: Curtain Call (premium skin) with Cape Flourish, a themed title and the
	-- house they play in (a frame and a seal, bundle-only). Cape Flourish is a Coin item, so no
	-- Robux "separate total" exists: no saving is claimed.
	table.freeze({
		id = "vampire_spotlight",
		version = 1,
		kind = "spotlight" :: "spotlight",
		displayName = "Vampire Spotlight",
		items = table.freeze({
			"vampire_skin_premium",
			"vampire_emote_coin",
			"title_spotlight_curtain_call",
			"banner_spotlight_curtain_call",
			"badge_spotlight_curtain_call",
		}),
		robux = 199,
		productKey = "bundle_vampire_spotlight_v1",
	}),
} :: { Bundle })

function BundleCatalog.get(id: string, version: number?): Bundle?
	local best: Bundle? = nil
	for _, bundle in BundleCatalog.BUNDLES do
		if bundle.id == id and (version == nil or bundle.version == version) then
			if best == nil or bundle.version > best.version then
				best = bundle
			end
		end
	end
	return best
end

-- Problems with the bundle list against the catalog (ids unique per version, items real and never
-- earned-only, product keys unique).
function BundleCatalog.validate(catalog: LaunchCatalog.Catalog?): { string }
	return BundleCatalog.validateList(BundleCatalog.BUNDLES, catalog)
end

-- The same check over any list of bundles (the specs hand it a deliberately bad one).
function BundleCatalog.validateList(list: { Bundle }, catalog: LaunchCatalog.Catalog?): { string }
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local problems = {}
	local seen: { [string]: boolean } = {}
	local keys: { [string]: boolean } = {}
	for _, bundle in list do
		local tag = bundle.id .. "@" .. bundle.version
		if seen[tag] then
			table.insert(problems, "duplicate bundle " .. tag)
		end
		seen[tag] = true
		if keys[bundle.productKey] then
			table.insert(problems, "product key reused: " .. bundle.productKey)
		end
		keys[bundle.productKey] = true
		if #bundle.items < 2 then
			table.insert(problems, tag .. ": a bundle has at least two pieces")
		end
		for _, id in bundle.items do
			local item = items[id]
			if not item then
				table.insert(problems, tag .. ": unknown item " .. id)
				continue
			end
			for _, how in EARNED do
				if LaunchCatalog.has(item, how :: any) then
					table.insert(problems, tag .. ": " .. id .. " is earned-only (" .. how .. ")")
				end
			end
		end
	end
	return problems
end

-- Pieces not finished yet (art). Empty = the contents are real.
function BundleCatalog.unfinished(bundle: Bundle, catalog: LaunchCatalog.Catalog?): { string }
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local out = {}
	for _, id in bundle.items do
		local item = items[id]
		if not item or not CosmeticReadiness.isFinished(item) then
			table.insert(out, id)
		end
	end
	return out
end

-- The sum of the pieces' own Robux prices, or nil when any piece is not sold alone for Robux
-- (then no saving may be claimed).
function BundleCatalog.separateTotal(bundle: Bundle, catalog: LaunchCatalog.Catalog?): number?
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local total = 0
	for _, id in bundle.items do
		local item = items[id]
		local offer = item and item.robux
		if not item or not offer or not LaunchCatalog.has(item, "ROBUX") then
			return nil
		end
		total += offer.price
	end
	return total
end

export type Offer = {
	id: string,
	version: number,
	name: string,
	kind: string,
	items: { { id: string, name: string, owned: boolean } },
	robuxPrice: number,
	productId: number, -- 0 = not for sale here
	separateTotal: number?,
	partiallyOwned: boolean,
	fullyOwned: boolean,
	canBuy: boolean,
	reason: string?, -- why not: NOT_FINISHED | NO_PRODUCT | PARTLY_OWNED | OWNED
}

-- The shop's view of a bundle for one player (`owns`: item ownership; `productId`: this
-- universe's product for the bundle, 0 when none).
function BundleCatalog.offer(
	bundle: Bundle,
	owns: (itemId: string) -> boolean,
	productId: number,
	catalog: LaunchCatalog.Catalog?
): Offer
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local rows = {}
	local ownedCount = 0
	for _, id in bundle.items do
		local item = items[id]
		local owned = owns(id)
		ownedCount += if owned then 1 else 0
		table.insert(rows, { id = id, name = if item then item.displayName else id, owned = owned })
	end
	local fully = ownedCount == #bundle.items
	local partly = ownedCount > 0 and not fully
	local reason: string? = nil
	if #BundleCatalog.unfinished(bundle, catalog) > 0 then
		reason = "NOT_FINISHED"
	elseif productId <= 0 or bundle.retired then
		reason = "NO_PRODUCT"
	elseif fully then
		reason = "OWNED"
	elseif partly then
		reason = "PARTLY_OWNED"
	end
	local separate = BundleCatalog.separateTotal(bundle, catalog)
	return {
		id = bundle.id,
		version = bundle.version,
		name = bundle.displayName,
		kind = bundle.kind,
		items = rows,
		robuxPrice = bundle.robux,
		productId = if reason == "NOT_FINISHED" or bundle.retired then 0 else productId,
		separateTotal = if separate and separate > bundle.robux then separate else nil,
		partiallyOwned = partly,
		fullyOwned = fully,
		canBuy = reason == nil,
		reason = reason,
	}
end

return table.freeze(BundleCatalog)
