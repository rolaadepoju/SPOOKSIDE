--!strict
-- Casual Current Game and Custom Games over the fake MemoryStore, with two Hub servers sharing
-- one backend.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local CasualStore = require(Platform.CasualStore)
local CustomStore = require(Platform.CustomStore)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchAdmission = require(Platform.MatchAdmission)
local MatchDirectory = require(Platform.MatchDirectory)
local PlatformRuntime = require(Platform.PlatformRuntime)
local SeatHolds = require(Platform.SeatHolds)

-- The fakes' test environment: its Match place carries the dev maps (Matchmaking/MatchMapRules).
local LIVE = LiveConfig.withEnvironment(
	LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil),
	Fakes.TEST_ENVIRONMENT
)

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

local function listMatch(ctx: any, matchId: string, players: number)
	MatchDirectory.register(ctx, {
		matchId = matchId,
		matchType = "Casual",
		modeId = "keep_the_pumpkin",
		mapId = "greybox_arena",
		placeId = 103,
		accessCode = "ACCESS-" .. matchId,
		privateServerId = "ps-" .. matchId,
		capacity = 16,
		createdAt = ctx.clock.now(),
		closed = false,
	})
	CasualStore.heartbeat(ctx, {
		record = {
			matchId = matchId,
			matchType = "Casual",
			mode = "keep_the_pumpkin",
			map = "greybox_arena",
			phase = "Waiting",
			players = players,
			capacity = 16,
			joinPolicy = "open",
			heartbeatAt = ctx.clock.now(),
		},
	}, LIVE)
end

-- Two Hubs on one backend.
local function twoHubs()
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local reservations = Fakes.reservations()
	local a = Fakes.platform({
		clock = clock,
		stores = stores,
		reservations = reservations,
		jobId = "hub-a",
		idPrefix = "a-",
	})
	local b = Fakes.platform({
		clock = clock,
		stores = stores,
		reservations = reservations,
		jobId = "hub-b",
		idPrefix = "b-",
	})
	return a, b, clock
end

