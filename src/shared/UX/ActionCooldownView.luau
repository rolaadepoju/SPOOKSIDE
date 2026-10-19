--!strict
-- READY or NOT READY for every Keep HUD action (Dash, Grab/Throw, the Monster Attack), from the
-- simulation's own state and rules. Pure: the client passes in what its body, the pumpkin and its
-- input context say (Facts), on the simulation clock; one data-driven model serves all three
-- actions on every input (key caps, gamepad glyphs, touch buttons). UI/Ink/ActionCooldown draws it.
--
-- Clock. The simulation writes cooldown ends inside its step with that step's time(): `dCd`
-- (Dash, Gameplay/Movement), `abCd` (the attack, Gameplay/Attacks, from the catalog COOLDOWN),
-- `lockEnd` (the re-grab lockout) and the pumpkin's `noGrab`. The server and the predicting client
-- share that clock frame for frame (prediction compares the attributes), and on the client
-- Gameplay/Simulation.clock() is its newest simulated frame. So `cooldownEnd - now` is the real
-- remaining time both for a press the client predicted and for a server snapshot. These times are
-- never compared with workspace:GetServerTimeNow() (a different clock).
--
-- States
--   READY        usable now
--   CONTEXT      usable now with its context meaning (Grab reads THROW while carrying)
--   PRESSED      pressed while ready, waiting (≤ PRESS_WINDOW) for the simulation's answer
--   COOLING      on cooldown: `fraction` of it still to run (1 → 0); long cooldowns add a small
--                `numeral` in their final seconds (never a big number, never on Dash)
--   READY_AGAIN  it just came off cooldown (READY_AGAIN_SECONDS): the small Candle Wake
--   DISABLED     the simulation would refuse a press here: the menu is open, no body, someone
--                else holds the pumpkin, the match is not live, a stun or the body's own attack,
--                an attack that is blocked while carrying. No false affordances.
--
-- Reconciliation (no flicker). A cooldown end that moves by less than RETIME_TOLERANCE is the same
-- cooldown (the client predicted it a frame or two apart from the server): it re-times, it never
-- restarts. A cooldown withdrawn within REJECT_WINDOW of its start was a predicted press the
-- server refused: straight back to READY, no wake. A press made while cooling (spam) never shows
-- PRESSED. A cooldown first seen part-way through (a late snapshot, a HUD mounted mid-cooldown)
-- shows its true remaining share.

local GrabArbiter = require(script.Parent.Parent.Pumpkin.GrabArbiter)

local ActionCooldownView = {}

export type ActionId = "Dash" | "GrabThrow" | "MonsterAttack"

export type State = "READY" | "CONTEXT" | "PRESSED" | "COOLING" | "READY_AGAIN" | "DISABLED"

export type Reason =
	"paused" -- gameplay input is off (a menu is open)
	| "nobody" -- no simulated body to act with (respawning, not in the round)
	| "noAttack" -- the body has no attack
	| "carrying" -- this attack cannot be used while carrying
	| "noPumpkin"
	| "closed" -- the match is not live: nobody may grab
	| "held" -- someone else has the pumpkin (hit them to make them drop it)
	| "stunned" -- stunned, ragdolled or in hit-stop
	| "busy" -- the body's own attack is driving it

-- What one action's simulation rules say right now (ActionCooldownView.input builds it).
export type Input = {
	now: number, -- the simulation clock
	cooldownEnd: number, -- when the action is usable again, same clock (0: never used)
	duration: number, -- the cooldown's full length (catalog / config); a longer one counts as seen
	available: boolean, -- false: DISABLED even over a running cooldown (the context forbids it)
	free: boolean, -- false: the body cannot act at the moment (a running cooldown still shows)
	freeAt: number?, -- when a time-based block lifts (a stun, a Phase Glide), same clock
	reason: Reason?, -- why it is not available, or not free
	context: string?, -- the context word of a ready action (CONTEXT): "Throw"
}

export type View = {
	state: State,
	remaining: number, -- seconds of cooldown left (0 when not cooling)
	fraction: number, -- share of the cooldown still to run, 1 → 0 (0 when not cooling)
	numeral: number?, -- the small final-seconds numeral (3, 2, 1), long cooldowns only
	endsAt: number, -- the cooldown end on the simulation clock
	total: number, -- the length of the cooldown being shown
	episode: number, -- changes only when a new cooldown starts (a re-timed one keeps it)
	context: string?,
	reason: Reason?,
	nextCheck: number?, -- seconds until the view changes on its own (nil: only inputs move it)
}

