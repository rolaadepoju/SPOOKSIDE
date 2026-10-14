--!strict
-- Remote gateway, intents, rate limits, error codes and the teleport coordinator.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ErrorCodes = require(Shared.Platform.ErrorCodes)
local Intents = require(Shared.Platform.Intents)
local RateLimiter = require(Platform.RateLimiter)
local RemoteGateway = require(Platform.RemoteGateway)
local TeleportCoordinator = require(Platform.TeleportCoordinator)
local TeleportPolicy = require(Platform.TeleportPolicy)

-- True if any string anywhere in `value` contains `needle`.
local function leaks(value: any, needle: string): boolean
	if typeof(value) == "string" then
		return string.find(value, needle, 1, true) ~= nil
	elseif typeof(value) == "table" then
		for k, v in value do
			if leaks(k, needle) or leaks(v, needle) then
				return true
			end
		end
	end
	return false
end

return {
	["every mapped domain reason resolves to a declared code"] = function()
		for _, code in ErrorCodes.mappedCodes() do
			Expect.truthy(ErrorCodes.isCode(code), code)
		end
		Expect.equal(ErrorCodes.fromReason("custom", "friendsOnly"), "CUSTOM_PRIVATE")
		Expect.equal(ErrorCodes.fromReason("custom", "made-up internal detail"), "CUSTOM_NOT_FOUND")
		Expect.errors(function()
			ErrorCodes.fail("NOT_A_CODE")
		end)
	end,

	["intent payloads are strict: types, ranges, unknown keys and probes are rejected"] = function()
		Expect.deepEqual(Intents.parse("party.invite", { targetUserId = 5 }), { targetUserId = 5 })
		Expect.equal(Intents.parse("party.invite", { targetUserId = "5" }), nil)
		Expect.equal(Intents.parse("party.invite", { targetUserId = 5.5 }), nil)
		Expect.equal(Intents.parse("party.invite", { targetUserId = -1 }), nil)
		Expect.equal(Intents.parse("party.invite", { targetUserId = 5, xp = 99999 }), nil)
		Expect.equal(
			Intents.parse("reward.battlePass", { tier = 3, track = "premium", owned = true }),
			nil
		)
		Expect.equal(Intents.parse("reward.battlePass", { tier = 0, track = "free" }), nil)
		Expect.equal(Intents.parse("custom.join", { code = string.rep("A", 100) }), nil)
		Expect.equal(Intents.parse("custom.join", { code = "KTP-7XQ4\0" }), nil)
		Expect.equal(Intents.parse("ranked.queue", { modeId = "keep the pumpkin" }), nil)
		Expect.equal(Intents.parse("admin.grant", {}), nil)
		Expect.equal(Intents.parse("ranked.cancel", "nope"), nil)
		Expect.deepEqual(Intents.parse("ranked.cancel", nil), {})
	end,

	["rate limits absorb normal bursts and stop spam; they refill over time"] = function()
		local limiter = RateLimiter.new()
		local allowed = 0
		for _ = 1, 20 do
			if RateLimiter.take(limiter, 1, "promo", 0) then
				allowed += 1
			end
		end
		Expect.equal(allowed, 3) -- promo burst
		Expect.falsy(RateLimiter.take(limiter, 1, "promo", 5))
		Expect.truthy(RateLimiter.take(limiter, 1, "promo", 13)) -- 5/min refill
		-- Normal use: one reward claim every few seconds never trips the limit.
		for second = 0, 120, 3 do
			Expect.truthy(RateLimiter.take(limiter, 2, "reward", second), "reward at " .. second)
		end
		-- Buckets are per player.
		Expect.truthy(RateLimiter.take(limiter, 3, "promo", 5))
		RateLimiter.forget(limiter, 1)
		Expect.truthy(RateLimiter.take(limiter, 1, "promo", 13))
	end,

	["the gateway checks shape, presence, rate, role, maintenance and flags in order"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		Expect.equal(hub.request(1, "made.up", {}).code, "REQUEST_INVALID")
		Expect.equal(hub.request(99, "query.state", {}).code, "REQUEST_INVALID") -- not on this server
		Expect.equal(hub.request(1, "beginner.next", {}).code, "NOT_AVAILABLE_HERE") -- a Beginner intent
		Expect.equal(
			hub.request(1, "reward.battlePass", { tier = 1, track = "free" }).code,
			"FEATURE_DISABLED"
		)
		local spam = nil
		for _ = 1, 20 do
			spam = hub.request(1, "reward.promo", { code = "GUESS1234" })
		end
		Expect.equal((spam :: any).code, "RATE_LIMITED")

		local maintenance = Fakes.platform({ flags = { maintenance = true } })
		maintenance.join(1)
		Expect.equal(maintenance.request(1, "casual.join", {}).code, "MAINTENANCE")
		Expect.truthy(maintenance.request(1, "query.state", {}).ok)
	end,

	["handler errors are caught and never leak details"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local gateway = RemoteGateway.new(hub.server, {
			{
				["query.state"] = {
					bucket = "query",
					handler = function()
						error("secret internal path ACCESS-1")
					end,
				},
			},
		})
		local result = RemoteGateway.handle(gateway, 1, "query.state", {})
		Expect.equal(result.code, "INTERNAL")
		Expect.falsy(leaks(result, "ACCESS"))
		Expect.equal(#gateway.errors, 1)
	end,

	["teleports go only to configured places with the right kind of destination"] = function()
		local ctx = Fakes.context({ players = Fakes.players({ 1, 2 }) })
		local coordinator = TeleportCoordinator.new(ctx)
		local function send(purpose: string, target: any, users: { number }?)
			return TeleportCoordinator.send(
				coordinator,
				{ purpose = purpose :: any, userIds = users or { 1 }, target = target }
			)
		end
		Expect.equal(send("toHub", { placeId = 999 }).code, "SERVICE_UNAVAILABLE") -- unknown place
		Expect.equal(send("toHub", { placeId = 103 }).code, "SERVICE_UNAVAILABLE") -- a Match place without a code
		Expect.equal(send("casual", { placeId = 102 }).code, "SERVICE_UNAVAILABLE") -- reserved purpose to a Hub
		Expect.equal(send("toHub", { placeId = 101 }).code, "REQUEST_INVALID") -- Hub purpose to Beginner
		Expect.equal(send("toHub", { placeId = 102 }, { 1, 50 }).code, "REQUEST_INVALID") -- 50 not here
		Expect.truthy(send("toHub", { placeId = 102 }).ok)
		Expect.equal(send("toHub", { placeId = 102 }).code, "TELEPORT_IN_PROGRESS")
		local data = ctx.teleport.calls[1].data
		Expect.equal(data.from, "job-hub-1")
		Expect.equal(data.purpose, "toHub")
	end,

	["teleports retry within policy, then give up through the purpose hook"] = function()
		local ctx = Fakes.context({ players = Fakes.players({ 1 }) })
		local coordinator = TeleportCoordinator.new(ctx)
		local gaveUp = {}
		TeleportCoordinator.onGiveUp(coordinator, "casual", function(_, userId)
			table.insert(gaveUp, userId)
		end)
		ctx.teleport.fail = true
		local result = TeleportCoordinator.send(coordinator, {
			purpose = "casual",
			userIds = { 1 },
			target = { placeId = 103, accessCode = "X" },
		})
		Expect.equal(result.code, "TELEPORT_FAILED")
		Expect.equal(#ctx.teleport.calls, TeleportPolicy.outcome("casual").maxAttempts)
		Expect.deepEqual(gaveUp, { 1 })
		Expect.falsy(TeleportCoordinator.isPending(coordinator, 1))
		Expect.equal(ctx.analytics.count("teleport_failed"), 1)

		-- Async failure: one retry, then give up; a timeout counts as failure too.
		ctx.teleport.fail = false
		TeleportCoordinator.send(
			coordinator,
			{ purpose = "casual", userIds = { 1 }, target = { placeId = 103, accessCode = "X" } }
		)
		ctx.teleport.asyncFail(1, "Unauthorized")
		Expect.truthy(TeleportCoordinator.isPending(coordinator, 1)) -- retried
		ctx.clock.advance(TeleportPolicy.TIMEOUT)
		TeleportCoordinator.tick(coordinator)
		Expect.deepEqual(gaveUp, { 1, 1 })
		-- A player who left was teleported: nothing pending, nothing to clean.
		TeleportCoordinator.send(
			coordinator,
			{ purpose = "casual", userIds = { 1 }, target = { placeId = 103, accessCode = "X" } }
		)
		ctx.players.leave(1)
		ctx.clock.advance(TeleportPolicy.TIMEOUT)
		TeleportCoordinator.tick(coordinator)
		Expect.deepEqual(gaveUp, { 1, 1 })
	end,

	["a group teleport retries each player on their own attempts and timeout (P2-1)"] = function()
		local ctx = Fakes.context({ players = Fakes.players({ 1, 2 }) })
		local coordinator = TeleportCoordinator.new(ctx)
		local gaveUp = {}
		TeleportCoordinator.onGiveUp(coordinator, "results", function(_, userId)
			table.insert(gaveUp, userId)
		end)
		local max = TeleportPolicy.outcome("results").maxAttempts
		Expect.truthy(
			TeleportCoordinator.send(
				coordinator,
				{ purpose = "results", userIds = { 1, 2 }, target = { placeId = 102 } }
			).ok
		)
		Expect.equal(#ctx.teleport.calls, 1, "one call for the group")
		-- Player 1 burns through every attempt; player 2's are untouched.
		for _ = 1, max do
			ctx.teleport.asyncFail(1, "Flooded")
		end
		Expect.deepEqual(gaveUp, { 1 })
		Expect.truthy(TeleportCoordinator.isPending(coordinator, 2))
		ctx.teleport.asyncFail(2, "Flooded")
		Expect.truthy(TeleportCoordinator.isPending(coordinator, 2), "player 2 still retries")
		Expect.deepEqual(ctx.teleport.calls[#ctx.teleport.calls].userIds, { 2 })
		Expect.deepEqual(gaveUp, { 1 })

		-- A retry restarts only the retried player's timeout.
		ctx.players.leave(2)
		TeleportCoordinator.left(coordinator, 2)
		ctx.players.join(3)
		ctx.players.join(4)
		TeleportCoordinator.send(
			coordinator,
			{ purpose = "results", userIds = { 3, 4 }, target = { placeId = 102 } }
		)
		local before = #ctx.teleport.calls
		ctx.clock.advance(TeleportPolicy.TIMEOUT - 5)
		ctx.teleport.asyncFail(3, "Flooded")
		ctx.clock.advance(5)
		TeleportCoordinator.tick(coordinator)
		Expect.deepEqual(ctx.teleport.calls[#ctx.teleport.calls].userIds, { 4 }, "4 timed out")
		Expect.equal(#ctx.teleport.calls, before + 2)
	end,

	["reconnect retries stop once the deadline passes"] = function()
		local ctx = Fakes.context({ players = Fakes.players({ 1 }) })
		local coordinator = TeleportCoordinator.new(ctx)
		local deadline = ctx.clock.now() + 5
		TeleportCoordinator.send(coordinator, {
			purpose = "reconnect",
			userIds = { 1 },
			target = { placeId = 103, accessCode = "X" },
			stillValid = function()
				return ctx.clock.now() <= deadline
			end,
		})
		ctx.clock.advance(10)
		ctx.teleport.asyncFail(1, "Flooded")
		Expect.falsy(TeleportCoordinator.isPending(coordinator, 1))
		Expect.equal(#ctx.teleport.calls, 1) -- no retry past the deadline
	end,
}
