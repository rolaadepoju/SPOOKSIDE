--!strict
-- Owning and equipping cosmetics. Ownership is the profile's `Inventory.Cosmetics` set, written
-- only by RewardLedger grants (rewards, purchases); equipping writes `Loadout.Cosmetics`. A
-- client asks to equip; the server checks ownership, slot, category, monster/attack compatibility
-- and flags. Granting an owned cosmetic again is harmless (sets are idempotent).

local Shared = script.Parent.Parent
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

export type Rejection =
	"unknownSlot"
	| "unknownCosmetic"
	| "wrongSlot"
	| "notOwned"
	| "unavailable"
	| "incompatible"

local CosmeticInventory = {}

function CosmeticInventory.owns(
	profile: ProfileSchema.Profile,
	catalog: CosmeticCatalog.Catalog,
	id: string
): boolean
	local def = CosmeticCatalog.get(catalog, id)
	return def ~= nil and (def.starter == true or profile.Inventory.Cosmetics[id] == true)
end

-- Equips `id` in `slot`, or clears the slot when `id` is nil.
function CosmeticInventory.equip(
	profile: ProfileSchema.Profile,
	catalog: CosmeticCatalog.Catalog,
	slot: string,
	id: string?,
	disabled: { [string]: boolean }?
): Rejection?
	local category = CosmeticCatalog.slotCategory(slot)
	if not category then
		return "unknownSlot"
	end
	if id == nil then
		profile.Loadout.Cosmetics[slot] = nil
		return nil
	end
	local def = CosmeticCatalog.get(catalog, id)
	if not def then
		return "unknownCosmetic"
	end
	if def.category ~= category then
		return "wrongSlot"
	end
	if def.category == "AttackVFX" and slot ~= "AttackVFX:" .. tostring(def.attack) then
		return "wrongSlot"
	end
	if def.attack and not AttackCatalog.get(def.attack) then
		return "incompatible"
	end
	if def.status == "planned" or (def.featureFlag and disabled and disabled[def.featureFlag]) then
		return "unavailable"
	end
	if not CosmeticInventory.owns(profile, catalog, id) then
		return "notOwned"
	end
	profile.Loadout.Cosmetics[slot] = id
	return nil
end

-- What is equipped and still valid (owned, known). Stale entries (retired from the catalog,
-- revoked) are skipped rather than shown.
function CosmeticInventory.equipped(
	profile: ProfileSchema.Profile,
	catalog: CosmeticCatalog.Catalog
): { [string]: string }
	local out = {}
	local slots: { [string]: string } = profile.Loadout.Cosmetics or {}
	for slot, id in slots do
		if CosmeticInventory.owns(profile, catalog, id) then
			out[slot] = id
		end
	end
	return out
end

-- Owned cosmetics grouped by category, for the Locker.
function CosmeticInventory.owned(
	profile: ProfileSchema.Profile,
	catalog: CosmeticCatalog.Catalog
): { [string]: { string } }
	local out: { [string]: { string } } = {}
	for _, def in catalog.list do
		if CosmeticInventory.owns(profile, catalog, def.id) then
			local list = out[def.category] or {}
			table.insert(list, def.id)
			out[def.category] = list
		end
	end
	return out
end

return table.freeze(CosmeticInventory)