-- What a tracker remembers between steps (one per action).
export type Memory = {
	episode: number,
	episodeEnd: number,
	episodeStart: number,
	total: number,
	cooling: boolean,
	pressedAt: number?,
	context: string?,
	wakeUntil: number,
}

local ACTIONS: { ActionId } = { "GrabThrow", "MonsterAttack", "Dash" }
ActionCooldownView.ACTIONS = table.freeze(ACTIONS)
ActionCooldownView.THROW = "Throw"

ActionCooldownView.PRESS_WINDOW = 0.25 -- a press waits this long for the simulation's answer
ActionCooldownView.READY_AGAIN_SECONDS = 0.45 -- the Candle Wake window after a cooldown ends
ActionCooldownView.FINAL_SECONDS = 3 -- the numeral counts these last whole seconds…
ActionCooldownView.NUMERAL_MIN_DURATION = 4 -- …of cooldowns at least this long (never Dash)
ActionCooldownView.RETIME_TOLERANCE = 0.25 -- an end that moves less than this is the same cooldown
ActionCooldownView.REJECT_WINDOW = 0.5 -- withdrawn this soon after starting: a refused press

-- The simulation's replicated attributes the views read (their writers: Gameplay/Movement,
-- Attacks, Objective, Knockback, Ragdoll, the attack behaviors, KeepThePumpkinRules). A change to
-- any of them can move a view; the client watches exactly these.
ActionCooldownView.BODY_ATTRIBUTES = table.freeze({
	"aid", -- the body became a simulation actor (Server/Characters/CharacterService.prepare)
	"dCd", -- Dash cooldown end
	"abCd", -- Monster Attack cooldown end
	"lockEnd", -- re-grab lockout end (after a throw, a drop, a burst)
	"stunEnd",
	"ragEnd",
	"hStart",
	"pwStart",
	"phEnd",
	"gsAt",
	"twAt",
	"collEnd",
	"mon",
	"atk",
	"dHeld",
	"abHeld",
	"gHeld",
})
ActionCooldownView.PUMPKIN_ATTRIBUTES = table.freeze({
	"holder",
	"locked",
	"noGrab",
	-- Capture the Pumpkin (Gameplay/CaptureRules): the team pumpkin's owner and state
	"owner",
	"capStatus",
})

-- Which pumpkin the Grab/Throw action is about when there is more than one (Capture the Pumpkin has
-- a team pumpkin each; Keep has one, so this always picks it). Pure: the client lists what it sees.
export type PumpkinFacts = {
	holder: number, -- the actor holding it, 0 when nobody
	locked: boolean,
	owner: number, -- the owning team (Capture), 0 for the shared Keep pumpkin
	status: string?, -- Capture: HOME | HOME_REARMING | CARRIED | LOOSE | RETURNING
	distance: number, -- from the local body, studs
}

