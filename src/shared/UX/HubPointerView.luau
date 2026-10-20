--!strict
-- The Hub first-visit pointer's words, steps and placement (rules and persistence:
-- Onboarding/HubPointer; shown by Screens/Hub/HubPointer). Pure. Three calm, skippable pointers to
-- the things that matter on the first Hub visit after graduating: PLAY at the Gate, the Locker and
-- the Shop, and Rewards. It never blocks PLAY (a card beside the HUD, no scrim, nothing modal),
-- and nothing here grants or claims anything.
--
-- The sequence is a tiny state machine: `start`, then `advance` (Next / Got it) or `skip`. Either
-- way out ends in a `finished` outcome, which the client reports once (hub.pointerSeen) and which
-- the server records, so it is never offered twice.

local UiLayout = require(script.Parent.UiLayout)

type Rect = UiLayout.Rect
type Canvas = UiLayout.Canvas

local HubPointerView = {}

export type TargetId = string -- "play" | "locker" | "shop" | "rewards"

export type Step = {
	id: string,
	title: string,
	line: string,
	targets: { TargetId }, -- what the candle ring rings (their union)
}

HubPointerView.STEPS = table.freeze({
	table.freeze({
		id = "play",
		title = "PLAY",
		line = "Press PLAY at the Gate to join the next round.",
		targets = table.freeze({ "play" }),
	}),
	table.freeze({
		id = "locker",
		title = "LOCKER AND SHOP",
		line = "Change your monster and look in the Locker. New things wait in the Shop.",
		targets = table.freeze({ "locker", "shop" }),
	}),
	table.freeze({
		id = "rewards",
		title = "REWARDS",
		line = "Daily and playtime rewards wait here. A glowing dot means one is ready.",
		targets = table.freeze({ "rewards" }),
	}),
} :: { Step })

HubPointerView.NEXT = "Next"
HubPointerView.DONE = "Got it"
HubPointerView.SKIP = "Skip"

export type Outcome = "completed" | "skipped"

export type State = {
	index: number, -- the step on screen (1..#STEPS); stays on the last step once finished
	finished: Outcome?, -- set once the player has gone through or skipped it
}

function HubPointerView.start(): State
	return { index = 1, finished = nil }
end

-- Next / Got it. On the last step it completes. A finished sequence stays finished.
function HubPointerView.advance(state: State): State
	if state.finished then
		return state
	end
	if state.index >= #HubPointerView.STEPS then
		return { index = state.index, finished = "completed" }
	end
	return { index = state.index + 1, finished = nil }
end

-- Skip, from any step. A finished sequence keeps how it ended.
function HubPointerView.skip(state: State): State
	if state.finished then
		return state
	end
	return { index = state.index, finished = "skipped" }
end

function HubPointerView.step(state: State): Step
	return HubPointerView.STEPS[math.clamp(state.index, 1, #HubPointerView.STEPS)]
end

function HubPointerView.isLast(state: State): boolean
	return state.index >= #HubPointerView.STEPS
end

-- The primary button's label for the step on screen.
function HubPointerView.buttonLabel(state: State): string
	return if HubPointerView.isLast(state) then HubPointerView.DONE else HubPointerView.NEXT
end

-- "1 of 3" (a small caption; never a fuse or a timer).
function HubPointerView.progressLabel(state: State): string
	return string.format(
		"%d of %d",
		math.clamp(state.index, 1, #HubPointerView.STEPS),
		#HubPointerView.STEPS
	)
end

-- Whether the card may be on screen at all: the client has been offered it, it is not finished,
-- the Hub chrome is showing (never in or beside a round) and no book, shop or Settings is open
-- (the player is already doing something). An open book never finishes it: it simply waits.
export type Visible = {
	offered: boolean, -- query.hub arrival.hubPointer.show
	finished: boolean, -- already ended this session (the server write may still be in flight)
	hubChrome: boolean, -- the route shows the Hub (UI/Router: not in a match)
	modalOpen: boolean,
}

function HubPointerView.visible(facts: Visible): boolean
	return facts.offered and not facts.finished and facts.hubChrome and not facts.modalOpen
end

HubPointerView.CARD_MIN_W = 220
HubPointerView.CARD_MAX_W = 380
HubPointerView.CARD_H = 156

-- Where the card stands: the first free spot among a few calm candidates (beside the corner, centre,
-- right-hand side), none of which meets `avoid` (the HUD's rects: corner, seals, Gate Ticket and
-- its tabs, the touch thumbstick and Jump button). If none is free it takes the centre.
function HubPointerView.cardRect(c: Canvas, avoid: { Rect }): Rect
	local mx, my = UiLayout.margins(c)
	local widest = math.clamp(c.w - mx * 2, HubPointerView.CARD_MIN_W, HubPointerView.CARD_MAX_W)
	local h = HubPointerView.CARD_H
	local top = my + 80
	local bottom = c.h - my - h
	local centre: Rect =
		{ x = (c.w - widest) / 2, y = math.max(my, (c.h - h) / 2), w = widest, h = h }
	-- A narrower card is better than a covered control: try the widest, then two smaller widths.
	for _, w in { widest, math.max(HubPointerView.CARD_MIN_W, 300), HubPointerView.CARD_MIN_W } do
		local xs = { mx, (c.w - w) / 2, c.w - mx - w }
		local y = top
		while y <= bottom do
			for _, x in xs do
				local candidate: Rect = { x = x, y = y, w = w, h = h }
				local free = true
				for _, blocked in avoid do
					if UiLayout.overlaps(candidate, blocked) then
						free = false
						break
					end
				end
				if free then
					return candidate
				end
			end
			y += 24
		end
	end
	return centre
end

return table.freeze(HubPointerView)
