--!strict
-- The Locker's wardrobe (Screens/Hub/LockerBook): what the focused monster can WEAR, from the
-- server's `store.catalog` answer. The Locker is own / equip / customize, never a storefront: it
-- lists only what the player OWNS (plus the default look), and an empty slot says so in two words.
-- Nothing here decides ownership or equips anything; it reads the answer and names the existing
-- `store.equip` request (slot, item, monster) the server validates.
--
--   skin, social idle, select / ready animation, result pose
--       one row each: the current choice and, as chips, the default look and every owned item that
--       fits this monster (monster-specific, or universal and proven for it)
--   emotes
--       the four emote slots (the equipped emote, or "Empty") and the owned emotes not worn yet
--
--   identity (title, nameplate, banner, badge)
--       the profile slots (Store.ProfileEquipped, not per monster): what you own of each, with a
--       live preview of every item, EQUIP / UNEQUIP through the same `store.equip` request (no
--       monster), and an empty slot that points at the Shop's identity shelves
--
-- Pure and headless-tested.

local MonsterCatalog = require(script.Parent.Parent.Catalog.MonsterCatalog)

local LockerBookView = {}

export type Choice = {
	id: string?, -- nil: the default look / an empty slot
	name: string,
	active: boolean, -- what the slot wears right now
}

export type Row = {
	slot: string,
	label: string,
	current: string, -- the name of what it wears ("Default" when nothing is equipped)
	choices: { Choice },
	note: string?, -- "None owned yet" when only the default exists
}

export type EmoteSlot = { slot: string, itemId: string?, name: string }

export type Emotes = {
	slots: { EmoteSlot },
	locked: number, -- emote slots beyond the player's limit (Emote Wheel+ opens them)
	lockedLine: string?, -- said when slots are locked
	spare: { { id: string, name: string } }, -- owned, fits, not in a slot yet
	freeSlot: string?, -- where a spare emote goes (the first empty slot, else the first)
	note: string?,
}

export type Cosmetics = { rows: { Row }, emotes: Emotes }

LockerBookView.DEFAULT_NAME = "Default"
LockerBookView.EMPTY_NAME = "Empty"
LockerBookView.NONE_OWNED = "None owned yet"
LockerBookView.EMOTE_SLOTS = table.freeze({ "emote1", "emote2", "emote3", "emote4" })
-- All six slots; the last two are Emote Wheel+ (Entitlements/GamePassEntitlements).
LockerBookView.ALL_EMOTE_SLOTS =
	table.freeze({ "emote1", "emote2", "emote3", "emote4", "emote5", "emote6" })
LockerBookView.EMOTE_WHEEL_LINE = "Emote Wheel+ adds two more emote slots."

-- The single-choice rows, in the order the book shows them.
local ROWS: { { slot: string, kind: string, label: string } } = {
	{ slot = "skin", kind = "skin", label = "Skin" },
	{ slot = "socialIdle", kind = "socialIdle", label = "Social idle" },
	{ slot = "selectAnim", kind = "selectAnim", label = "Select animation" },
	{ slot = "readyAnim", kind = "readyAnim", label = "Ready animation" },
	{ slot = "resultPose", kind = "resultPose", label = "Result pose" },
	{ slot = "inkwork", kind = "inkwork", label = "Inkwork" },
	{ slot = "abilityVfx", kind = "abilityVfx", label = "Attack effect" },
}
LockerBookView.ROWS = table.freeze(ROWS)

local function fits(item: any, monsterId: string): boolean
	if item.monsterId ~= nil then
		return item.monsterId == monsterId
	end
	local compat = item.compatibility
	return compat == nil or (typeof(compat) == "table" and table.find(compat, monsterId) ~= nil)
end

-- Owned catalog items of `kind` that fit `monsterId`, by name.
local function ownedOf(catalog: any, monsterId: string, kind: string): { any }
	local out = {}
	if typeof(catalog) == "table" and typeof(catalog.items) == "table" then
		for _, item in catalog.items do
			if
				typeof(item) == "table"
				and item.kind == kind
				and item.owned == true
				and typeof(item.id) == "string"
				and fits(item, monsterId)
			then
				table.insert(out, item)
			end
		end
	end
	table.sort(out, function(a, b)
		return tostring(a.displayName) < tostring(b.displayName)
	end)
	return out
end

local function nameOf(item: any): string
	return if typeof(item.displayName) == "string" then item.displayName else tostring(item.id)
end

