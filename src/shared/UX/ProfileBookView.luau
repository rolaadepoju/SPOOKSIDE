--!strict
-- The Profile book (Screens/Hub/ProfileBook): a crooked town record book with three bookmarked
-- spreads, built only from query.hub (Platform/HubState `profile.card`, `locker`, `mastery`).
-- Pure and read-only: every number is the server's; a stat the server does not keep is not shown,
-- and a part with no data says so instead of inventing one.
--
--   keeper   who you are: name, level and XP, Coins, the equipped monster (its live portrait),
--            the monster you have played most, and your equipped identity (banner behind the
--            card, title under the name, nameplate on the name, badge; Meta/ProfileCard.identity,
--            drawn by UI/Ink/Identity).
--   record   the Keep record the server keeps: matches, wins, Top 3, pumpkin held; the last
--            haunts (mode, map, placement, monster) from the match history; and Ranked: the
--            server's visible rank ("UNRANKED — Placements 2/5" until the fifth placement, then
--            the rank and its badge), the season, the season peak and finished seasons
--            (Ranked/RankedSummary in `ranked.standing`, Meta/ProfileCard `rankedHistory`; never
--            a rating, and never worked out on the client)
--   candles  Mastery: ten candles per launch monster, and the total

local Shared = script.Parent.Parent
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local RankedMath = require(Shared.Ranked.RankedMath)
local SeasonCatalog = require(Shared.Seasons.SeasonCatalog)
local HubViews = require(script.Parent.HubViews)
local MasteryView = require(script.Parent.MasteryView)
local RankedView = require(script.Parent.RankedView)
local UiLayout = require(script.Parent.UiLayout)

local ProfileBookView = {}

-- The launch roster: ten monsters with ten Mastery candles each (docs/architecture/ECONOMY.md §6).
-- MonsterCatalog lists only the monsters built so far plus "???" teasers, so the collection
-- headline counts against this launch size, never against the catalog's current length.
ProfileBookView.LAUNCH_ROSTER_SIZE = 10
ProfileBookView.CANDLE_TOTAL = ProfileBookView.LAUNCH_ROSTER_SIZE * MasteryView.CANDLES

export type PageId = "keeper" | "record" | "candles"

export type Page = { id: PageId, label: string, icon: string }

local function pageEntry(id: PageId, label: string, icon: string): Page
	return table.freeze({ id = id, label = label, icon = icon })
end

ProfileBookView.PAGES = table.freeze({
	pageEntry("keeper", "Keeper", "profile"),
	pageEntry("record", "Record", "pumpkin"),
	pageEntry("candles", "Candles", "candle"),
})

-- One equipped identity cosmetic as the card drew it: nil when the slot is empty.
export type IdentityRef = { id: string?, name: string?, style: string? }
export type KeeperIdentity = {
	title: IdentityRef?,
	nameplate: IdentityRef?,
	banner: IdentityRef?,
	badge: IdentityRef?,
	inkwork: IdentityRef?, -- the Mastery Inkwork over the equipped monster's portrait
}

-- One showcase entry as the card draws it (Meta/ProfileShowcase.entries).
export type ShowcaseEntry = {
	kind: string, -- "cosmetic" | "monster"
	id: string,
	name: string,
	cosmeticKind: string?,
	style: string?,
}

