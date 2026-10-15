--!strict
-- The Hub Gate's physical look for THIS player (docs/art/hub/hub-gate.md, "States"): the hero Gate
-- in the plaza and the Gate Ticket bottom-right are one object. The ticket's state
-- (UX/GateTicketView.TicketState, from the server's Current Game) picks a mood; the mood says how
-- far the hinged leaves stand open, how bright the candles and the inner light burn, whether the
-- live board is lit and how far the bell swings when the gate wakes. Each player sees their own
-- gate (the leaves open for whoever is queued); nothing here is replicated or trusted.
--
-- Same server: no mood is a portal, a flash or a teleport. "Called" and "ready" open the leaves
-- wide and light the way through; that is all. Pure, so the moods and beats are headless-tested;
-- Presentation/Cinematic/HubGatePresentation turns them into hinge swings and light tweens.

local HubGateView = {}

export type Mood =
	"asleep" -- no Current Game view yet (loading)
	| "resting" -- the hub refuses PLAY now or no round runs: shut, low candles
	| "inviting" -- a round you can join now or soon: the leaves stand ajar, candles lit
	| "waiting" -- this round is closing or full: a crack open, the next one is coming
	| "called" -- you are in (enrolled or queued): the leaves swing well open
	| "ready" -- picking, ready or stepping in: wide open, the way through lit
	| "away" -- you are in the round (on its own map): left open behind you

export type Look = {
	mood: Mood,
	leaf: number, -- degrees each leaf stands open (0 shut .. LEAF_WIDE)
	candles: number, -- flame brightness, 0 out .. 1 full
	inner: number, -- the warm light behind the leaves, 0 .. 1
	board: boolean, -- the live board's face is lit
	bell: number, -- degrees the bell swings when the gate wakes into this look (0: still)
}

-- What the gate does on the way from one look to the next.
export type Beat =
	"none" -- the first look (arriving in the Hub): set, never animated
	| "open" -- the leaves swing further open
	| "settle" -- the leaves swing back toward shut
	| "wake" -- the leaves hold; the lights change
	| "return" -- back from the round: the leaves swing in from wide open and settle heavily

export type Swing = {
	seconds: number, -- 0 = snap (Reduced Motion or no change)
	overshoot: boolean, -- a heavy leaf overruns its stop and settles back (Back easing)
	bell: number, -- the bell's swing for this beat (degrees, 0 = still)
	flare: boolean, -- the candles flare once before settling at the look's brightness
}

HubGateView.LEAF_WIDE = 100
HubGateView.COG_RATIO = 2.4 -- the cog turns this many degrees per degree of leaf (the chain)
HubGateView.PRESS_NUDGE = 8 -- a PLAY press pushes the leaves this much further for a moment

local function look(
	mood: Mood,
	leaf: number,
	candles: number,
	inner: number,
	board: boolean,
	bell: number
): Look
	return table.freeze({
		mood = mood,
		leaf = leaf,
		candles = candles,
		inner = inner,
		board = board,
		bell = bell,
	})
end

local LOOKS: { [Mood]: Look } = {
	asleep = look("asleep", 0, 0.15, 0.1, false, 0),
	resting = look("resting", 0, 0.35, 0.2, true, 0),
	inviting = look("inviting", 24, 0.85, 0.65, true, 4),
	waiting = look("waiting", 10, 0.6, 0.45, true, 0),
	called = look("called", 62, 1, 0.85, true, 7),
	ready = look("ready", HubGateView.LEAF_WIDE, 1, 1, true, 10),
	away = look("away", HubGateView.LEAF_WIDE, 0.8, 0.8, true, 0),
}

-- GateTicketView.TicketState -> mood. Unknown states rest (never a wrongly open gate).
local MOOD_OF: { [string]: Mood } = {
	loading = "asleep",
	blocked = "resting",
	resting = "resting",
	upcoming = "inviting",
	loadout = "inviting",
	live = "inviting",
	closing = "waiting",
	ending = "waiting",
	full = "waiting",
	underway = "waiting",
	enrolled = "called",
	queued = "called",
	picking = "ready",
	ready = "ready",
	stepping = "ready",
	inGame = "away",
}

function HubGateView.mood(ticketState: string?): Mood
	return if ticketState then MOOD_OF[ticketState] or "resting" else "asleep"
end

function HubGateView.look(ticketState: string?): Look
	return LOOKS[HubGateView.mood(ticketState)]
end

function HubGateView.forMood(mood: Mood): Look
	return LOOKS[mood]
end

-- The beat from the previous mood (nil on arrival) to the next.
function HubGateView.beat(previous: Mood?, next: Mood): Beat
	if previous == nil or previous == next then
		return "none"
	end
	if previous == "away" and next ~= "ready" then
		return "return"
	end
	local before, after = LOOKS[previous], LOOKS[next]
	if after.leaf > before.leaf then
		return "open"
	elseif after.leaf < before.leaf then
		return "settle"
	end
	return "wake"
end

-- How the leaves move for a beat. Heavier swings take longer; Reduced Motion snaps everything and
-- keeps the bell still (the lights still change).
function HubGateView.swing(previous: Mood?, next: Mood, reduced: boolean): Swing
	local beat = HubGateView.beat(previous, next)
	local after = LOOKS[next]
	if beat == "none" or reduced then
		return { seconds = 0, overshoot = false, bell = 0, flare = false }
	end
	local before = LOOKS[previous :: Mood]
	if beat == "return" then
		return { seconds = 2.2, overshoot = true, bell = 5, flare = true }
	end
	local travel = math.abs(after.leaf - before.leaf) / HubGateView.LEAF_WIDE
	local seconds = if beat == "wake" then 0 else 0.7 + 1.1 * travel
	return {
		seconds = math.floor(seconds * 100 + 0.5) / 100,
		overshoot = beat == "open" or beat == "settle",
		bell = if beat == "open" or beat == "wake" then after.bell else 0,
		flare = after.candles > before.candles,
	}
end

-- The cog's turn (degrees) for a leaf angle: the chain winds as the leaves open.
function HubGateView.cogAngle(leaf: number): number
	return leaf * HubGateView.COG_RATIO
end

-- A PLAY press acknowledged by the gate: the leaves nudge further (never past wide) and the bell
-- answers. Reduced Motion: no nudge, no bell.
function HubGateView.pressed(current: Look, reduced: boolean): (number, number)
	if reduced then
		return current.leaf, 0
	end
	return math.min(current.leaf + HubGateView.PRESS_NUDGE, HubGateView.LEAF_WIDE), 8
end

return table.freeze(HubGateView)