local function equippedMap(catalog: any, monsterId: string): { [string]: any }
	local all = if typeof(catalog) == "table" then catalog.equipped else nil
	local map = if typeof(all) == "table" then all[monsterId] else nil
	return if typeof(map) == "table" then map else {}
end

-- The equipped skin's item id and name for `monsterId` ("Default" when none): what the hero wears.
function LockerBookView.look(catalog: any, monsterId: string): (string?, string)
	local worn = equippedMap(catalog, monsterId).skin
	if typeof(worn) == "string" then
		for _, item in ownedOf(catalog, monsterId, "skin") do
			if item.id == worn then
				return worn, nameOf(item)
			end
		end
	end
	return nil, LockerBookView.DEFAULT_NAME
end

-- The wardrobe for `monsterId`, or nil while the catalog has not arrived.
-- `emoteSlots` is the player's limit from the server's passes view (default: the base four);
-- `offerWheel` is true only while Emote Wheel+ is for sale here (a pass that is not on sale is never
-- advertised: no line, no door).
function LockerBookView.build(
	catalog: any,
	monsterId: string,
	emoteSlots: number?,
	offerWheel: boolean?
): Cosmetics?
	if typeof(catalog) ~= "table" or typeof(catalog.items) ~= "table" then
		return nil
	end
	if not MonsterCatalog.get(monsterId) then
		return nil
	end
	local worn = equippedMap(catalog, monsterId)
	local rows: { Row } = {}
	for _, spec in ROWS do
		local owned = ownedOf(catalog, monsterId, spec.kind)
		local wearing = worn[spec.slot]
		local current = LockerBookView.DEFAULT_NAME
		local choices: { Choice } = {}
		local anyActive = false
		for _, item in owned do
			local active = item.id == wearing
			if active then
				anyActive = true
				current = nameOf(item)
			end
			table.insert(choices, { id = item.id, name = nameOf(item), active = active })
		end
		table.insert(
			choices,
			1,
			{ id = nil, name = LockerBookView.DEFAULT_NAME, active = not anyActive }
		)
		table.insert(rows, {
			slot = spec.slot,
			label = spec.label,
			current = current,
			choices = choices,
			note = if #owned == 0 then LockerBookView.NONE_OWNED else nil,
		})
	end

	local owned = ownedOf(catalog, monsterId, "emote")
	local byId: { [string]: any } = {}
	for _, item in owned do
		byId[item.id] = item
	end
	local slots: { EmoteSlot } = {}
	local placed: { [string]: boolean } = {}
	local freeSlot: string? = nil
	local limit = math.clamp(
		emoteSlots or #LockerBookView.EMOTE_SLOTS,
		#LockerBookView.EMOTE_SLOTS,
		#LockerBookView.ALL_EMOTE_SLOTS
	)
	for index, slot in LockerBookView.ALL_EMOTE_SLOTS do
		if index > limit then
			break
		end
		local id = worn[slot]
		local item = if typeof(id) == "string" then byId[id] else nil
		if item then
			placed[item.id] = true
			table.insert(slots, { slot = slot, itemId = item.id, name = nameOf(item) })
		else
			freeSlot = freeSlot or slot
			table.insert(slots, { slot = slot, itemId = nil, name = LockerBookView.EMPTY_NAME })
		end
	end
	local spare = {}
	for _, item in owned do
		if not placed[item.id] then
			table.insert(spare, { id = item.id, name = nameOf(item) })
		end
	end
	return {
		rows = rows,
		emotes = {
			slots = slots,
			locked = #LockerBookView.ALL_EMOTE_SLOTS - limit,
			lockedLine = if limit < #LockerBookView.ALL_EMOTE_SLOTS and offerWheel == true
				then LockerBookView.EMOTE_WHEEL_LINE
				else nil,
			spare = spare,
			freeSlot = freeSlot or LockerBookView.EMOTE_SLOTS[1],
			note = if #owned == 0 then LockerBookView.NONE_OWNED else nil,
		},
	}
end

-- Profile identity -----------------------------------------------------------------------------

export type IdentityItem = {
	id: string,
	name: string,
	kind: string,
	style: string?, -- IdentityStyles key (previewRef "style:<key>"), nil for a plain title
	active: boolean,
}

export type IdentityRow = {
	slot: string, -- the profile slot (= the item kind)
	label: string,
	current: string, -- the name of what is worn ("None" when the slot is empty)
	currentId: string?,
	items: { IdentityItem }, -- owned and finished, by name
	note: string?, -- said when the player owns none of this kind
}

