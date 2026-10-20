--!strict
-- The Gate Ticket's printed face (docs/ui/FINAL_PASS_V1_1.md §3, CURRENT-GAME state sheet): one
-- ticket, bottom-right on the Hub, that IS this Hub server's Current Game. Built from the server's
-- CurrentGame.View (query.hub `currentGame`, kept live from SpkData.CurrentGame) and the hub's
-- `actions["casual.join"]` gate. Pure: the semantic `primary` action comes from the server; this
-- module only chooses the words, the stub stamp and the status dot.
--
-- Copy rules: the big word says what pressing does (PLAY, JOIN NOW, NEXT GAME, READY, YOU'RE IN,
-- QUEUED; STEP IN only after a press, as the transition word). The status line says where the
-- round is: a dot plus words, never colour alone. Same server: nothing here ever mentions
-- finding, connecting to, travelling to or teleporting to another game.

local Shared = script.Parent.Parent
local CurrentGame = require(Shared.Platform.CurrentGame)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local SliceViews = require(script.Parent.SliceViews)

local GateTicketView = {}

-- The ticket's display states (CURRENT-GAME state sheet + the enrolled states).
export type TicketState =
	"loading" -- no view yet
	| "blocked" -- the hub refuses PLAY right now (profile loading, maintenance…)
	| "resting" -- no Casual round runs on this server
	| "upcoming" -- forming, waiting for players
	| "loadout" -- the round is choosing monsters; PLAY opens monster select
	| "live" -- in progress and join in progress is open
	| "closing" -- past the join cut-off: PLAY queues for the next one
	| "ending" -- the round is in its results
	| "full" -- at capacity
	| "underway" -- this mode takes no join-in-progress players
	| "enrolled" -- in the forming round, waiting for it to start
	| "picking" -- this player is choosing a monster
	| "ready" -- this player pressed Ready
	| "queued" -- in the next round
	| "inGame" -- playing or in the results (the ticket is not shown then)
	| "stepping" -- just pressed: the same-server transition word

-- Dot tone: always paired with words; never the only signal.
export type Dot = "soon" | "live" | "muted" | "rest" | "ok"

export type Ticket = {
	state: TicketState,
	word: string,
	status: string,
	stub: string,
	check: boolean, -- the stub carries a tick (enrolled states)
	dot: Dot,
	enabled: boolean, -- pressing does something
	primary: CurrentGame.ActionId,
	secondary: CurrentGame.ActionId?,
	-- The explicit, restrained way out of an enrollment ("Leave", "Leave queue"). Pressing the
	-- ticket itself never unenrolls.
	leave: string?,
	material: "candle" | "disabled",
	-- "Next: <Mode> · <Map>": what the Hub's rotation plays after this round (the server decides,
	-- the ticket only prints it). nil when the server names none or the ticket is mid-transition.
	nextLine: string?,
	-- "Watch": the chip that looks at the live round from the plaza (the server offers it with
	-- `view.watch`: a live round this player is not in). nil otherwise.
	watch: string?,
}

export type Options = {
	pressed: boolean?, -- the player just pressed and the server accepted: STEP IN
	readyCount: number?, -- MatchState.Ready while the round is choosing monsters
}

local function ticket(
	state: TicketState,
	word: string,
	status: string,
	stub: string,
	dot: Dot,
	primary: CurrentGame.ActionId,
	secondary: CurrentGame.ActionId?
): Ticket
	local enabled = primary ~= "DISABLED"
	local leave: string? = nil
	if secondary == "RETURN_SOCIAL" then
		if state == "picking" or state == "ready" then
			leave = "Leave"
		elseif state == "queued" or state == "enrolled" then
			leave = "Leave queue"
		end
	end
	return {
		state = state,
		word = word,
		status = status,
		stub = stub,
		check = false,
		dot = dot,
		enabled = enabled,
		primary = primary,
		secondary = secondary,
		leave = leave,
		material = if enabled then "candle" else "disabled",
		nextLine = nil,
		watch = nil,
	}
end

local function left(view: { [string]: any }, now: number?): string?
	if typeof(view.endsAt) == "number" and now then
		return SliceViews.clock(view.endsAt - now)
	end
	return nil
