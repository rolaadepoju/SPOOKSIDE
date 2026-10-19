--!strict
-- Join Friend (Shared/Platform/FriendJoin, Platform/HubPresence, Handlers/SocialHandlers): the
-- friend's Hub server comes from the platform's own presence registry; the requester's routing,
-- the friendship and the destination are the server's facts; nobody skips First Knock or the Yard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local FriendJoin = require(ReplicatedStorage.Shared.Platform.FriendJoin)
local HubPresence = require(Platform.HubPresence)

local function graduated(profile: any)
	profile.Progression.Level = 6
	profile.Beginner.Graduated = true
end

-- Two Hub servers on one backend: `here` (the requester's) and `there` (the friend's).
local function twoHubs(friendPairs: { { number } })
	local clock = Fakes.clock(1000)
	local stores = Fakes.stores(clock)
	local friends = Fakes.friends(friendPairs)
	local here = Fakes.platform({
		clock = clock,
		stores = stores,
		friends = friends,
		jobId = "job-hub-1111",
	})
	local there = Fakes.platform({
		clock = clock,
		stores = stores,
		friends = friends,
		jobId = "job-hub-2222",
	})
	return here, there, clock
end

return {
	["a graduated player joins a friend's Hub server from the presence registry"] = function()
		local here, there = twoHubs({ { 1, 2 } })
		here.join(1, graduated)
		there.join(2, graduated)
		HubPresence.publish(there.ctx, "Hub")
		local listed = here.request(1, "social.friends", {})
		Expect.truthy(listed.ok)
		Expect.equal(#listed.data.friends, 1)
		Expect.equal(listed.data.friends[1].userId, 2)
		local result = here.request(1, "social.joinFriend", { friendUserId = 2 })
		Expect.truthy(result.ok, tostring(result.code))
		local call = here.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 102)
		Expect.equal(call.target.jobId, "job-hub-2222")
		Expect.equal(call.target.accessCode, nil, "never a reserved code")
	end,

	["a player who belongs in the Yard or First Knock cannot use it"] = function()
		local here, there = twoHubs({ { 1, 2 } })
		here.join(1, function(p: any)
			p.Progression.Level = 2
		end)
		there.join(2, graduated)
		HubPresence.publish(there.ctx, "Hub")
		Expect.equal(
			here.request(1, "social.joinFriend", { friendUserId = 2 }).code,
			"FRIEND_JOIN_LOCKED"
		)
		Expect.equal(#here.ctx.teleport.calls, 0)
	end,

	["not friends, not in a Hub, stale or same server are refused"] = function()
		local here, there, clock = twoHubs({ { 1, 2 } })
		here.join(1, graduated)
		there.join(2, graduated)
		there.join(3, graduated)
		Expect.equal(
			here.request(1, "social.joinFriend", { friendUserId = 2 }).code,
			"FRIEND_NOT_IN_HUB",
			"no presence yet"
		)
		HubPresence.publish(there.ctx, "Hub")
		Expect.equal(
			here.request(1, "social.joinFriend", { friendUserId = 3 }).code,
			"FRIEND_NOT_FRIENDS"
		)
		clock.advance(FriendJoin.PRESENCE_MAX_AGE + 1)
		Expect.equal(
			here.request(1, "social.joinFriend", { friendUserId = 2 }).code,
			"FRIEND_NOT_IN_HUB",
			"stale presence"
		)
		local _, same = twoHubs({ { 1, 4 } })
		same.join(1, graduated)
		same.join(4, graduated)
		HubPresence.publish(same.ctx, "Hub")
		Expect.equal(
			same.request(1, "social.joinFriend", { friendUserId = 4 }).code,
			"FRIEND_SAME_SERVER"
		)
	end,

	["only Hub servers publish presence; a leaver is removed"] = function()
		local here, there = twoHubs({ { 1, 2 } })
		here.join(1, graduated)
		there.join(2, graduated)
		HubPresence.publish(there.ctx, "Match")
		Expect.equal(HubPresence.locate(here.ctx, 2), nil, "a Match server is never joinable")
		HubPresence.publish(there.ctx, "Hub")
		Expect.truthy(HubPresence.locate(here.ctx, 2) ~= nil)
		there.ctx.players.leave(2)
		HubPresence.publish(there.ctx, "Hub")
		Expect.equal(HubPresence.locate(here.ctx, 2), nil)
	end,

	["the client cannot name a server, a place or a code"] = function()
		local here = twoHubs({ { 1, 2 } })
		here.join(1, graduated)
		local bad = here.request(1, "social.joinFriend", { friendUserId = 2, jobId = "x" })
		Expect.falsy(bad.ok, "extra fields are refused by the intent schema")
	end,
}
