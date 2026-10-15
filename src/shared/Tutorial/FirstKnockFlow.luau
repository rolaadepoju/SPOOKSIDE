--!strict
-- The First Knock's stage machine (docs/tutorial/THE_FIRST_KNOCK.md). Pure and server-driven: a
-- stage advances only on its own event, and the server produces every event from what it observes
-- (positions, the real Keep the Pumpkin simulation, its own commits). A client never sends a stage
-- event; the only client requests (the Monster Hall pick, "try again" after a failed transfer) are
-- checked against the current stage by the server before they can produce one.
--
--   ARRIVAL         Arrived         the player has control and has moved (or a moment passed)
--   KNOCK           Knocked         pressed Grab at the knock door (server sees the press in range)
--   DASH            DashedThrough   crossed the closing inner gate
--   GRAB            Grabbed         holds the pumpkin (the real grab)
--   THROW_QUICK     QuickThrow      a throw with charge below the heavy threshold
--   THROW_HEAVY     HeavyThrow      a charged throw (KeepThePumpkin.CHARGED_THROW or more)
--   LIT_FUSE        FuseBurst       the real Lit Fuse burst while the player held the pumpkin
--   MONSTER_CHOICE  MonsterChosen   the Monster Hall pick, validated and saved by the server
--   MONSTER_ATTACK  AttackUsed      the real attack activated (abAt); never needs a hit (Ghost)
--   FINAL_TEST      BellRang        the short timed Keep round ended with real score > 0
--   REWARD          RewardCommitted completion and the reward are committed durably, once
--   GATE_OPEN       GateOpened      the gate presentation finished; the transfer starts
--   COMPLETE        (terminal)
--
-- Fallbacks (no softlocks): a lesson that keeps getting the "wrong" action accepts the action it
-- got after MISSES_TO_ACCEPT tries (a heavy throw in the quick lesson, a quick throw in the heavy
-- one), and FINAL_TEST with no score simply runs again.

export type Stage =
	"ARRIVAL"
	| "KNOCK"
	| "DASH"
	| "GRAB"
	| "THROW_QUICK"
	| "THROW_HEAVY"
	| "LIT_FUSE"
	| "MONSTER_CHOICE"
	| "MONSTER_ATTACK"
	| "FINAL_TEST"
	| "REWARD"
	| "GATE_OPEN"
	| "COMPLETE"

export type Event =
	"Arrived"
	| "Knocked"
	| "DashedThrough"
	| "Grabbed"
	| "QuickThrow"
	| "HeavyThrow"
	| "FuseBurst"
	| "MonsterChosen"
	| "AttackUsed"
	| "BellRang"
	| "RewardCommitted"
	| "GateOpened"

export type State = {
	stage: Stage,
	index: number,
	enteredAt: number, -- server time the current stage started
	misses: number, -- wrong-but-related actions in the current stage (fallback counter)
	attempts: number, -- FINAL_TEST runs, DASH tries
	monster: string?, -- the Monster Hall pick
	finalScore: number?, -- score at the bell of the passing final test
}

export type Result = {
	accepted: boolean,
	reason: string?, -- "wrongStage" | "noScore" | "complete" | "unknownEvent"
	stage: Stage, -- the stage after the event
	advanced: boolean,
}

local FirstKnockFlow = {}

FirstKnockFlow.STAGES = table.freeze({
	"ARRIVAL",
	"KNOCK",
	"DASH",
	"GRAB",
	"THROW_QUICK",
	"THROW_HEAVY",
	"LIT_FUSE",
	"MONSTER_CHOICE",
	"MONSTER_ATTACK",
	"FINAL_TEST",
	"REWARD",
	"GATE_OPEN",
	"COMPLETE",
} :: { Stage })

-- The event that completes each stage.
FirstKnockFlow.COMPLETES = table.freeze({
	ARRIVAL = "Arrived",
	KNOCK = "Knocked",
	DASH = "DashedThrough",
	GRAB = "Grabbed",
	THROW_QUICK = "QuickThrow",
	THROW_HEAVY = "HeavyThrow",
	LIT_FUSE = "FuseBurst",
	MONSTER_CHOICE = "MonsterChosen",
	MONSTER_ATTACK = "AttackUsed",
	FINAL_TEST = "BellRang",
	REWARD = "RewardCommitted",
	GATE_OPEN = "GateOpened",
} :: { [string]: Event })

