--!strict
-- Monster Mastery as players see it: ten candles per monster (docs/architecture/ECONOMY.md §6).
-- Pure view models for the Locker's Mastery page, Monster Select's pips, the postmatch candle
-- moment and the Profile summary, built only from server data: the Hub view (query.hub
-- `mastery`), the published snapshot (SpkData.Mastery, MonsterMastery.snapshot) and the player's
-- own settled result (SpkData.Rewards `mastery`, UX/ResultsViews.forPlayer). Candles come from the
-- same thresholds the server uses (Meta/MonsterMastery); nothing here grants or decides anything.
--
--   unlit      a candle the monster has not reached
--   glow       the current candle: its wick glows and its wax warms with the progress toward it
--   lit        a candle whose threshold the monster's Mastery XP has passed
--   milestone  candles 5 and 10 carry an authored treatment
--   mastered   all ten lit
--
-- No rarity tiers, no Coins, no stats: Mastery is attachment. Every candle grants its real catalog
-- rewards (Catalog/LaunchCatalog Mastery ladder, claimed by the server); `nextReward` names the
-- next candle's.

local Shared = script.Parent.Parent
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterMastery = require(Shared.Meta.MonsterMastery)

local MasteryView = {}

MasteryView.CANDLES = MonsterMastery.CANDLES

-- The rewards candle `candle` grants `monsterId`, by their catalog names in ladder order, joined
-- with " + " (candle 10: the MASTERED skin and pose); nil for a candle with none.
function MasteryView.rewardName(monsterId: string, candle: number): string?
	local names: { string } = {}
	for _, item in LaunchCatalog.DEFAULT.items do
		if
			item.monsterId == monsterId
			and item.candle == candle
			and LaunchCatalog.has(item, "MASTERY")
		then
			table.insert(names, item.displayName)
		end
	end
	return if #names > 0 then table.concat(names, " + ") else nil
end
-- The player's own published snapshot (Server/PlayerData value): { [monsterId] = Mastery XP }.
MasteryView.DATA_NAME = MonsterMastery.DATA_NAME
-- Authored milestone candles (presentation only).
MasteryView.MILESTONES = table.freeze({ 5, 10 })
-- The short line of the candle-lit moment (postmatch).
MasteryView.LIT_LINE = "Candle %d lit"

export type CandleState = "unlit" | "glow" | "lit"

export type Candle = {
	index: number,
	state: CandleState,
	milestone: boolean,
	threshold: number, -- cumulative Mastery XP that lights it
	progress: number, -- 0..1: 1 lit, 0 unlit, the way to its threshold while it glows
}

export type Track = {
	monster: string,
	name: string,
	xp: number, -- total (cumulative) Mastery XP
	lit: number, -- candles lit, 0..CANDLES
	total: number, -- CANDLES
	current: number?, -- the glowing candle (lit + 1); nil once mastered
	progress: number, -- 0..1 toward `current`; 1 when mastered
	toNext: number?, -- Mastery XP still needed for `current`
	mastered: boolean,
	milestoneLit: number?, -- the highest milestone candle lit (5 or 10)
	candles: { Candle },
	-- What the next candle grants ("Ghost Mastery Ready Animation"); nil once mastered.
	nextReward: string?,
	litText: string,
	nextText: string?,
	totalText: string,
}

