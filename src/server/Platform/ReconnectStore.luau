--!strict
-- Cross-server reconnect pointers (MemoryStore `reconnect`, key `slot:<UserId>`). A Match server
-- writes one when a player drops and their slot is held; the Router reads only the ARRIVING
-- player's own key, so nobody can look up or take another user's slot. The pointer only says
-- where to go: the Match server re-checks ownership with its in-process ReconnectSessions book.
-- The TTL equals the reconnect window, so stale pointers vanish without cleanup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MatchTypes = require(ReplicatedStorage.Shared.Match.MatchTypes)
local MatchDirectory = require(script.Parent.MatchDirectory)
local Ports = require(script.Parent.Ports)

export type Pointer = {
	matchId: string,
	matchType: MatchTypes.MatchType,
	slot: number,
	deadline: number,
}

local ReconnectStore = {}

local function key(userId: number): string
	return "slot:" .. userId
end

function ReconnectStore.hold(ctx: Ports.Context, userId: number, pointer: Pointer): boolean
	local ttl = math.max(1, pointer.deadline - ctx.clock.now())
	return ctx.stores.reconnect.set(key(userId), pointer, ttl)
end

-- Casual: a soft preference, not a pointer the Router follows. When the player next presses
-- Current Game, the Hub tries their old match first if it still accepts them.
function ReconnectStore.holdCasual(
	ctx: Ports.Context,
	userId: number,
	matchId: string,
	deadline: number
): boolean
	local ttl = math.max(1, deadline - ctx.clock.now())
	return ctx.stores.reconnect.set(
		"casual:" .. userId,
		{ matchId = matchId, deadline = deadline },
		ttl
	)
end

function ReconnectStore.casualPreference(ctx: Ports.Context, userId: number): string?
	local ok, value = ctx.stores.reconnect.get("casual:" .. userId)
	if ok and typeof(value) == "table" and value.deadline >= ctx.clock.now() then
		return value.matchId
	end
	return nil
end

function ReconnectStore.clear(ctx: Ports.Context, userId: number): boolean
	return ctx.stores.reconnect.remove(key(userId))
end

-- The live destination for `userId`'s own held slot, or nil. A pointer to a match that closed
-- or vanished is deleted. `ok` is false when the store could not be read (caller may retry).
function ReconnectStore.lookup(
	ctx: Ports.Context,
	userId: number
): (boolean, Pointer?, MatchDirectory.Entry?)
	local ok, pointer = ctx.stores.reconnect.get(key(userId))
	if not ok then
		return false, nil, nil
	end
	if typeof(pointer) ~= "table" or not MatchTypes.isMatchId(pointer.matchId) then
		return true, nil, nil
	end
	if pointer.deadline < ctx.clock.now() then
		ReconnectStore.clear(ctx, userId)
		return true, nil, nil
	end
	local entry = MatchDirectory.byMatchId(ctx, pointer.matchId)
	if not entry or entry.closed or entry.matchType ~= "Ranked" then
		ReconnectStore.clear(ctx, userId)
		return true, nil, nil
	end
	return true, pointer, entry
end

return table.freeze(ReconnectStore)
