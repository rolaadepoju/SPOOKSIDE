--!strict
-- The Curiosity Shop's PATRON shelf (the permanent Game Passes shown as objects on the Patron
-- plinth): the pure words and states behind Screens/Hub/ShopPassShelf. Nothing here touches the
-- engine. Built only from the Hub view's `passes` section (Entitlements/GamePassView, server-built).
--
--   * each pass is a large preview of its props (UX/ShopMerchView.passProps), its description (what
--     it is, looks and convenience only: nothing here may promise power), an entitlement status
--     (OWNED, or GET through the existing prompt flow) and a BENEFIT PREVIEW:
--       Night Patron     its four profile pieces (title, nameplate, frame, seal), drawn by the
--                        identity display with the player's own name
--       Wardrobe+        saved outfits, 3 -> 8
--       Emote Wheel+     emote wheel slots, 4 -> 6 (the base wheel stays fully useful)
--       Showcase+        profile shelf slots, 3 -> 6
--   * a pass with no Game Pass id in this universe is HIDDEN (never "coming soon", never a dead
--     button) unless the player already owns it; an owned pass says OWNED and offers no prompt;
--   * the ticket carries no Robux number: Roblox's own prompt shows the real price, so the shelf can
--     never disagree with Creator Hub.

local GamePassCatalog = require(script.Parent.Parent.Catalog.GamePassCatalog)
local GamePassEntitlements = require(script.Parent.Parent.Entitlements.GamePassEntitlements)
local GamePassBookView = require(script.Parent.GamePassBookView)
local ShopMerchView = require(script.Parent.ShopMerchView)

local ShopPassShelfView = {}

ShopPassShelfView.LABEL = "Patron"
ShopPassShelfView.KICKER = "PERMANENT PASS"
ShopPassShelfView.PROMISE = GamePassBookView.PROMISE
ShopPassShelfView.MODE_PASS = "THE PASS"
ShopPassShelfView.MODE_BENEFIT = "WHAT YOU GET"
ShopPassShelfView.OWNED_STAMP = "OWNED"
ShopPassShelfView.GET = "GET"
ShopPassShelfView.WAITING = "WAITING"
ShopPassShelfView.OWNED = "OWNED"
ShopPassShelfView.LOADING = "Reading your passes..."
ShopPassShelfView.EMPTY_TITLE = "The Patron shelf is bare"
ShopPassShelfView.EMPTY_LINE = "Nothing is on sale here right now."

export type Mode = "pass" | "benefit"

export type Chip = { index: number, extra: boolean } -- one slot; `extra`: opened by the pass

export type Benefit = {
	kind: "identity" | "slots",
	title: string, -- WHAT YOU GET
	caption: string, -- one plain line
	itemIds: { string }, -- identity: the profile pieces
	from: number, -- slots: the base count everyone has
	to: number, -- slots: the count with the pass
	unit: string, -- "saved outfits", "emote slots", "showcase slots"
	chips: { Chip }, -- slots: `to` chips, the last `to - from` marked extra
}

export type Entry = {
	id: string,
	name: string,
	kicker: string,
	description: string,
	benefits: { string },
	owned: boolean,
	canGet: boolean, -- a prompt may open (for sale here, not owned)
	stamp: string?,
	status: string, -- the entitlement in words
	benefit: Benefit,
}

export type View = { entries: { Entry }, loading: boolean }

local function passesOf(state: any): any
	if typeof(state) ~= "table" or typeof(state.passes) ~= "table" then
		return nil
	end
	return state.passes
end

local UNIT: { [string]: { unit: string, key: string, line: string } } = {
	wardrobe_plus = {
		unit = "saved outfits",
		key = "presets",
		line = "Put a monster's saved skin, emotes and profile pieces back in one tap.",
	},
	emote_wheel_plus = {
		unit = "emote slots",
		key = "emoteSlots",
		line = "Your base wheel keeps working exactly as it is; two more places are added.",
	},
	showcase_plus = {
		unit = "showcase slots",
		key = "showcase",
		line = "Show favourite cosmetics, badges and mastered monsters.",
	},
}

local EFFECT_KEY: { [string]: string } = {
	presets = "presetSlots",
	emoteSlots = "emoteSlots",
	showcase = "showcaseSlots",
}

local function benefitOf(pass: GamePassCatalog.Pass, base: GamePassEntitlements.Limits): Benefit
	local items = pass.effects.identityItems
	if items and #items > 0 then
		return {
			kind = "identity",
			title = ShopPassShelfView.MODE_BENEFIT,
			caption = "Four profile pieces, yours while you own the pass. Looks only.",
			itemIds = table.clone(items),
			from = 0,
			to = #items,
			unit = "profile pieces",
			chips = {},
		}
	end
	local info = UNIT[pass.id]
	local from = if info then (base :: any)[info.key] else 0
	local to = if info then (pass.effects :: any)[EFFECT_KEY[info.key]] or from else from
	local chips: { Chip } = {}
	for index = 1, to do
		table.insert(chips, { index = index, extra = index > from })
	end
	return {
		kind = "slots",
		title = ShopPassShelfView.MODE_BENEFIT,
		caption = if info then info.line else "",
		itemIds = {},
		from = from,
		to = to,
		unit = if info then info.unit else "slots",
		chips = chips,
	}
