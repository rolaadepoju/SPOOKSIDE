--!strict
-- Saved cosmetic presets ("outfits"): a convenience that remembers, for ONE monster, its equipped
-- cosmetic skin and emote slots plus the player's profile pieces (nameplate, title, badge,
-- banner), and puts them back in one tap. Pure and server-authoritative: the server hands in the
-- loaded profile, the launch catalog and the slot limits (Entitlements/GamePassEntitlements:
-- 3 for everyone, 8 with Wardrobe+).
--
-- A preset never touches the gameplay loadout: it does not change the worn monster, the attack or
-- the base skin, so applying one can never alter a match. Applying re-validates every piece
-- through the ONE equip rule (Meta/LaunchStore.equip): a piece the player no longer owns, or an
-- emote slot beyond their Emote Wheel limit, is skipped and counted, never forced.

local Shared = script.Parent.Parent
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(script.Parent.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

type Profile = ProfileSchema.Profile

-- Why a preset request is refused (stable strings; Platform/ErrorCodes maps them, domain "preset").
--   INVALID        malformed slot number
--   SLOT_LOCKED    the slot is beyond the player's limit (needs Wardrobe+)
--   NO_MONSTER     nothing to save: no worn monster, or one the player does not own
--   EMPTY          applying a slot nothing was saved in
export type Reason = "INVALID" | "SLOT_LOCKED" | "NO_MONSTER" | "EMPTY"

export type Result = {
	ok: boolean,
	reason: Reason?,
	index: number?,
	monster: string?,
	applied: number?, -- pieces put back
	skipped: number?, -- pieces that could not be (not owned any more, or beyond the Emote Wheel)
}

local LoadoutPresets = {}

-- The most presets any player can ever have (Wardrobe+): saved keys are "1".."MAX".
LoadoutPresets.MAX = 8

local function fail(reason: Reason): Result
	return { ok = false, reason = reason }
end

local function validIndex(index: any): boolean
	return typeof(index) == "number"
		and index == index
		and math.floor(index) == index
		and index >= 1
		and index <= LoadoutPresets.MAX
end

function LoadoutPresets.key(index: number): string
	return tostring(index)
end

local EMOTE_SLOTS: { string } = {}
for _, slot in LaunchCatalog.MONSTER_SLOTS do
	if string.sub(slot, 1, 5) == "emote" then
		table.insert(EMOTE_SLOTS, slot)
	end
end

-- Saves the worn monster's cosmetic look into preset `index` (1..limit).
function LoadoutPresets.save(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	index: number,
	limit: number,
	now: number
): Result
	if not validIndex(index) then
		return fail("INVALID")
	end
	if index > limit then
		return fail("SLOT_LOCKED")
	end
	local monsterId = profile.Loadout.Monster
	if
		typeof(monsterId) ~= "string"
		or not catalog.monsterById[monsterId]
		or not LaunchStore.ownsMonster(profile, monsterId)
	then
		return fail("NO_MONSTER")
	end
	local worn = (profile.Store.Equipped[monsterId] or {}) :: { [string]: string }
	local emotes: { [string]: string } = {}
	for _, slot in EMOTE_SLOTS do
		local id = worn[slot]
		if typeof(id) == "string" then
			emotes[slot] = id
		end
	end
	local pieces: { [string]: string } = {}
	for _, slot in LaunchCatalog.PROFILE_SLOTS do
		local id = (profile.Store.ProfileEquipped :: { [string]: string? })[slot]
		if typeof(id) == "string" then
			pieces[slot] = id
		end
	end
	local skin = worn.skin
	profile.Store.Presets[LoadoutPresets.key(index)] = {
		Monster = monsterId,
		Skin = if typeof(skin) == "string" then skin else nil,
		Emotes = emotes,
		Profile = pieces,
		At = now,
	}
	return { ok = true, index = index, monster = monsterId }
end

-- Puts preset `index` back: that monster's skin and emote slots and the profile pieces. Every
-- piece goes through LaunchStore.equip (ownership, scope, slot kind); `emoteSlots` is the player's
-- Emote Wheel limit. The slots the preset covers are cleared first, so applying REPLACES the look.
function LoadoutPresets.apply(
	profile: Profile,
	catalog: LaunchCatalog.Catalog,
	index: number,
	limit: number,
	emoteSlots: number
): Result
	if not validIndex(index) then
		return fail("INVALID")
	end
	if index > limit then
		return fail("SLOT_LOCKED")
	end
	local preset = profile.Store.Presets[LoadoutPresets.key(index)]
	if not preset then
		return fail("EMPTY")
	end
	local monsterId = preset.Monster
	if not LaunchStore.ownsMonster(profile, monsterId) then
		return fail("NO_MONSTER")
	end
	local applied, skipped = 0, 0
	local function put(slot: string, itemId: string?, monster: string?)
		LaunchStore.equip(profile, catalog, slot, nil, monster)
		if itemId == nil then
			return
		end
		local result = LaunchStore.equip(profile, catalog, slot, itemId, monster, emoteSlots)
		if result.ok then
			applied += 1
		else
			skipped += 1
		end
	end
	put("skin", preset.Skin, monsterId)
	for _, slot in EMOTE_SLOTS do
		put(slot, preset.Emotes[slot], monsterId)
	end
	for _, slot in LaunchCatalog.PROFILE_SLOTS do
		put(slot, preset.Profile[slot], nil)
	end
	return { ok = true, index = index, monster = monsterId, applied = applied, skipped = skipped }
end

-- The client's read-only view: one entry per slot up to `limit` (plus the locked rest as teasers),
-- never the raw preset. `catalog` names pieces for display.
export type Slot = {
	index: number,
	locked: boolean, -- beyond the player's limit
	saved: boolean,
	monster: string?,
	skin: string?,
	emotes: number, -- how many emote slots the preset holds
	pieces: number, -- how many profile pieces
}

function LoadoutPresets.view(profile: Profile, limit: number): { Slot }
	local out: { Slot } = {}
	for index = 1, LoadoutPresets.MAX do
		local preset = profile.Store.Presets[LoadoutPresets.key(index)]
		local emotes, pieces = 0, 0
		if preset then
			for _ in preset.Emotes do
				emotes += 1
			end
			for _ in preset.Profile do
				pieces += 1
			end
		end
		table.insert(out, {
			index = index,
			locked = index > limit,
			saved = preset ~= nil,
			monster = if preset then preset.Monster else nil,
			skin = if preset then preset.Skin else nil,
			emotes = emotes,
			pieces = pieces,
		})
	end
	return out
end

return table.freeze(LoadoutPresets)
