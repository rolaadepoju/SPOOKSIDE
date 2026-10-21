--!strict
-- Player-facing words and states for Custom Matches (docs/modes/CUSTOM_MATCHES.md): the Hub's
-- CUSTOM panel (JOIN with a code, CREATE) and the lobby on the Custom's Match server. Pure: built
-- from the server's answers (custom.options, custom.lobby / the "customLobby" push) so every
-- string and state is headless-tested; the client screens only lay it out. No backend vocabulary
-- reaches a player (ERROR_STATES_UX).

local CustomGameCode = require(script.Parent.Parent.CustomGames.CustomGameCode)
local SliceViews = require(script.Parent.SliceViews)

local CustomView = {}

CustomView.NO_PROGRESS = "Custom games are just for fun: no XP, Coins, rank or Mastery."

local ERRORS: { [string]: string } = {
	CUSTOM_CODE_INVALID = "Codes are 6 letters and numbers. Check it and try again.",
	CUSTOM_NOT_FOUND = "No game with that code. Check it and try again.",
	CUSTOM_EXPIRED = "That code has expired.",
	CUSTOM_CLOSED = "That game has closed.",
	CUSTOM_PRIVATE = "That game is for the host's friends only.",
	CUSTOM_FULL = "That game is full.",
	CUSTOM_IN_PROGRESS = "That game has already started.",
	CUSTOM_CONFIG_INVALID = "Those settings can't be used right now.",
	CUSTOM_HOST_LIMIT = "You already have a custom game open.",
	CUSTOM_NO_SPECTATORS = "That game has no spectator seats.",
	CUSTOM_NOT_HOST = "Only the host can do that.",
	CUSTOM_STARTED = "The game has already started.",
	CUSTOM_NEED_PLAYERS = "Waiting for more players.",
	CUSTOM_LIMIT_TOO_LOW = "More players are here than that limit.",
	CUSTOM_BUSY = "Hang on, the last change is still being set up.",
	CUSTOM_NOT_RESULTS = "The next round is already being set up.",
	REQUEST_INVALID = "That setting isn't available for this game.",
	RATE_LIMITED = "One sec… try again in a moment.",
}

function CustomView.errorText(code: string?): string
	return (code and ERRORS[code]) or SliceViews.errorText(code)
end