export type Keeper = {
	name: string,
	handle: string?, -- "@username" when it differs from the display name
	level: number,
	xp: number,
	xpToNext: number,
	xpFraction: number, -- 0..1
	xpText: string,
	coins: number,
	monster: string?, -- the equipped monster's id (its portrait), nil before one is saved
	monsterName: string?,
	monsterTitle: string?,
	favorite: string?, -- "Most played: Witch" (from the server's career seconds)
	identity: KeeperIdentity, -- the equipped title / nameplate / banner / badge (all nil: plain card)
	patron: boolean, -- the small Night Patron mark (Game Pass; status only)
	showcase: { ShowcaseEntry }, -- the profile showcase, at most six
	rank: string, -- "UNRANKED — Placements 2/5" or "GOLD II" (RankedView.rankLabel)
}

export type Stat = { label: string, value: string }

export type Haunt = {
	place: string, -- "1st"
	top3: boolean,
	line: string, -- "Keep the Pumpkin · The Crooked Suburb"
	monster: string?, -- "Witch"
}

export type Record = {
	stats: { Stat },
	haunts: { Haunt },
	empty: string?, -- said when the server has no career yet
}

export type CandleRow = {
	monster: string,
	name: string,
	lit: number,
	total: number,
	mastered: boolean,
	line: string, -- "3 of 10 candles lit"
}

export type Candles = { rows: { CandleRow }, lit: number, total: number, text: string }

-- The collection headline on the Keeper page: monsters owned and candles lit, of the launch totals.
export type Collection = {
	owned: number,
	rosterTotal: number,
	rosterText: string, -- "4 / 10"
	lit: number,
	candleTotal: number,
	candleText: string, -- "12 / 100"
}

export type Book = {
	loading: boolean, -- no profile from the server yet
	keeper: Keeper?,
	collection: Collection,
	record: Record,
	ranked: RankedView.ProfileRank,
	candles: Candles,
}

local function seasonName(id: string): string?
	local season = SeasonCatalog.get(SeasonCatalog.SEASONS, id)
	return if season then season.displayName else nil
end

-- The server's Ranked standing: query.hub's `ranked.standing`; without it (an older snapshot) the
-- card's own rank and placement count.
local function standingOf(state: { [string]: any }?, card: any): { [string]: any }?
	local ranked = state and state.ranked
	if typeof(ranked) == "table" and typeof(ranked.standing) == "table" then
		return ranked.standing
	end
	if typeof(card) ~= "table" then
		return nil
	end
	local played = tonumber(card.placementsPlayed) or 0
	local total = RankedMath.CONFIG.PLACEMENTS
	return {
		rank = card.rank,
		peakRank = card.peakRank,
		placementsPlayed = played,
		placementsTotal = total,
		placed = played >= total and card.rank ~= nil and card.rank ~= RankedMath.CONFIG.UNRANKED,
	}
end

-- "1st", "2nd", "3rd", "4th", "11th", "22nd".
function ProfileBookView.ordinal(n: number): string
	local value = math.floor(n)
	local tens = value % 100
	local suffix = "th"
	if tens < 11 or tens > 13 then
		local last = value % 10
		suffix = if last == 1
			then "st"
			elseif last == 2 then "nd"
			elseif last == 3 then "rd"
			else "th"
	end
	return tostring(value) .. suffix
end

local function monsterName(id: any): string?
	local def = if typeof(id) == "string" then MonsterCatalog.get(id) else nil
	return if def then def.displayName else nil
end

local function equipped(state: { [string]: any }): string?
	local locker = state.locker
	if typeof(locker) ~= "table" then
		return nil
	end
	local roster = locker.roster
	if typeof(roster) == "table" and typeof(roster.equipped) == "string" then
		return roster.equipped
	end
	local loadout = locker.loadout
	if typeof(loadout) == "table" and typeof(loadout.Monster) == "string" then
		return loadout.Monster
	end
	return nil
end

local IDENTITY_SLOTS = { "title", "nameplate", "banner", "badge", "inkwork" }

-- The equipped identity from the server's card (state.profile.card.identity): only well-formed
-- entries, so a missing or damaged payload is a plain card, never an error.
function ProfileBookView.identity(card: any): KeeperIdentity
	local out: { [string]: IdentityRef } = {}
	local raw = if typeof(card) == "table" then card.identity else nil
	if typeof(raw) == "table" then
		for _, slot in IDENTITY_SLOTS do
			local entry = raw[slot]
			if typeof(entry) == "table" and typeof(entry.name) == "string" then
				out[slot] = {
					id = if typeof(entry.id) == "string" then entry.id else nil,
					name = entry.name,
					style = if typeof(entry.style) == "string" then entry.style else nil,
				}
			end
		end
	end
	return {
		title = out.title,
		nameplate = out.nameplate,
		banner = out.banner,
		badge = out.badge,
		inkwork = out.inkwork,
	}
end

-- The showcase entries from the server's card (state.profile.card.showcase): only well-formed
-- entries, at most six, so a missing or damaged payload is an empty shelf.
function ProfileBookView.showcase(card: any): { ShowcaseEntry }
	local out: { ShowcaseEntry } = {}
	local raw = if typeof(card) == "table" then card.showcase else nil
	for _, entry in (if typeof(raw) == "table" then raw else {}) :: { any } do
		if #out >= 6 then
			break
		end
		if
			typeof(entry) == "table"
			and typeof(entry.id) == "string"
			and typeof(entry.name) == "string"
		then
			table.insert(out, {
				kind = if entry.kind == "monster" then "monster" else "cosmetic",
				id = entry.id,
				name = entry.name,
				cosmeticKind = if typeof(entry.cosmeticKind) == "string"
					then entry.cosmeticKind
					else nil,
				style = if typeof(entry.style) == "string" then entry.style else nil,
			})
		end
	end
	return out
end

-- Monsters owned (the Hub's locker roster), counted only for playable catalog monsters, once each,
-- never above the launch roster.
function ProfileBookView.ownedCount(state: { [string]: any }?): number
	local locker = state and state.locker
	local roster = if typeof(locker) == "table" then locker.roster else nil
	local ids = if typeof(roster) == "table" then roster.owned else nil
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, id in (if typeof(ids) == "table" then ids else {}) :: { any } do
		if typeof(id) == "string" and not seen[id] and MonsterCatalog.isPlayable(id) then
			seen[id] = true
			count += 1
		end
	end
	return math.min(count, ProfileBookView.LAUNCH_ROSTER_SIZE)
end

function ProfileBookView.build(
	state: { [string]: any }?,
	player: { displayName: string, name: string }
): Book
	local profile = state and state.profile
	local card = if typeof(profile) == "table" then profile.card else nil
	local ranked = RankedView.profile(
		standingOf(state, card),
		if typeof(card) == "table" then card.rankedHistory else nil,
		seasonName
	)
	local keeper: Keeper? = nil
	if typeof(profile) == "table" then
		local toNext = profile.xpToNext or 0
		local xp = profile.xp or 0
		local monster = equipped(state :: any)
		local def = if monster then MonsterCatalog.get(monster) else nil
		local favorite = monsterName(typeof(card) == "table" and card.favoriteMonster)
		keeper = {
			name = player.displayName,
			handle = if player.name ~= player.displayName then "@" .. player.name else nil,
			level = profile.level or 1,
			xp = xp,
			xpToNext = toNext,
			xpFraction = if toNext > 0 then math.clamp(xp / toNext, 0, 1) else 1,
			xpText = if toNext > 0 then string.format("%d / %d XP", xp, toNext) else "Top level",
			coins = profile.coins or 0,
			monster = if def then def.id else nil,
			monsterName = if def then def.displayName else nil,
			monsterTitle = if def then def.title else nil,
			favorite = if favorite then "Most played: " .. favorite else nil,
			identity = ProfileBookView.identity(card),
			patron = typeof(card) == "table" and card.patron == true,
			showcase = ProfileBookView.showcase(card),
			rank = ranked.label,
		}
	end

	local record: Record = { stats = {}, haunts = {}, empty = nil }
	local career = if typeof(card) == "table" then card.career else nil
	if typeof(career) == "table" then
		record.stats = {
			{ label = "Matches", value = tostring(career.matches or 0) },
			{ label = "Wins", value = tostring(career.wins or 0) },
			{ label = "Top 3", value = tostring(career.top3 or 0) },
			{ label = "Pumpkin held", value = HubViews.heldTime(career.possessionHours or 0) },
		}
	end
	local recent = if typeof(card) == "table" then card.recent else nil
	for _, entry in (if typeof(recent) == "table" then recent else {}) :: { any } do
		if typeof(entry) ~= "table" or typeof(entry.placement) ~= "number" then
			continue
		end
		local mode = if typeof(entry.mode) == "string" then ModeCatalog.get(entry.mode) else nil
		local map = if typeof(entry.map) == "string" then MapCatalog.get(entry.map) else nil
		local parts = {}
		table.insert(parts, if mode then mode.displayName else "A round")
		if map then
			table.insert(parts, map.displayName)
		end
		table.insert(record.haunts, {
			place = ProfileBookView.ordinal(entry.placement),
			top3 = entry.placement >= 1 and entry.placement <= 3,
			line = table.concat(parts, " · "),
			monster = monsterName(entry.monster),
		})
	end
	if #record.stats == 0 then
		record.empty = "Your record starts with your first game."
	elseif #record.haunts == 0 then
		record.empty = "No haunts yet. Press PLAY and it starts here."
	end

	local summary = MasteryView.summary(state)
	local rows: { CandleRow } = {}
	for _, row in summary.rows do
		local track = MasteryView.fromHub(state, row.monster)
		table.insert(rows, {
			monster = row.monster,
			name = row.name,
			lit = row.lit,
			total = MasteryView.CANDLES,
			mastered = row.mastered,
			line = track.litText,
		})
	end
	local candleTotal = ProfileBookView.CANDLE_TOTAL
	-- MasteryView.track caps every monster at ten candles, so the sum cannot pass the total.
	local lit = math.min(summary.lit, candleTotal)
	local owned = ProfileBookView.ownedCount(state)
	local rosterTotal = ProfileBookView.LAUNCH_ROSTER_SIZE
	return {
		loading = keeper == nil,
		keeper = keeper,
		collection = {
			owned = owned,
			rosterTotal = rosterTotal,
			rosterText = string.format("%d / %d", owned, rosterTotal),
			lit = lit,
			candleTotal = candleTotal,
			candleText = string.format("%d / %d", lit, candleTotal),
		},
		record = record,
		ranked = ranked,
		candles = {
			rows = rows,
			lit = lit,
			total = candleTotal,
			text = string.format("%d of %d candles lit", lit, candleTotal),
		},
	}
end

-- LB / RB: the next bookmark, stopping at the ends (a book does not wrap).
function ProfileBookView.step(page: PageId, delta: number): PageId
	local index = 1
	for i, entry in ProfileBookView.PAGES do
		if entry.id == page then
			index = i
		end
	end
	local nextIndex = math.clamp(index + delta, 1, #ProfileBookView.PAGES)
	return ProfileBookView.PAGES[nextIndex].id
end

export type Rect = UiLayout.Rect
export type Layout = {
	book: Rect, -- the cover board
	page: Rect, -- the paper pages inside it (relative to the book)
	tabs: { Rect }, -- the bookmarks on the book's top edge (relative to the book)
	close: Rect, -- the close seal (relative to the book)
	spread: boolean, -- two facing pages; false: one column that scrolls
}

ProfileBookView.TAB_TUCK = 10 -- bookmark pixels hidden behind the cover's top edge

-- The book on a canvas (UX/UiLayout.Canvas): as large as the Hub allows, two facing pages when
-- there is room for both (a phone's landscape canvas has it), one scrolling page otherwise. The
-- bookmarks and the close seal keep their touch size.
function ProfileBookView.layout(c: UiLayout.Canvas): Layout
	local mx, my = UiLayout.margins(c)
	local tabH = math.max(48, 44 / c.s)
	local w = math.min(1080, c.w - 2 * mx)
	local h = math.min(660, c.h - 2 * my - tabH + ProfileBookView.TAB_TUCK)
	local x = math.max(mx, (c.w - w) / 2)
	local y = math.max(my + tabH - ProfileBookView.TAB_TUCK, (c.h - h) / 2)
	local book = { x = x, y = y, w = w, h = h }
	local seal = math.max(48, 44 / c.s)
	local inset = 18
	local page = { x = inset, y = inset, w = w - 2 * inset, h = h - 2 * inset }
	local tabW = math.max(150, 88 / c.s)
	local tabs = {}
	for index = 1, #ProfileBookView.PAGES do
		table.insert(tabs, {
			x = 28 + (index - 1) * (tabW + 10),
			y = -tabH + ProfileBookView.TAB_TUCK,
			w = tabW,
			h = tabH,
		})
	end
	local close = { x = w - seal - 8, y = -seal * 0.5, w = seal, h = seal }
	return { book = book, page = page, tabs = tabs, close = close, spread = page.w >= 760 }
end

-- The book's controls in canvas space (for the layout specs: no overlap, inside, touch size).
function ProfileBookView.items(l: Layout): { UiLayout.Item }
	local function abs(r: Rect): Rect
		return { x = l.book.x + r.x, y = l.book.y + r.y, w = r.w, h = r.h }
	end
	local items: { UiLayout.Item } = {
		{ name = "close", rect = abs(l.close), touch = true },
	}
	for index, tab in l.tabs do
		table.insert(items, { name = "bookmark " .. index, rect = abs(tab), touch = true })
	end
	return items
end

return table.freeze(ProfileBookView)
