--!strict
-- Monster select (docs/ui/FINAL_PASS_V1_1.md §4, MONSTER-SELECT-final, hero picker v2): the hero
-- monster dominates (a live 3D figure), one paper ability card, the WHOLE roster at once and a big
-- READY. Each monster has exactly one attack (its catalog starter attack), so there is no attack
-- selector. THE ROSTER NEVER PAGES: all ten launch monsters are visible together (a 5 + 5 grid, or
-- one touch-scrolling strip on a short canvas) and controller focus runs through them continuously
-- (`neighbor`: left and right wrap the whole roster, row to row). Pure: built from the catalogs and
-- the player's published roster; the server validates the pick (RequestLoadout) and READY (ReadyUp).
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
-- `dispatch` is the one door the screen's input goes through: it names what each input does to the
-- state and which server intent (if any) it asks for. Only a click / A / tap asks to pick and only
-- READY asks to commit; hover and focus never produce an intent.
--
-- Unowned monsters (Meta/MonsterRoster) can be previewed, never selected; the server refuses
-- them too. A locked Coin monster carries its price (600 Coins) and, where the Hub is reachable,
-- the Shop action. Rapid check (spec): hover Werewolf, hover Witch, hover Ghost, CLICK Skeleton,
-- hover Witch, READY → Skeleton.

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local CaptureRoles = require(script.Parent.CaptureRoles)
local RosterView = require(script.Parent.RosterView)
local UiLayout = require(script.Parent.UiLayout)

local MonsterSelectView = {}

export type Rect = UiLayout.Rect

export type AttackCard = {
	id: string,
	name: string,
	line: string, -- the full catalog description
	short: string, -- the one-line explanation shown on the hero's ability card
	carrierTag: string?, -- what it does to the pumpkin, from the runtime carrier rule
}

export type Hero = {
	id: string,
	name: string, -- display serif, upper case by the component
	epithet: string,
	subtitle: string, -- the personality line under the epithet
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
	index: number, -- 1-based place in the roster (catalog order)
	shown: boolean, -- in the hero right now (the preview, else the selection)
	selected: boolean, -- the pending pick
	committed: boolean, -- READY confirmed it
	owned: boolean,
	lock: RosterView.LockInfo?, -- a locked monster: when it unlocks, its price, the Shop action
	lockLine: string?, -- the same, as the line on the card's veil ("600 Coins", "Unlocks at Level 2")
}

-- What the hero tells the player about the monster it shows.
export type HeroTag = { text: string, tone: "selected" | "preview" | "locked" | "ready" }

-- The personality line under the epithet: short, in the game's own voice. Presentation copy, owned
-- here so Monster Select and the Locker say the same thing. A monster without an entry shows none.
local SUBTITLES: { [string]: string } = {
	werewolf = "Loud, loyal, and first through every door.",
	witch = "Polite, right up until the hat starts to hum.",
	ghost = "Sweet as taffy. Gone before you blink.",
	skeleton = "Rattles loudest right before the fight.",
	vampire = "Impeccably dressed. Impossible to pin down.",
	mummy = "Patient, tangled, and a little unraveled.",
	patchwork = "Stitched together and not about to come apart.",
	slime = "Cheerful, sticky, and into everything.",
	scarecrow = "Stands very still. Then the crows arrive.",
	gargoyle = "Grumpy on the rooftop, worse on the way down.",
}

-- The one-line ability explanation for the hero's card (the catalog description is the fallback).
local ABILITY_LINES: { [string]: string } = {
	pounce = "Crouch, then lunge for one heavy hit.",
	hex_gust = "A cone of wind that shoves rivals away.",
	phase_glide = "Glide through light hits. The fuse burns faster.",
	rattle_apart = "Fall to pieces, shrug off hits, snap back with a shove.",
	bat_burst = "Vault over the crowd in a bat arc.",
	tangle_wrap = "Fling a bandage that snags and slows.",
	static_slam = "Slam the ground. Up close it knocks rivals flat.",
	sludge_slide = "Slide low and leave a sticky trail.",
	crow_scatter = "Send a flock that slows everyone it settles on.",
	stone_drop = "Leap, steer, then drop on your rivals.",
}

