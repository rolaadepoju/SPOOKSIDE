--!strict
-- Monster select (docs/ui/FINAL_PASS_V1_1.md §4, MONSTER-SELECT-final): the hero monster
-- dominates, one paper attack card, a rail of doorway cards, a big READY. Each monster has exactly
-- one attack (its catalog starter attack), so there is no attack selector. The rail pages beyond
-- eight monsters, so 12 or 20+ fit the same layout. Pure: built from the catalogs and the player's
-- published roster; the server validates the pick (RequestLoadout) and READY (ReadyUp).
--
-- Selection semantics (docs/ui/runtime-validation/RUNTIME_UI_V1.md §2). HOVER IS NOT SELECTION.
-- FOCUS IS NOT SELECTION. Three separate things, one state machine (`Selection`):
--
--   preview     what the hero shows: mouse hover, controller focus (and LB / RB browsing). It never
--               reaches the server and is never saved; when the pointer or focus leaves a card the
--               hero returns to the selection.
--   selected    the pending pick: a click, A, or a tap (touch has no hover). Only an owned monster
--               can be selected. Hovering or focusing another card afterwards changes the preview,
--               never the selection.
--   committed   READY: the server commits the selected monster for THIS round and makes it the
--               player's preferred (Locker-equipped) monster. READY is the confirmation; there is
--               no "are you sure". After READY the selection is fixed.
--
-- Unowned monsters (Meta/MonsterRoster) can be previewed, never selected; the server refuses
-- them too. Rapid check (spec): hover Werewolf, hover Witch, hover Ghost, CLICK Skeleton, hover
-- Witch, READY → Skeleton.

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)

local MonsterSelectView = {}

MonsterSelectView.PER_PAGE = 8 -- rail cards per page (page dots only beyond this)
MonsterSelectView.PER_PAGE_COMPACT = 4 -- phones in landscape

export type AttackCard = {
	id: string,
	name: string,
	line: string,
	carrierTag: string?, -- what it does to the pumpkin, from the runtime carrier rule
}

export type Hero = {
	id: string,
	name: string, -- display serif, upper case by the component
	epithet: string,
	attack: AttackCard?,
}

-- The selection state. `owned` is nil until the player's roster has arrived (the server still
-- validates every pick, so nothing is locked on a guess).
export type Selection = {
	owned: { [string]: boolean }?,
	preview: string?,
	selected: string?,
	committed: string?,
	readied: boolean,
}

export type RailEntry = {
	id: string,
	name: string,
	shown: boolean, -- in the hero right now (the preview, else the selection)
	selected: boolean, -- the pending pick
	committed: boolean, -- READY confirmed it
	owned: boolean,
	lockLine: string?, -- a locked monster: when it unlocks ("Unlocks at Level 2")
	page: number,
}

-- What the hero tells the player about the monster it shows.
export type HeroTag = { text: string, tone: "selected" | "preview" | "locked" | "ready" }

-- The carrier rule as one short tag (AttackCatalog.CarrierRule). "normal" needs none.
local CARRIER_TAGS: { [string]: string } = {
	variant = "Weaker while carrying",
	dropsPumpkin = "Drops the pumpkin",
	blocked = "Can't use while carrying",
}

-- The one attack card for a monster: its canonical starter attack.
function MonsterSelectView.attack(monsterId: string): AttackCard?
	local monster = MonsterCatalog.get(monsterId)
	local attack = monster and monster.starterAttack and AttackCatalog.get(monster.starterAttack)
	if not attack then
		return nil
	end
	return {
		id = attack.id,
		name = attack.displayName,
		line = attack.description,
		carrierTag = CARRIER_TAGS[attack.carrier],
	}
end

function MonsterSelectView.hero(monsterId: string): Hero?
	local monster = MonsterCatalog.get(monsterId)
	if not monster then
		return nil
	end
	return {
		id = monster.id,
		name = monster.displayName,
		epithet = monster.title,
		attack = MonsterSelectView.attack(monster.id),
	}
end

-- Selection -------------------------------------------------------------------------------------

function MonsterSelectView.isOwned(selection: Selection, monsterId: string): boolean
	local owned = selection.owned
	return MonsterCatalog.isPlayable(monsterId) and (owned == nil or owned[monsterId] == true)
end

local function firstOwned(selection: Selection): string?
	for _, def in MonsterCatalog.playable() do
		if MonsterSelectView.isOwned(selection, def.id) then
			return def.id
		end
	end
	return nil
end

-- A fresh select: the selection starts on the player's current monster (their body's, else the
-- saved one) when they own it, else on their first owned monster. Nothing is committed yet.
function MonsterSelectView.newSelection(owned: { [string]: boolean }?, current: string?): Selection
	local selection: Selection =
		{ owned = owned, preview = nil, selected = nil, committed = nil, readied = false }
	if current and MonsterSelectView.isOwned(selection, current) then
		selection.selected = current
	else
		selection.selected = firstOwned(selection)
	end
	return selection
end

-- The monster the hero shows: the preview, else the selection.
function MonsterSelectView.shown(selection: Selection): string?
	return selection.preview or selection.selected
