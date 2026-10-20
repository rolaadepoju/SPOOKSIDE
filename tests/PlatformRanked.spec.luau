--!strict
-- Distributed Ranked: queue across Hubs, leased matchmaking, atomic ticket claims, reserved
-- matches with expected rosters, teleport failures, reconnect and Play Again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ArrivalRouter = require(Platform.ArrivalRouter)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchAdmission = require(Platform.MatchAdmission)
local PlatformRuntime = require(Platform.PlatformRuntime)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local RankedStore = require(Platform.RankedStore)
local ReconnectSessions = require(Shared.Sessions.ReconnectSessions)

local LIVE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

local function backend()
	local clock = Fakes.clock()
	return { clock = clock, stores = Fakes.stores(clock), reservations = Fakes.reservations() }
end

local function server(shared: any, jobId: string, role: string?)
	return Fakes.platform({
		clock = shared.clock,
		stores = shared.stores,
		reservations = shared.reservations,
		jobId = jobId,
		idPrefix = jobId .. "-",
		role = role,
	})
end

-- 16 Ranked-ready players, 8 on each Hub, all queued.
local function queueSixteen()
	local shared = backend()
	local a, b = server(shared, "hub-a"), server(shared, "hub-b")
	for id = 1, 16 do
		local hub = if id <= 8 then a else b
		hub.join(id, Fakes.rankedReady)
		local result = hub.request(id, "ranked.queue", { modeId = "keep_the_pumpkin" })
		assert(result.ok, "queue failed for " .. id .. ": " .. tostring(result.code))
	end
	return shared, a, b
end