MonsterSelectView.SUBTITLES = table.freeze(SUBTITLES)
MonsterSelectView.ABILITY_LINES = table.freeze(ABILITY_LINES)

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
		short = ABILITY_LINES[attack.id] or attack.description,
		carrierTag = CARRIER_TAGS[attack.carrier],
	}
end

-- How the monster plays in Capture the Pumpkin (UX/CaptureRoles); nil when it has no phrase.
function MonsterSelectView.captureHint(monsterId: string): string?
	return CaptureRoles.hint(monsterId)
end

function MonsterSelectView.subtitle(monsterId: string): string
	return SUBTITLES[monsterId] or ""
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
		subtitle = MonsterSelectView.subtitle(monster.id),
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

-- One input, one meaning (the screen wires every control through this):
--   hover / focus   preview the monster (the hero only)       → no intent
--   leave / blur    the hero goes back to the selection        → no intent
--   click / tap / A pick the monster (owned only)              → "pick" when the selection changed
--   ready           commit the selection                       → "ready"
-- A refused input says why (`refusal`: "locked", "readied", "unknown"). A locked monster that is
-- tapped or clicked is previewed (touch has no hover, and the hero then shows its price).
export type Input = "hover" | "focus" | "leave" | "blur" | "click" | "ready"
export type Effect = {
	intent: ("pick" | "ready")?, -- the server intent to send, if any
	monster: string?, -- the monster it names
	refusal: string?,
}

function MonsterSelectView.dispatch(selection: Selection, input: Input, monsterId: string?): Effect
	if input == "hover" or input == "focus" then
		if monsterId then
			MonsterSelectView.preview(selection, monsterId)
		end
		return {}
	elseif input == "leave" or input == "blur" then
		MonsterSelectView.endPreview(selection, monsterId)
		return {}
	elseif input == "click" then
		if not monsterId then
			return { refusal = "unknown" }
		end
		local changed, why = MonsterSelectView.select(selection, monsterId)
		if why == "locked" then
			MonsterSelectView.preview(selection, monsterId)
			return { refusal = why, monster = monsterId }
		elseif changed then
			return { intent = "pick", monster = monsterId }
		end
		return { refusal = why, monster = monsterId }
	end
	-- ready: the pick, never the preview. Nothing is selectable → the server keeps the saved one.
	return { intent = "ready", monster = MonsterSelectView.ready(selection) }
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

-- What the hero's detail row says about the shown monster, below its ability card: the equipped
-- skin and ownership for a monster the player owns, the price and the Shop door (or the Hub hint)
-- for a locked one.
export type Detail = {
	kind: "owned" | "locked",
	skinLine: string?, -- "Skin · Default", owned monsters
	ownedLine: string?, -- "Owned"
	priceText: string?, -- "600 Coins", locked Coin monsters
	lockLine: string?, -- "Unlocks at Level 3" / "600 Coins"
	shop: boolean, -- show the UNLOCK IN SHOP action
	shopText: string?,
	hint: string?, -- "Unlock in the Shop at the Hub" where the Hub is not reachable
}

function MonsterSelectView.detail(
	selection: Selection,
	monsterId: string,
	lock: RosterView.LockInfo?,
	skinName: string?
): Detail
	if MonsterSelectView.isOwned(selection, monsterId) then
		return {
			kind = "owned",
			-- Unknown (a Match place does not publish the wardrobe): no skin line, never a guess.
			skinLine = if skinName then "Skin · " .. skinName else nil,
			ownedLine = "Owned",
			shop = false,
		}
	end
	local info = lock or RosterView.lockInfo(nil, monsterId, false)
	return {
		kind = "locked",
		priceText = info.priceText,
		lockLine = info.line,
		shop = info.shop,
		shopText = info.shopText,
		hint = info.hint,
	}
