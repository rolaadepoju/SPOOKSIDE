--!strict
-- Directory of reserved Match servers (MemoryStore `matches`). Written by the server that
-- reserved the match; read by the Match server itself on boot (to learn its match type, mode,
-- map and expected roster from SERVER data, never from teleport data) and by Routers/Hubs to
-- resolve reconnects. Holds the access code, so entries never leave the server.
--
--   ps:<PrivateServerId> → Entry        (the Match server finds itself)
--   id:<MatchId>         → Entry        (reconnect and Hub lookups)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MatchTypes = require(ReplicatedStorage.Shared.Match.MatchTypes)
local Ports = require(script.Parent.Ports)

export type Entry = {
	matchId: string,
	matchType: MatchTypes.MatchType,
	modeId: string,
	mapId: string,
	seasonId: string?,
	placeId: number,
	accessCode: string, -- SECRET
	privateServerId: string,
	capacity: number, -- player seats (16, the Custom's maxPlayers, or the Ranked roster)
	spectators: boolean?, -- Custom: spectators may fill seats above `capacity`, up to 16 in total
	expectedPlayers: { number }?, -- Ranked roster
	customCode: string?,
	-- Custom: the creating host and the round length they picked (the lobby starts from these;
	-- docs/modes/CUSTOM_MATCHES.md). Written by the Hub that reserved the server, never a client.
	customHostUserId: number?,
	customRoundTime: number?,
	createdAt: number,
	closed: boolean,
}

local MatchDirectory = {}

MatchDirectory.TTL = 3 * 3600 -- refreshed by the Match server's heartbeat; crashes expire

function MatchDirectory.register(ctx: Ports.Context, entry: Entry): boolean
	local store = ctx.stores.matches
	return store.set("ps:" .. entry.privateServerId, entry, MatchDirectory.TTL)
		and store.set("id:" .. entry.matchId, entry, MatchDirectory.TTL)
end

function MatchDirectory.byPrivateServer(ctx: Ports.Context, privateServerId: string): Entry?
	local ok, value = ctx.stores.matches.get("ps:" .. privateServerId)
	return if ok then value else nil
end

function MatchDirectory.byMatchId(ctx: Ports.Context, matchId: string): Entry?
	if not MatchTypes.isMatchId(matchId) then
		return nil
	end
	local ok, value = ctx.stores.matches.get("id:" .. matchId)
	return if ok then value else nil
end

-- The Match server refreshes its entry while it runs, and marks it closed at the end.
function MatchDirectory.touch(ctx: Ports.Context, entry: Entry, closed: boolean?): boolean
	local copy = table.clone(entry)
	copy.closed = closed == true or entry.closed
	return MatchDirectory.register(ctx, copy)
end

function MatchDirectory.target(entry: Entry): Ports.TeleportTarget
	return { placeId = entry.placeId, accessCode = entry.accessCode }
end

return table.freeze(MatchDirectory)