return {
	["Casual: no match → create and hold seats → second player joins the same match"] = function()
		local a = twoHubs()
		a.join(1)
		a.join(2)
		local first = a.dedicatedCasual(1, {})
		Expect.truthy(first.ok)
		local call = a.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 103)
		Expect.truthy(call.target.accessCode)
		Expect.falsy(leaks(first, "ACCESS")) -- the client never sees the reserved code
		local second = a.dedicatedCasual(2, {})
		Expect.truthy(second.ok)
		Expect.equal(a.ctx.teleport.calls[2].target.accessCode, call.target.accessCode)
		Expect.equal(a.ctx.analytics.count("match_joined"), 2)
	end,

	["Casual: two Hubs racing for the last seats never overfill a match"] = function()
		local a, b, clock = twoHubs()
		-- A match with 14 players listed and heartbeating.
		local entry = {
			matchId = "casual-race-1",
			matchType = "Casual",
			modeId = "keep_the_pumpkin",
			mapId = "greybox_arena",
			placeId = 103,
			accessCode = "ACCESS-race",
			privateServerId = "ps-race",
			createdAt = clock.now(),
			closed = false,
		}
		MatchDirectory.register(a.ctx, entry :: any)
		CasualStore.heartbeat(a.ctx, {
			record = {
				matchId = "casual-race-1",
				matchType = "Casual",
				mode = "keep_the_pumpkin",
				map = "greybox_arena",
				phase = "Waiting",
				players = 14,
				capacity = 16,
				joinPolicy = "open",
				heartbeatAt = clock.now(),
			},
		}, LIVE)
		-- Both Hubs read 14/16 before either commits, then each tries to seat a party of two.
		local _, seenByB = CasualStore.snapshot(b.ctx)
		local planA = CasualStore.plan(a.ctx, { 1, 2 }, nil, LIVE)
		local planB = CasualStore.plan(b.ctx, { 3, 4 }, nil, LIVE, seenByB)
		Expect.equal(planA.matchId, "casual-race-1")
		Expect.equal(planB.kind, "create") -- lost the race: the hold re-check refused, so a new match
		local _, record = a.ctx.stores.casual.get("casual-race-1")
		Expect.equal(SeatHolds.count(record.holds, clock.now()), 2)
	end,

	["Casual: crashed match servers disappear when heartbeats stop; holds expire"] = function()
		local a, _, clock = twoHubs()
		a.join(1)
		Expect.truthy(a.dedicatedCasual(1, {}).ok)
		local matchId = a.ctx.teleport.calls[1].data.matchId
		clock.advance(LIVE.settings.casual.heartbeatTtlSeconds + 1)
		local ok, listings = CasualStore.snapshot(a.ctx)
		Expect.truthy(ok)
		Expect.equal(#listings, 0)
		local _, gone = a.ctx.stores.casual.get(matchId)
		Expect.equal(gone, nil)
	end,

	["Casual: a failed teleport gives the seats back and the player can retry"] = function()
		local a = twoHubs()
		a.join(1)
		a.ctx.teleport.fail = true
		Expect.equal(a.dedicatedCasual(1, {}).code, "TELEPORT_FAILED")
		local matchId = a.ctx.teleport.calls[1].data.matchId
		local _, record = a.ctx.stores.casual.get(matchId)
		Expect.equal(SeatHolds.count(record.holds, a.ctx.clock.now()), 0)
		Expect.truthy(a.ctx.push.last(1, "teleportFailed"))
		a.ctx.teleport.fail = false
		Expect.truthy(a.dedicatedCasual(1, {}).ok)
	end,

	["Casual: store outage fails safe"] = function()
		local a = twoHubs()
		a.join(1)
		a.ctx.stores.casual.down = true
		Expect.equal(a.dedicatedCasual(1, {}).code, "SERVICE_UNAVAILABLE")
		Expect.equal(#a.ctx.teleport.calls, 0)
	end,

	["Casual: a party travels together, only the leader can start it"] = function()
		local a = twoHubs()
		a.join(1)
		a.join(2)
		local invite = a.request(1, "party.invite", { targetUserId = 2 })
		Expect.truthy(invite.ok)
		Expect.truthy(a.request(2, "party.accept", { partyId = invite.data.party.partyId }).ok)
		Expect.equal(a.dedicatedCasual(2, {}).code, "PARTY_NOT_LEADER")
		Expect.truthy(a.dedicatedCasual(1, {}).ok)
		Expect.deepEqual(a.ctx.teleport.calls[1].userIds, { 1, 2 })
		local _, snapshot = a.ctx.stores.parties.get("p:" .. invite.data.party.partyId)
		Expect.deepEqual(snapshot.snapshot.members, { 1, 2 })
	end,

	["Custom: create returns only the human code; join holds a seat; the code expires"] = function()
		local a, b, clock = twoHubs()
		a.join(1)
		b.join(2)
		local created = a.request(
			1,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena", maxPlayers = 4 } }
		)
		Expect.truthy(created.ok)
		Expect.falsy(leaks(created, "ACCESS"))
		local code = created.data.code
		Expect.equal(#code, 6)
		-- The host is sent to their own lobby at once (a seat held for them).
		Expect.truthy(created.data.travelling)
		Expect.equal(a.ctx.teleport.calls[1].data.purpose, "custom")
		Expect.deepEqual(a.ctx.teleport.calls[1].userIds, { 1 })
		-- Another Hub resolves it server-side, case-insensitively.
		Expect.truthy(b.request(2, "custom.join", { code = string.lower(code) }).ok)
		Expect.truthy(b.ctx.teleport.calls[1].target.accessCode)
		Expect.equal(b.request(2, "custom.join", { code = "222222" }).code, "TELEPORT_IN_PROGRESS")
		clock.advance(LIVE.settings.custom.codeTtlSeconds + 1)
		b.join(3)
		Expect.equal(b.request(3, "custom.join", { code = code }).code, "CUSTOM_NOT_FOUND")
	end,

	["Custom: friends-only is enforced server-side; unknown codes and spam are refused"] = function()
		local a, b = twoHubs()
		a.join(1)
		b.join(2)
		b.join(3)
		b.ctx.friends.pairs = { { 1, 3 } }
		local created = a.request(1, "custom.create", {
			config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena", privacy = "friends" },
		})
		local code = created.data.code
		Expect.equal(b.request(2, "custom.join", { code = code }).code, "CUSTOM_PRIVATE")
		Expect.truthy(b.request(3, "custom.join", { code = code }).ok)
		b.ctx.friends.down = true
		b.join(4)
		Expect.equal(b.request(4, "custom.join", { code = code }).code, "SERVICE_UNAVAILABLE")
		local last = nil
		for _ = 1, 12 do
			last = b.request(2, "custom.join", { code = "234567" })
		end
		Expect.equal((last :: any).code, "RATE_LIMITED")
	end,

	["Custom: capacity holds stop a race past maxPlayers; host limit; invalid config"] = function()
		local a, b = twoHubs()
		a.join(1)
		-- The host's own trip fails here (they stay in the Hub), but their seat stays held.
		a.ctx.teleport.fail = true
		local created = a.request(
			1,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena", maxPlayers = 3 } }
		)
		local code = created.data.code
		Expect.falsy(created.data.travelling)
		for id = 10, 12 do
			b.join(id)
		end
		Expect.truthy(b.request(10, "custom.join", { code = code }).ok)
		Expect.truthy(b.request(11, "custom.join", { code = code }).ok)
		Expect.equal(b.request(12, "custom.join", { code = code }).code, "CUSTOM_FULL")
		Expect.equal(
			a.request(
				1,
				"custom.create",
				{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
			).code,
			"CUSTOM_HOST_LIMIT"
		)
		a.join(5)
		Expect.equal(
			a.request(5, "custom.create", {
				config = {
					modeId = "keep_the_pumpkin",
					mapId = "greybox_arena",
					maxPlayers = 40,
				},
			}).code,
			"CUSTOM_CONFIG_INVALID"
		)
		Expect.equal(a.request(5, "custom.create", { config = "x" }).code, "REQUEST_INVALID")
	end,

	["Custom: the Match server identifies itself from server data and stays progression-free"] = function()
		local a = twoHubs()
		a.join(1)
		local created = a.request(
			1,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
		)
		local _, record = a.ctx.stores.customs.get("c:" .. created.data.code)
		local state = MatchAdmission.identify(a.ctx, record.privateServerId, LIVE)
		Expect.truthy(state)
		Expect.equal((state :: any).entry.matchType, "Custom")
		Expect.equal(MatchAdmission.identify(a.ctx, "ps-forged", LIVE), nil)
		local _ = CustomStore
	end,

	["a running Casual match keeps its listing alive and drops it when closed"] = function()
		local a, _, clock = twoHubs()
		a.join(1)
		a.dedicatedCasual(1, {})
		local matchId = a.ctx.teleport.calls[1].data.matchId
		local match = Fakes.platform({
			clock = clock,
			stores = a.ctx.stores,
			role = "Match",
			jobId = "match-1",
		})
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		match.server.match = state
		MatchAdmission.arrive(match.ctx, state, 1, LIVE)
		for _ = 1, 30 do
			clock.advance(2)
			PlatformRuntime.tick(match.server)
		end
		local _, listings = CasualStore.snapshot(a.ctx)
		Expect.equal(#listings, 1)
		Expect.equal(listings[1].record.players, 1)
		Expect.equal(listings[1].record.matchId, matchId)
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		local _, after = CasualStore.snapshot(a.ctx)
		Expect.equal(#after, 0)
		Expect.truthy((MatchDirectory.byMatchId(a.ctx, matchId) :: any).closed)
	end,

	["a running Custom keeps its code alive past a round; closing the session ends it"] = function()
		local a, _, clock = twoHubs()
		a.join(1)
		local created = a.request(
			1,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
		)
		local code = created.data.code
		local _, record = a.ctx.stores.customs.get("c:" .. code)
		local match = Fakes.platform({
			clock = clock,
			stores = a.ctx.stores,
			role = "Match",
			jobId = "match-1",
		})
		local state =
			MatchAdmission.identify(match.ctx, record.privateServerId, LIVE) :: MatchAdmission.State
		match.server.match = state
		clock.advance(LIVE.settings.custom.codeTtlSeconds - 10)
		PlatformRuntime.tick(match.server)
		clock.advance(60)
		a.join(2)
		Expect.truthy(a.request(2, "custom.join", { code = code }).ok) -- kept alive by the heartbeat
		-- A round closing is not the session closing: the same code plays the next round.
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		a.join(3)
		Expect.truthy(a.request(3, "custom.join", { code = code }).ok, "the code outlives a round")
		-- The server shutting down (or the session closing) ends the code.
		PlatformRuntime.closeForShutdown(match.server)
		a.join(4)
		Expect.equal(a.request(4, "custom.join", { code = code }).code, "CUSTOM_CLOSED")
	end,

	["a dropped Casual player's Current Game goes back to their own match first"] = function()
		local a, _, clock = twoHubs()
		a.join(1)
		a.join(2)
		a.dedicatedCasual(1, {})
		local first = a.ctx.teleport.calls[1].data.matchId
		local match = Fakes.platform({
			clock = clock,
			stores = a.ctx.stores,
			role = "Match",
			jobId = "match-1",
		})
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		match.server.match = state
		MatchAdmission.arrive(match.ctx, state, 1, LIVE)
		state.phase = "Live"
		state.liveEndsAt = clock.now() + 200
		PlatformRuntime.matchHeartbeat(match.server)
		-- Another, fuller match exists, which selection would normally prefer.
		listMatch(a.ctx, "casual-other", 12)
		MatchAdmission.leave(match.ctx, state, 1, LIVE)
		PlatformRuntime.matchHeartbeat(match.server)
		a.ctx.teleport.calls = {}
		a.server.coordinator.pending = {}
		Expect.truthy(a.dedicatedCasual(1, {}).ok)
		Expect.equal(a.ctx.teleport.calls[1].data.matchId, first)
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, LIVE).reconnect)
		-- Someone else just gets normal selection.
		Expect.truthy(a.dedicatedCasual(2, {}).ok)
		Expect.equal(a.ctx.teleport.calls[2].data.matchId, "casual-other")
	end,

	["party members are told the Custom code their leader joined"] = function()
		local a, b = twoHubs()
		b.join(9)
		local created = b.request(
			9,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
		)
		a.join(1)
		a.join(2)
		local invite = a.request(1, "party.invite", { targetUserId = 2 })
		a.request(2, "party.accept", { partyId = invite.data.party.partyId })
		Expect.truthy(a.request(1, "custom.join", { code = string.lower(created.data.code) }).ok)
		Expect.equal(a.ctx.push.last(2, "partyFollow").code, created.data.code)
	end,
}