end

-- Hero clips --------------------------------------------------------------------------------------

-- Which of a presentation profile's clips plays for each hero moment (Presentation/Monsters/*
-- `clips`): the SELECT sting when a monster is previewed, the READY clip on READY, the result pose
-- (the victory clip, else the Top Keepers pose) in the Locker. A monster whose profile has no such
-- clip simply keeps its idle: nothing is invented.
export type ClipRole = "idle" | "select" | "ready" | "result"
MonsterSelectView.CLIP_ROLES = table.freeze({
	idle = table.freeze({ "idle" }),
	select = table.freeze({ "select" }),
	ready = table.freeze({ "ready" }),
	result = table.freeze({ "victory", "topKeepers" }),
})

-- The animation id for `role` in a profile's clip table, or nil (never an empty id).
function MonsterSelectView.clipFor(clips: { [string]: string }?, role: ClipRole): string?
	if not clips then
		return nil
	end
	for _, name in MonsterSelectView.CLIP_ROLES[role] do
		local id = clips[name]
		if typeof(id) == "string" and id ~= "" then
			return id
		end
	end
	return nil
end

-- The roster ------------------------------------------------------------------------------------

-- Every playable monster in catalog order with its selection state and, when locked, what it takes
-- to open it (`locks`: RosterView.lockInfos). One list, no pages.
function MonsterSelectView.rail(
	selection: Selection,
	locks: { [string]: RosterView.LockInfo }?
): { RailEntry }
	local shown = MonsterSelectView.shown(selection)
	local entries = {}
	for index, def in MonsterCatalog.playable() do
		local owned = MonsterSelectView.isOwned(selection, def.id)
		local lock = if owned then nil else (locks and locks[def.id]) or nil
		table.insert(entries, {
			id = def.id,
			name = def.displayName,
			index = index,
			shown = def.id == shown,
			selected = def.id == selection.selected,
			committed = selection.readied and def.id == selection.committed,
			owned = owned,
			lock = lock,
			lockLine = if owned
				then nil
				else (if lock then lock.line else RosterView.lockInfo(nil, def.id, false).line),
		})
	end
	return entries
end

-- The ids in roster order (the focus order).
function MonsterSelectView.order(): { string }
	local ids = {}
	for _, def in MonsterCatalog.playable() do
		table.insert(ids, def.id)
	end
	return ids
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

export type Direction = "left" | "right" | "up" | "down"

-- Where controller focus goes from `fromId` in a roster laid out `columns` wide: one continuous
-- roster, no dead ends. Left and right walk the roster in order and wrap (the end of row one
-- continues into row two, the last monster back to the first). Up and down move a row; at the
-- top or bottom edge they return nil so the screen can hand focus to its neighbour (the back
-- seal above, READY below). A short last row is reached from any card above it.
function MonsterSelectView.neighbor(fromId: string?, direction: Direction, columns: number): string?
	local ids = MonsterSelectView.order()
	local count = #ids
	if count == 0 then
		return nil
	end
	local at = if fromId then table.find(ids, fromId) or 1 else 1
	local cols = math.clamp(columns, 1, count)
	if direction == "left" then
		return ids[((at - 2) % count) + 1]
	elseif direction == "right" then
		return ids[(at % count) + 1]
	elseif direction == "up" then
		return if at - cols >= 1 then ids[at - cols] else nil
	end
	local rows = math.ceil(count / cols)
	local row = (at - 1) // cols + 1
	if at + cols <= count then
		return ids[at + cols]
	elseif row < rows then
		return ids[count] -- the short last row
	end
	return nil
end

-- Roster layout (pure geometry) -------------------------------------------------------------------