-- What the code box keeps of what was typed: upper case, only code characters, at most six.
-- (Spaces and dashes are dropped; ambiguous characters never appear in a code.)
function CustomView.sanitizeInput(text: string): string
	local out = {}
	for index = 1, math.min(#text, 64) do
		local char = string.upper(string.sub(text, index, index))
		if string.find(CustomGameCode.ALPHABET, char, 1, true) then
			table.insert(out, char)
			if #out >= CustomGameCode.LENGTH then
				break
			end
		end
	end
	return table.concat(out)
end

export type CodeEntry = { code: string?, ready: boolean, hint: string }

-- The JOIN box's state for `text` (already sanitized or not).
function CustomView.codeEntry(text: string): CodeEntry
	local clean = CustomView.sanitizeInput(text)
	local code = CustomGameCode.normalize(clean)
	if code then
		return { code = code, ready = true, hint = "Press JOIN" }
	end
	local missing = CustomGameCode.LENGTH - #clean
	return {
		code = nil,
		ready = false,
		hint = if #clean == 0
			then "Enter the 6-character code from the host"
			else string.format("%d more", missing),
	}
end

-- "Standard · 4:00".
function CustomView.lengthLabel(label: string, seconds: number): string
	return string.format("%s · %s", label, SliceViews.clock(seconds))
end

export type Choice = { id: string, label: string, selected: boolean }

-- One short line per mode: how it plays, as the player meets it (never the rules engine's words).
CustomView.MODE_RULES = table.freeze({
	keep_the_pumpkin = "Everyone for themselves: hold the pumpkin longest to win.",
	capture_the_pumpkin = "Two teams: steal the other pumpkin and bring it home while yours is home.",
} :: { [string]: string })

-- "Needs 4 players to start" (the server's real minimum for the mode).
function CustomView.needsText(minPlayers: number): string
	return string.format(
		"Needs %d player%s to start",
		minPlayers,
		if minPlayers == 1 then "" else "s"
	)
end

-- The mode's one-line rules and its real start minimum.
function CustomView.rulesLine(modeId: string, minPlayers: number): string
	local rules = CustomView.MODE_RULES[modeId]
	local needs = CustomView.needsText(minPlayers) .. "."
	return if rules then rules .. " " .. needs else needs
end

-- Seconds under which an unstarted lobby warns that it will close (CustomLobby.IDLE_SECONDS).
CustomView.IDLE_WARNING_SECONDS = 120

-- The mode entry of custom.options for `modeId` (the first when it is not offered). Older answers
-- without `modes` describe one mode at the top level.
function CustomView.modeOption(options: any, modeId: string?): any?
	if typeof(options) ~= "table" then
		return nil
	end
	local modes = options.modes
	if typeof(modes) ~= "table" or #modes == 0 then
		return options
	end
	for _, mode in modes do
		if mode.id == modeId then
			return mode
		end
	end
	return modes[1]
end

-- The CREATE choices from custom.options and the current picks.
export type CreateView = {
	open: boolean, -- false: nothing can be created here right now
	note: string?,
	modeId: string?, -- the mode the picks apply to
	modes: { Choice },
	maps: { Choice },
	durations: { Choice },
	limitMin: number,
	limitMax: number,
	rules: string, -- the mode's one-line rules and its real start minimum
}

function CustomView.create(
	options: any,
	mapId: string?,
	durationId: string?,
	modeId: string?
): CreateView
	local modes: { Choice } = {}
	local maps: { Choice } = {}
	local durations: { Choice } = {}
	local mode = CustomView.modeOption(options, modeId)
	if typeof(options) ~= "table" or typeof(mode) ~= "table" then
		return {
			open = false,
			note = "Custom games aren't available right now.",
			modeId = nil,
			modes = modes,
			maps = maps,
			durations = durations,
			limitMin = 2,
			limitMax = 16,
			rules = "",
		}
	end
	local chosen = tostring(mode.id or options.modeId or "")
	for _, entry in if typeof(options.modes) == "table" then options.modes else {} do
		table.insert(modes, {
			id = tostring(entry.id),
			label = tostring(entry.name),
			selected = entry.id == chosen,
		})
	end
	for _, map in if typeof(mode.maps) == "table" then mode.maps else {} do
		table.insert(maps, {
			id = tostring(map.id),
			label = tostring(map.name),
			selected = map.id == mapId,
		})
	end
	for _, preset in if typeof(mode.durations) == "table" then mode.durations else {} do
		table.insert(durations, {
			id = tostring(preset.id),
			label = CustomView.lengthLabel(tostring(preset.label), tonumber(preset.seconds) or 0),
			selected = preset.id == durationId,
		})
	end
	local startMin = tonumber(mode.minPlayers) or 2
	return {
		open = #maps > 0,
		note = if #maps == 0 then "No maps are open for custom games right now." else nil,
		modeId = if chosen ~= "" then chosen else nil,
		modes = modes,
		maps = maps,
		durations = durations,
		limitMin = tonumber(mode.limitMin) or tonumber(mode.minPlayers) or 2,
		limitMax = tonumber(mode.maxPlayers) or 16,
		rules = CustomView.rulesLine(chosen, startMin),
	}
end

export type Row = { userId: number, name: string, host: boolean, you: boolean }

export type LobbyView = {
	code: string,
	mode: string, -- the mode's name
	modeId: string,
	rules: string, -- one line: how it plays and the real start minimum
	roster: { Row },
	count: string, -- "3 / 8 players"
	limit: string, -- "8 players"
	length: string, -- "Standard · 4:00"
	map: string,
	mapId: string,
	host: boolean, -- the viewer hosts: settings and START are theirs
	editable: boolean, -- settings may change now (host, lobby)
	start: { visible: boolean, enabled: boolean, hint: string },
	status: string,
	round: number, -- rounds this session has played
	warning: string?, -- the idle closeout, shortly before it happens
}

-- The lobby from the server's view (CustomLobby.view). `nameOf`, `mapName` and `modeName` resolve
-- display names on the client (players here, MapCatalog, ModeCatalog); `now` (server time) times
-- the idle warning.
function CustomView.lobby(
	view: any,
	you: number,
	nameOf: (number) -> string,
	mapName: (string) -> string,
	modeName: ((string) -> string)?,
	now: number?
): LobbyView
	local roster: { Row } = {}
	local hostName = "the host"
	for _, member in if typeof(view.members) == "table" then view.members else {} do
		local userId = tonumber(member.userId) or 0
		local name = nameOf(userId)
		if member.host then
			hostName = name
		end
		table.insert(
			roster,
			{ userId = userId, name = name, host = member.host == true, you = userId == you }
		)
	end
	local players = tonumber(view.players) or #roster
	local maxPlayers = tonumber(view.maxPlayers) or players
	local minPlayers = tonumber(view.minPlayers) or 2
	local seconds = tonumber(view.roundTime) or 0
	local presetLabel = if view.duration == "short"
		then "Short"
		elseif view.duration == "standard" then "Standard"
		elseif view.duration == "long" then "Long"
		else "Custom"
	local host = view.isHost == true
	local state = view.state
	local pending = view.pending == true
	local editable = host and state == "lobby" and not pending
	local modeId = tostring(view.modeId or "")
	local status: string
	if state == "closed" then
		status = if view.closedReason == "idle"
			then "This game closed after sitting idle."
			else "This game has closed."
	elseif state == "started" then
		status = "Starting…"
	elseif state == "results" then
		status = if host
			then "Round over. Play again, or change the mode or map."
			else string.format("Round over. Waiting for %s.", hostName)
	elseif pending then
		status = "Setting up the next round…"
	elseif host then
		status = if view.canStart
			then "You're the host. Press START when everyone's here."
			else string.format(
				"You're the host. Waiting for %d more.",
				math.max(1, minPlayers - players)
			)
	else
		status = string.format("Waiting for %s to start.", hostName)
	end
	local warning: string? = nil
	local closesAt = tonumber(view.closesAt)
	if
		state == "lobby"
		and closesAt
		and now
		and closesAt - now <= CustomView.IDLE_WARNING_SECONDS
	then
		warning = string.format(
			"This lobby closes in %s unless the host starts.",
			SliceViews.clock(math.max(0, closesAt - now))
		)
	end
	return {
		code = if typeof(view.display) == "string" then view.display else tostring(view.code),
		mode = if modeName then modeName(modeId) else modeId,
		modeId = modeId,
		rules = CustomView.rulesLine(modeId, minPlayers),
		mapId = tostring(view.mapId),
		roster = roster,
		count = string.format("%d / %d players", players, maxPlayers),
		limit = string.format("%d players", maxPlayers),
		length = CustomView.lengthLabel(presetLabel, seconds),
		map = mapName(tostring(view.mapId)),
		host = host,
		editable = editable,
		start = {
			visible = host,
			enabled = editable and view.canStart == true,
			hint = if players < minPlayers then CustomView.needsText(minPlayers) else "",
		},
		status = status,
		round = tonumber(view.round) or 0,
		warning = warning,
	}
end

return table.freeze(CustomView)
