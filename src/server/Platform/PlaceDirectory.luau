--!strict
-- Place roles from the server-only PlaceConfig, validated. Engine-free so the rules are tested.
--
-- PlaceConfig holds one environment per Roblox universe (keyed by GameId): a name, an optional
-- profile DataStore scope and a role table. The server uses the entry of the universe it runs in
-- (`environmentFor`, `rolesFor`); every other universe gets an all-zero role table and stays
-- inert. In a role table each slot is a place id with 0 meaning "not set yet"; the developer
-- copies real ids from Roblox by hand and nothing here guesses one. Validation refuses
-- the whole table (the platform stays inert) when it is ambiguous or malformed, because a wrong
-- role mapping would teleport players to the wrong place:
--   * unknown role names, non-integer or negative ids;
--   * one id used for two roles (a place has exactly one role).
-- A partial table is valid: each flow reports whether the places it needs are set, so a dev
-- experience can bring up the Hub before the Match place exists and the rest stays inert.
--
-- Destinations always come from here (server config), never from a client payload.

local LiveConfig = require(game:GetService("ReplicatedStorage").Shared.Flags.LiveConfig)
local Ports = require(script.Parent.Ports)

local PlaceDirectory = {}

PlaceDirectory.ROLES = table.freeze({ "Router", "Beginner", "Hub", "Match", "Tutorial" })

local KNOWN: { [string]: boolean } =
	{ Router = true, Beginner = true, Hub = true, Match = true, Tutorial = true }

-- The places each player-facing flow needs.
local FLOWS: { [string]: { string } } = {
	-- Router sends first-time players to the Tutorial, then 1-4 to Beginner, 5+ to the Hub.
	arrival = { "Router", "Tutorial", "Beginner", "Hub" },
	tutorial = { "Tutorial", "Beginner", "Hub" }, -- the First Knock and its hand-off
	beginner = { "Beginner", "Hub" }, -- Beginner place plus the graduation hand-off
	casual = { "Hub", "Match" },
	ranked = { "Hub", "Match" },
	customs = { "Hub", "Match" },
	reconnect = { "Match" },
}
PlaceDirectory.FLOWS = table.freeze(FLOWS)

export type Validation = {
	ok: boolean,
	problems: { string }, -- the table is refused
	unset: { string }, -- roles still at 0
	ids: { [string]: number }, -- valid, set roles only
}

