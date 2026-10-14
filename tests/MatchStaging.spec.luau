--!strict
-- Staging contract (Shared/Platform/Staging) and its publisher: Hub travel pushes, the match-side
-- stage per player from admission and phase, join-in-progress quick loadout, Ranked roster
-- loading, post-match options and the automatic return to the Hub.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local LiveConfig = require(ReplicatedStorage.Shared.Flags.LiveConfig)
local Staging = require(ReplicatedStorage.Shared.Platform.Staging)
local MatchAdmission = require(Server.Platform.MatchAdmission)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)
local StagingPublisher = require(Server.Platform.StagingPublisher)

local LIVE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

local function leaksAccess(value: any): boolean
	if typeof(value) ~= "table" then
		return typeof(value) == "string" and string.find(value, "ACCESS", 1, true) ~= nil
	end
	for key, inner in value do
		if key == "accessCode" or key == "mmr" or key == "MMR" or key == "privateServerId" then
			return true
		end
		if leaksAccess(inner) then
			return true
		end
	end
	return false
end

local function pushes(ctx: any, userId: number): { any }
	local out = {}
	for _, item in ctx.push.sent or {} do
		if item.userId == userId and item.topic == "staging" then
			table.insert(out, item.data)
		end
	end
	return out
end

-- A Hub that reserved a Casual match, and that match's server.
local function casualMatch()
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local reservations = Fakes.reservations()
	local hub = Fakes.platform({ clock = clock, stores = stores, reservations = reservations })
	hub.join(1)
	assert(hub.request(1, "casual.join", {}).ok, "casual.join failed")
	local match = Fakes.platform({
		clock = clock,
		stores = stores,
		reservations = reservations,
		role = "Match",
		jobId = "match-1",
	})
	local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
	match.server.match = state
	return hub, match, state, clock
end

local function admit(match: any, state: any, userId: number)
	match.ctx.players.join(userId)
	local admission = MatchAdmission.arrive(match.ctx, state, userId, LIVE)
	assert(admission.admit, admission.reason)
	StagingPublisher.admitted(match.server, userId, admission.reconnect)
end

