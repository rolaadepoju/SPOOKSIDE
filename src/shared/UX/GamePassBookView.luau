--!strict
-- The Passes book (Screens/Hub/PassesBook): the words and states for the Game Passes, pure and
-- headless-tested. Built only from the Hub view's `passes` section (Entitlements/GamePassView,
-- server-built); nothing is invented here.
--
--   * a pass for sale shows GET; Roblox's own prompt shows the real price (the book never prints
--     a Robux number, so it can never disagree with Creator Hub);
--   * a pass with no Game Pass id in this universe is HIDDEN (never a "coming soon" tag, never a
--     dead button), unless the player already owns it;
--   * an owned pass says OWNED and keeps its benefits listed;
--   * every pass says what it is NOT: it never changes a match, Ranked, Capture, monsters or crates.
--
-- Presets and the showcase read the same section: slots up to the player's limit, plus the locked
-- rest as one calm line naming the pass that opens them.

local GamePassBookView = {}

GamePassBookView.TITLE = "Passes"
GamePassBookView.KICKER = "Support Spookside"
GamePassBookView.PROMISE =
	"Passes are looks and conveniences. They never change a match, Ranked, Capture, monsters or crates."
GamePassBookView.EMPTY = "No passes are on sale right now."
GamePassBookView.LOADING = "Reading your passes..."
GamePassBookView.GET = "Get"
GamePassBookView.OWNED = "Owned"
GamePassBookView.WAITING = "Checking..."

export type Row = {
	id: string,
	name: string,
	description: string,
	benefits: { string },
	owned: boolean,
	canGet: boolean, -- a prompt may open (for sale here, not owned)
	button: string, -- GET / OWNED
	stamp: string?, -- OWNED
}

export type Book = {
	rows: { Row },
	promise: string,
	empty: string?, -- said when nothing is for sale and nothing is owned
	loading: boolean,
}

local function passesOf(state: any): any
	if typeof(state) ~= "table" or typeof(state.passes) ~= "table" then
		return nil
	end
	return state.passes
end

-- Whether the server's passes section has arrived.
function GamePassBookView.available(state: any): boolean
	return passesOf(state) ~= nil
end

-- The book. `waiting`: a purchase prompt just closed and the server has not confirmed yet.
function GamePassBookView.build(state: any, waiting: boolean?): Book
	local passes = passesOf(state)
	if not passes or typeof(passes.passes) ~= "table" then
		return { rows = {}, promise = GamePassBookView.PROMISE, empty = nil, loading = true }
	end
	local rows: { Row } = {}
	for _, entry in passes.passes do
		if typeof(entry) ~= "table" then
			continue
		end
		local owned: boolean = entry.owned == true
		local forSale = entry.forSale == true
		if not (owned or forSale) then
			continue -- hidden: not for sale in this universe, and not owned
		end
		local canGet = forSale
			and not owned
			and typeof(entry.gamePassId) == "number"
			and entry.gamePassId > 0
		local row: Row = {
			id = tostring(entry.id),
			name = tostring(entry.name),
			description = tostring(entry.description),
			benefits = if typeof(entry.benefits) == "table" then entry.benefits else {},
			owned = owned :: boolean,
			canGet = canGet and waiting ~= true,
			button = if owned
				then GamePassBookView.OWNED
				elseif waiting then GamePassBookView.WAITING
				else GamePassBookView.GET,
			stamp = if owned then GamePassBookView.OWNED else nil,
		}
		table.insert(rows, row)
	end
	return {
		rows = rows,
		promise = GamePassBookView.PROMISE,
		empty = if #rows == 0 then GamePassBookView.EMPTY else nil,
		loading = false,
	}
end

-- ---- presets -----------------------------------------------------------------------------------

export type PresetChip = {
	index: number,
	label: string, -- "1" .. "8"
	saved: boolean,
	locked: boolean,
	detail: string, -- "Vampire" / "Empty"
}

export type Presets = { chips: { PresetChip }, lockedLine: string? }

GamePassBookView.WARDROBE_LINE = "Wardrobe+ adds five more saved outfits."
GamePassBookView.PRESETS_NOTE =
	"An outfit keeps one monster's skin and emotes, and your profile pieces."

