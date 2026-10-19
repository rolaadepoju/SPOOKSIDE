--!strict
-- Join Friend (Shared/Platform/FriendJoin): `social.friends` lists which of the requester's
-- friends are in a Hub right now (from the platform's own presence registry), and
-- `social.joinFriend { friendUserId }` sends the requester to that friend's Hub server. Every fact
-- is the server's: the friendship, the friend's location (Platform/HubPresence), the requester's
-- routing from their loaded profile. The client names a friend; it never names a place, server or
-- code. The destination Hub routes the arrival again (Platform/ArrivalRouter).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local FriendJoin = require(Shared.Platform.FriendJoin)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local HubPresence = require(script.Parent.Parent.HubPresence)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local TeleportCoordinator = require(script.Parent.Parent.TeleportCoordinator)

type Server = PlatformServer.Server

local SocialHandlers = {}

SocialHandlers.FRIENDS_LIMIT = 50

local HUB = { "Hub" }

local function belongsInHub(server: Server, userId: number): boolean
	local profile, readOnly = server.ctx.profiles.get(userId)
	if not profile then
		return false
	end
	local route = PlayerRouting.onJoin(PlayerRouting.factsFromProfile(profile, readOnly, nil))
	return route.destination == "Hub"
end

local function busy(server: Server, userId: number): boolean
	if TeleportCoordinator.isPending(server.coordinator, userId) or server.queued[userId] then
		return true
	end
	local host = server.casualHost
	if host then
		local view = host.view(userId)
		return view.state ~= nil and view.state ~= "social"
	end
	return false
end

function SocialHandlers.friendsHere(server: Server, userId: number): ErrorCodes.Result
	local ok, friends = server.ctx.friends.list(userId)
	if not ok then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE")
	end
	local now = server.ctx.clock.now()
	local hubPlace = server.ctx.places.placeFor("Hub")
	local rows = {}
	for index = 1, math.min(#friends, SocialHandlers.FRIENDS_LIMIT) do
		local friendId = friends[index]
		local presence = HubPresence.locate(server.ctx, friendId)
		if
			presence
			and FriendJoin.fresh(presence, now)
			and presence.role == "Hub"
			and presence.placeId == hubPlace
		then
			table.insert(rows, {
				userId = friendId,
				sameServer = presence.jobId == server.ctx.jobId,
			})
		end
	end
	return ErrorCodes.ok({ friends = rows, canJoin = belongsInHub(server, userId) })
end

function SocialHandlers.joinFriend(
	server: Server,
	userId: number,
	friendUserId: number
): ErrorCodes.Result
	local okFriends, friends = server.ctx.friends.areFriends(userId, friendUserId)
	if not okFriends then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE")
	end
	local presence = HubPresence.locate(server.ctx, friendUserId)
	local code = FriendJoin.decide({
		belongsInHub = belongsInHub(server, userId),
		areFriends = friends,
		presence = presence,
		hubPlaceId = server.ctx.places.placeFor("Hub"),
		thisJobId = server.ctx.jobId,
		now = server.ctx.clock.now(),
		busy = busy(server, userId),
	})
	if code then
		return ErrorCodes.fail(code :: any)
	end
	local target = presence :: FriendJoin.Presence
	local sent = TeleportCoordinator.send(server.coordinator, {
		purpose = "toHub",
		userIds = { userId },
		target = { placeId = target.placeId, jobId = target.jobId },
	})
	if not sent.ok then
		return ErrorCodes.fail((sent.code or "TELEPORT_FAILED") :: any)
	end
	server.ctx.analytics.emit("friend_join", { userId = userId })
	return ErrorCodes.ok({ teleporting = true })
end

function SocialHandlers.routes(): { [string]: any }
	return {
		["social.friends"] = {
			bucket = "query",
			roles = HUB,
			handler = function(server: Server, userId: number)
				return SocialHandlers.friendsHere(server, userId)
			end,
		},
		["social.joinFriend"] = {
			bucket = "partyInvite",
			roles = HUB,
			handler = function(server: Server, userId: number, payload)
				return SocialHandlers.joinFriend(server, userId, payload.friendUserId)
			end,
		},
	}
end

return table.freeze(SocialHandlers)
