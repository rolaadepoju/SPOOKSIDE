--!strict
-- Join code → reserved Custom server (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §4, §7).
-- The registry (MemoryStore `custom/<Code>` in production, in-memory here) holds the access code
-- the Hub received from ReserveServer. Only the server reads `destination`; clients receive
-- `publicView`, which never contains the access code. A client sends code text only, so it can
-- never choose or forge a reserved-server secret.
--
-- The match type of a Custom server is "Custom" in its server-side record, so a client cannot
-- relabel it as Casual, and Meta/ProgressionPolicy grants it nothing.

local Shared = script.Parent.Parent
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchTypes = require(Shared.Match.MatchTypes)
local CustomGameCode = require(script.Parent.CustomGameCode)
local CustomGameConfig = require(script.Parent.CustomGameConfig)

export type CustomState = "lobby" | "live" | "closed"

export type Entry = {
	code: string,
	matchId: string,
	matchType: "Custom",
	hostUserId: number,
	accessCode: string, -- SECRET: server-only
	config: CustomGameConfig.CustomGameConfig,
	createdAt: number,
	expiresAt: number,
	state: CustomState,
	players: number,
}

export type PublicView = {
	code: string,
	hostUserId: number,
	modeId: string,
	mapId: string,
	players: number,
	maxPlayers: number,
	state: CustomState,
	joinInProgress: boolean,
}

-- Server-only teleport target.
export type Destination = { matchId: string, accessCode: string }

export type Rejection =
	"invalidCode"
	| "notFound"
	| "expired"
	| "closed"
	| "full"
	| "inProgress"
	| "invalidConfig"
	| "hostLimit"
	| "codeTaken"
	| "friendsOnly"

export type Registry = { byCode: { [string]: Entry } }

local CustomGameRegistry = {}

function CustomGameRegistry.new(): Registry
	return { byCode = {} }
end

function CustomGameRegistry.isTaken(registry: Registry, code: string): boolean
	return registry.byCode[code] ~= nil
end

local function activeForHost(registry: Registry, hostUserId: number, now: number): number
	local count = 0
	for _, entry in registry.byCode do
		if
			entry.hostUserId == hostUserId
			and entry.state ~= "closed"
			and entry.expiresAt >= now
		then
			count += 1
		end
	end
	return count
end

-- Registers a Custom the Hub server just reserved. `code` comes from CustomGameCode.generate,
-- `matchId` and `accessCode` from the server's ReserveServer call.
function CustomGameRegistry.create(
	registry: Registry,
	config: CustomGameConfig.CustomGameConfig,
	code: string,
	matchId: string,
	accessCode: string,
	live: LiveConfig.Config,
	now: number
): (Entry?, Rejection?)
	if #CustomGameConfig.validate(config, live) > 0 then
		return nil, "invalidConfig"
	end
	if
		CustomGameCode.normalize(code) ~= code
		or not MatchTypes.isMatchId(matchId)
		or #accessCode == 0
	then
		return nil, "invalidCode"
	end
	if registry.byCode[code] then
		return nil, "codeTaken"
	end
	if activeForHost(registry, config.hostUserId, now) >= live.settings.custom.maxPerHost then
		return nil, "hostLimit"
	end
	local entry: Entry = {
		code = code,
		matchId = matchId,
		matchType = "Custom",
		hostUserId = config.hostUserId,
		accessCode = accessCode,
		config = table.freeze(table.clone(config)),
		createdAt = now,
		expiresAt = now + live.settings.custom.codeTtlSeconds,
		state = "lobby",
		players = 0,
	}
	registry.byCode[code] = entry
	return entry, nil
end

-- A player typed `text`. Returns the server-side destination when they may join.
-- `friendOfHost` is the server's own friendship check (Player:IsFriendsWith); a "friends"
-- Custom refuses everyone else, even with the right code.
function CustomGameRegistry.resolve(
	registry: Registry,
	text: unknown,
	now: number,
	friendOfHost: boolean?
): (Destination?, Rejection?)
	local code = CustomGameCode.normalize(text)
	if not code then
		return nil, "invalidCode"
	end
	local entry = registry.byCode[code]
	if not entry then
		return nil, "notFound"
	end
	if entry.state == "closed" then
		return nil, "closed"
	end
	if entry.expiresAt < now then
		return nil, "expired"
	end
	if entry.config.privacy == "friends" and friendOfHost ~= true then
		return nil, "friendsOnly"
	end
	if entry.players >= entry.config.maxPlayers then
		return nil, "full"
	end
	if entry.state == "live" and not entry.config.joinInProgress then
		return nil, "inProgress"
	end
	return { matchId = entry.matchId, accessCode = entry.accessCode }, nil
end

function CustomGameRegistry.publicView(entry: Entry): PublicView
	return {
		code = entry.code,
		hostUserId = entry.hostUserId,
		modeId = entry.config.modeId,
		mapId = entry.config.mapId,
		players = entry.players,
		maxPlayers = entry.config.maxPlayers,
		state = entry.state,
		joinInProgress = entry.config.joinInProgress,
	}
end

-- The Custom server's heartbeat: player count and state. Activity keeps the code alive.
function CustomGameRegistry.update(
	registry: Registry,
	code: string,
	state: CustomState,
	players: number,
	live: LiveConfig.Config,
	now: number
)
	local entry = registry.byCode[code]
	if not entry then
		return
	end
	entry.state = state
	entry.players = math.clamp(players, 0, entry.config.maxPlayers)
	if state ~= "closed" then
		entry.expiresAt = now + live.settings.custom.codeTtlSeconds
	end
end

function CustomGameRegistry.prune(registry: Registry, now: number): number
	local removed = 0
	for code, entry in registry.byCode do
		if entry.state == "closed" or entry.expiresAt < now then
			registry.byCode[code] = nil
			removed += 1
		end
	end
	return removed
end

return table.freeze(CustomGameRegistry)