-- "28,000".
function MasteryView.number(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local grouped, n = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if n == 0 then
			return text
		end
	end
end

function MasteryView.isMilestone(candle: number): boolean
	return table.find(MasteryView.MILESTONES, candle) ~= nil
end

local function displayName(monsterId: string): string
	local def = MonsterCatalog.get(monsterId)
	return if def then def.displayName else "Monster"
end

local function cleanXp(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return math.floor(value)
end

-- One monster's ten candles from its cumulative Mastery XP.
function MasteryView.track(monsterId: string, xp: number): Track
	local total = MasteryView.CANDLES
	local clean = cleanXp(xp)
	local lit = MonsterMastery.candlesFor(clean)
	local mastered = lit >= total
	local current: number? = if mastered then nil else lit + 1
	local progress = 1
	local toNext: number? = nil
	if current then
		local from = MonsterMastery.thresholdFor(lit) or 0
		local to = MonsterMastery.thresholdFor(current) or from
		local span = math.max(1, to - from)
		progress = math.clamp((clean - from) / span, 0, 1)
		toNext = math.max(0, to - clean)
	end
	local candles: { Candle } = {}
	local milestoneLit: number? = nil
	for index = 1, total do
		local state: CandleState = if index <= lit
			then "lit"
			elseif index == current then "glow"
			else "unlit"
		local milestone = MasteryView.isMilestone(index)
		if milestone and state == "lit" then
			milestoneLit = index
		end
		table.insert(candles, {
			index = index,
			state = state,
			milestone = milestone,
			threshold = MonsterMastery.thresholdFor(index) or 0,
			progress = if state == "lit" then 1 elseif state == "glow" then progress else 0,
		})
	end
	return {
		monster = monsterId,
		name = displayName(monsterId),
		xp = clean,
		lit = lit,
		total = total,
		current = current,
		progress = progress,
		toNext = toNext,
		mastered = mastered,
		milestoneLit = milestoneLit,
		candles = candles,
		nextReward = if current then MasteryView.rewardName(monsterId, current) else nil,
		litText = if mastered
			then "All ten candles lit"
			elseif lit == 0 then "No candles lit yet"
			else string.format("%d of %d candles lit", lit, total),
		nextText = if current and toNext
			then string.format("%s Mastery XP to candle %d", MasteryView.number(toNext), current)
			else nil,
		totalText = string.format("%s Mastery XP in all", MasteryView.number(clean)),
	}
end

-- The monster's track from the Hub view (query.hub `mastery`: { monster, xp, ... } per playable
-- monster, Platform/HubState). A monster with no entry yet has played no official match: 0 XP.
function MasteryView.fromHub(state: { [string]: any }?, monsterId: string): Track
	for _, entry in (state and state.mastery) or {} do
		if typeof(entry) == "table" and entry.monster == monsterId then
			if typeof(entry.xp) ~= "number" and typeof(entry.level) == "number" then
				-- An older Hub view without XP: the level's own threshold (candles = level - 1).
				local candles = MonsterMastery.candleForLevel(entry.level)
				return MasteryView.track(monsterId, MonsterMastery.thresholdFor(candles) or 0)
			end
			return MasteryView.track(monsterId, entry.xp)
		end
	end
	return MasteryView.track(monsterId, 0)
end

-- The monster's track from the published snapshot (SpkData.Mastery: { [monsterId] = xp }), or
-- nil while nothing has been published (the indicator then stays hidden rather than guessing).
function MasteryView.fromData(data: any, monsterId: string): Track?
	if typeof(data) ~= "table" then
		return nil
	end
	local xp = data[monsterId]
	return MasteryView.track(monsterId, if typeof(xp) == "number" then xp else 0)
end

export type Moment = {
	monster: string,
	name: string,
	before: Track,
	after: Track,
	added: number,
	newlyLit: { number }, -- candles this match lit, in order (usually none or one)
	masteredNow: boolean, -- this match lit the tenth candle
	line: string?, -- "Candle 4 lit" for the highest candle lit this match
	addedText: string, -- "+132 Mastery XP"
	heading: string, -- "Werewolf Mastery"
	-- What the candles this match lit granted (the server claims them in settlement):
	-- "Unlocked: Ghost Mastery Emote"; nil when no candle was lit.
	unlockedText: string?,
}

-- The postmatch Mastery moment from THIS match's saved result only (`matchId` must match): the
-- monster played, its candles before and after, and which candles this match lit, all as the
-- server settled them. Nil when there is nothing to show (no Mastery, not saved, another match).
function MasteryView.postmatch(result: any, matchId: string?): Moment?
	if typeof(result) ~= "table" or matchId == nil or result.matchId ~= matchId then
		return nil
	end
	if result.state ~= "saved" or result.official == false then
		return nil
	end
	local mastery = result.mastery
	if typeof(mastery) ~= "table" or typeof(mastery.monster) ~= "string" then
		return nil
	end
	local before = MasteryView.track(mastery.monster, mastery.xpBefore)
	local after = MasteryView.track(mastery.monster, mastery.xpAfter)
	local fromCandles = if typeof(mastery.candlesBefore) == "number"
		then mastery.candlesBefore
		else before.lit
	local toCandles = if typeof(mastery.candlesAfter) == "number"
		then mastery.candlesAfter
		else after.lit
	local newlyLit: { number } = {}
	for candle = math.max(1, fromCandles + 1), math.min(MasteryView.CANDLES, toCandles) do
		table.insert(newlyLit, candle)
	end
	local highest = newlyLit[#newlyLit]
	local added = cleanXp(mastery.added or (after.xp - before.xp))
	local unlocked: { string } = {}
	for _, candle in newlyLit do
		local reward = MasteryView.rewardName(mastery.monster, candle)
		if reward then
			table.insert(unlocked, reward)
		end
	end
	return {
		monster = mastery.monster,
		name = after.name,
		before = before,
		after = after,
		added = added,
		newlyLit = newlyLit,
		masteredNow = highest == MasteryView.CANDLES,
		line = if highest then string.format(MasteryView.LIT_LINE, highest) else nil,
		addedText = string.format("+%s Mastery XP", MasteryView.number(added)),
		heading = after.name .. " Mastery",
		unlockedText = if #unlocked > 0 then "Unlocked: " .. table.concat(unlocked, " + ") else nil,
	}
end

-- The candle-lit moment as timed beats (seconds from the start), so the client only plays them
-- and the reduced forms are tested headless:
--   warm    the glowing candle's wax warms to its end state (1 when this match lit it)
--   spark   the wick sparks                         (none with Reduced Motion or Reduced Flash)
--   flame   the flame catches (CANDLE_FLARE; a plain appearance under Reduced Motion/Flash)
--   halo    warm light spreads around it (a short fade, kept under Reduced Motion)
--   react   a small monster-specific reaction        (none with Reduced Motion)
--   glow    the next candle starts glowing toward the new progress
--   ripple  candle 10: every flame flares in turn    (none with Reduced Motion or Reduced Flash)
--   seal    candle 10: the Mastered seal lands
--   line    the short "Candle X lit" line (always shown when a candle was lit)
-- Reduced Motion puts every kept beat at 0: the final state and the line appear at once.
export type BeatKind =
	"warm"
	| "spark"
	| "flame"
	| "halo"
	| "react"
	| "glow"
	| "ripple"
	| "seal"
	| "line"
export type Beat = { at: number, kind: BeatKind, candle: number? }

MasteryView.BEAT = table.freeze({ warm = 0.5, step = 0.8, catch = 0.12, react = 0.3, seal = 0.3 })

function MasteryView.beats(moment: Moment, reduced: boolean, flashAllowed: boolean): { Beat }
	local beats: { Beat } = {}
	local B = MasteryView.BEAT
	local function add(at: number, kind: BeatKind, candle: number?)
		table.insert(beats, { at = if reduced then 0 else at, kind = kind, candle = candle })
	end
	local warming = moment.before.current
	if warming then
		add(0, "warm", warming)
	end
	local lit = moment.newlyLit
	for index, candle in lit do
		local base = B.warm + (index - 1) * B.step
		if not reduced and flashAllowed then
			add(base, "spark", candle)
		end
		add(base + B.catch, "flame", candle)
		add(base + B.catch, "halo", candle)
		if not reduced then
			add(base + B.react, "react", candle)
		end
	end
	local finish = if #lit > 0 then B.warm + #lit * B.step else 0
	if moment.after.current and #lit > 0 then
		add(finish, "glow", moment.after.current)
	end
	if moment.masteredNow then
		if not reduced and flashAllowed then
			add(finish, "ripple", nil)
		end
		add(finish + B.seal, "seal", nil)
	end
	if moment.line then
		add(finish, "line", lit[#lit])
	end
	-- Stable by time: beats at the same moment keep their story order.
	local order: { [Beat]: number } = {}
	for index, beat in beats do
		order[beat] = index
	end
	table.sort(beats, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return order[a] < order[b]
	end)
	return beats
end

export type Pips = { lit: number, total: number, mastered: boolean, label: string }

-- Monster Select's subtle indicator: candles lit for the shown monster, or nil while the snapshot
-- has not arrived.
function MasteryView.pips(data: any, monsterId: string): Pips?
	local track = MasteryView.fromData(data, monsterId)
	if not track then
		return nil
	end
	return {
		lit = track.lit,
		total = track.total,
		mastered = track.mastered,
		label = track.litText,
	}
end

export type SummaryRow = { monster: string, name: string, lit: number, mastered: boolean }
export type Summary = { lit: number, total: number, rows: { SummaryRow }, text: string }

-- The Profile's summary: candles lit per playable monster and in all.
function MasteryView.summary(state: { [string]: any }?): Summary
	local rows: { SummaryRow } = {}
	local lit = 0
	for _, def in MonsterCatalog.playable() do
		local track = MasteryView.fromHub(state, def.id)
		lit += track.lit
		table.insert(rows, {
			monster = def.id,
			name = def.displayName,
			lit = track.lit,
			mastered = track.mastered,
		})
	end
	local total = #rows * MasteryView.CANDLES
	return {
		lit = lit,
		total = total,
		rows = rows,
		text = string.format("%d of %d candles lit", lit, total),
	}
end

return table.freeze(MasteryView)
