--!strict
-- Custom Games over MemoryStore `customs` (key `c:<CODE>`). The Hub validates the host's config
-- (pure CustomGameConfig), reserves a Match server, claims an unused human code atomically and
-- stores code → { public fields, access code, seat holds }. The client only ever receives the
-- human code and the public view. Joins re-run the pure registry checks (expiry, closed,
-- friends-only via the server's own friendship check, capacity with seat holds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CustomGameCode = require(Shared.CustomGames.CustomGameCode)
local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomGameRegistry = require(Shared.CustomGames.CustomGameRegistry)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)
local SeatHolds = require(script.Parent.SeatHolds)

export type CreateResult = {
	ok: boolean,
	reason: string?,
	code: string?,
	view: CustomGameRegistry.PublicView?,
}

export type JoinResult = {
	ok: boolean,
	reason: string?,
	target: Ports.TeleportTarget?,
	matchId: string?,
	holdToken: string?,
}

local CustomStore = {}

CustomStore.CODE_ATTEMPTS = 8

local function key(code: string): string
	return "c:" .. code
end

local function hostKey(userId: number): string
	return "h:" .. userId
end

local function ttl(config: LiveConfig.Config): number
	return config.settings.custom.codeTtlSeconds
end

function CustomStore.create(
	ctx: Ports.Context,
	config: CustomGameConfig.CustomGameConfig,
	live: LiveConfig.Config,
	random: { NextInteger: (any, number, number) -> number }
): CreateResult
	if #CustomGameConfig.validate(config, live) > 0 then
		return { ok = false, reason = "invalidConfig" }
	end
	local now = ctx.clock.now()
	-- One active Custom per host (custom.maxPerHost), enforced across servers.
	local okHost, existing = ctx.stores.customs.get(hostKey(config.hostUserId))
	if not okHost then
		return { ok = false, reason = "storeUnavailable" }
	end
	if
		typeof(existing) == "table"
		and existing.expiresAt > now
		and live.settings.custom.maxPerHost <= 1
	then
		return { ok = false, reason = "hostLimit" }
	end
	local placeId = ctx.places.placeFor("Match")
	if not placeId then
		return { ok = false, reason = "placeNotConfigured" }
	end
	local reserved, accessCode, privateServerId = ctx.reservations.reserve(placeId)
	if not reserved or not accessCode or not privateServerId then
		return { ok = false, reason = "reserveFailed" }
	end
	local matchId = ctx.ids.newId()
	for _ = 1, CustomStore.CODE_ATTEMPTS do
		local code = CustomGameCode.generate(random, function()
			return false
		end)
		if not code then
			break
		end
		local registry = CustomGameRegistry.new()
		local entry =
			CustomGameRegistry.create(registry, config, code, matchId, accessCode, live, now)
		if not entry then
			return { ok = false, reason = "invalidConfig" }
		end
		local claimed = false
		local okWrite = ctx.stores.customs.update(key(code), function(old)
			claimed = false -- UpdateAsync may run this more than once
			if
				old ~= nil
				and old.entry
				and old.entry.expiresAt > now
				and old.entry.state ~= "closed"
			then
				return nil -- collision with a live code: try another
			end
			claimed = true
			return {
				entry = entry,
				privateServerId = privateServerId,
				placeId = placeId,
				holds = {},
			}
		end, ttl(live))
		if not okWrite then
			return { ok = false, reason = "storeUnavailable" }
		end
		if claimed then
			ctx.stores.customs.set(
				hostKey(config.hostUserId),
				{ code = code, expiresAt = entry.expiresAt },
				ttl(live)
			)
			MatchDirectory.register(ctx, {
				matchId = matchId,
				matchType = "Custom",
				modeId = config.modeId,
				mapId = config.mapId,
				placeId = placeId,
				accessCode = accessCode,
				privateServerId = privateServerId,
				customCode = code,
				customHostUserId = config.hostUserId,
				customRoundTime = config.roundTime,
				capacity = config.maxPlayers,
				spectators = config.spectatorsEnabled,
				createdAt = now,
				closed = false,
			})
			return { ok = true, code = code, view = CustomGameRegistry.publicView(entry) }
		end
	end
	return { ok = false, reason = "codeTaken" }
end

