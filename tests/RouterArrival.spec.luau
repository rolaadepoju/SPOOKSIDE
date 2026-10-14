--!strict
-- Place roles are authoritative (Platform/PlaceDirectory.runsMatchRuntime) and a Router only
-- routes (Platform/PlatformRuntime.arrive). Written after the first live Roblox Player test of the
-- private dev universe, where a working Router → Beginner hand-off (3.4 s) read as a failure:
-- these pin down what each place role starts and how a Router behaves while it waits.

local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)
local TeleportCoordinator = require(Server.Platform.TeleportCoordinator)

local ROUTER, BEGINNER, HUB = 100, 101, 102 -- Fakes.places()

-- Runs the arrival with a manual clock. `onWait(elapsed)` lets a spec change the world while the
-- server waits (the profile finishes loading, a teleport takes the player away...).
local function arrive(platform: any, userId: number, onWait: ((number) -> ())?)
	local elapsed = 0
	local waits = 0
	local decisions = {}
	local last = PlatformRuntime.arrive(platform.server, userId, function(seconds: number)
		waits += 1
		assert(waits < 1000, "arrival never settled")
		elapsed += seconds
		platform.ctx.clock.advance(seconds)
		if onWait then
			onWait(elapsed)
		end
	end, function(decision)
		table.insert(decisions, decision)
	end)
	return last, decisions, elapsed
end

local function lastTeleport(platform: any): any
	local calls = platform.ctx.teleport.calls
	return calls[#calls]
end

-- A teleport in flight (started, not given up) takes the player off this server.
local function leaveOnTeleport(platform: any, userId: number)
	return function(_elapsed: number)
		if TeleportCoordinator.isPending(platform.server.coordinator, userId) then
			platform.ctx.players.leave(userId)
		end
	end
end

return {
	["place roles decide the match runtime, never the map"] = function()
		Expect.falsy(PlaceDirectory.runsMatchRuntime("Router"), "a Router never starts gameplay")
		Expect.falsy(PlaceDirectory.runsMatchRuntime("Hub"), "a Hub never starts Keep, map or not")
		Expect.truthy(PlaceDirectory.runsMatchRuntime("Beginner"), "Beginner runs its own match")
		Expect.truthy(PlaceDirectory.runsMatchRuntime("Match"), "Match runs the match runtime")
		Expect.truthy(
			PlaceDirectory.runsMatchRuntime(nil),
			"places outside PlaceConfig (Studio, test places) keep running local matches"
		)
		Expect.falsy(PlaceDirectory.runsMatchRuntime("Lobby"), "an unknown role runs nothing")
	end,

	["only the Hub hosts a public Casual rotation, deliberately, by role"] = function()
		Expect.truthy(PlaceDirectory.hostsPublicCasual("Hub"), "the Hub hosts its own Casual")
		for _, role in { "Router", "Beginner", "Match", "Lobby" } do
			Expect.falsy(PlaceDirectory.hostsPublicCasual(role), role)
		end
		Expect.falsy(PlaceDirectory.hostsPublicCasual(nil), "an unconfigured place")
		-- Hosting is opt-in per player: the Hub still never runs a match for everyone on it.
		Expect.falsy(PlaceDirectory.runsMatchRuntime("Hub"))
	end,

	["Router: a Level 1 profile is sent to Beginner as soon as it is ready"] = function()
		local router = Fakes.platform({ role = "Router" })
		router.join(1)
		local last, decisions = arrive(router, 1, leaveOnTeleport(router, 1))
		Expect.equal(last and last.action, "teleport")
		Expect.equal(last and last.purpose, "toBeginner")
		Expect.equal(lastTeleport(router).target.placeId, BEGINNER)
		Expect.deepEqual(lastTeleport(router).userIds, { 1 })
		Expect.equal(#decisions, 1, "one decision: routed once")
	end,

	["Router: Level 5+ goes to the Hub (with the graduation sequence while it is pending)"] = function()
		local router = Fakes.platform({ role = "Router" })
		router.join(2, function(p)
			p.Progression.Level = 6
		end)
		local pending = arrive(router, 2, leaveOnTeleport(router, 2))
		Expect.equal(pending and pending.purpose, "graduation")
		Expect.equal(lastTeleport(router).target.placeId, HUB)

		local graduated = Fakes.platform({ role = "Router" })
		graduated.join(3, function(p)
			p.Progression.Level = 12
			p.Beginner.Graduated = true
		end)
		local decision = arrive(graduated, 3, leaveOnTeleport(graduated, 3))
		Expect.equal(decision and decision.purpose, "toHub")
		Expect.equal(lastTeleport(graduated).target.placeId, HUB)
	end,

	["Router: waits as long as the profile takes (a hand-off can exceed 30 s), never routes a default"] = function()
		local router = Fakes.platform({ role = "Router" })
		router.ctx.players.join(4) -- here, profile still loading on the persistence side
		local last = arrive(router, 4, function(elapsed: number)
			if not router.ctx.profiles.loaded[4] then
				Expect.equal(#router.ctx.teleport.calls, 0, "nothing routed while not ready")
				if elapsed >= 75 then
					router.ctx.profiles.add(4) -- the previous server finally handed the profile over
				end
			end
			leaveOnTeleport(router, 4)(elapsed)
		end)
		Expect.equal(last and last.purpose, "toBeginner")
		Expect.equal(#router.ctx.teleport.calls, 1)
	end,

	["Router: a profile that never loads is never routed; the player leaving ends the wait"] = function()
		local router = Fakes.platform({ role = "Router" })
		router.ctx.players.join(5)
		local last = arrive(router, 5, function(elapsed: number)
			if elapsed >= 130 then
				router.ctx.players.leave(5) -- the persistence layer sent them away (unavailable)
			end
		end)
		Expect.equal(last and last.action, "wait")
		Expect.equal(#router.ctx.teleport.calls, 0, "no destination from a placeholder")
	end,

	["Router: a failed teleport is retried with backoff; the Router never keeps the player"] = function()
		local router = Fakes.platform({ role = "Router" })
		router.join(6)
		router.ctx.teleport.fail = true
		local last, decisions, elapsed = arrive(router, 6, function(at: number)
			if at >= 30 then
				router.ctx.teleport.fail = false -- the teleport service recovers
			end
			leaveOnTeleport(router, 6)(at)
		end)
		Expect.equal(last and last.action, "teleport")
		Expect.truthy(#decisions >= 3, "failed attempts were followed by retries")
		Expect.equal(decisions[1].reason, "teleportFailed")
		Expect.truthy(elapsed >= 30)
		Expect.equal(lastTeleport(router).target.placeId, BEGINNER)
	end,

	["Hub and Beginner stop at their first decision"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		hub.join(7, function(p)
			p.Progression.Level = 12
			p.Beginner.Graduated = true
		end)
		local stay = arrive(hub, 7)
		Expect.equal(stay and stay.action, "stay")

		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(8)
		local keep = arrive(beginner, 8)
		Expect.equal(keep and keep.action, "stay")
		Expect.equal(keep and keep.reason, "notGraduated")
		Expect.equal(#beginner.ctx.teleport.calls, 0)
		Expect.equal(ROUTER, 100)
	end,
}
