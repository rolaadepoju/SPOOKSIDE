--!strict
-- How The First Knock reads the real gameplay simulation (docs/tutorial/THE_FIRST_KNOCK.md): pure
-- rules that turn what the server observes into stage events (Shared/Tutorial/FirstKnockFlow).
-- Tutorial/FirstKnockService feeds them from the authoritative simulation; the headless specs
-- feed them from the same gameplay modules the simulation uses (Pumpkin/LitFuse,
-- Pumpkin/GrabArbiter, Modes/KeepThePumpkin), so the lessons are proven to teach the real
-- mechanics, not copies:
--
--   grab     the pumpkin's holder becoming the runner (the real grab decided by GrabArbiter)
--   throw    the simulation's release hook with reason "throw" and its charge; heavy from
--            KeepThePumpkin.CHARGED_THROW, the same threshold the charged throw uses
--   burst    the pumpkin's burstAt changing (KeepThePumpkinRules' real Lit Fuse burst)
--   attack   the runner's abAt rising past the lesson's baseline: set when the real attack
--            activates, before and without any hit (the Ghost's Phase Glide never needs one)
--   press    Grab pressed (the actor's gHeld rising edge) at the door or a display's mat
--   bell     the final test's clock running out: Keep is timer-based, no score ends it early

local Shared = script.Parent.Parent
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local FirstKnockFlow = require(script.Parent.FirstKnockFlow)
local Layout = require(script.Parent.FirstKnockLayout)

local FirstKnockObserver = {}

FirstKnockObserver.FINAL_SECONDS = 35 -- TUNABLE: the final test's clock (timer-based Keep)
FirstKnockObserver.FINAL_RETRY_DELAY = 3 -- seconds before a final test with no score runs again

type Event = FirstKnockFlow.Event

function FirstKnockObserver.arrived(moved: number, elapsed: number): boolean
	return moved >= Layout.ARRIVED_DISTANCE or elapsed >= Layout.ARRIVED_SECONDS
end

-- The pumpkin's holder changed to `holder`.
function FirstKnockObserver.grab(stage: string, holder: number, runner: number): Event?
	return if stage == "GRAB" and holder == runner and runner ~= 0 then "Grabbed" else nil
end

-- A throw the simulation reported (release reason "throw").
function FirstKnockObserver.throw(holder: number, runner: number, charge: number): Event?
	if holder ~= runner then
		return nil
	end
	return if charge >= KeepThePumpkin.CHARGED_THROW then "HeavyThrow" else "QuickThrow"
end

-- The pumpkin burst (its burstAt changed) during the Lit Fuse lesson.
function FirstKnockObserver.burst(stage: string): Event?
	return if stage == "LIT_FUSE" then "FuseBurst" else nil
end

-- The runner's abAt changed to `abAt`; `baseline` is its value when the lesson began.
function FirstKnockObserver.attack(stage: string, abAt: unknown, baseline: number): Event?
	if stage ~= "MONSTER_ATTACK" or typeof(abAt) ~= "number" then
		return nil
	end
	return if abAt > baseline then "AttackUsed" else nil
end

export type Press = { kind: "knock" } | { kind: "pick", monster: string }

-- Grab pressed at `at`: a knock at the door, a pick at a display, or nothing.
function FirstKnockObserver.press(stage: string, at: Layout.Point): Press?
	if stage == "KNOCK" and Layout.atDoor(at) then
		return { kind = "knock" }
	elseif stage == "MONSTER_CHOICE" then
		local display = Layout.displayAt(at)
		if display then
			return { kind = "pick", monster = display.monster }
		end
	end
	return nil
end

-- The final test: when the clock starts (the runner steps into the ring, or the retry delay of a
-- run with no score passed) and when it ends. Only time ends it.
function FirstKnockObserver.finalStarts(inRing: boolean, now: number, restartAt: number): boolean
	return if restartAt > 0 then now >= restartAt else inRing
end

function FirstKnockObserver.finalEnds(now: number, endsAt: number): boolean
	return endsAt > 0 and now >= endsAt
end

-- The play-area safety net: given where the runner is and since when they have been outside the
-- stage's play area (nil while inside), returns the new "outside since" and whether the server
-- returns them to the stage checkpoint now. A short grace lets a launch arc touch the margin.
function FirstKnockObserver.leftArea(
	stage: string,
	position: Layout.Point,
	outSince: number?,
	now: number
): (number?, boolean)
	if Layout.inPlayArea(stage, position) then
		return nil, false
	end
	if outSince == nil then
		return now, false
	end
	if now - outSince >= Layout.OUT_OF_AREA_GRACE then
		return nil, true
	end
	return outSince, false
end

-- The runner's real Keep score at the bell (possession seconds from KeepThePumpkinRules).
function FirstKnockObserver.finalScore(scores: { [number]: number }, runner: number): number
	return scores[runner] or 0
end

return table.freeze(FirstKnockObserver)