return {
	["Capture is live in Casual but offered in Ranked only once its ranked flag is on"] = function()
		local shared = backend()
		local hub = server(shared, "hub-a")
		local modes = PlatformRuntime.rankedModes(hub.server)
		Expect.truthy(table.find(modes, "keep_the_pumpkin") ~= nil)
		Expect.equal(table.find(modes, "capture_the_pumpkin"), nil, "off by default at launch")
		hub.server.live = LiveConfig.resolve({ ranked_capture_the_pumpkin = true }, nil, nil)
		Expect.truthy(
			table.find(PlatformRuntime.rankedModes(hub.server), "capture_the_pumpkin") ~= nil
		)
	end,

	["16 players queue on two Hubs, one leased matchmaker forms the lobby, both Hubs send theirs"] = function()
		local shared, a, b = queueSixteen()
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server) -- lease held by hub-a: b only polls
		Expect.equal(#a.ctx.teleport.calls, 8)
		Expect.equal(#b.ctx.teleport.calls, 8)
		local matchId = a.ctx.teleport.calls[1].data.matchId
		for _, call in b.ctx.teleport.calls do
			Expect.equal(call.data.matchId, matchId)
			Expect.equal(call.data.purpose, "ranked")
		end
		Expect.equal(shared.reservations.count, 1)
		Expect.equal(a.ctx.push.last(1, "queue").state, "matchFound")
		Expect.equal(a.ctx.analytics.count("queue_matched"), 8)
	end,

	["ineligible, party and duplicate queue attempts are refused"] = function()
		local shared = backend()
		local a, b = server(shared, "hub-a"), server(shared, "hub-b")
		a.join(1) -- level 1
		local refused = a.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" })
		Expect.equal(refused.code, "QUEUE_NOT_ELIGIBLE")
		Expect.deepEqual(refused.data.failed, { "level", "casualMatches" })
		a.join(2, Fakes.rankedReady)
		a.join(3, Fakes.rankedReady)
		local invite = a.request(2, "party.invite", { targetUserId = 3 })
		a.request(3, "party.accept", { partyId = invite.data.party.partyId })
		Expect.equal(
			a.request(2, "ranked.queue", { modeId = "keep_the_pumpkin" }).code,
			"QUEUE_PARTY_NOT_ALLOWED"
		)
		a.join(4, Fakes.rankedReady)
		Expect.truthy(a.request(4, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		Expect.equal(
			a.request(4, "ranked.queue", { modeId = "keep_the_pumpkin" }).code,
			"QUEUE_ALREADY_JOINED"
		)
		b.join(4, Fakes.rankedReady) -- the same account racing from another server
		Expect.equal(
			b.request(4, "ranked.queue", { modeId = "keep_the_pumpkin" }).code,
			"QUEUE_ALREADY_JOINED"
		)
		a.join(5, Fakes.rankedReady)
		Expect.equal(
			a.request(5, "ranked.queue", { modeId = "pumpkin_hoard" }).code,
			"QUEUE_MODE_UNAVAILABLE"
		)
		Expect.truthy(a.request(4, "ranked.cancel", {}).ok)
		Expect.equal(a.request(4, "ranked.cancel", {}).code, "QUEUE_NOT_JOINED")
		local requeue = a.request(4, "ranked.queue", { modeId = "keep_the_pumpkin" })
		Expect.truthy(requeue.ok, tostring(requeue.code))
	end,

	["two matchmakers can never match the same player twice"] = function()
		local shared, a, b = queueSixteen()
		local planA = RankedStore.plan(a.ctx, "keep_the_pumpkin", LIVE)
		local planB = RankedStore.plan(b.ctx, "keep_the_pumpkin", LIVE) -- overlapping lease
		Expect.equal(#planA, 1)
		Expect.equal(#planB, 1)
		Expect.truthy(RankedStore.commit(a.ctx, planA[1], LIVE, "S1"))
		local second, why = RankedStore.commit(b.ctx, planB[1], LIVE, "S1")
		Expect.equal(second, nil)
		Expect.equal(why, "contended")
		Expect.equal(shared.reservations.count, 1)
	end,

	["a partly conflicting commit rolls its own claims back"] = function()
		local _, a, b = queueSixteen()
		local plan = RankedStore.plan(a.ctx, "keep_the_pumpkin", LIVE)[1]
		local tickets = plan.tickets
		-- b claims a lobby whose LAST ticket a will take first.
		local reordered = { tickets[2], tickets[3], tickets[1] }
		Expect.truthy(RankedStore.commit(a.ctx, {
			modeId = plan.modeId,
			tickets = { tickets[1] },
			players = { tickets[1].userId },
			averageMmr = 1000,
		}, LIVE, "S1"))
		local made, why = RankedStore.commit(
			b.ctx,
			{ modeId = plan.modeId, tickets = reordered, players = {}, averageMmr = 1000 },
			LIVE,
			"S1"
		)
		Expect.equal(made, nil)
		Expect.equal(why, "contended")
		local _, t2 = b.ctx.stores.rankedQueue.get("t:" .. tickets[2].userId)
		Expect.equal(t2.state, "queued") -- rolled back
	end,

	["expected roster: random joiners refused, disconnect holds the slot, only the owner reclaims it"] = function()
		local shared, a, b = queueSixteen()
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		local match = server(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		Expect.equal(state.entry.matchType, "Ranked")
		for id = 1, 16 do
			Expect.truthy(MatchAdmission.arrive(match.ctx, state, id, LIVE).admit)
		end
		Expect.falsy(MatchAdmission.arrive(match.ctx, state, 99, LIVE).admit) -- random joiner
		local roster = state.roster :: RankedRoster.Roster
		RankedRoster.lock(roster)
		state.phase = "Live"
		MatchAdmission.leave(match.ctx, state, 5, LIVE)
		-- Player 5 rejoins the experience: the Router sends them back to their own slot.
		local router = server(shared, "router-1", "Router")
		router.join(5, Fakes.rankedReady)
		local decision = ArrivalRouter.decide(router.ctx, 5, "Router")
		Expect.equal(decision.purpose, "reconnect")
		Expect.equal(decision.matchId, state.entry.matchId)
		-- Nobody else is routed there or can take it.
		router.join(6, Fakes.rankedReady)
		Expect.equal(ArrivalRouter.decide(router.ctx, 6, "Router").purpose, "toHub")
		Expect.equal(
			ReconnectSessions.claimSlot(roster.sessions, 6, 5, shared.clock.now()).reason,
			"notSlotOwner"
		)
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 5, LIVE).admit)
		local _, pointer = match.ctx.stores.reconnect.get("slot:5")
		Expect.equal(pointer, nil)
	end,

	["an expired Ranked reconnect is an abandon and routes normally"] = function()
		local shared, a, b = queueSixteen()
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		local match = server(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		for id = 1, 16 do
			MatchAdmission.arrive(match.ctx, state, id, LIVE)
		end
		RankedRoster.lock(state.roster :: any)
		state.phase = "Live"
		MatchAdmission.leave(match.ctx, state, 7, LIVE)
		shared.clock.advance(LIVE.settings.ranked.reconnectWindowSeconds + 1)
		local router = server(shared, "router-1", "Router")
		router.join(7, Fakes.rankedReady)
		Expect.equal(ArrivalRouter.decide(router.ctx, 7, "Router").purpose, "toHub")
		Expect.falsy(MatchAdmission.arrive(match.ctx, state, 7, LIVE).admit)
		Expect.equal(
			RankedRoster.abandonment(state.roster :: any, 7, shared.clock.now()),
			"abandoned"
		)
	end,

	["a failed Ranked teleport is excused, not charged, and frees the player to requeue"] = function()
		local shared, a, b = queueSixteen()
		a.ctx.teleport.failUsers[3] = true
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		Expect.equal(a.ctx.push.last(3, "teleportFailed").code, "TELEPORT_FAILED")
		-- The client is told its queue is over (the searching panel resets).
		local told = a.ctx.push.last(3, "queue")
		Expect.equal(told.state, "idle")
		Expect.equal(told.reason, "teleportFailed")
		Expect.equal(a.server.queued[3], nil)
		local match = server(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		for id = 1, 16 do
			if id ~= 3 then
				MatchAdmission.arrive(match.ctx, state, id, LIVE)
			end
		end
		-- hub-a's group teleport failed for its whole call, so 1-8 all failed; 9-16 arrived.
		local excused = MatchAdmission.excuseFailedTeleports(match.ctx, state)
		Expect.truthy(table.find(excused, 3) ~= nil)
		local roster = state.roster :: RankedRoster.Roster
		Expect.equal(RankedRoster.startDecision(roster, shared.clock.now()), "start")
		RankedRoster.lock(roster)
		Expect.equal(RankedRoster.abandonment(roster, 3, shared.clock.now()), "excused")
		Expect.truthy(a.request(3, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
	end,

	["Play Again requeues straight from a closed Ranked match"] = function()
		local shared, a, b = queueSixteen()
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		local match = server(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		match.server.match = state
		match.join(1, Fakes.rankedReady)
		MatchAdmission.arrive(match.ctx, state, 1, LIVE)
		Expect.equal(match.request(1, "ranked.playAgain", {}).code, "NOT_AVAILABLE_HERE") -- not closed yet
		state.phase = "Closed"
		local again = match.request(1, "ranked.playAgain", {})
		Expect.truthy(again.ok)
		Expect.equal(again.data.state, "searching")
		match.join(77, Fakes.rankedReady)
		Expect.equal(match.request(77, "ranked.playAgain", {}).code, "NOT_AVAILABLE_HERE") -- not in this match
	end,

	["idle Hubs make no lease requests; a Play-Again-only queue still forms a match"] = function()
		local shared, a, b = queueSixteen()
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		local idle = server(shared, "hub-idle")
		local before = shared.stores.rankedLeases.calls
		PlatformRuntime.tick(idle.server)
		Expect.equal(
			shared.stores.rankedLeases.calls,
			before,
			"nobody queued here: no lease traffic"
		)
		local match = server(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		match.server.match = state
		for id = 1, 16 do
			match.join(id, Fakes.rankedReady)
			MatchAdmission.arrive(match.ctx, state, id, LIVE)
			RankedStore.arrived(match.ctx, id)
		end
		state.phase = "Closed"
		for id = 1, 16 do
			Expect.truthy(match.request(id, "ranked.playAgain", {}).ok)
		end
		-- No Hub has anyone queued; the Match server holding the tickets runs matchmaking itself
		-- once the previous holder's lease has lapsed (it stopped renewing when its queue emptied).
		PlatformRuntime.tick(a.server)
		shared.clock.advance(RankedStore.LEASE_SECONDS + 1)
		PlatformRuntime.tick(match.server)
		Expect.equal(#match.ctx.teleport.calls, 16)
		Expect.equal(match.ctx.teleport.calls[1].data.purpose, "ranked")
	end,

	["a ticket cannot be cancelled once a match claimed it"] = function()
		local _, a = queueSixteen()
		local plan = RankedStore.plan(a.ctx, "keep_the_pumpkin", LIVE)
		RankedStore.commit(a.ctx, plan[1], LIVE, "S1")
		Expect.equal(a.request(1, "ranked.cancel", {}).code, "BUSY")
	end,

	["queue store outages fail safe"] = function()
		local shared = backend()
		local a = server(shared, "hub-a")
		a.join(1, Fakes.rankedReady)
		shared.stores.rankedQueue.down = true
		Expect.equal(
			a.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).code,
			"SERVICE_UNAVAILABLE"
		)
		Expect.deepEqual(RankedStore.plan(a.ctx, "keep_the_pumpkin", LIVE), {})
	end,

	["a ticket that vanished from the store stops showing as queued"] = function()
		local shared = backend()
		local a = server(shared, "hub-a")
		a.join(1, Fakes.rankedReady)
		Expect.truthy(a.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		shared.stores.rankedQueue.remove("t:1") -- expired or cancelled elsewhere
		shared.clock.advance(60)
		PlatformRuntime.tick(a.server)
		Expect.equal(a.server.queued[1], nil)
		Expect.equal(a.ctx.push.last(1, "queue").state, "idle")
		Expect.truthy(a.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok) -- can requeue at once
	end,

	["launch population: 4 players on two Hubs form a lobby only after fillAfterSeconds"] = function()
		local shared = backend()
		local a, b = server(shared, "hub-a"), server(shared, "hub-b")
		for id = 1, 4 do
			local hub = if id <= 2 then a else b
			hub.join(id, Fakes.rankedReady)
			Expect.truthy(hub.request(id, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		end
		local fill = LIVE.settings.ranked.fillAfterSeconds
		local waited = 0
		while waited + 10 < fill do
			shared.clock.advance(10)
			waited += 10
			PlatformRuntime.tick(a.server)
			PlatformRuntime.tick(b.server)
		end
		Expect.equal(#a.ctx.teleport.calls + #b.ctx.teleport.calls, 0, "too early for 4")
		shared.clock.advance(fill - waited)
		PlatformRuntime.tick(a.server)
		PlatformRuntime.tick(b.server)
		Expect.equal(#a.ctx.teleport.calls, 2)
		Expect.equal(#b.ctx.teleport.calls, 2)
		Expect.equal(shared.reservations.count, 1)
	end,

	["a waiting ticket keeps its dedupe key alive past the TTL"] = function()
		local shared = backend()
		local a, b = server(shared, "hub-a"), server(shared, "hub-b")
		a.join(1, Fakes.rankedReady)
		Expect.truthy(a.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		for _ = 1, math.ceil((RankedStore.TICKET_TTL + 60) / 10) do
			shared.clock.advance(10)
			PlatformRuntime.tick(a.server)
		end
		Expect.truthy(a.server.queued[1] ~= nil, "still searching")
		local _, index = shared.stores.rankedQueue.get("u:1")
		Expect.truthy(index ~= nil, "dedupe key refreshed with the ticket")
		b.join(1, Fakes.rankedReady)
		Expect.equal(
			b.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).code,
			"QUEUE_ALREADY_JOINED"
		)
		Expect.truthy(a.request(1, "ranked.cancel", {}).ok)
	end,

	["a stale ticket (home server gone) is never matched and is swept"] = function()
		local shared = backend()
		local dead, live = server(shared, "hub-dead"), server(shared, "hub-live")
		for id = 1, 4 do
			dead.join(id, Fakes.rankedReady)
			Expect.truthy(dead.request(id, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		end
		-- hub-dead crashed: it never ticks again, so its tickets stop being refreshed.
		shared.clock.advance(RankedStore.STALE_SECONDS + 1)
		for id = 5, 8 do
			live.join(id, Fakes.rankedReady)
			Expect.truthy(live.request(id, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		end
		for _ = 1, math.ceil((LIVE.settings.ranked.fillAfterSeconds + 1) / 5) do
			shared.clock.advance(5)
			PlatformRuntime.tick(live.server)
		end
		Expect.equal(#live.ctx.teleport.calls, 4, "only the live players were matched")
		for _, call in live.ctx.teleport.calls do
			Expect.truthy(call.userIds[1] >= 5)
		end
		for id = 1, 4 do
			local _, ticket = shared.stores.rankedQueue.get("t:" .. id)
			local _, index = shared.stores.rankedQueue.get("u:" .. id)
			Expect.equal(ticket, nil, "stale ticket swept")
			Expect.equal(index, nil, "dedupe key freed")
		end
		-- The player rejoins another Hub and can queue at once.
		live.join(1, Fakes.rankedReady)
		Expect.truthy(live.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
	end,

	["a team party that changes while queued is pulled from the shared queue"] = function()
		local shared = backend()
		local a = server(shared, "hub-a")
		for id = 1, 3 do
			a.join(id, Fakes.rankedReady)
		end
		local invite = a.request(1, "party.invite", { targetUserId = 2 })
		a.request(2, "party.accept", { partyId = invite.data.party.partyId })
		a.request(1, "party.invite", { targetUserId = 3 })
		a.request(3, "party.accept", { partyId = invite.data.party.partyId })
		-- Capture is planned (flag off by default); switch it on for this team-Ranked case.
		a.server.live = LiveConfig.resolve(
			{ mode_capture_the_pumpkin = true },
			{ ["custom.allowDevMaps"] = true },
			nil
		)
		Expect.truthy(a.request(1, "ranked.queue", { modeId = "capture_the_pumpkin" }).ok)
		local _, ticket = shared.stores.rankedQueue.get("t:1")
		Expect.equal(ticket.state, "queued")
		Expect.truthy(a.request(3, "party.leave", {}).ok)
		local _, gone = shared.stores.rankedQueue.get("t:1")
		Expect.equal(gone, nil)
		Expect.equal(a.server.queued[1], nil)
		Expect.equal(a.ctx.push.last(2, "queue").state, "idle")
	end,

	["simultaneous accepts never overfill a party"] = function()
		local shared = backend()
		local a = server(shared, "hub-a")
		for id = 1, 6 do
			a.join(id)
		end
		local invite = a.request(1, "party.invite", { targetUserId = 2 })
		local partyId = invite.data.party.partyId
		for id = 3, 5 do
			a.request(1, "party.invite", { targetUserId = id })
		end
		a.request(2, "party.accept", { partyId = partyId })
		a.request(3, "party.accept", { partyId = partyId })
		a.request(4, "party.accept", { partyId = partyId })
		Expect.equal(a.request(5, "party.accept", { partyId = partyId }).code, "PARTY_FULL")
		Expect.equal(#a.request(1, "query.state", {}).data.party.members, 4)
	end,
}