end

-- The semantic action for a view, from the server's `primary` when present (current servers) or
-- derived from its state and admission (an older snapshot without it).
function GateTicketView.primary(
	view: { [string]: any }
): (CurrentGame.ActionId, CurrentGame.ActionId?)
	if typeof(view.primary) == "string" then
		local primary: CurrentGame.ActionId = view.primary :: any
		local secondary: CurrentGame.ActionId? = if typeof(view.secondary) == "string"
			then view.secondary :: any
			else nil
		return primary, secondary
	end
	return CurrentGame.actions(view.state or "social", view.admission or "unavailable", view.phase)
end

local NEXT_STATUS: { [string]: { state: TicketState, status: string, stub: string } } = {
	closing = {
		state = "closing",
		status = "This round is closing · next one soon",
		stub = "CLOSING",
	},
	ending = {
		state = "ending",
		status = "This round is wrapping up · next one soon",
		stub = "ENDING",
	},
	full = { state = "full", status = "This round is full · next one soon", stub = "FULL" },
	underway = {
		state = "underway",
		status = "This round is underway · next one soon",
		stub = "LIVE",
	},
}

local function nextKind(view: { [string]: any }): string
	if view.admission == "full" then
		return "full"
	elseif view.admission == "closing" then
		return "closing"
	elseif view.reason == CurrentGame.REASONS.JOIN_CLOSED then
		return "underway"
	end
	return "ending"
end

local function buildTicket(
	view: { [string]: any }?,
	joinAction: { enabled: boolean, code: string? }?,
	serverNow: number?,
	options: Options?
): Ticket
	local o: Options = options or {}
	if not view then
		return ticket("loading", "PLAY", "Loading your stuff…", "WAIT", "muted", "DISABLED")
	end
	local primary: CurrentGame.ActionId, secondary: CurrentGame.ActionId? =
		GateTicketView.primary(view)
	local state: string = view.state or "social"
	local count = view.participants or 0
	local capacity = view.capacity or 0

	local inRound = state == "playing" or state == "postmatch"
	if o.pressed and not inRound then
		local stepping =
			ticket("stepping", "STEP IN", "Into the Gate…", "GO", "soon", primary, secondary)
		stepping.enabled = false
		return stepping
	end

	if inRound then
		local t = ticket("inGame", "YOU'RE IN", "In the game", "LIVE", "live", primary, secondary)
		t.enabled = false
		return t
	elseif state == "loadout" then
		local t = left(view, serverNow)
		return ticket(
			"picking",
			"READY",
			"Pick your monster" .. (if t then " · " .. t else ""),
			"PICK",
			"soon",
			primary,
			secondary
		)
	elseif state == "ready" or state == "queued" then
		local t: Ticket
		if state == "ready" then
			local clock = left(view, serverNow)
			t = ticket(
				"ready",
				"YOU'RE IN",
				"Ready" .. (if clock then " · starts in " .. clock else ""),
				"READY",
				"ok",
				primary,
				secondary
			)
		elseif view.queuedNext then
			t = ticket(
				"queued",
				"QUEUED",
				"You're in the next game · we'll bring you",
				"IN",
				"ok",
				primary,
				secondary
			)
		else
			-- Alone below the minimum, a Casual round counts down to a solo start (MatchLifecycle).
			local solo = if view.phase == "Waiting" and view.soloStart == true
				then left(view, serverNow)
				else nil
			t = ticket(
				"enrolled",
				"YOU'RE IN",
				if solo
					then "Starts solo in " .. solo -- short: the Leave chip shares the line
					else string.format(
						"Waiting for players · %d/%d",
						count,
						math.max(view.minPlayers or 1, 1)
					),
				"IN",
				"ok",
				primary,
				secondary
			)
		end
		t.check = true
		return t
	end

	-- Social: what PLAY does for this round.
	if joinAction and not joinAction.enabled and primary ~= "DISABLED" then
		local code = joinAction.code
		if code == "QUEUE_MODE_UNAVAILABLE" then
			return ticket(
				"resting",
				"PLAY",
				"Games are resting. Back soon.",
				"REST",
				"rest",
				"DISABLED"
			)
		end
		return ticket("blocked", "PLAY", SliceViews.errorText(code), "WAIT", "muted", "DISABLED")
	end
	if primary == "DISABLED" then
		return ticket(
			"resting",
			"PLAY",
			"Games are resting. Back soon.",
			"REST",
			"rest",
			"DISABLED"
		)
	elseif primary == "JOIN_UPCOMING" then
		return ticket(
			"upcoming",
			"PLAY",
			string.format("Starting soon · %d here", count),
			"SOON",
			"soon",
			primary
		)
	elseif primary == "OPEN_LOADOUT" then
		local t = left(view, serverNow)
		local ready = if o.readyCount then string.format(" · %d ready", o.readyCount) else ""
		return ticket(
			"loadout",
			"PLAY",
			(if t then "Starts in " .. t else "Picking monsters") .. ready,
			"SOON",
			"soon",
			primary
		)
	elseif primary == "JOIN_CURRENT" then
		local t = left(view, serverNow)
		local status = if view.phase == "Live"
			then "Live" .. (if t then " · " .. t .. " left" else "")
			else "Starting now"
		if capacity > 0 then
			status ..= string.format(" · %d/%d", count, capacity)
		end
		return ticket("live", "JOIN NOW", status, "LIVE", "live", primary)
	end
	local kind = NEXT_STATUS[nextKind(view)]
	return ticket(kind.state, "NEXT GAME", kind.status, kind.stub, "muted", "QUEUE_NEXT")