function PlaceDirectory.validate(config: { [string]: any }): Validation
	local problems, unset = {}, {}
	local ids: { [string]: number } = {}
	local byId: { [number]: string } = {}
	for key, value in config do
		if typeof(key) ~= "string" or not KNOWN[key] then
			table.insert(problems, "unknown role " .. tostring(key))
			continue
		end
		if typeof(value) ~= "number" or value ~= math.floor(value) or value < 0 then
			table.insert(problems, key .. ": place id must be a whole number ≥ 0 (0 = not set)")
			continue
		end
		if value == 0 then
			continue
		end
		local other = byId[value]
		if other then
			table.insert(problems, string.format("%s and %s share place id %d", other, key, value))
			continue
		end
		byId[value] = key
		ids[key] = value
	end
	for _, role in PlaceDirectory.ROLES do
		if not ids[role] then
			table.insert(unset, role)
		end
	end
	table.sort(problems)
	return { ok = #problems == 0, problems = problems, unset = unset, ids = ids }
end

-- Whether a server of `role` runs the match runtime (pumpkin, gameplay simulation, MatchService)
-- for everyone on it when it has a map. The place role from PlaceConfig decides, never the map: a
-- Router never starts a match, whatever geometry it contains. Beginner and Match places do. A place
-- with no role (Studio, test places, harnesses outside a configured universe) does when it has a
-- map, which is what the local test places rely on. A Hub never runs it for everyone: see
-- hostsPublicCasual.
function PlaceDirectory.runsMatchRuntime(role: string?): boolean
	return role == nil or role == "Beginner" or role == "Match"
end

-- Whether a server of `role` hosts its own public Casual rotation (docs/architecture/
-- HUB_HOSTED_CASUAL.md): the Hub, deliberately, by role. It builds its own Casual map far from the
-- plaza and only players who press PLAY take part; social players stay social. Map geometry alone
-- never makes a place host anything.
function PlaceDirectory.hostsPublicCasual(role: string?): boolean
	return role == "Hub"
end

-- Whether a server of `role` is a same-server SOCIAL space whose round only players who press PLAY
-- join (Casual/HubCasualHost over Platform/HubCasualSession): the Hub (its public Casual) and the
-- Beginner place (THE YARD, docs/architecture/THE_YARD.md: the same flow, its own arena beside the
-- Yard). Nobody on either is ever enrolled by anything but their own PLAY.
function PlaceDirectory.hostsSameServerCasual(role: string?): boolean
	return role == "Hub" or role == "Beginner"
end

-- Whether a server of `role` runs the First Knock (docs/tutorial/THE_FIRST_KNOCK.md): the solo
-- tutorial world with the real gameplay simulation but no match (no MatchService, no settlement).
function PlaceDirectory.runsTutorial(role: string?): boolean
	return role == "Tutorial"
end

-- One universe's place setup (Roblox/PlaceConfig entry).
export type Environment = {
	name: string, -- "private-dev" today; "production" once the public experience exists
	dataScope: string?, -- profile DataStore scope on live servers (nil = the default scope)
	places: { [string]: any }, -- role table
	-- The maps this universe's Match place builds and may run (Matchmaking/MatchMapRules). Absent =
	-- production rules (live maps only).
	matchMaps: { string }?,
	-- Private dev universe only: managed matches start with this many players (test override).
	devMinPlayers: number?,
	-- Private dev universe only: Ranked lobbies may form (and reserved Ranked matches start) with
	-- this many players, so one developer can live-test Ranked (RankedQueue.lobbyMin). Such a
	-- small match is UNRATED (RankedMath.MIN_LOBBY): it never moves a rating or a placement.
	devRankedMinPlayers: number?,
	-- Private dev universe only: the Curiosity Shop and Coin-pack receipts are on without a live
	-- config (Platform/DevStoreSwitch). Ignored in every other environment.
	devStore: boolean?,
}

local INERT = table.freeze({ Router = 0, Beginner = 0, Hub = 0, Match = 0, Tutorial = 0 })

-- The environment of the universe `gameId`, or nil when it has none (Studio's unpublished places
-- report GameId 0) or the entry is malformed (refused whole, like a malformed role table).
function PlaceDirectory.environmentFor(environments: { [any]: any }, gameId: number): Environment?
	local env = environments[gameId]
	if
		typeof(env) ~= "table"
		or typeof(env.name) ~= "string"
		or #env.name == 0
		or typeof(env.places) ~= "table"
	then
		return nil
	end
	local scope = env.dataScope
	if scope ~= nil and (typeof(scope) ~= "string" or #scope == 0 or #scope > 50) then
		return nil
	end
	return env :: Environment
end

-- The code-side match rules of an environment, for LiveConfig.withEnvironment. Nil = production
-- rules. devMinPlayers and devRankedMinPlayers only ever apply to the private dev universe.
function PlaceDirectory.matchEnvironment(environment: Environment?): LiveConfig.Environment?
	if not environment then
		return nil
	end
	local maps: { [string]: boolean }? = nil
	if typeof(environment.matchMaps) == "table" then
		local set: { [string]: boolean } = {}
		for _, id in environment.matchMaps :: { any } do
			if typeof(id) == "string" then
				set[id] = true
			end
		end
		maps = set
	end
	local minPlayers = environment.devMinPlayers
	local rankedMin = environment.devRankedMinPlayers
	local privateDev = environment.name == "private-dev"
	return {
		name = environment.name,
		matchMaps = maps,
		devMinPlayers = if privateDev and typeof(minPlayers) == "number" then minPlayers else nil,
		devRankedMinPlayers = if privateDev and typeof(rankedMin) == "number"
			then rankedMin
			else nil,
	}
end

-- The role table for the universe `gameId`: its environment's, or all slots 0 (inert).
function PlaceDirectory.rolesFor(environments: { [any]: any }, gameId: number): { [string]: any }
	local env = PlaceDirectory.environmentFor(environments, gameId)
	return if env then env.places else INERT
end

-- The directory the platform uses. An invalid table yields an empty directory (fully inert).
function PlaceDirectory.new(config: { [string]: any }): (Ports.PlaceDirectory, Validation)
	local validation = PlaceDirectory.validate(config)
	local ids: { [string]: number } = if validation.ok then validation.ids else {}
	return {
		placeFor = function(role: string): number?
			return ids[role]
		end,
		roleOf = function(placeId: number): string?
			for role, id in ids do
				if id == placeId then
					return role
				end
			end
			return nil
		end,
	},
		validation
end

export type Diagnostics = {
	role: string?, -- this place's role, nil = the platform is inert here
	problems: { string },
	unset: { string },
	flows: { [string]: boolean }, -- flow → every place it needs is set
	summary: string,
}

-- One readable line for the server log plus per-flow readiness (also handy for a dev overlay).
function PlaceDirectory.diagnose(config: { [string]: any }, placeId: number): Diagnostics
	local directory, validation = PlaceDirectory.new(config)
	local flows: { [string]: boolean } = {}
	local ready, blocked = {}, {}
	for flow, roles in FLOWS do
		local ok = validation.ok
		for _, role in roles do
			if not validation.ids[role] then
				ok = false
			end
		end
		flows[flow] = ok
		table.insert(if ok then ready else blocked, flow)
	end
	table.sort(ready)
	table.sort(blocked)
	local role = directory.roleOf(placeId)
	local summary
	if not validation.ok then
		summary = "PlaceConfig refused (platform inert): "
			.. table.concat(validation.problems, "; ")
	elseif not role then
		summary = string.format(
			"place %d is not in PlaceConfig (platform inert); unset: %s",
			placeId,
			if #validation.unset > 0 then table.concat(validation.unset, ", ") else "none"
		)
	else
		summary = string.format(
			"role %s; ready: %s; blocked: %s",
			role,
			if #ready > 0 then table.concat(ready, ", ") else "none",
			if #blocked > 0 then table.concat(blocked, ", ") else "none"
		)
	end
	return {
		role = role,
		problems = validation.problems,
		unset = validation.unset,
		flows = flows,
		summary = summary,
	}
end

return table.freeze(PlaceDirectory)