export type Identity = {
	rows: { IdentityRow },
	any: boolean, -- owns at least one identity item
	emptyLine: string?, -- the empty state when nothing is owned
	shopLine: string, -- where to get more
}

LockerBookView.IDENTITY_SLOTS = table.freeze({
	{ slot = "title", label = "Title" },
	{ slot = "nameplate", label = "Nameplate" },
	{ slot = "banner", label = "Banner" },
	{ slot = "badge", label = "Badge" },
})
LockerBookView.NONE_WORN = "None"
LockerBookView.IDENTITY_EMPTY =
	"Nothing to wear on your profile yet. Titles, nameplates, banners and badges wait in the Shop."
LockerBookView.IDENTITY_SHOP_LINE = "More titles, nameplates, banners and badges are in the Shop."

local function styleOf(item: any): string?
	local ref = item.previewRef
	if typeof(ref) ~= "string" then
		return nil
	end
	return string.match(ref, "^style:([%w_]+)$")
end

-- The identity wardrobe from a `store.catalog` answer (items + profileEquipped), or nil while the
-- catalog has not arrived. Only items the player OWNS and that are finished are listed; the server
-- re-checks ownership on equip.
function LockerBookView.identity(catalog: any): Identity?
	if typeof(catalog) ~= "table" or typeof(catalog.items) ~= "table" then
		return nil
	end
	local worn = if typeof(catalog.profileEquipped) == "table" then catalog.profileEquipped else {}
	local rows: { IdentityRow } = {}
	local any = false
	for _, spec in LockerBookView.IDENTITY_SLOTS do
		local items: { IdentityItem } = {}
		local current, currentId = LockerBookView.NONE_WORN, nil
		for _, item in catalog.items do
			if
				typeof(item) == "table"
				and item.kind == spec.slot
				and item.owned == true
				and item.finished ~= false
				and typeof(item.id) == "string"
			then
				local active = worn[spec.slot] == item.id
				if active then
					current, currentId = nameOf(item), item.id
				end
				table.insert(items, {
					id = item.id,
					name = nameOf(item),
					kind = spec.slot,
					style = styleOf(item),
					active = active,
				})
			end
		end
		table.sort(items, function(a, b)
			return a.name < b.name
		end)
		any = any or #items > 0
		table.insert(rows, {
			slot = spec.slot,
			label = spec.label,
			current = current,
			currentId = currentId,
			items = items,
			note = if #items == 0 then LockerBookView.NONE_OWNED else nil,
		})
	end
	return {
		rows = rows,
		any = any,
		emptyLine = if any then nil else LockerBookView.IDENTITY_EMPTY,
		shopLine = LockerBookView.IDENTITY_SHOP_LINE,
	}
end

export type IdentityEquipRequest = { slot: string, itemId: string? }

-- The `store.equip` payload for a profile slot: no monster (the server ignores it for profile
-- slots). A nil item clears the slot (UNEQUIP).
function LockerBookView.identityEquipRequest(slot: string, itemId: string?): IdentityEquipRequest
	return { slot = slot, itemId = itemId }
end

-- EQUIP or UNEQUIP for an item: unequip when it is the worn one.
function LockerBookView.identityAction(item: IdentityItem): { label: string, itemId: string? }
	if item.active then
		return { label = "Unequip", itemId = nil }
	end
	return { label = "Equip", itemId = item.id }
end

export type EquipRequest = { slot: string, itemId: string?, monsterId: string }

-- The `store.equip` payload: the slot, the item (nil clears the slot) and the monster. The server
-- re-checks ownership, scope and slot.
function LockerBookView.equipRequest(monsterId: string, slot: string, itemId: string?): EquipRequest
	return { slot = slot, itemId = itemId, monsterId = monsterId }
end

-- The state line of the hero: EQUIPPED, OWNED or the lock line. `inRound` is the player's own
-- round holding the pick (the server refuses an equip then).
export type State = { text: string, canEquip: boolean, tone: "equipped" | "owned" | "locked" }

function LockerBookView.state(
	owned: boolean,
	equipped: boolean,
	inRound: boolean,
	lockLine: string?
): State
	if not owned then
		return { text = lockLine or "Locked", canEquip = false, tone = "locked" }
	elseif equipped then
		return { text = "Equipped", canEquip = false, tone = "equipped" }
	elseif inRound then
		return { text = "Set for this game. Change it after.", canEquip = false, tone = "owned" }
	end
	return { text = "Owned", canEquip = true, tone = "owned" }
end

return table.freeze(LockerBookView)