-- `text` is what the player typed. Friends-only Customs ask the friends port (server-side).
function CustomStore.join(
	ctx: Ports.Context,
	userId: number,
	text: unknown,
	live: LiveConfig.Config,
	spectate: boolean?
): JoinResult
	local code = CustomGameCode.normalize(text)
	if not code then
		return { ok = false, reason = "invalidCode" }
	end
	local okRead, record = ctx.stores.customs.get(key(code))
	if not okRead then
		return { ok = false, reason = "storeUnavailable" }
	end
	if typeof(record) ~= "table" or typeof(record.entry) ~= "table" then
		return { ok = false, reason = "notFound" }
	end
	local entry: CustomGameRegistry.Entry = record.entry
	local friend: boolean? = nil
	if entry.config.privacy == "friends" and entry.hostUserId ~= userId then
		local okFriends, areFriends = ctx.friends.areFriends(userId, entry.hostUserId)
		if not okFriends then
			return { ok = false, reason = "verifyUnavailable" }
		end
		friend = areFriends
	elseif entry.hostUserId == userId then
		friend = true
	end
	local now = ctx.clock.now()
	local token = ctx.ids.newId()
	local failure: string? = nil
	local okUpdate = ctx.stores.customs.update(key(code), function(old)
		failure = nil -- UpdateAsync may run this more than once
		if typeof(old) ~= "table" or typeof(old.entry) ~= "table" then
			failure = "notFound"
			return nil
		end
		local holds = SeatHolds.prune(old.holds, now)
		local check: CustomGameRegistry.Entry = table.clone(old.entry)
		check.players += SeatHolds.count(holds, now)
		if spectate then
			-- Spectators skip the player cap (the Match server enforces the 16 ceiling) but not
			-- privacy, expiry or closing.
			if not check.config.spectatorsEnabled then
				failure = "spectatorsDisabled"
				return nil
			end
			check.players = 0
		end
		local registry: CustomGameRegistry.Registry = { byCode = { [code] = check } }
		local _, why = CustomGameRegistry.resolve(registry, code, now, friend)
		if why then
			failure = why
			return nil
		end
		holds[token] = { seats = 1, userIds = { userId }, expiresAt = now + SeatHolds.TTL }
		return {
			entry = old.entry,
			privateServerId = old.privateServerId,
			placeId = old.placeId,
			holds = holds,
		}
	end, ttl(live))
	if not okUpdate then
		return { ok = false, reason = "storeUnavailable" }
	end
	if failure then
		return { ok = false, reason = failure }
	end
	return {
		ok = true,
		matchId = entry.matchId,
		holdToken = token,
		target = { placeId = record.placeId, accessCode = entry.accessCode },
	}
end

-- The Custom Match server's heartbeat: state and player count (also keeps the code alive).
function CustomStore.heartbeat(
	ctx: Ports.Context,
	code: string,
	state: CustomGameRegistry.CustomState,
	players: number,
	arrivedUserId: number?,
	live: LiveConfig.Config
)
	local now = ctx.clock.now()
	local hostToClear: number? = nil
	ctx.stores.customs.update(key(code), function(old)
		hostToClear = nil
		if typeof(old) ~= "table" or typeof(old.entry) ~= "table" then
			return nil
		end
		local registry: CustomGameRegistry.Registry =
			{ byCode = { [code] = table.clone(old.entry) } }
		CustomGameRegistry.update(registry, code, state, players, live, now)
		local holds = if arrivedUserId
			then SeatHolds.release(old.holds, arrivedUserId, now)
			else SeatHolds.prune(old.holds, now)
		if state == "closed" then
			hostToClear = old.entry.hostUserId
		end
		return {
			entry = registry.byCode[code],
			privateServerId = old.privateServerId,
			placeId = old.placeId,
			holds = holds,
		}
	end, ttl(live))
	if hostToClear then
		ctx.stores.customs.remove(hostKey(hostToClear))
	end
end

export type LobbyChange = {
	hostUserId: number?,
	maxPlayers: number?,
	roundTime: number?,
	modeId: string?,
	mapId: string?,
}

-- The Custom Match server's lobby changed (Platform/CustomLobbyHost): a new host after the host
-- left, or the host's settings (mode, map, limit, length). Keeps the Hub-side record honest: joins
-- check the new player limit and see the new mode and map, a friends-only Custom follows the new
-- host's friends, and the previous host may create a Custom of their own again. Values come from
-- the Match server's own validated lobby. Returns false when the record could not be written.
function CustomStore.updateLobby(
	ctx: Ports.Context,
	code: string,
	change: LobbyChange,
	live: LiveConfig.Config
): boolean
	local previousHost: number? = nil
	local ok = ctx.stores.customs.update(key(code), function(old)
		previousHost = nil
		if typeof(old) ~= "table" or typeof(old.entry) ~= "table" then
			return nil
		end
		local entry = table.clone(old.entry)
		local config = table.clone(entry.config)
		if change.maxPlayers then
			config.maxPlayers = change.maxPlayers
		end
		if change.roundTime then
			config.roundTime = change.roundTime
		end
		if change.modeId and change.modeId ~= config.modeId then
			-- The new mode's own shape (teams, Lit Fuse), as CREATE would have written it.
			local shaped = CustomGameConfig.defaults(config.hostUserId, change.modeId, config.mapId)
			config.modeId = change.modeId
			config.teams = shaped.teams
			config.litFuse = shaped.litFuse
		end
		if change.mapId then
			config.mapId = change.mapId
		end
		if change.hostUserId and change.hostUserId ~= entry.hostUserId then
			previousHost = entry.hostUserId
			entry.hostUserId = change.hostUserId
			config.hostUserId = change.hostUserId
		end
		entry.config = config
		return {
			entry = entry,
			privateServerId = old.privateServerId,
			placeId = old.placeId,
			holds = old.holds,
		}
	end, ttl(live))
	if ok and previousHost then
		ctx.stores.customs.remove(hostKey(previousHost))
	end
	return ok
end

return table.freeze(CustomStore)
