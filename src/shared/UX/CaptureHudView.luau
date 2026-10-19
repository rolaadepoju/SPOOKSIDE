--!strict
-- The Capture the Pumpkin HUD's view model (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §3, §7, §8):
-- everything the screen draws, from what the server publishes and nothing else. Pure, so the words,
-- the Candle and the beats are headless-tested and the client only lays them out.
--
-- Inputs (ReplicatedStorage.MatchState): `Capture` (CaptureStage.hudState: phase, phaseEndsAt,
-- regulationEndsAt, scores, pumpkins, pending, outcome) and `CaptureEvents` (the latest drained
-- events of Modes/CaptureObjective). The HUD READS state, never decides it: a missed event can
-- never desync anything, the next `Capture` snapshot corrects the screen (§1 rule 6).
--
-- Clock. Every time in the payload (`phaseEndsAt`, `regulationEndsAt`, `candleEndsAt`, `looseUntil`,
-- event `at`) is the SIMULATION clock the rules ran on (the same clock as the pumpkin's `candleEnd`
-- and the body's `dCd`): the client passes `now` from CaptureClient.clock(), never
-- workspace:GetServerTimeNow().
--
-- Words (PLACEHOLDER copy; the final pass is the UX copy pass). No "first to" copy anywhere (the
-- static checks forbid it): the target is "3 captures".
--   * the Candle is a WAX CANDLE (a burning-down stub), never sparks, never the Lit Fuse;
--   * a number appears on the Candle only in its last CANDLE_WARNING seconds;
--   * Last Stand / Sudden Death replace the clock with a state plate carrying word, rule and role.

local CaptureThePumpkin = require(script.Parent.Parent.Modes.CaptureThePumpkin)
local CaptureTeamView = require(script.Parent.CaptureTeamView)
local SliceViews = require(script.Parent.SliceViews)

local CaptureHudView = {}

-- Plain strings (the Luau old solver widens literal unions in table literals); the values are:
export type PumpkinState = string -- home | rearming | carried | loose | returning | unknown
export type Side = string -- mine | theirs
export type CarrierKind = string -- you | ally | enemy

export type Plate = {
	team: number,
	name: string, -- "Moon"
	word: string, -- "MOON"
	score: number,
	pips: { boolean }, -- CAPTURES_TO_WIN pips, filled up to the score
	isMine: boolean,
}

export type Candle = {
	fraction: number, -- wax left, 1 → 0
	secondsLeft: number,
	number: number?, -- only in the last CANDLE_WARNING seconds
	guttering: boolean, -- the last CANDLE_WARNING seconds: the flame gutters (≤ 3 Hz)
}

export type Card = {
	owner: number,
	side: Side,
	state: PumpkinState,
	glyph: string, -- Ink/Icons name for the state (the words below carry the meaning too)
	label: string, -- "HOME", "STOLEN", "LOOSE"...
	detail: string?, -- who has it
	carrier: CarrierKind?,
	away: boolean, -- counts as away for the home rule (carried, loose, returning)
	candle: Candle?,
	looseSeconds: number?, -- the loose-return countdown when the server publishes it
	cracked: boolean, -- one Jostle on its carrier
	youCarry: boolean,
}

export type Phase = {
	kind: string, -- regulation | lastStand | overtime | ended
	timer: string, -- "7:42"
	secondsLeft: number,
	word: string?, -- "LAST STAND" / "SUDDEN DEATH": the state plate's word
	rule: string?,
	role: string?,
	bar: number?, -- the remaining share of the phase cap, 1 → 0 (state plate only)
	final: boolean, -- the last 10 s of a phase: the clock enlarges (never flashes)
}

export type Prompt = { kind: string, text: string, detail: string? } -- pending | stolen | carry

export type Hud = {
	myTeam: number, -- 0 for a spectator (team 1 is then shown as "mine")
	mine: Plate,
	theirs: Plate,
	phase: Phase,
	cards: { mine: Card, theirs: Card },
	prompt: Prompt?,
	carrying: boolean,
	jostled: boolean,
	pendingMine: boolean,
	ended: boolean,
	outcome: Outcome?,
}

export type Outcome = { kind: string, team: number?, reason: string? } -- kind: win | draw
export type RulesCard = { headline: string, lines: { string } }

export type Beat = {
	kind: string, -- the event kind
	text: string, -- the feed / banner line
	detail: string?,
	tone: string, -- good | bad | neutral
	banner: boolean, -- also a top-centre banner (≤ 2 s)
	cue: string?, -- SoundRegistry cue
	team: number?, -- the team the beat is about (for the mark on the banner)
}

export type Context = {
	myTeam: number,
	myUserId: number,
	nameOf: (number) -> string,
}

CaptureHudView.TARGET = CaptureThePumpkin.CAPTURES_TO_WIN
CaptureHudView.CANDLE_SECONDS = CaptureThePumpkin.CANDLE_TIME
CaptureHudView.CANDLE_WARNING = CaptureThePumpkin.CANDLE_WARNING
CaptureHudView.BANNER_SECONDS = 2
CaptureHudView.FEED_LINES = 2
CaptureHudView.FEED_SECONDS = 3
CaptureHudView.RULES_SECONDS = 8
CaptureHudView.RULES_LIMIT = 3 -- the rules card shows at the start of the first 3 rounds a session
CaptureHudView.PROMPT_SECONDS = 6
CaptureHudView.CARRY_PROMPT_LIMIT = 3 -- "Throw to pass" shows for the first 3 carries a session

-- The one-liner card at round start (Mode card, §7): the headline is the mode's line, then the two
-- rules a new player gets wrong (own pumpkin home, three captures).
CaptureHudView.RULES = table.freeze({
	headline = "Steal theirs. Bring it home. Keep yours.",
	-- Most important first: a short card (a phone) shows only the first lines that fit.
	lines = table.freeze({
		"Your own pumpkin must be home to score.",
		"Three captures wins.",
		"Grab their pumpkin and carry it to your Hearth.",
	}),
})

-- JSON decoding turns {[1]=a,[2]=b} into an array and {["1"]=a} into an object: read either.
local function keyed(map: any, key: number): any
	if type(map) ~= "table" then
		return nil
	end
	local value = map[key]
	if value == nil then
		value = map[tostring(key)]
	end
	return value
end
CaptureHudView.keyed = keyed

function CaptureHudView.scoreOf(scores: any, team: number): number
	local value = keyed(scores, team)
	return if type(value) == "number" then math.max(0, math.floor(value)) else 0
end

local STATE_OF: { [string]: PumpkinState } = {
	HOME = "home",
	HOME_REARMING = "rearming",
	CARRIED = "carried",
	LOOSE = "loose",
	RETURNING = "returning",
}

-- Shape-first glyph per state (§2): the pumpkin on its stand, the stand with a lock tick, a hand,
-- a bounce, a wisp curling home. Names from UI/Ink/Icons.
local GLYPH: { [string]: string } = {
	home = "pumpkin",
	rearming = "lock",
	carried = "grab",
	loose = "dash",
	returning = "curl",
	unknown = "pumpkin",
}

function CaptureHudView.stateOf(status: unknown): PumpkinState
	local found = if type(status) == "string" then STATE_OF[status] else nil
	if found then
		return found
	end
	return "unknown"
end

function CaptureHudView.glyphFor(state: PumpkinState): string
	return GLYPH[state]
end

-- A pumpkin that counts as AWAY for the home rule (§4.1): everything but home and rearming.
function CaptureHudView.isAway(state: PumpkinState): boolean
	return state == "carried" or state == "loose" or state == "returning"
end

-- The Candle of an away-run (§4.2): wax left from the published end, a number only in the last
-- CANDLE_WARNING seconds. nil with no run, with the Candle disabled, or once it has burned out.
function CaptureHudView.candle(endsAt: unknown, now: number): Candle?
	local total = CaptureHudView.CANDLE_SECONDS
	if type(endsAt) ~= "number" or endsAt <= 0 or total <= 0 then
		return nil
	end
	local left = endsAt - now
	local guttering = left <= CaptureHudView.CANDLE_WARNING
	return {
		fraction = math.clamp(left / total, 0, 1),
		secondsLeft = math.max(0, left),
		number = if guttering then math.max(0, math.ceil(left)) else nil,
		guttering = guttering,
	}
end

-- "You" for the local player, else the name.
local function who(userId: unknown, ctx: Context): (string, CarrierKind?)
	if type(userId) ~= "number" or userId == 0 then
		return "A monster", nil
	end
	if userId == ctx.myUserId then
		return "You", "you"
	end
	return ctx.nameOf(userId), nil
end

local function cardFor(raw: any, owner: number, side: Side, now: number, ctx: Context): Card
	local state = CaptureHudView.stateOf(if raw then raw.status else nil)
	local carrierId = if raw then raw.carrier else nil
	local name, kind = who(carrierId, ctx)
	local detail: string? = nil
	local carrier: CarrierKind? = nil
	if state == "carried" and type(carrierId) == "number" then
		-- The carrier of a pumpkin is on the other team from its owner (owners never carry).
		carrier = kind or (if side == "mine" then "enemy" else "ally")
		detail = if kind == "you" then "You have it" else name .. " has it"
	end
	local label: string
	if side == "mine" then
		label = if state == "home"
			then "HOME"
			elseif state == "rearming" then "HOME · LOCKED"
			elseif state == "carried" then "STOLEN"
			elseif state == "loose" then "LOOSE"
			elseif state == "returning" then "RETURNING"
			else "—"
	else
		label = if state == "home"
			then "AT THEIR HEARTH"
			elseif state == "rearming" then "LOCKED"
			elseif state == "carried" then (if kind == "you" then "YOU CARRY" else "OURS")
			elseif state == "loose" then "LOOSE"
			elseif state == "returning" then "GOING HOME"
			else "—"
	end
	local away = CaptureHudView.isAway(state)
	local loose: number? = nil
	if state == "loose" and raw and type(raw.looseUntil) == "number" then
		loose = math.max(0, raw.looseUntil - now)
	end
	return {
		owner = owner,
		side = side,
		state = state,
		glyph = GLYPH[state],
		label = label,
		detail = detail,
		carrier = carrier,
		away = away,
		candle = if state == "carried" or state == "loose"
			then CaptureHudView.candle(if raw then raw.candleEndsAt else nil, now)
			else nil,
		looseSeconds = loose,
		cracked = state == "carried" and type(raw) == "table" and (raw.jostles or 0) >= 1,
		youCarry = kind == "you" and state == "carried",
	}
end

local function plateFor(team: number, scores: any, mine: boolean): Plate
	local kit = CaptureTeamView.kit(team)
	local score = CaptureHudView.scoreOf(scores, team)
	local pips = {}
	for index = 1, CaptureHudView.TARGET do
		pips[index] = index <= score
	end
	return {
		team = team,
		name = if kit then kit.name else "Team",
		word = if kit then kit.word else "TEAM",
		score = score,
		pips = pips,
		isMine = mine,
	}
end

local function phaseFor(snapshot: any, now: number, scores: any, mineTeam: number): Phase
	local phase = if type(snapshot) == "table" then snapshot.phase else nil
	local regulationEnds = if type(snapshot) == "table" then snapshot.regulationEndsAt else nil
	local phaseEnds = if type(snapshot) == "table" then snapshot.phaseEndsAt else nil
	if phase == "LAST_STAND" then
		local left = if type(phaseEnds) == "number" then math.max(0, phaseEnds - now) else 0
		local mineScore = CaptureHudView.scoreOf(scores, mineTeam)
		local theirScore = CaptureHudView.scoreOf(scores, CaptureTeamView.other(mineTeam))
		local leaderTeam = if mineScore >= theirScore
			then mineTeam
			else CaptureTeamView.other(mineTeam)
		local leaderKit = CaptureTeamView.kit(leaderTeam)
		local iLead = leaderTeam == mineTeam
		return {
			kind = "lastStand",
			timer = SliceViews.clock(left),
			secondsLeft = left,
			word = "LAST STAND",
			rule = (if leaderKit then leaderKit.name else "The leader")
				.. "'s pumpkin is still out",
			role = if iLead then "Get yours back to win" else "Score now to force Sudden Death",
			bar = math.clamp(left / CaptureThePumpkin.LAST_STAND.duration, 0, 1),
			final = left <= 10,
		}
	elseif phase == "OVERTIME" then
		local left = if type(phaseEnds) == "number" then math.max(0, phaseEnds - now) else 0
		return {
			kind = "overtime",
			timer = SliceViews.clock(left),
			secondsLeft = left,
			word = "SUDDEN DEATH",
			rule = "Next capture wins · home rule off",
			role = "Score first. Stop their carrier.",
			bar = math.clamp(left / CaptureThePumpkin.OVERTIME.duration, 0, 1),
			final = left <= 10,
		}
	elseif phase == "ENDED" then
		return {
			kind = "ended",
			timer = SliceViews.clock(0),
			secondsLeft = 0,
			final = false,
		}
	end
	local left = if type(regulationEnds) == "number" then math.max(0, regulationEnds - now) else 0
	return {
		kind = "regulation",
		timer = SliceViews.clock(left),
		secondsLeft = left,
		final = left <= 10 and type(regulationEnds) == "number",
	}
end

local function pendingFor(snapshot: any, userId: number): boolean
	local pending = if type(snapshot) == "table" then snapshot.pending else nil
	if type(pending) ~= "table" then
		return false
	end
	for _, row in pending do
		if type(row) == "table" and row.carrier == userId then
			return true
		end
	end
	return false
end

-- The HUD for this player. `snapshot` is the decoded `Capture` JSON (nil before the first
-- publish), `myTeam` the local player's team (0 = none: team 1 is "mine"), `now` the simulation
-- clock.
function CaptureHudView.build(snapshot: any, myTeam: number, now: number, ctx: Context): Hud
	local shown = if CaptureTeamView.isTeam(myTeam) then myTeam else 1
	local theirTeam = CaptureTeamView.other(shown)
	local scores = if type(snapshot) == "table" then snapshot.scores else nil
	local pumpkins = if type(snapshot) == "table" then snapshot.pumpkins else nil
	local mineCard = cardFor(keyed(pumpkins, shown), shown, "mine", now, ctx)
	local theirCard = cardFor(keyed(pumpkins, theirTeam), theirTeam, "theirs", now, ctx)
	local phase = phaseFor(snapshot, now, scores, shown)
	local carrying = theirCard.youCarry or mineCard.youCarry
	local pendingMine = pendingFor(snapshot, ctx.myUserId)
	local prompt: Prompt? = nil
	if pendingMine and myTeam == shown then
		prompt = {
			kind = "pending",
			text = "Your pumpkin must be home to score",
			detail = "Hold here until it's back, or go get it.",
		}
	elseif myTeam == shown and mineCard.state == "carried" and not carrying then
		prompt = {
			kind = "stolen",
			text = "Your pumpkin was stolen!",
			detail = mineCard.detail,
		}
	elseif carrying then
		prompt = { kind = "carry", text = "Throw to pass", detail = "Hold to charge" }
	end
	local outcome: Outcome? = nil
	local rawOutcome = if type(snapshot) == "table" then snapshot.outcome else nil
	if type(rawOutcome) == "table" and (rawOutcome.kind == "win" or rawOutcome.kind == "draw") then
		outcome = {
			kind = rawOutcome.kind :: string,
			team = if rawOutcome.kind == "win" then rawOutcome.team else nil,
			reason = rawOutcome.reason,
		}
	end
	return {
		myTeam = myTeam,
		mine = plateFor(shown, scores, true),
		theirs = plateFor(theirTeam, scores, false),
		phase = phase,
		cards = { mine = mineCard, theirs = theirCard },
		prompt = prompt,
		carrying = carrying,
		jostled = carrying and theirCard.cracked,
		pendingMine = pendingMine,
		ended = phase.kind == "ended",
		outcome = outcome,
	}
end

-- Rules card gating (the first RULES_LIMIT rounds a session). Counts the showing.
function CaptureHudView.rulesCard(counts: { [string]: number }): RulesCard?
	local shown = counts.rules or 0
	if shown >= CaptureHudView.RULES_LIMIT then
		return nil
	end
	counts.rules = shown + 1
	return CaptureHudView.RULES
end

-- The carry prompt shows for the first CARRY_PROMPT_LIMIT carries a session. Counts the showing.
function CaptureHudView.carryPrompt(counts: { [string]: number }): boolean
	local shown = counts.carry or 0
	if shown >= CaptureHudView.CARRY_PROMPT_LIMIT then
		return false
	end
	counts.carry = shown + 1
	return true
end

-- Events ----------------------------------------------------------------------------------------

-- The events newer than `lastSeq` (ascending seq) and the new high-water mark. `lastSeq` nil is the
-- first read of a client that joined mid-match: nothing is new, the current batch is the baseline.
-- A batch whose highest seq is below `lastSeq` is a new round (the counter restarted).
function CaptureHudView.fresh(lastSeq: number?, events: any): ({ { [string]: any } }, number)
	local list = {}
	local highest = 0
	if type(events) == "table" then
		for _, event in events do
			if type(event) == "table" and type(event.seq) == "number" then
				table.insert(list, event)
				highest = math.max(highest, event.seq)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.seq < b.seq
	end)
	if lastSeq == nil then
		return {}, highest
	end
	local floor = lastSeq
	if #list > 0 and highest < lastSeq then
		floor = 0
	end
	local out = {}
	for _, event in list do
		if event.seq > floor then
			table.insert(out, event)
		end
	end
	return out, math.max(floor, highest)