-- The preset chips to draw: every slot up to the player's limit, and a single line for the locked
-- rest (never five greyed chips). `monsterName` names a saved preset's monster.
function GamePassBookView.presets(state: any, monsterName: ((string) -> string)?): Presets
	local passes = passesOf(state)
	local chips: { PresetChip } = {}
	local lockedCount = 0
	if passes and typeof(passes.presets) == "table" then
		for _, slot in passes.presets do
			if typeof(slot) ~= "table" then
				continue
			end
			if slot.locked == true then
				lockedCount += 1
				continue
			end
			local saved = slot.saved == true
			local monster = if typeof(slot.monster) == "string" then slot.monster else nil
			table.insert(chips, {
				index = slot.index,
				label = tostring(slot.index),
				saved = saved,
				locked = false,
				detail = if saved and monster
					then (if monsterName then monsterName(monster) else monster)
					else "Empty",
			})
		end
	end
	return {
		chips = chips,
		lockedLine = if lockedCount > 0 then GamePassBookView.WARDROBE_LINE else nil,
	}
end

-- ---- showcase ----------------------------------------------------------------------------------

export type Showcase = {
	slots: number, -- how many the player may show
	entries: { any },
	free: number,
	lockedLine: string?,
}

GamePassBookView.SHOWCASE_LINE = "Show favourite cosmetics, badges and mastered monsters."
GamePassBookView.SHOWCASE_PLUS_LINE = "Showcase+ adds three more showcase slots."

function GamePassBookView.showcase(state: any): Showcase
	local passes = passesOf(state)
	local show = if passes and typeof(passes.showcase) == "table" then passes.showcase else nil
	local slots = if show and typeof(show.slots) == "number" then show.slots else 3
	local entries = if show and typeof(show.entries) == "table" then show.entries else {}
	local base = if passes
			and typeof(passes.base) == "table"
			and typeof(passes.base.showcase) == "number"
		then passes.base.showcase
		else 3
	return {
		slots = slots,
		entries = entries,
		free = math.max(0, slots - #entries),
		lockedLine = if slots <= base then GamePassBookView.SHOWCASE_PLUS_LINE else nil,
	}
end

-- The words a showcase name is told apart by when two pieces share it (the Night Patron title and
-- nameplate are both "Night Patron").
local KIND_WORDS: { [string]: string } = {
	badge = "badge",
	title = "title",
	nameplate = "nameplate",
	banner = "banner",
	skin = "skin",
	emote = "emote",
	monster = "monster",
}

-- The labels for `list` ({ name, kind }): a name used by more than one piece gets its kind,
-- "Night Patron (title)"; a unique name stays as it is. Pure, same order as `list`.
function GamePassBookView.distinctNames(list: { { name: string, kind: string? } }): { string }
	local seen: { [string]: number } = {}
	for _, entry in list do
		seen[entry.name] = (seen[entry.name] or 0) + 1
	end
	local out: { string } = {}
	for _, entry in list do
		local word = if entry.kind then KIND_WORDS[entry.kind] else nil
		if seen[entry.name] > 1 and word then
			table.insert(out, entry.name .. " (" .. word .. ")")
		else
			table.insert(out, entry.name)
		end
	end
	return out
end

-- The kind a showcase entry from the server's view is told apart by: its cosmetic kind, or monster.
function GamePassBookView.entryKind(entry: any): string?
	if entry.kind == "monster" then
		return "monster"
	end
	return if typeof(entry.cosmeticKind) == "string" then entry.cosmeticKind else nil
end

-- The request form of a showcase entry from the server's view ({ kind, id }).
function GamePassBookView.entryKey(entry: any): string
	return (if entry.kind == "monster" then "m:" else "c:") .. tostring(entry.id)
end

-- The showcase list after adding or removing `entry` ("c:<id>" / "m:<id>"), capped at `slots`;
-- nil when it would not fit (the caller says why). Pure helper for the picker.
function GamePassBookView.toggled(current: { string }, entry: string, slots: number): { string }?
	local out: { string } = {}
	local found = false
	for _, existing in current do
		if existing == entry then
			found = true
		else
			table.insert(out, existing)
		end
	end
	if found then
		return out
	end
	if #out >= slots then
		return nil
	end
	table.insert(out, entry)
	return out
end

-- The toast after WEAR (`preset.apply`): an outfit lives on the monster it was saved for, and a
-- preset never switches the worn monster (Meta/LoadoutPresets), so when that is not the monster
-- being worn the toast says where the outfit went instead of claiming it is on show.
function GamePassBookView.appliedToast(
	data: any,
	wornMonster: string?,
	nameOf: (string) -> string
): ("success" | "warning", string)
	local skipped = if typeof(data) == "table" then tonumber(data.skipped) or 0 else 0
	local monster = if typeof(data) == "table" and typeof(data.monster) == "string"
		then data.monster
		else nil
	if monster and wornMonster and monster ~= wornMonster then
		local name = nameOf(monster)
		return "warning", string.format("Set on your %s. Wear the %s to show it.", name, name)
	end
	if skipped > 0 then
		return "warning", "Worn, except pieces you no longer have"
	end
	return "success", "Outfit worn"
end

return table.freeze(GamePassBookView)
