--!strict
-- Stress and failure injection for the platform layer, on fakes with a shared backend.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local CasualStore = require(Platform.CasualStore)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchAdmission = require(Platform.MatchAdmission)
local MatchDirectory = require(Platform.MatchDirectory)
local PlatformRuntime = require(Platform.PlatformRuntime)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local RankedStore = require(Platform.RankedStore)
local SeatHolds = require(Platform.SeatHolds)

-- The fakes' test environment: its Match place carries the dev maps (Matchmaking/MatchMapRules).
local LIVE = LiveConfig.withEnvironment(
	LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil),
	Fakes.TEST_ENVIRONMENT
)

local function backend()
	local clock = Fakes.clock()
	return { clock = clock, stores = Fakes.stores(clock), reservations = Fakes.reservations() }
end

local function hub(shared: any, jobId: string, role: string?)
	return Fakes.platform({
		clock = shared.clock,
		stores = shared.stores,
		reservations = shared.reservations,
		jobId = jobId,
		idPrefix = jobId .. "-",
		role = role,
	})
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
			phase = "Live",
			players = players,
			capacity = 16,
			joinPolicy = "open",
			heartbeatAt = ctx.clock.now(),
		},
		liveEndsAt = ctx.clock.now() + 200,
	}, LIVE)
end