end

local function scoreLine(scores: any, ctx: Context): string
	local shown = if CaptureTeamView.isTeam(ctx.myTeam) then ctx.myTeam else 1
	return string.format(
		"%d–%d",
		CaptureHudView.scoreOf(scores, shown),
		CaptureHudView.scoreOf(scores, CaptureTeamView.other(shown))
	)
end

local function wordOf(team: unknown): string
	local kit = CaptureTeamView.kit(team)
	return if kit then kit.word else "A team"
end

local function nameWord(team: unknown): string
	local kit = CaptureTeamView.kit(team)
	return if kit then kit.name else "A team"
end

-- The beat an event makes for this player, or nil (most events change nothing the player reads).
-- Cues are SoundRegistry names: team-relative ("ours" vs "theirs" sound different, §8).
function CaptureHudView.describe(event: { [string]: any }, ctx: Context): Beat?
	local kind = event.kind
	local mineTeam = if CaptureTeamView.isTeam(ctx.myTeam) then ctx.myTeam else 1
	if kind == "PumpkinStolen" then
		local owner = event.owner or event.pumpkin
		if owner == mineTeam then
			return {
				kind = event.kind :: string,
				text = nameWord(event.team) .. " stole your pumpkin",
				tone = "bad",
				banner = true,
				cue = "Capture_StolenMine",
				team = event.team,
			}
		end
		return {
			kind = event.kind :: string,
			text = if event.team == mineTeam
				then "Your team stole their pumpkin"
				else nameWord(event.team) .. " stole a pumpkin",
			tone = if event.team == mineTeam then "good" else "neutral",
			banner = false,
			cue = "Capture_StolenTheirs",
			team = event.team,
		}
	elseif kind == "Captured" then
		local team = event.team
		local ours = team == mineTeam
		local carrierName = who(event.carrier, ctx)
		return {
			kind = event.kind :: string,
			text = string.format("%s captured · %s", nameWord(team), scoreLine(event.scores, ctx)),
			detail = carrierName,
			tone = if ours then "good" else "bad",
			banner = true,
			cue = if ours then "Capture_ScoredMine" else "Capture_ScoredTheirs",
			team = team,
		}
	elseif kind == "PumpkinReturned" then
		local reason = event.reason
		if reason == "scored" then
			return nil -- Captured already told the story
		end
		local owner = event.owner or event.pumpkin
		local mineBack = owner == mineTeam
		local text: string
		if reason == "candle" then
			text = if mineBack
				then "The Candle ran out · yours is going home"
				else "The Candle ran out"
		elseif reason == "recovered" then
			text = if mineBack then "Your pumpkin is going home" else "They took it back"
		else
			text = if mineBack then "Your pumpkin is going home" else "Their pumpkin is going home"
		end
		return {
			kind = event.kind :: string,
			text = text,
			tone = if mineBack then "good" else "neutral",
			banner = reason == "recovered" and mineBack,
			cue = if mineBack then "Capture_ReturnedMine" else "Capture_ReturnedTheirs",
			team = owner,
		}
	elseif kind == "PumpkinHome" then
		local owner = event.owner or event.pumpkin
		if owner == mineTeam then
			return {
				kind = event.kind :: string,
				text = "Your pumpkin is home",
				tone = "good",
				banner = false,
				team = owner,
			}
		end
		return nil
	elseif kind == "PhaseChanged" then
		if event.phase == "LAST_STAND" then
			return {
				kind = event.kind :: string,
				text = "LAST STAND",
				detail = "A pumpkin is still out",
				tone = "neutral",
				banner = true,
				cue = "Capture_LastStand",
			}
		elseif event.phase == "OVERTIME" then
			return {
				kind = event.kind :: string,
				text = "SUDDEN DEATH",
				detail = "Next capture wins",
				tone = "neutral",
				banner = true,
				cue = "Capture_Overtime",
			}
		end
		return nil
	elseif kind == "CandleWarning" then
		local owner = event.pumpkin or event.owner
		return {
			kind = event.kind :: string,
			text = if owner == mineTeam
				then "Your pumpkin's Candle is guttering"
				else "Their pumpkin's Candle is guttering",
			tone = "neutral",
			banner = false,
			cue = "Capture_CandleWarn",
			team = owner,
		}
	elseif kind == "Jostled" then
		if event.carrier == ctx.myUserId then
			return {
				kind = event.kind :: string,
				text = "Jostled! One more and you fumble",
				tone = "bad",
				banner = false,
				cue = "Capture_Jostle",
			}
		end
		return nil
	elseif kind == "PumpkinDropped" then
		if
			event.carrier == ctx.myUserId and (event.cause == "fumble" or event.cause == "heavy")
		then
			return {
				kind = event.kind :: string,
				text = "Fumble!",
				tone = "bad",
				banner = false,
				cue = "Capture_Fumble",
			}
		end
		return nil
	elseif kind == "CapturePending" then
		if event.carrier == ctx.myUserId then
			return {
				kind = event.kind :: string,
				text = "Waiting for your pumpkin",
				tone = "neutral",
				banner = false,
				cue = "Capture_Pending",
			}
		end
		return nil
	end
	return nil
end

-- The cue names this module can ask for, for the registry spec.
CaptureHudView.CUES = table.freeze({
	"Capture_StolenMine",
	"Capture_StolenTheirs",
	"Capture_ReturnedMine",
	"Capture_ReturnedTheirs",
	"Capture_ScoredMine",
	"Capture_ScoredTheirs",
	"Capture_LastStand",
	"Capture_Overtime",
	"Capture_CandleWarn",
	"Capture_Jostle",
	"Capture_Fumble",
	"Capture_Pending",
})

-- A short line for the "who has what" subtitle of a card, for screen readers and the row text.
function CaptureHudView.cardLine(card: Card): string
	local parts = { card.label }
	if card.detail then
		table.insert(parts, card.detail)
	end
	local candle = card.candle
	if candle and candle.number then
		table.insert(parts, tostring(candle.number))
	end
	return table.concat(parts, " · ")
end

CaptureHudView.wordOf = wordOf

return table.freeze(CaptureHudView)