-- 16 Ranked-ready players queued on two Hubs sharing one backend; one tick forms the match.
local function rankedMatch()
	local clock = Fakes.clock()
	local shared =
		{ clock = clock, stores = Fakes.stores(clock), reservations = Fakes.reservations() }
	local function server(jobId: string, role: string?)
		return Fakes.platform({
			clock = clock,
			stores = shared.stores,
			reservations = shared.reservations,
			jobId = jobId,
			idPrefix = jobId .. "-",
			role = role,
		})
	end
	local a, b = server("hub-a"), server("hub-b")
	for id = 1, 16 do
		local hub = if id <= 8 then a else b
		hub.join(id, Fakes.rankedReady)
		assert(hub.request(id, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok, "queue failed")
	end
	PlatformRuntime.tick(a.server)
	PlatformRuntime.tick(b.server)
	local match = server("match-1", "Match")
	local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
	match.server.match = state
	return a, match, state
end

return {
	["Ranked: searching → matchFound on the Hub; roster loading counts on the Match server"] = function()
		local hub, match, state = rankedMatch()
		local sent = pushes(hub.ctx, 1)
		Expect.equal(sent[1].stage, "searching")
		Expect.equal(sent[#sent].stage, "matchFound")
		Expect.equal(sent[#sent].flow, "ranked")
		state.phase = "Waiting"
		for id = 1, 3 do
			admit(match, state, id)
		end
		PlatformRuntime.tick(match.server)
		local arriving = pushes(match.ctx, 1)
		Expect.equal(arriving[#arriving].stage, "arriving")
		Expect.equal(arriving[#arriving].expected, 16)
		Expect.equal(arriving[#arriving].arrived, 3)
		Expect.truthy(arriving[#arriving].loadDeadline)
		admit(match, state, 4)
		PlatformRuntime.tick(match.server)
		arriving = pushes(match.ctx, 1)
		Expect.equal(arriving[#arriving].arrived, 4, "a new arrival re-publishes the count")
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		local post = pushes(match.ctx, 1)
		Expect.deepEqual(post[#post].options, { "playAgain", "returnHub" })
		Expect.equal(
			leaksAccess(post),
			false,
			"no access code, MMR or private server id in any staging payload"
		)
	end,

	["fresh match stages follow the lifecycle"] = function()
		local expected = {
			Waiting = "arriving",
			Loadout = "loadoutSelect",
			Locked = "locked",
			Loading = "transition",
			Intro = "transition",
			Countdown = "transition",
			Live = "playing",
			Ending = "results",
			Podium = "results",
			Rewards = "results",
			Closed = "postMatch",
		}
		for phase, stage in expected do
			Expect.equal(Staging.matchStage("casualFresh", phase :: any, false, 0), stage, phase)
		end
	end,

	["join-in-progress: quick loadout, then straight into play, never the shared intro"] = function()
		Expect.equal(Staging.matchStage("casualJoinInProgress", "Live", true, 2), "quickLoadout")
		Expect.equal(Staging.matchStage("casualJoinInProgress", "Intro", true, 2), "quickLoadout")
		Expect.equal(
			Staging.matchStage("casualJoinInProgress", "Intro", true, Staging.QUICK_LOADOUT_SECONDS),
			"playing"
		)
		Expect.equal(Staging.matchStage("ranked", "Live", true, 0), "playing", "Ranked never")
		Expect.truthy(Staging.isAfterLock("Locked"))
		Expect.falsy(Staging.isAfterLock("Loadout"))
	end,

	["post-match options and the ready policy"] = function()
		Expect.deepEqual(Staging.options("ranked"), { "playAgain", "returnHub" })
		Expect.deepEqual(Staging.options("casualFresh"), { "returnHub" })
		Expect.deepEqual(Staging.options("custom"), { "returnHub" })
		Expect.deepEqual(Staging.options("beginner"), { "nextBeginner" })
		Expect.equal(Staging.loadoutDeadline(120, 100, 4, 4, 3), 103, "everyone ready: shrink")
		Expect.equal(Staging.loadoutDeadline(120, 100, 3, 4, 3), 120, "an AFK player never holds")
		Expect.equal(Staging.loadoutDeadline(101, 100, 4, 4, 3), 101, "never extends")
		Expect.equal(Staging.loadoutDeadline(120, 100, 0, 0, 3), 120)
	end,

	["Hub: Current Game pushes teleporting with the fresh-match flow"] = function()
		local hub = casualMatch()
		local sent = pushes(hub.ctx, 1)
		Expect.equal(#sent, 1)
		Expect.equal(sent[1].stage, "teleporting")
		Expect.equal(sent[1].flow, "casualFresh")
		Expect.equal(sent[1].version, Staging.VERSION)
	end,

	["Hub: Ranked queue and cancel publish searching and idle"] = function()
		local hub = Fakes.platform()
		Fakes.rankedReady(hub.join(1))
		Expect.truthy(hub.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		Expect.equal(pushes(hub.ctx, 1)[1].stage, "searching")
		Expect.truthy(hub.request(1, "ranked.cancel").ok)
		local sent = pushes(hub.ctx, 1)
		Expect.equal(sent[#sent].stage, "idle")
	end,

	["Match server: stages are pushed once per change, not every tick"] = function()
		local _, match, state, clock = casualMatch()
		admit(match, state, 1)
		state.phase = "Waiting"
		PlatformRuntime.tick(match.server)
		PlatformRuntime.tick(match.server)
		Expect.equal(#pushes(match.ctx, 1), 1)
		Expect.equal(pushes(match.ctx, 1)[1].stage, "arriving")
		state.phase = "Loadout"
		clock.advance(2)
		PlatformRuntime.tick(match.server)
		local sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "loadoutSelect")
		Expect.equal(sent[#sent].modeId, "keep_the_pumpkin")
	end,

	["Match server: a joiner after the lock gets quick loadout, then playing"] = function()
		local _, match, state, clock = casualMatch()
		state.phase = "Live"
		admit(match, state, 1)
		PlatformRuntime.tick(match.server)
		local sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "quickLoadout")
		Expect.equal(sent[#sent].flow, "casualJoinInProgress")
		clock.advance(Staging.QUICK_LOADOUT_SECONDS)
		PlatformRuntime.tick(match.server)
		sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "playing")
	end,

	["Match server: post-match choices, then everyone left is sent to the Hub"] = function()
		local _, match, state, clock = casualMatch()
		admit(match, state, 1)
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		local sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "postMatch")
		Expect.deepEqual(sent[#sent].options, { "returnHub" })
		Expect.equal(#match.ctx.teleport.calls, 0, "a choice window first")
		clock.advance(StagingPublisher.AUTO_RETURN_SECONDS)
		PlatformRuntime.tick(match.server)
		Expect.equal(match.ctx.teleport.calls[1].target.placeId, 102)
		sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "returning")
		PlatformRuntime.tick(match.server)
		Expect.equal(#match.ctx.teleport.calls, 1, "sent once")
	end,

	["Match server: everyone left goes home together in one teleport (P2-1)"] = function()
		local hub, match, state, clock = casualMatch()
		hub.join(2)
		assert(hub.request(2, "casual.join", {}).ok, "second casual.join failed")
		admit(match, state, 1)
		admit(match, state, 2)
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		clock.advance(StagingPublisher.AUTO_RETURN_SECONDS)
		PlatformRuntime.tick(match.server)
		Expect.equal(#match.ctx.teleport.calls, 1, "one teleport")
		local ids = table.clone(match.ctx.teleport.calls[1].userIds)
		table.sort(ids)
		Expect.deepEqual(ids, { 1, 2 })
		for _, userId in { 1, 2 } do
			local sent = pushes(match.ctx, userId)
			Expect.equal(sent[#sent].stage, "returning")
		end
	end,

	["Match server: a group refused before it starts falls back to one teleport each"] = function()
		local hub, match, state, clock = casualMatch()
		hub.join(2)
		assert(hub.request(2, "casual.join", {}).ok, "second casual.join failed")
		admit(match, state, 1)
		admit(match, state, 2)
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		clock.advance(StagingPublisher.AUTO_RETURN_SECONDS)
		match.ctx.players.leave(2) -- gone, but the runtime has not heard yet
		PlatformRuntime.tick(match.server)
		local last = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.deepEqual(last.userIds, { 1 })
		local sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "returning")
		sent = pushes(match.ctx, 2)
		Expect.equal(sent[#sent].stage, "postMatch")
	end,

	["a reconnect keeps how the player first joined"] = function()
		local _, match, state = casualMatch()
		state.phase = "Loadout"
		admit(match, state, 1)
		StagingPublisher.admitted(match.server, 1, true)
		state.phase = "Live"
		PlatformRuntime.tick(match.server)
		local sent = pushes(match.ctx, 1)
		Expect.equal(sent[#sent].stage, "playing", "not a joiner: no quick loadout")
		Expect.equal(sent[#sent].flow, "casualFresh")
	end,
}