return {
	["eight Hubs reading the same snapshot never overfill one match"] = function()
		local shared = backend()
		local hubs = {}
		for index = 1, 8 do
			hubs[index] = hub(shared, "hub-" .. index)
		end
		listMatch(hubs[1].ctx, "casual-hot", 10) -- 6 free seats
		local snapshots = {}
		for index, h in hubs do
			local _, listings = CasualStore.snapshot(h.ctx)
			snapshots[index] = listings
		end
		local seatedThere = 0
		for index, h in hubs do
			local plan =
				CasualStore.plan(h.ctx, { index * 10, index * 10 + 1 }, nil, LIVE, snapshots[index])
			if plan.matchId == "casual-hot" then
				seatedThere += 2
			end
		end
		local _, record = shared.stores.casual.get("casual-hot")
		Expect.equal(seatedThere, 6)
		Expect.equal(SeatHolds.count(record.holds, shared.clock.now()), 6)
	end,

	["64 Ranked players on four Hubs: every player lands in exactly one lobby"] = function()
		local shared = backend()
		local hubs = {}
		for index = 1, 4 do
			hubs[index] = hub(shared, "hub-" .. index)
		end
		for userId = 1, 64 do
			local h = hubs[(userId - 1) % 4 + 1]
			h.join(userId, function(p)
				Fakes.rankedReady(p)
				p.Ranked.MMR = 900 + (userId % 8) * 20
			end)
			assert(
				h.request(userId, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok,
				"queue failed"
			)
		end
		for _ = 1, 3 do
			for _, h in hubs do
				PlatformRuntime.tick(h.server)
			end
		end
		local seen: { [number]: string } = {}
		local lobbies: { [string]: number } = {}
		for _, h in hubs do
			for _, call in h.ctx.teleport.calls do
				for _, userId in call.userIds do
					Expect.equal(seen[userId], nil, "player " .. userId .. " sent twice")
					seen[userId] = call.data.matchId
					lobbies[call.data.matchId] = (lobbies[call.data.matchId] or 0) + 1
				end
			end
		end
		local count = 0
		for _ in seen do
			count += 1
		end
		Expect.equal(count, 64)
		local lobbyCount = 0
		for _, size in lobbies do
			Expect.equal(size, 16)
			lobbyCount += 1
		end
		Expect.equal(lobbyCount, 4)
		Expect.equal(shared.reservations.count, 4)
	end,

	["a store failure mid-commit rolls the whole lobby back; the next pass succeeds"] = function()
		local shared = backend()
		local h = hub(shared, "hub-1")
		for userId = 1, 16 do
			h.join(userId, Fakes.rankedReady)
			h.request(userId, "ranked.queue", { modeId = "keep_the_pumpkin" })
		end
		local plan = RankedStore.plan(h.ctx, "keep_the_pumpkin", LIVE)
		-- Ticket flips go through `update`; fail the 6th call so five claims must be undone.
		local queue = shared.stores.rankedQueue
		local calls = 0
		local realUpdate = queue.update
		queue.update = function(key: string, transform: any, ttl: number)
			calls += 1
			if calls == 6 then
				return false, nil
			end
			return realUpdate(key, transform, ttl)
		end
		local made, why = RankedStore.commit(h.ctx, plan[1], LIVE, "S1")
		queue.update = realUpdate
		Expect.equal(made, nil)
		Expect.equal(why, "contended")
		for userId = 1, 16 do
			local _, ticket = queue.get("t:" .. userId)
			Expect.equal(ticket.state, "queued", "ticket " .. userId)
		end
		Expect.truthy(
			RankedStore.commit(
				h.ctx,
				RankedStore.plan(h.ctx, "keep_the_pumpkin", LIVE)[1],
				LIVE,
				"S1"
			)
		)
	end,

	["a reservation failure leaves everyone queued for the next pass"] = function()
		local shared = backend()
		local h = hub(shared, "hub-1")
		for userId = 1, 16 do
			h.join(userId, Fakes.rankedReady)
			h.request(userId, "ranked.queue", { modeId = "keep_the_pumpkin" })
		end
		shared.reservations.fail = true
		PlatformRuntime.tick(h.server)
		Expect.equal(#h.ctx.teleport.calls, 0)
		shared.reservations.fail = false
		shared.clock.advance(RankedStore.LEASE_SECONDS) -- lease renews for the same holder anyway
		PlatformRuntime.tick(h.server)
		Expect.equal(#h.ctx.teleport.calls, 16)
	end,

	["reconnect storm: sixteen drops and returns, every slot reclaimed by its owner only"] = function()
		local shared = backend()
		local h = hub(shared, "hub-1")
		for userId = 1, 16 do
			h.join(userId, Fakes.rankedReady)
			h.request(userId, "ranked.queue", { modeId = "keep_the_pumpkin" })
		end
		PlatformRuntime.tick(h.server)
		local match = hub(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		for userId = 1, 16 do
			MatchAdmission.arrive(match.ctx, state, userId, LIVE)
		end
		RankedRoster.lock(state.roster :: any)
		state.phase = "Live"
		for userId = 1, 16 do
			MatchAdmission.leave(match.ctx, state, userId, LIVE)
		end
		for userId = 101, 116 do
			Expect.falsy(MatchAdmission.arrive(match.ctx, state, userId, LIVE).admit)
		end
		for userId = 16, 1, -1 do
			Expect.truthy(
				MatchAdmission.arrive(match.ctx, state, userId, LIVE).admit,
				"owner " .. userId
			)
		end
	end,

	["a hundred daily-claim requests pay once"] = function()
		local h = Fakes.platform({ flags = { dailyRewards = true } })
		local profile = h.join(1)
		local paid = 0
		for _ = 1, 100 do
			h.ctx.clock.advance(2)
			if h.request(1, "reward.daily", {}).ok then
				paid += 1
			end
		end
		Expect.equal(paid, 1)
		Expect.equal(profile.Wallet.Coins, 50)
	end,

	["five thousand board entries page best-first; stale listings clean up in bulk"] = function()
		local h = Fakes.platform()
		for userId = 1, 5000 do
			h.ctx.leaderboards.write(
				"lb:career_wins:allTime:all",
				userId,
				(userId * 7919) % 1000,
				"add"
			)
		end
		local _, first = h.ctx.leaderboards.read("lb:career_wins:allTime:all", 25, 1)
		local _, second = h.ctx.leaderboards.read("lb:career_wins:allTime:all", 25, 2)
		Expect.equal(#first, 25)
		Expect.truthy(first[25].value >= second[1].value)
		for index = 1, 50 do
			listMatch(h.ctx, "casual-" .. index, 4)
		end
		h.ctx.clock.advance(LIVE.settings.casual.heartbeatTtlSeconds + 1)
		local _, listings = CasualStore.snapshot(h.ctx)
		Expect.equal(#listings, 0)
	end,

	["Match heartbeats stay cheap: a minute of ticks costs a handful of writes"] = function()
		local shared = backend()
		local h = hub(shared, "hub-1")
		h.join(1)
		h.request(1, "casual.join", {})
		local match = hub(shared, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		match.server.match = state
		MatchAdmission.arrive(match.ctx, state, 1, LIVE)
		local before = shared.stores.casual.calls + shared.stores.matches.calls
		for _ = 1, 30 do
			shared.clock.advance(2)
			PlatformRuntime.matchHeartbeat(match.server)
		end
		local writes = shared.stores.casual.calls + shared.stores.matches.calls - before
		Expect.truthy(writes <= 16, "writes: " .. writes) -- 12 listing beats + 2 directory touches
		state.phase = "Live" -- a change is published at once
		PlatformRuntime.matchHeartbeat(match.server)
		local _, record = shared.stores.casual.get(state.entry.matchId)
		Expect.equal(record.listing.record.phase, "Live")
	end,
}