end

-- The ticket's "Next:" line from the server's rotation preview (CurrentGame.View nextModeId /
-- nextMapId), or nil when the server named none, a name is unknown, or the player is in the round.
function GateTicketView.nextLine(view: { [string]: any }?): string?
	if not view or typeof(view.nextModeId) ~= "string" or typeof(view.nextMapId) ~= "string" then
		return nil
	end
	local mode = ModeCatalog.get(view.nextModeId)
	local map = MapCatalog.get(view.nextMapId)
	if not (mode and map) then
		return nil
	end
	return GateTicketView.NEXT_PREFIX .. mode.displayName .. " · " .. map.displayName
end

GateTicketView.NEXT_PREFIX = "Next: "
GateTicketView.WATCH = "Watch"

function GateTicketView.build(
	view: { [string]: any }?,
	joinAction: { enabled: boolean, code: string? }?,
	serverNow: number?,
	options: Options?
): Ticket
	local built = buildTicket(view, joinAction, serverNow, options)
	if built.state ~= "inGame" and built.state ~= "stepping" and built.state ~= "loading" then
		built.nextLine = GateTicketView.nextLine(view)
		-- WATCH only when nothing else sits on the status line and the server offers it.
		if view and view.watch == true and built.leave == nil then
			built.watch = GateTicketView.WATCH
		end
	end
	return built
end

-- The kicker printed on the ticket's top edge ("KEEP THE PUMPKIN · CROOKED SUBURB").
function GateTicketView.kicker(modeName: string?, mapName: string?): string
	if modeName and mapName then
		return string.upper(modeName .. " · " .. mapName)
	elseif modeName then
		return string.upper(modeName)
	end
	return "CURRENT GAME"
end

-- Every word the ticket can print, for the no-travel-copy checks.
function GateTicketView.allCopy(): { string }
	local copy = {
		"PLAY",
		"JOIN NOW",
		"NEXT GAME",
		"READY",
		"YOU'RE IN",
		"QUEUED",
		"STEP IN",
		"Into the Gate…",
		"Loading your stuff…",
		"Games are resting. Back soon.",
		"Leave",
		"Leave queue",
		"You're in the next game · we'll bring you",
		"Pick your monster",
		"Starting soon",
		"Starts in",
		"Picking monsters",
		"Starting now",
		"In the game",
		"Next:",
		GateTicketView.WATCH,
	}
	for _, entry in NEXT_STATUS do
		table.insert(copy, entry.status)
		table.insert(copy, entry.stub)
	end
	return copy
end

return table.freeze(GateTicketView)