-- The index of the pumpkin the action reads, or nil with none. In order: the one the local body
-- holds (Throw), then the nearest one a press could actually take (an enemy pumpkin, or one of the
-- player's own that is LOOSE and can be sent home), then the nearest one someone else holds, then
-- the nearest at all. The second result is whether a press could take or throw that pumpkin: false
-- for the last two, where a press would do nothing (the button reads disabled).
function ActionCooldownView.focus(
	list: { PumpkinFacts },
	myTeam: number,
	actorId: number
): (number?, boolean)
	if actorId ~= 0 then
		for index, p in list do
			if p.holder == actorId then
				return index, true
			end
		end
	end
	local best: number? = nil
	local bestDistance = math.huge
	for index, p in list do
		local takeable = p.holder == 0
			and not p.locked
			and (p.owner == 0 or p.owner ~= myTeam or p.status == "LOOSE")
		if takeable and p.distance < bestDistance then
			best, bestDistance = index, p.distance
		end
	end
	if best then
		return best, true
	end
	for index, p in list do
		if p.holder ~= 0 and p.distance < bestDistance then
			best, bestDistance = index, p.distance
		end
	end
	if best then
		return best, false
	end
	bestDistance = math.huge
	for index, p in list do
		if p.distance < bestDistance then
			best, bestDistance = index, p.distance
		end
	end
	return best, false
end

-- The held flag each action's simulation input writes on the body: its rising edge is a press the
-- body's own simulation saw.
local HELD: { [ActionId]: string } = {
	Dash = "dHeld",
	MonsterAttack = "abHeld",
	GrabThrow = "gHeld",
}
ActionCooldownView.HELD = table.freeze(HELD)

function ActionCooldownView.new(): Memory
	return {
		episode = 0,
		episodeEnd = 0,
		episodeStart = 0,
		total = 0,
		cooling = false,
		pressedAt = nil,
		context = nil,
		wakeUntil = 0,
	}
end

-- The player pressed the action (a touch button went down, or the body's held flag rose), at
-- `now` on the simulation clock.
function ActionCooldownView.press(memory: Memory, now: number)
	memory.pressedAt = now
end

-- The view for one action now. Updates `memory` (episodes, the press, the wake).
function ActionCooldownView.step(memory: Memory, input: Input): View
	local now = input.now
	local ends = input.cooldownEnd
	local cooling = ends > now
	local tolerance = ActionCooldownView.RETIME_TOLERANCE

	if cooling then
		if math.abs(ends - memory.episodeEnd) > tolerance then
			-- A new cooldown. Seen late (a server snapshot, a HUD mounted part-way), it counts as
			-- long as what is left of it, so the wipe starts at its true share.
			memory.episode += 1
			memory.total = math.max(input.duration, ends - now)
			memory.episodeStart = ends - memory.total
		end
		-- Otherwise the same cooldown, re-timed (prediction and server a frame apart).
		memory.episodeEnd = ends
		memory.cooling = true
		memory.pressedAt = nil -- the press that started it, or spam the simulation ignored
	elseif memory.cooling then
		memory.cooling = false
		if ends < memory.episodeEnd - tolerance then
			-- Withdrawn before it ran out. Right after it started: a predicted press the server
			-- refused (no wake). Later: a reset (a fresh pick, a new monster), ready again.
			if now - memory.episodeStart >= ActionCooldownView.REJECT_WINDOW then
				memory.wakeUntil = now + ActionCooldownView.READY_AGAIN_SECONDS
			end
			memory.episodeEnd = ends
		else
			memory.wakeUntil = ends + ActionCooldownView.READY_AGAIN_SECONDS
		end
	end

	if input.context ~= memory.context then
		memory.context = input.context
		memory.pressedAt = nil -- a Grab answered by THROW, a Throw answered by Grab
	end

	local remaining = if cooling then ends - now else 0
	local pressedAt = memory.pressedAt
	local pressed = pressedAt ~= nil
		and now - pressedAt < ActionCooldownView.PRESS_WINDOW
		and pressedAt >= ends -- made while ready, never spam made while cooling

	local state: State
	local reason: Reason? = nil
	-- The context forbids it (over a cooldown too), or the body can't act and no cooldown already
	-- says NOT READY.
	if not input.available or (not cooling and not input.free) then
		state, reason = "DISABLED", input.reason
	elseif cooling then
		state = "COOLING"
	elseif pressed then
		state = "PRESSED"
	elseif now < memory.wakeUntil then
		state = "READY_AGAIN"
	elseif input.context ~= nil then
		state = "CONTEXT"
	else
		state = "READY"
	end
	if state == "DISABLED" or not pressed then
		memory.pressedAt = nil
	end

	local long = memory.total >= ActionCooldownView.NUMERAL_MIN_DURATION
	local numeral: number? = nil
	if state == "COOLING" and long and remaining <= ActionCooldownView.FINAL_SECONDS then
		numeral = math.max(1, math.ceil(remaining - 1e-6))
	end

	local nextCheck: number? = nil
	local function soon(seconds: number)
		if seconds > 0 and (nextCheck == nil or seconds < (nextCheck :: number)) then
			nextCheck = seconds
		end
	end
	if cooling then
		soon(remaining)
		if long then
			if remaining > ActionCooldownView.FINAL_SECONDS then
				soon(remaining - ActionCooldownView.FINAL_SECONDS)
			else
				soon(remaining - (math.ceil(remaining - 1e-6) - 1))
			end
		end
	end
	if state == "DISABLED" and input.available and input.freeAt then
		soon(input.freeAt - now)
	end
	if state == "PRESSED" and pressedAt then
		soon(pressedAt + ActionCooldownView.PRESS_WINDOW - now)
	end
	if state == "READY_AGAIN" then
		soon(memory.wakeUntil - now)
	end

	return {
		state = state,
		remaining = remaining,
		fraction = if cooling
			then math.clamp(remaining / math.max(memory.total, 1e-6), 0, 1)
			else 0,
		numeral = numeral,
		endsAt = ends,
		total = memory.total,
		episode = memory.episode,
		context = input.context,
		reason = reason,
		nextCheck = nextCheck,
	}
end

-- Ready to press (what the HUD promises): the simulation would act on a press now.
function ActionCooldownView.offered(view: View): boolean
	return view.state == "READY"
		or view.state == "CONTEXT"
		or view.state == "READY_AGAIN"
		or view.state == "PRESSED"
end

-- Everything the three actions' rules read, gathered by the client from its body (Gameplay/Actor
-- body reads), the pumpkin's attributes and its GameplayInput context, on the simulation clock.
export type Facts = {
	now: number,
	inputOn: boolean, -- the GameplayInput context is enabled (no blocking menu, in the round)
	body: boolean, -- a simulated body to act with
	canAct: boolean, -- Actor.bodyCanAct
	busy: boolean, -- Actor.bodyBusy
	freeAt: number, -- Actor.bodyBlockEnd
	dashEnd: number, -- `dCd`
	dashDuration: number, -- Gameplay/Config.DASH_COOLDOWN
	attackEnd: number, -- `abCd`
	attackDuration: number, -- the equipped attack's catalog COOLDOWN
	attackCarrier: string?, -- the equipped attack's carrier rule; nil: no attack
	carrying: boolean, -- the pumpkin's holder is this body
	objective: boolean, -- a pumpkin exists
	closed: boolean, -- the pumpkin is locked (the match is not live)
	held: boolean, -- someone holds the pumpkin
	noGrabUntil: number, -- the pumpkin's `noGrab` (right after a burst)
	lockoutUntil: number, -- `lockEnd`
	lockoutDuration: number, -- the mode's REGRAB_LOCKOUT (a longer burst lockout counts as seen)
}

-- GrabArbiter's denials that no waiting fixes: the button is DISABLED, not cooling.
local GRAB_CONTEXT: { [string]: Reason } = {
	["no objective"] = "noPumpkin",
	["match not live"] = "closed",
	["already held"] = "held",
}

-- One action's Input from the facts, by the simulation's own rules:
--   Dash          Simulation.step runs Dash only for a body that can act and is not busy, and
--                 Movement.dashInput needs `dCd` passed.
--   MonsterAttack Attacks.input: `abCd` passed, can act, not busy; Attacks.activate does nothing
--                 for a carrier whose attack is `blocked` while carrying (the catalog's rule).
--   GrabThrow     carrying: THROW (Objective.grabInput: press to charge, release to throw; no
--                 cooldown, no stun check). Otherwise GrabArbiter.denial, the server's own grab
--                 rule: no pumpkin, not live, held by someone else → DISABLED; just burst or the
--                 re-grab lockout → COOLING; stunned → DISABLED. Reach is not a button state: the
--                 world shows how far the pumpkin is.
function ActionCooldownView.input(id: ActionId, f: Facts): Input
	local base: Reason? = if not f.body then "nobody" elseif not f.inputOn then "paused" else nil
	local free = f.canAct and not f.busy
	local blocked: Reason = if f.canAct then "busy" else "stunned"
	if id == "Dash" then
		return {
			now = f.now,
			cooldownEnd = f.dashEnd,
			duration = f.dashDuration,
			available = base == nil,
			free = free,
			freeAt = f.freeAt,
			reason = base or blocked,
			context = nil,
		}
	elseif id == "MonsterAttack" then
		local reason: Reason? = base
		if reason == nil and f.attackCarrier == nil then
			reason = "noAttack"
		elseif reason == nil and f.carrying and f.attackCarrier == "blocked" then
			reason = "carrying"
		end
		return {
			now = f.now,
			cooldownEnd = f.attackEnd,
			duration = f.attackDuration,
			available = reason == nil,
			free = free,
			freeAt = f.freeAt,
			reason = reason or blocked,
			context = nil,
		}
	end
	if f.carrying then
		return {
			now = f.now,
			cooldownEnd = 0,
			duration = f.lockoutDuration,
			available = base == nil,
			free = true,
			freeAt = nil,
			reason = base,
			context = ActionCooldownView.THROW,
		}
	end
	local denial = GrabArbiter.denial({
		now = f.now,
		hasObjective = f.objective,
		closed = f.closed,
		held = f.held,
		noGrabUntil = f.noGrabUntil,
		lockoutUntil = f.lockoutUntil,
		canAct = f.canAct,
		distance = 0,
		range = 1,
	})
	local reason: Reason? = base or (if denial then GRAB_CONTEXT[denial] else nil)
	local stunned: Reason = "stunned"
	return {
		now = f.now,
		cooldownEnd = math.max(f.noGrabUntil, f.lockoutUntil),
		duration = f.lockoutDuration,
		available = reason == nil,
		free = f.canAct,
		freeAt = f.freeAt,
		reason = reason or stunned,
		context = nil,
	}
end

return table.freeze(ActionCooldownView)