end

-- Hover or controller focus on a card: the hero previews it (locked ones too). Never selects.
function MonsterSelectView.preview(selection: Selection, monsterId: string)
	if MonsterCatalog.isPlayable(monsterId) then
		selection.preview = monsterId
	end
end

-- The pointer or focus left `monsterId`'s card: the hero goes back to the selection.
function MonsterSelectView.endPreview(selection: Selection, monsterId: string?)
	if monsterId == nil or selection.preview == monsterId then
		selection.preview = nil
	end
end

-- A click, A or a tap: the pending pick. Refused, with nothing changed, for a locked monster or
-- once READY was pressed. Returns whether the selection changed and, if not, why.
function MonsterSelectView.select(selection: Selection, monsterId: string): (boolean, string?)
	if selection.readied then
		return false, "readied"
	elseif not MonsterCatalog.isPlayable(monsterId) then
		return false, "unknown"
	elseif not MonsterSelectView.isOwned(selection, monsterId) then
		return false, "locked"
	end
	local changed = selection.selected ~= monsterId
	selection.selected = monsterId
	selection.preview = nil
	return changed, if changed then nil else "same"
end

-- What READY commits: the selected monster (never the preview). Nil when nothing is selectable
-- (the server then keeps the player's saved monster).
function MonsterSelectView.ready(selection: Selection): string?
	return if selection.readied then selection.committed else selection.selected
end

-- The server accepted READY for `monsterId`: committed for this round, the selection is fixed.
function MonsterSelectView.confirm(selection: Selection, monsterId: string?)
	selection.readied = true
	selection.committed = monsterId or selection.selected
	selection.selected = selection.committed
	selection.preview = nil
end

-- The player's roster changed (a monster unlocked, or it first arrived). A selection that is no
-- longer allowed falls back to the first owned monster.
function MonsterSelectView.setOwned(selection: Selection, owned: { [string]: boolean }?)
	selection.owned = owned
	local selected = selection.selected
	if
		not selection.readied
		and (selected == nil or not MonsterSelectView.isOwned(selection, selected))
	then
		selection.selected = firstOwned(selection)
	end
end

-- The tag above the hero's name: the selection, a preview, a locked monster, or READY.
function MonsterSelectView.heroTag(selection: Selection, lockLine: string?): HeroTag?
	local shown = MonsterSelectView.shown(selection)
	if not shown then
		return nil
	end
	if not MonsterSelectView.isOwned(selection, shown) then
		return { text = lockLine or "Locked", tone = "locked" }
	elseif selection.readied and shown == selection.committed then
		return { text = "Ready", tone = "ready" }
	elseif shown == selection.selected then
		return { text = "Selected", tone = "selected" }
	end
	return { text = "Preview", tone = "preview" }
end

-- The line under READY: whose READY it is ("Skeleton selected").
function MonsterSelectView.readyCaption(selection: Selection): string?
	if selection.readied then
		return "Waiting for the others"
	end
	local def = selection.selected and MonsterCatalog.get(selection.selected)
	return if def then def.displayName .. " selected" else nil
end

-- The rail ---------------------------------------------------------------------------------------

-- Every playable monster in catalog order, paged, with its selection state and, when locked, the
-- line saying when it unlocks (`lines`, from the roster: RosterView.lines).
function MonsterSelectView.rail(
	selection: Selection,
	perPage: number?,
	lines: { [string]: string }?
): { RailEntry }
	local size = perPage or MonsterSelectView.PER_PAGE
	local shown = MonsterSelectView.shown(selection)
	local entries = {}
	for index, def in MonsterCatalog.playable() do
		local owned = MonsterSelectView.isOwned(selection, def.id)
		table.insert(entries, {
			id = def.id,
			name = def.displayName,
			shown = def.id == shown,
			selected = def.id == selection.selected,
			committed = selection.readied and def.id == selection.committed,
			owned = owned,
			lockLine = if owned then nil else (lines and lines[def.id]) or "Locked",
			page = (index - 1) // size + 1,
		})
	end
	return entries
end

function MonsterSelectView.pages(count: number, perPage: number?): number
	return math.max(1, math.ceil(count / (perPage or MonsterSelectView.PER_PAGE)))
end

-- The rail neighbour of `current` (LB/RB browsing, arrows): wraps around the whole roster. It moves
-- the preview (and controller focus), never the selection.
function MonsterSelectView.step(current: string?, delta: number): string?
	local list = MonsterCatalog.playable()
	if #list == 0 then
		return nil
	end
	local at = 1
	for index, def in list do
		if def.id == current then
			at = index
		end
	end
	return list[((at - 1 + delta) % #list) + 1].id
end

-- The header line: the server's timer and Ready count ("0:14 · 8/12 ready").
function MonsterSelectView.readyLine(ready: any, present: any): string?
	if typeof(ready) == "number" and typeof(present) == "number" and present > 0 then
		return string.format("%d/%d ready", ready, present)
	end
	return nil
end

return table.freeze(MonsterSelectView)
