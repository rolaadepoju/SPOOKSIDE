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

-- The CREATE choices from custom.options and the current picks.
export type CreateView = {
	open: boolean, -- false: nothing can be created here right now
	note: string?,
	maps: { Choice },
	durations: { Choice },
	limitMin: number,
	limitMax: number,
}

function CustomView.create(options: any, mapId: string?, durationId: string?): CreateView
	local maps: { Choice } = {}
	local durations: { Choice } = {}
	if typeof(options) ~= "table" then
		return {
			open = false,
			note = "Custom games aren't available right now.",
			maps = maps,
			durations = durations,
			limitMin = 2,
			limitMax = 16,
		}
	end
	for _, map in if typeof(options.maps) == "table" then options.maps else {} do
		table.insert(maps, {
			id = tostring(map.id),
			label = tostring(map.name),
			selected = map.id == mapId,
		})
	end
	for _, preset in if typeof(options.durations) == "table" then options.durations else {} do
		table.insert(durations, {
			id = tostring(preset.id),
			label = CustomView.lengthLabel(tostring(preset.label), tonumber(preset.seconds) or 0),
			selected = preset.id == durationId,
		})
	end
	return {
		open = #maps > 0,
		note = if #maps == 0 then "No maps are open for custom games right now." else nil,
		maps = maps,
		durations = durations,
		limitMin = tonumber(options.minPlayers) or 2,
		limitMax = tonumber(options.maxPlayers) or 16,
	}
end

export type Row = { userId: number, name: string, host: boolean, you: boolean }

export type LobbyView = {
	code: string,
	roster: { Row },
	count: string, -- "3 / 8 players"
	limit: string, -- "8 players"
	length: string, -- "Standard · 4:00"
	map: string,
	host: boolean, -- the viewer hosts: settings and START are theirs
	editable: boolean, -- settings may change now (host, lobby)
	start: { visible: boolean, enabled: boolean, hint: string },
	status: string,
}

-- The lobby from the server's view (CustomLobby.view). `nameOf` and `mapName` resolve display
-- names on the client (players here, MapCatalog).
function CustomView.lobby(
	view: any,
	you: number,
	nameOf: (number) -> string,
	mapName: (string) -> string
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
	local editable = host and state == "lobby"
	local status: string
	if state == "closed" then
		status = "This game has closed."
	elseif state == "started" then
		status = "Starting…"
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
	return {
		code = if typeof(view.display) == "string" then view.display else tostring(view.code),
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
			hint = if players < minPlayers
				then string.format("Needs %d players", minPlayers)
				else "",
		},
		status = status,
	}
end

return table.freeze(CustomView)
