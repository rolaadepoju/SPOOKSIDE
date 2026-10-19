--!strict
-- Which Hub server each player is on, for Join Friend (Shared/Platform/FriendJoin). Each Hub
-- server writes its present players into the shared `presence` store with a short TTL and
-- refreshes them; a player who leaves is removed. Only the server writes; nothing a client sends
-- reaches this store. Budget: one write per present player every PRESENCE_REFRESH seconds per Hub.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FriendJoin = require(ReplicatedStorage.Shared.Platform.FriendJoin)
local Ports = require(script.Parent.Ports)

local HubPresence = {}

-- Per server context (weak): when each present player was last written.
local refreshed: { [any]: { [number]: number } } = setmetatable({}, { __mode = "k" }) :: any

local function key(userId: number): string
	return "u:" .. userId
end

-- Refreshes this Hub's present players (call from the platform tick; cheap when nothing is due).
function HubPresence.publish(ctx: Ports.Context, role: string)
	if role ~= "Hub" then
		return
	end
	local store = ctx.stores.presence
	if not store then
		return
	end
	local lastRefresh = refreshed[ctx]
	if not lastRefresh then
		lastRefresh = {}
		refreshed[ctx] = lastRefresh
	end
	local now = ctx.clock.now()
	local here: { [number]: boolean } = {}
	for _, userId in ctx.players.list() do
		here[userId] = true
		if now - (lastRefresh[userId] or -math.huge) >= FriendJoin.PRESENCE_REFRESH then
			lastRefresh[userId] = now
			store.set(key(userId), {
				jobId = ctx.jobId,
				placeId = ctx.placeId,
				role = role,
				at = now,
			}, FriendJoin.PRESENCE_TTL)
		end
	end
	for userId in lastRefresh do
		if not here[userId] then
			lastRefresh[userId] = nil
			store.remove(key(userId))
		end
	end
end

-- The friend's presence entry (nil when absent, unreadable or malformed).
function HubPresence.locate(ctx: Ports.Context, userId: number): FriendJoin.Presence?
	local store = ctx.stores.presence
	if not store then
		return nil
	end
	local ok, value = store.get(key(userId))
	if not ok or typeof(value) ~= "table" then
		return nil
	end
	return value :: any
end

return table.freeze(HubPresence)