-- Related actions that count as a miss (then, after MISSES_TO_ACCEPT, as success).
local NEAR_MISS: { [string]: Event } = {
	THROW_QUICK = "HeavyThrow",
	THROW_HEAVY = "QuickThrow",
}

FirstKnockFlow.MISSES_TO_ACCEPT = 3 -- TUNABLE

-- Stages the player can be "in" for the gameplay rules: the Keep rules score and heat the fuse
-- only from the Lit Fuse lesson on (before it, grab and throw are taught without a ticking fuse).
local RULES_ACTIVE: { [string]: boolean } = { LIT_FUSE = true, FINAL_TEST = true }

-- Stages after which Roblox's Reset Character is switched off (the reward and gate beats).
local RESET_LOCKED: { [string]: boolean } = { REWARD = true, GATE_OPEN = true, COMPLETE = true }

local KNOWN_EVENT: { [string]: boolean } = {}
for _, event in FirstKnockFlow.COMPLETES do
	KNOWN_EVENT[event] = true
end

function FirstKnockFlow.new(now: number): State
	return {
		stage = "ARRIVAL",
		index = 1,
		enteredAt = now,
		misses = 0,
		attempts = 0,
	}
end

function FirstKnockFlow.indexOf(stage: Stage): number
	return table.find(FirstKnockFlow.STAGES, stage) or 0
end

function FirstKnockFlow.isComplete(state: State): boolean
	return state.stage == "COMPLETE"
end

function FirstKnockFlow.rulesActive(state: State): boolean
	return RULES_ACTIVE[state.stage] == true
end

function FirstKnockFlow.resetLocked(state: State): boolean
	return RESET_LOCKED[state.stage] == true
end

-- At or past `stage` (used by presentation and the world: doors stay open once passed).
function FirstKnockFlow.reached(state: State, stage: Stage): boolean
	return state.index >= FirstKnockFlow.indexOf(stage)
end

local function advance(state: State, now: number)
	state.index += 1
	state.stage = FirstKnockFlow.STAGES[state.index]
	state.enteredAt = now
	state.misses = 0
	state.attempts = 0
end

export type EventData = {
	monster: string?, -- MonsterChosen
	score: number?, -- BellRang
}

-- Records one server-observed event. Only the current stage's event (or, after enough misses, its
-- near-miss) advances; everything else is refused with a reason and changes nothing but counters.
function FirstKnockFlow.record(state: State, event: Event, now: number, data: EventData?): Result
	if not KNOWN_EVENT[event] then
		return { accepted = false, reason = "unknownEvent", stage = state.stage, advanced = false }
	end
	if state.stage == "COMPLETE" then
		return { accepted = false, reason = "complete", stage = state.stage, advanced = false }
	end
	local expected = FirstKnockFlow.COMPLETES[state.stage]
	if event ~= expected then
		if NEAR_MISS[state.stage] == event then
			state.misses += 1
			if state.misses >= FirstKnockFlow.MISSES_TO_ACCEPT then
				advance(state, now)
				return { accepted = true, stage = state.stage, advanced = true }
			end
		end
		return { accepted = false, reason = "wrongStage", stage = state.stage, advanced = false }
	end
	if event == "MonsterChosen" then
		local monster = data and data.monster
		if typeof(monster) ~= "string" then
			return { accepted = false, reason = "wrongStage", stage = state.stage, advanced = false }
		end
		state.monster = monster
	elseif event == "BellRang" then
		local score = data and data.score or 0
		state.attempts += 1
		if typeof(score) ~= "number" or score <= 0 then
			-- Nothing held before the bell: the final test runs again (no fail state).
			return { accepted = false, reason = "noScore", stage = state.stage, advanced = false }
		end
		state.finalScore = score
	end
	advance(state, now)
	return { accepted = true, stage = state.stage, advanced = true }
end

-- A short public view for the client (published to the player's own SpkData). No secrets.
export type View = {
	stage: Stage,
	index: number,
	total: number,
	enteredAt: number,
	misses: number,
	monster: string?,
}

function FirstKnockFlow.view(state: State): View
	return {
		stage = state.stage,
		index = state.index,
		total = #FirstKnockFlow.STAGES,
		enteredAt = state.enteredAt,
		misses = state.misses,
		monster = state.monster,
	}
end

return table.freeze(FirstKnockFlow)