end

-- Whether the server's passes section has arrived.
function ShopPassShelfView.available(state: any): boolean
	return passesOf(state) ~= nil
end

-- The shelf. `waiting`: a purchase prompt just closed and the server has not confirmed yet.
function ShopPassShelfView.build(state: any, waiting: boolean?): View
	local passes = passesOf(state)
	if not passes or typeof(passes.passes) ~= "table" then
		return { entries = {}, loading = true }
	end
	local base: GamePassEntitlements.Limits = GamePassEntitlements.BASE
	if typeof(passes.base) == "table" then
		base = {
			presets = if typeof(passes.base.presets) == "number"
				then passes.base.presets
				else base.presets,
			emoteSlots = if typeof(passes.base.emoteSlots) == "number"
				then passes.base.emoteSlots
				else base.emoteSlots,
			showcase = if typeof(passes.base.showcase) == "number"
				then passes.base.showcase
				else base.showcase,
		}
	end
	local entries: { Entry } = {}
	for _, raw in passes.passes do
		if typeof(raw) ~= "table" or typeof(raw.id) ~= "string" then
			continue
		end
		local pass = GamePassCatalog.get(raw.id)
		if not pass then
			continue -- a pass this client does not know is never drawn
		end
		local owned: boolean = raw.owned == true
		local forSale = raw.forSale == true
		if not (owned or forSale) then
			continue
		end
		local canGet = forSale
			and not owned
			and typeof(raw.gamePassId) == "number"
			and raw.gamePassId > 0
			and waiting ~= true
		local entry: Entry = {
			id = pass.id,
			name = pass.displayName,
			kicker = ShopPassShelfView.KICKER,
			description = pass.description,
			benefits = table.clone(pass.benefits),
			owned = owned,
			canGet = canGet,
			stamp = if owned then ShopPassShelfView.OWNED_STAMP else nil,
			status = if owned
				then "You own this pass."
				elseif waiting then "Checking with Roblox..."
				else "Not owned yet.",
			benefit = benefitOf(pass, base),
		}
		table.insert(entries, entry)
	end
	return { entries = entries, loading = false }
end

function ShopPassShelfView.find(view: View, id: string?): Entry?
	for _, entry in view.entries do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- The chosen entry: `id` when listed, else the first.
function ShopPassShelfView.selected(view: View, id: string?): Entry?
	return ShopPassShelfView.find(view, id) or view.entries[1]
end

-- The next index (wraps both ways).
function ShopPassShelfView.step(index: number, direction: number, count: number): number
	if count <= 0 then
		return 1
	end
	return ((index - 1 + direction) % count) + 1
end

function ShopPassShelfView.indexOf(view: View, id: string?): number
	for index, entry in view.entries do
		if entry.id == id then
			return index
		end
	end
	return 1
end

function ShopPassShelfView.countText(index: number, count: number): string
	return string.format("%d OF %d", index, count)
end

export type Ticket = {
	label: string, -- GET | WAITING | OWNED
	enabled: boolean, -- a press may open the prompt
	owned: boolean,
}

-- The ticket of an entry. An owned pass is a stamp, never a button; a pass with no id here has no
-- ticket at all (it is not listed unless owned, see `build`).
function ShopPassShelfView.ticket(entry: Entry, waiting: boolean): Ticket
	if entry.owned then
		return { label = ShopPassShelfView.OWNED, enabled = false, owned = true }
	end
	return {
		label = if waiting then ShopPassShelfView.WAITING else ShopPassShelfView.GET,
		enabled = entry.canGet and not waiting,
		owned = false,
	}
end

-- The comparison line of a slots benefit: "3 -> 8 saved outfits".
function ShopPassShelfView.compare(benefit: Benefit): string
	if benefit.kind ~= "slots" then
		return string.format("%d %s", benefit.to, benefit.unit)
	end
	return string.format("%d \u{2192} %d %s", benefit.from, benefit.to, benefit.unit)
end

-- The words the displays use in a mode.
function ShopPassShelfView.modeLabel(mode: Mode): string
	return if mode == "benefit" then ShopPassShelfView.MODE_BENEFIT else ShopPassShelfView.MODE_PASS
end

-- The pieces staged for a pass on the plinth (UX/ShopMerchView).
function ShopPassShelfView.props(entry: Entry): { ShopMerchView.PassProp }
	return ShopMerchView.passProps(entry.id)
end

return table.freeze(ShopPassShelfView)
