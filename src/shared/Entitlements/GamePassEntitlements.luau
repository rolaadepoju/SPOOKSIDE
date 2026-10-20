--!strict
-- What owning a Game Pass changes, resolved from an ownership set (Catalog/GamePassCatalog holds
-- the pass list; Entitlements/GamePassOwnership verifies ownership with Roblox). Pure.
--
-- The ONLY things a pass can move are three slot COUNTS (loadout presets, equipped emote slots,
-- profile showcase slots) and a set of profile identity items. Every limit has a fixed base that
-- every player has, and a pass only raises it. Nothing here touches a match: the Gameplay folder
-- never requires this module (tests/GamePasses.spec statically checks it).

local GamePassCatalog = require(script.Parent.Parent.Catalog.GamePassCatalog)

export type Owned = { [string]: boolean } -- pass id -> true

export type Limits = {
	presets: number,
	emoteSlots: number,
	showcase: number,
}

local GamePassEntitlements = {}

-- What every player has without a pass.
GamePassEntitlements.BASE = table.freeze({
	presets = 3,
	emoteSlots = 4,
	showcase = 3,
} :: Limits)

-- The per-monster emote slot names in order; the first BASE.emoteSlots are free, the rest need
-- Emote Wheel+ (LaunchCatalog.MONSTER_SLOTS lists all six).
GamePassEntitlements.EMOTE_SLOT_NAMES = table.freeze({
	"emote1",
	"emote2",
	"emote3",
	"emote4",
	"emote5",
	"emote6",
})

-- The limits for an ownership set: the base, raised by every owned pass (the largest wins).
function GamePassEntitlements.limits(owned: Owned?): Limits
	local presets = GamePassEntitlements.BASE.presets
	local emotes = GamePassEntitlements.BASE.emoteSlots
	local showcase = GamePassEntitlements.BASE.showcase
	if owned then
		for _, pass in GamePassCatalog.PASSES do
			if owned[pass.id] == true then
				presets = math.max(presets, pass.effects.presetSlots or 0)
				emotes = math.max(emotes, pass.effects.emoteSlots or 0)
				showcase = math.max(showcase, pass.effects.showcaseSlots or 0)
			end
		end
	end
	return { presets = presets, emoteSlots = emotes, showcase = showcase }
end

-- The identity item ids owned passes grant (profile marks), in catalog order, without duplicates.
function GamePassEntitlements.identityItems(owned: Owned?): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	if owned then
		for _, pass in GamePassCatalog.PASSES do
			if owned[pass.id] == true then
				local items: { string } = pass.effects.identityItems or {}
				for _, itemId in items do
					if not seen[itemId] then
						seen[itemId] = true
						table.insert(out, itemId)
					end
				end
			end
		end
	end
	return out
end

-- Whether `slot` (an emote slot name) is usable with `limits`. Non-emote slots are always usable
-- here (this module never gates anything but emote slots).
function GamePassEntitlements.emoteSlotAllowed(slot: string, limits: Limits): boolean
	local index = table.find(GamePassEntitlements.EMOTE_SLOT_NAMES, slot)
	if index == nil then
		return true
	end
	return index <= limits.emoteSlots
end

-- The emote slot names usable with `limits`, in order.
function GamePassEntitlements.emoteSlots(limits: Limits): { string }
	local out = {}
	for index, slot in GamePassEntitlements.EMOTE_SLOT_NAMES do
		if index <= limits.emoteSlots then
			table.insert(out, slot)
		end
	end
	return out
end

return table.freeze(GamePassEntitlements)