export type Roster = {
	mode: "grid" | "strip",
	columns: number,
	rows: number,
	cardW: number,
	cardH: number,
	gap: number,
	width: number, -- the cards' total width
	height: number,
	scroll: boolean, -- wider than its room: the strip scrolls sideways with a finger drag
	rects: { Rect }, -- one per monster, in roster order, relative to the roster's top-left
}

export type RosterOptions = {
	strip: boolean?, -- force one continuous strip (phones in landscape)
	gap: number?,
	minCardW: number?, -- narrower than this and a grid becomes a strip
	maxCardH: number?,
}

MonsterSelectView.CARD_RATIO = 0.69 -- the doorway card's width over height

-- Lays `count` doorway cards into a `w` × `h` room: two rows (5 + 5 for ten) when the cards stay
-- readable, else one strip that scrolls. Never pages: every card has a rect.
function MonsterSelectView.rosterLayout(
	w: number,
	h: number,
	count: number,
	o: RosterOptions?
): Roster
	local options: RosterOptions = o or {}
	local gap = options.gap or 12
	local ratio = MonsterSelectView.CARD_RATIO
	local minW = options.minCardW or 64
	local maxH = options.maxCardH or 186
	local n = math.max(count, 1)

	local function build(columns: number, rows: number, cardW: number, mode: "grid" | "strip")
		local cardH = cardW / ratio
		local rects: { Rect } = {}
		for index = 1, n do
			local col = (index - 1) % columns
			local row = (index - 1) // columns
			rects[index] = {
				x = col * (cardW + gap),
				y = row * (cardH + gap),
				w = cardW,
				h = cardH,
			}
		end
		local width = columns * cardW + (columns - 1) * gap
		return {
			mode = mode,
			columns = columns,
			rows = rows,
			cardW = cardW,
			cardH = cardH,
			gap = gap,
			width = width,
			height = rows * cardH + (rows - 1) * gap,
			scroll = mode == "strip" and width > w + 0.5,
			rects = rects,
		} :: Roster
	end

	local function strip(): Roster
		return build(n, 1, math.min(h, maxH) * ratio, "strip")
	end

	if options.strip then
		return strip()
	end
	local rows = if n <= 5 then 1 else 2
	local columns = math.ceil(n / rows)
	local fitW = (w - (columns - 1) * gap) / columns
	local fitH = ((h - (rows - 1) * gap) / rows) * ratio
	local cardW = math.min(fitW, fitH, maxH * ratio)
	if cardW < minW then
		return strip()
	end
	return build(columns, rows, cardW, "grid")
end

-- Screen layout -----------------------------------------------------------------------------------

