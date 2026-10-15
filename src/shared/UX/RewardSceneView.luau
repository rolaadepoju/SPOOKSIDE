--!strict
-- The results prize scene (Rewards V2, docs/ui/REWARDS_PRESENTATION_V1.md): the haul lands on a
-- dark crooked prize board as a short authored sequence. The board settles, the Account XP tally tag
-- lands, the Level stamp follows it, the Coin stamps down, the Mastery artifact appears, the
-- values count up as each one lands, and only then do CONTINUE / PLAY NEXT come in.
--
-- Pure: which order the prizes take, which motion each kind uses, when each beat starts and how
-- big the board is around the prize row. UX/PostmatchView still decides WHAT was earned (the
-- server's settled amounts only); this module only stages it. Screens/Match/Postmatch plays it.
--
-- Timing follows REWARDS_PRESENTATION_V1: each step ≤ 0.8 s and the whole scene ≤ 4 s however many
-- prizes land. Reduced Motion: every beat at 0 (everything is in place at once).

local RewardSceneView = {}

-- How a prize arrives (each is an Ink/Motion profile).
export type Motion =
	"land" -- PAPER_SETTLE: paper drops, flaps past its lean and settles (the XP tag)
	| "stamp" -- INK_SNAP: pressed down hard, a crooked settle (the Coin)
	| "appear" -- the Mastery artifact's own entrance (owned by the Mastery presentation)

export type Beat = {
	step: "board" | "prize" | "level" | "choice",
	kind: string?, -- the prize kind (step "prize")
	index: number?, -- its place in the ordered row (step "prize")
	motion: Motion?,
	at: number, -- seconds from the scene's start
	seconds: number, -- how long the beat's own motion runs
}

export type Plan = { beats: { Beat }, total: number }

export type Rect = { x: number, y: number, w: number, h: number }

-- The authored order: progress first, then the purse, then the monster's own reward.
RewardSceneView.ORDER = table.freeze({ xp = 1, coins = 2, mastery = 3, passXp = 4 })

RewardSceneView.BOARD_SECONDS = 0.34 -- WOOD_HEAVY
RewardSceneView.PRIZE_SECONDS = 0.48 -- each prize's own motion (≤ 0.8 s)
RewardSceneView.COUNT_SECONDS = 0.6 -- a count-up after its prize lands (Motion.count's ceiling)
RewardSceneView.GAP = 0.42 -- from one prize's start to the next
RewardSceneView.MAX_TOTAL = 4 -- the whole scene, choice included

-- Board padding around the prize row, in canvas px at scale 1: the candles stand above the planks.
RewardSceneView.BOARD_PAD = table.freeze({ left = 30, right = 30, top = 44, bottom = 12 })

-- Each slot of the prize row and the gap between them (Postmatch's row).
RewardSceneView.SLOT_W = 220
RewardSceneView.SLOT_GAP = 24

local MOTION: { [string]: Motion } = { xp = "land", coins = "stamp", mastery = "appear" }

function RewardSceneView.motionFor(kind: string): Motion
	return MOTION[kind] or "land"
end

-- The tiles in the authored order (stable: unknown kinds keep their order after the known ones).
function RewardSceneView.order<T>(tiles: { T & { kind: string } }): { T & { kind: string } }
	local indexed = {}
	for index, tile in tiles do
		table.insert(indexed, { tile = tile, index = index })
	end
	table.sort(indexed, function(a, b)
		local ra = RewardSceneView.ORDER[a.tile.kind] or 100
		local rb = RewardSceneView.ORDER[b.tile.kind] or 100
		if ra ~= rb then
			return ra < rb
		end
		return a.index < b.index
	end)
	local out = {}
	for _, entry in indexed do
		table.insert(out, entry.tile)
	end
	return out
end

local function round(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

-- The scene's beats for prizes of `kinds` (already ordered). `levelUp` adds the Level stamp right
-- after the XP tag. Reduced Motion puts every beat at 0 with no motion of its own.
function RewardSceneView.sequence(kinds: { string }, reduced: boolean, levelUp: boolean?): Plan
	local beats: { Beat } = {}
	if reduced then
		table.insert(beats, { step = "board", at = 0, seconds = 0 })
		for index, kind in kinds do
			table.insert(beats, {
				step = "prize",
				kind = kind,
				index = index,
				motion = RewardSceneView.motionFor(kind),
				at = 0,
				seconds = 0,
			})
			if kind == "xp" and levelUp then
				table.insert(beats, { step = "level", at = 0, seconds = 0 })
			end
		end
		table.insert(beats, { step = "choice", at = 0, seconds = 0 })
		return { beats = beats, total = 0 }
	end
	local count = #kinds + (if levelUp then 1 else 0)
	-- Room for the prizes inside the cap: the last count-up and the choice must still fit.
	local room = RewardSceneView.MAX_TOTAL
		- RewardSceneView.BOARD_SECONDS
		- RewardSceneView.PRIZE_SECONDS
		- RewardSceneView.COUNT_SECONDS
		- 0.2
	local gap = if count > 1 then math.min(RewardSceneView.GAP, room / (count - 1)) else 0
	table.insert(beats, { step = "board", at = 0, seconds = RewardSceneView.BOARD_SECONDS })
	local t = RewardSceneView.BOARD_SECONDS * 0.7 -- the first prize drops as the board knocks
	local last = t
	for index, kind in kinds do
		table.insert(beats, {
			step = "prize",
			kind = kind,
			index = index,
			motion = RewardSceneView.motionFor(kind),
			at = round(t),
			seconds = RewardSceneView.PRIZE_SECONDS,
		})
		last = t
		t += gap
		if kind == "xp" and levelUp then
			table.insert(beats, { step = "level", at = round(t), seconds = 0.3 })
			last = t
			t += gap
		end
	end
	local done = last + RewardSceneView.PRIZE_SECONDS + RewardSceneView.COUNT_SECONDS
	local choiceAt = round(math.min(done + 0.15, RewardSceneView.MAX_TOTAL - 0.05))
	table.insert(beats, { step = "choice", at = choiceAt, seconds = 0 })
	return { beats = beats, total = choiceAt }
end

-- The board's rectangle around the prize row, in the row's parent space. `rowX, rowY` is the row's
-- top-left, `slots` how many prizes, `fit` the row's UIScale, `centred` whether the row's slots are
-- centred in a `rowW` wide frame (else they start at its left).
function RewardSceneView.board(
	rowX: number,
	rowY: number,
	rowW: number,
	rowH: number,
	slots: number,
	fit: number,
	centred: boolean
): Rect
	local pad = RewardSceneView.BOARD_PAD
	local natural = slots * RewardSceneView.SLOT_W
		+ math.max(slots - 1, 0) * RewardSceneView.SLOT_GAP
	local used = natural * fit
	local frameW = rowW * fit
	local left = rowX + (if centred then (frameW - used) / 2 else 0)
	return {
		x = math.floor(left - pad.left * fit),
		y = math.floor(rowY - pad.top * fit),
		w = math.ceil(used + (pad.left + pad.right) * fit),
		h = math.ceil(rowH * fit + (pad.top + pad.bottom) * fit),
	}
end

return table.freeze(RewardSceneView)
