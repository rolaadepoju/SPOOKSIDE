--!strict
-- What each Ink Snap motion becomes under the player's accessibility settings
-- (docs/ui/UI_MOTION_V1.md, MICRO-FEEDBACK sheet). Reduced Motion turns movement (slides, drops,
-- lifts, overshoots, shakes, flips, the Curl wipe) into short cross-fades or instant state
-- changes; Reduced Flash removes the ink-darken frame and every pulse. Nothing gameplay-relevant
-- is carried by motion alone, so every reduced form still changes the visible state. Pure: the
-- client's UI/Ink/Motion asks this before animating.

local MotionPolicy = {}

export type Kind =
	"press" -- button squash
	| "focus" -- focus lift and mat
	| "select" -- card straighten
	| "stamp" -- PICKED, READY!, LEVEL, NEW
	| "panel" -- books, sheets
	| "modal"
	| "toast"
	| "reveal" -- reward tiles, Top 3 ribbons
	| "count" -- numbers counting up
	| "squash" -- score gain
	| "flip" -- leader change
	| "shake" -- error
	| "curl" -- the Through the Gate wipe
	| "inkDarken" -- the one dark frame under a stamp
	| "pulse" -- a looping glow (Lit Fuse stage 3 edge, Claim)
	| "wake" -- READY AGAIN on an action (Candle Wake): its rim flares, the dial snaps a touch

export type Mode = "full" | "fade" | "instant" | "none"

export type Plan = { mode: Mode, seconds: number }

-- Movement that a cross-fade replaces under Reduced Motion.
local FADES: { [string]: boolean } =
	{ panel = true, modal = true, toast = true, reveal = true, curl = true, wake = true }
-- Movement whose end state applies at once.
local INSTANT: { [string]: boolean } = {
	press = true,
	focus = true,
	select = true,
	stamp = true,
	count = true,
	squash = true,
	flip = true,
}
-- Motion that simply does not happen (the message or state carries it).
local DROPPED: { [string]: boolean } = { shake = true }

MotionPolicy.REDUCED_FADE = 0.12
MotionPolicy.MAX_UI_PULSE_HZ = 1 -- nothing in the UI pulses faster
MotionPolicy.MAX_PULSE_HZ = 3 -- and nothing anywhere (art bible §6)

local FULL: { [string]: number } = {
	press = 0.07,
	focus = 0.11,
	select = 0.16,
	stamp = 0.18,
	panel = 0.2,
	modal = 0.18,
	toast = 0.16,
	reveal = 0.24,
	count = 0.45,
	squash = 0.16,
	flip = 0.22,
	shake = 0.18,
	curl = 0.35,
	inkDarken = 1 / 30,
	pulse = 1,
	wake = 0.22,
}

function MotionPolicy.plan(kind: Kind, reducedMotion: boolean, reducedFlash: boolean): Plan
	if kind == "inkDarken" or kind == "pulse" then
		if reducedFlash or (kind == "pulse" and reducedMotion) then
			return { mode = "none", seconds = 0 }
		end
		return { mode = "full", seconds = FULL[kind] }
	end
	if not reducedMotion then
		return { mode = "full", seconds = FULL[kind] or 0.16 }
	end
	if FADES[kind] then
		return { mode = "fade", seconds = MotionPolicy.REDUCED_FADE }
	elseif INSTANT[kind] then
		return { mode = "instant", seconds = 0 }
	elseif DROPPED[kind] then
		return { mode = "none", seconds = 0 }
	end
	return { mode = "instant", seconds = 0 }
end

-- A pulse rate within the caps (UI pulses ≤ 1 Hz, world lights ≤ 3 Hz).
function MotionPolicy.pulseHz(requested: number, ui: boolean): number
	return math.min(
		requested,
		if ui then MotionPolicy.MAX_UI_PULSE_HZ else MotionPolicy.MAX_PULSE_HZ
	)
end

return table.freeze(MotionPolicy)