export type Layout = {
	compact: boolean,
	back: Rect,
	title: Rect,
	timer: Rect,
	hero: Rect, -- the 3D stage
	info: Rect, -- tag, name, epithet, personality
	ability: Rect, -- the paper ability card
	meta: Rect, -- skin / ownership, or the price and the Shop door
	rosterBox: Rect, -- the roster's room (the strip scrolls inside it)
	roster: Roster,
	ready: Rect,
	caption: Rect,
}

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- Monster select's rects on a canvas (hero picker v2): the hero stage left, the monster's words,
-- ability card and meta row top right, the whole roster above READY (a 5 + 5 grid), or on a short
-- canvas one touch-scrolling strip left of READY. Back, title, timer and READY come from the shared
-- Monster Select anchors (UiLayout.monsterSelect).
function MonsterSelectView.layout(c: UiLayout.Canvas, count: number): Layout
	local base = UiLayout.monsterSelect(c, count)
	local mx, my = UiLayout.margins(c)
	local compact = base.compact
	local top = base.hero.y
	local ready = base.ready
	local heroW = if compact then math.min(c.w * 0.34, 520) else math.min(c.w * 0.46, 820)
	local hero = rect(mx, top, heroW, c.h - top - my)
	local rightX = hero.x + hero.w + (if compact then 16 else 24)
	local rightW = c.w - mx - rightX

	local roster: Roster
	local rosterBox: Rect
	if compact then
		-- One strip left of READY, bottom aligned: a finger drag scrolls it.
		local cardH = math.clamp(c.h * 0.26, 96, 170)
		local room = ready.x - 16 - rightX
		roster = MonsterSelectView.rosterLayout(room, cardH, count, { strip = true, gap = 10 })
		local y = c.h - my - cardH - 22
		rosterBox = rect(rightX, y, math.min(room, roster.width), cardH)
	else
		local bottom = ready.y - 14
		-- The roster takes at most 40% of the height, always leaving the words their room.
		local most = math.max(120, math.min(c.h * 0.4, bottom - top - 12 - 206))
		roster = MonsterSelectView.rosterLayout(rightW, most, count, { maxCardH = 178 })
		rosterBox =
			rect(rightX, bottom - roster.height, math.min(rightW, roster.width), roster.height)
	end

	local textTop = top
	local room = rosterBox.y - 12 - textTop
	-- The meta row can hold the Shop button: a touch target at its minimum on every device.
	local touchH = UiLayout.TOUCH_MIN / c.s + 2
	local info: Rect, ability: Rect, meta: Rect
	if compact then
		-- Short canvas: the ability card and the meta row share one row under the monster's words.
		local rowH = math.max(math.min(room * 0.34, 92), touchH, 60)
		local infoH = room - rowH - 12
		local abilityW = math.min(rightW * 0.6, 520)
		info = rect(rightX, textTop, rightW, infoH)
		ability = rect(rightX, info.y + infoH + 12, abilityW, rowH)
		meta = rect(ability.x + abilityW + 12, ability.y, rightW - abilityW - 12, rowH)
	else
		local abilityH = math.clamp(room * 0.3, 60, 104)
		local metaH = math.max(52, touchH)
		local infoH = math.max(room - abilityH - metaH - 24, 70)
		info = rect(rightX, textTop, rightW, infoH)
		ability = rect(rightX, info.y + infoH + 12, math.min(rightW, 600), abilityH)
		meta = rect(rightX, ability.y + abilityH + 12, math.min(rightW, 600), metaH)
	end
	return {
		compact = compact,
		back = base.back,
		title = base.title,
		timer = base.timer,
		hero = hero,
		info = info,
		ability = ability,
		meta = meta,
		rosterBox = rosterBox,
		roster = roster,
		ready = ready,
		caption = rect(ready.x, ready.y + ready.h + 2, ready.w, 20),
	}
end

-- The laid-out items, for UiLayout.problems (the specs check every validation device).
function MonsterSelectView.layoutItems(l: Layout, count: number): { UiLayout.Item }
	local items: { UiLayout.Item } = {
		{ name = "title", rect = l.title },
		{ name = "timer", rect = l.timer },
		{ name = "hero", rect = l.hero },
		{ name = "info", rect = l.info },
		{ name = "ability", rect = l.ability },
		{ name = "meta", rect = l.meta, touch = true },
		{ name = "ready", rect = l.ready, touch = true, minPoints = 56 },
	}
	if l.back.w > 0 then
		table.insert(items, { name = "back", rect = l.back, touch = true })
	end
	if l.title.w == 0 then
		table.remove(items, 1)
	end
	for index = 1, count do
		local r = l.roster.rects[index]
		-- A strip's cards scroll inside the box; only the ones in the room can overlap anything.
		if r and r.x + r.w <= l.rosterBox.w + 0.5 then
			table.insert(items, {
				name = "card " .. index,
				rect = rect(l.rosterBox.x + r.x, l.rosterBox.y + r.y, r.w, r.h),
				touch = true,
			})
		end
	end
	return items
end

-- The header line: the server's timer and Ready count ("0:14 · 8/12 ready").
function MonsterSelectView.readyLine(ready: any, present: any): string?
	if typeof(ready) == "number" and typeof(present) == "number" and present > 0 then
		return string.format("%d/%d ready", ready, present)
	end
	return nil
end

return table.freeze(MonsterSelectView)
