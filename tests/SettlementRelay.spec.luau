--!strict
-- Cross-server settlement (Match/PlayerSettlement + Profile/SettlementRelay) end to end on one
-- shared fake record store. ProfileService is one server at a time: `become` turns it into the
-- next server on the same store (the previous one's in-memory state is gone, as when a server
-- moves on), and other servers are driven by hand with the protocol transforms
-- (tests/Fakes/RecordStore.otherServer / sender). Everything that pays is the production path:
-- PlayerSettlement routes, SettlementRelay carries, ProfileService delivers and applies,
-- MatchSettlement and PostMatch settle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local Shared = ReplicatedStorage.Shared
local Intents = require(Shared.Platform.Intents)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local ResultRoster = require(Shared.Match.ResultRoster)
local RewardLedger = require(Shared.Profile.RewardLedger)
local RewardModifiers = require(Shared.LiveOps.RewardModifiers)
local PlayerSettlement = require(Server.Match.PlayerSettlement)
local PostMatch = require(Server.Platform.PostMatch)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileSession = require(Server.Profile.ProfileSession)
local ProfileStoreConfig = require(Server.Profile.ProfileStoreConfig)
local SettlementRelay = require(Server.Profile.SettlementRelay)

local MATCH = "m-relay-0001"
local MMR = { mmrByUser = { [20] = 1000, [21] = 1000, [22] = 1000 } }

type World = { clock: any, store: any }

local function world(): World
	return { clock = Fakes.clock(50_000), store = RecordStore.new() }
end

-- ProfileService becomes server `name` on the world's store: the relay handler and the post-match
-- step run against a fake platform (counting leaderboard writes), and `settler` is this server's
-- match settlement.
local function become(w: World, name: string): any
	ProfileService.resetForTests()
	local harness = RecordStore.environment(w.store, w.clock, name)
	ProfileService.configure(harness.env)
	local platform = Fakes.platform({ clock = w.clock, profiles = ProfileService.port() })
	local server: any = {
		name = name,
		harness = harness,
		platform = platform,
		observed = {},
		ready = true,
		boardWrites = 0,
	}
	local boards = platform.ctx.leaderboards
	local write = boards.write
	boards.write = function(...)
		server.boardWrites += 1
		return write(...)
	end
	local function after(result, userId, grants, summary)
		PostMatch.apply(platform.server, result, userId, grants, summary)
	end
	ProfileService.handle(
		SettlementRelay.KIND,
		SettlementRelay.handler({
			pass = function()
				return nil
			end,
			after = after,
			now = w.clock.now,
			ready = function()
				return server.ready
			end,
			observe = function(_userId, _id, outcome)
				table.insert(server.observed, outcome)
			end,
		})
	)
	server.settler = PlayerSettlement.new({
		now = w.clock.now,
		isPresent = function(userId: number)
			return harness.present[userId] == true
		end,
		after = after,
		log = function(_message: string) end,
	})
	return server
end

local function rankedProfile(rating: number?): any
	local profile = ProfileSchema.default()
	Fakes.rankedReady(profile)
	profile.Ranked.MMR = rating or 500
	profile.Ranked.SeasonId = "S1"
	return profile
end

local function abandoner(userId: number): MatchResult.Entry
	return Fixtures.entry(userId, {
		finished = false,
		participation = "absent",
		participated = false,
		playedSeconds = 30,
	})
end

local function finisher(userId: number, score: number): MatchResult.Entry
	return Fixtures.entry(userId, { score = score, grabs = 3, possession = 40, steals = 1 })
end

-- A Ranked lobby is filled to the rated minimum (RankedMath.CONFIG.MIN_LOBBY) with finishers
-- 41, 42.. who place below the named players, so every Ranked result here moves a rating.
local function result(matchType: string, entries: { MatchResult.Entry }, matchId: string?)
	local list = table.clone(entries)
	if matchType == "Ranked" then
		local filler = 41
		while #list < 4 do
			table.insert(list, finisher(filler, 1))
			filler += 1
		end
	end
	return MatchResult.freeze(Fixtures.result(matchType, list, { matchId = matchId or MATCH }))
end

-- What a single local settlement of `profile` would leave (the exactly-once reference).
local function settledCopy(profile: any, r: MatchResult.Result, userId: number, ranked: any): any
	local copy = ProfileSession.copy(profile)
	MatchSettlement.settle(copy, r, userId, {
		level = copy.Progression.Level,
		graduated = copy.Beginner.Graduated,
	}, ranked, 0, nil)
	return copy
end

local function inboxCount(w: World, userId: number): number
	local count = 0
	for _ in (w.store.record(userId) or {}).Inbox or {} do
		count += 1
	end
	return count
end

local function stored(w: World, userId: number): any
	return w.store.record(userId).Data
end

-- Another server holds the player (they already left the match for a Hub).
local function heldElsewhere(w: World, userId: number, profile: any, sessionId: string?): any
	w.store.seed(userId, profile)
	local other = RecordStore.otherServer(w.store, w.clock, sessionId or "HUB")
	Expect.equal(other.acquire(userId).kind, "acquired")
	return other
end

-- That server hands the player on without having applied anything (a teleport).
local function handOn(w: World, other: any, userId: number)
	Expect.equal(other.write(userId, stored(w, userId), true).kind, "released")
end

return {
	["1. this server owns the profile: settled locally, committed, post-match once"] = function()
		local w = world()
		local match = become(w, "MATCH")
		match.harness.present[21] = true
		ProfileService.load(21)
		local r = result("Casual", { finisher(21, 80), finisher(22, 10) })
		local first = PlayerSettlement.settle(match.settler, { result = r, userId = 21 })
		Expect.equal(first.route, "local")
		Expect.truthy(first.durable)
		local data = stored(w, 21)
		Expect.truthy(data.Entitlements[MatchSettlement.keys(MATCH).base])
		Expect.truthy(data.Entitlements[PlaytimeRewards.matchKey(MATCH)], "post-match ran")
		Expect.truthy(data.Wallet.Coins > 0)
		local coins, xp, boards = data.Wallet.Coins, data.Progression.LifetimeXP, match.boardWrites
		local again = PlayerSettlement.settle(match.settler, { result = r, userId = 21 })
		Expect.equal(again.route, "local")
		Expect.truthy(again.summary and again.summary.alreadySettled)
		Expect.equal(stored(w, 21).Wallet.Coins, coins)
		Expect.equal(stored(w, 21).Progression.LifetimeXP, xp)
		Expect.equal(match.boardWrites, boards, "no second leaderboard submission")
		Expect.equal(inboxCount(w, 21), 0, "nothing was relayed")
	end,

	["2. the profile is owned by another server: relayed, never written here, applied by the owner"] = function()
		local w = world()
		local seeded = rankedProfile()
		local hub = heldElsewhere(w, 20, seeded)
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local writes = w.store.writes
		local outcome =
			PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		Expect.equal(outcome.route, "relayed")
		Expect.equal(outcome.detail, "detached:queued")
		Expect.truthy(outcome.durable)
		Expect.equal(w.store.writes, writes + 1, "one write: the inbox delivery")
		Expect.equal(stored(w, 20).Ranked.MMR, 500, "the match server never wrote the profile")
		Expect.equal(w.store.record(20).Session.Id, "HUB", "and never took the Hub's player")
		Expect.equal(ProfileService.status(20), nil, "the detached copy was dropped")
		Expect.truthy(w.store.record(20).Inbox[SettlementRelay.messageId(MATCH)])

		local expected = settledCopy(seeded, r, 20, MMR)
		Expect.truthy(expected.Ranked.MMR < 500, "the abandon costs RP")
		handOn(w, hub, 20)
		local owner = become(w, "HUB2")
		owner.harness.present[20] = true
		local profile = ProfileService.load(20)
		Expect.equal(profile.Ranked.MMR, expected.Ranked.MMR)
		Expect.deepEqual(owner.observed, { "applied" })
		Expect.truthy(ProfileService.save(20))
		Expect.equal(inboxCount(w, 20), 0, "removed in the write that stored its effects")
		Expect.equal(stored(w, 20).Ranked.MMR, expected.Ranked.MMR)
	end,

	["2b. the Hub that owns the abandoner applies the penalty on its next autosave"] = function()
		local w = world()
		local seeded = rankedProfile()
		w.store.seed(20, seeded)
		local hub = become(w, "HUB")
		hub.harness.present[20] = true
		local profile = ProfileService.load(20)
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		-- The Match server's relay (its own ProfileService.sendMessage → deliver).
		local ok, kind = SettlementRelay.relay(
			RecordStore.sender(w.store, w.clock),
			r,
			20,
			{ level = 12, graduated = true },
			MMR,
			w.clock.now(),
			nil
		)
		Expect.truthy(ok)
		Expect.equal(kind, "queued")
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave() -- writes, sees the message, applies it in memory
		local expected = settledCopy(seeded, r, 20, MMR)
		Expect.equal(profile.Ranked.MMR, expected.Ranked.MMR)
		Expect.equal(inboxCount(w, 20), 1, "kept until the write that stores its effects")
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		Expect.equal(inboxCount(w, 20), 0)
		Expect.equal(stored(w, 20).Ranked.MMR, expected.Ranked.MMR)
		Expect.deepEqual(hub.observed, { "applied" }, "applied once across both autosaves")
	end,

	["3. duplicate relay delivery and a replay after consumption pay once"] = function()
		local w = world()
		local seeded = rankedProfile()
		local hub = heldElsewhere(w, 20, seeded)
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local request = { result = r, userId = 20, ranked = MMR }
		Expect.equal(PlayerSettlement.settle(match.settler, request).detail, "detached:queued")
		Expect.equal(PlayerSettlement.settle(match.settler, request).detail, "detached:duplicate")
		Expect.equal(inboxCount(w, 20), 1)
		handOn(w, hub, 20)
		local owner = become(w, "HUB2")
		owner.harness.present[20] = true
		local profile = ProfileService.load(20)
		ProfileService.save(20)
		local rp = profile.Ranked.MMR
		-- A late re-delivery after the message was consumed and removed: applied again, no effect.
		SettlementRelay.relay(RecordStore.sender(w.store, w.clock), r, 20, {
			level = 12,
			graduated = true,
		}, MMR, w.clock.now(), nil)
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		ProfileService.save(20)
		Expect.equal(profile.Ranked.MMR, rp)
		Expect.equal(stored(w, 20).Ranked.MMR, settledCopy(seeded, r, 20, MMR).Ranked.MMR)
		Expect.equal(stored(w, 20).Ranked.PlacementsPlayed, 1, "one Ranked match recorded")
		Expect.equal(stored(w, 20).RankedStats.Matches, 1)
		Expect.equal(inboxCount(w, 20), 0)
	end,

	["4. a relay that cannot be delivered is retried with backoff, and given up only after its window"] = function()
		local w = world()
		heldElsewhere(w, 20, rankedProfile())
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		w.store.down = true
		local outcome =
			PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		Expect.equal(outcome.route, "pending")
		Expect.falsy(outcome.durable)
		Expect.equal(PlayerSettlement.pendingCount(match.settler), 1)
		Expect.deepEqual(PlayerSettlement.retry(match.settler), {}, "not due yet")
		w.store.down = false
		w.clock.advance(PlayerSettlement.RELAY_RETRY_SECONDS[1])
		local retried = PlayerSettlement.retry(match.settler)
		Expect.equal(#retried, 1)
		Expect.equal(retried[1].route, "relayed")
		Expect.equal(PlayerSettlement.pendingCount(match.settler), 0)
		Expect.equal(inboxCount(w, 20), 1)

		-- A store that stays down: retried on schedule, then given up (logged) after the window.
		local r2 = result("Ranked", { finisher(21, 80), abandoner(20) }, "m-relay-0002")
		w.store.down = true
		PlayerSettlement.settle(match.settler, { result = r2, userId = 20, ranked = MMR })
		local routes = {}
		for _ = 1, 40 do
			w.clock.advance(60)
			for _, o in PlayerSettlement.retry(match.settler) do
				table.insert(routes, o.route)
			end
			if PlayerSettlement.pendingCount(match.settler) == 0 then
				break
			end
		end
		Expect.equal(routes[#routes], "failed")
		Expect.equal(PlayerSettlement.pendingCount(match.settler), 0)
		w.store.down = false
	end,

	["4b. a corrupt record can never take a relay: reported as failed, never retried"] = function()
		local w = world()
		w.store.raw(20, "not a record")
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local outcome =
			PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		Expect.equal(outcome.route, "failed")
		Expect.equal(PlayerSettlement.pendingCount(match.settler), 0)
		Expect.equal(w.store.record(20), "not a record", "never overwritten")
	end,

	["5. ownership changes before the message is consumed: the next owner applies it"] = function()
		local w = world()
		local seeded = rankedProfile()
		local hub = heldElsewhere(w, 20, seeded)
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		-- The Hub autosaves without knowing the message kind (an older server) and lets go.
		Expect.equal(hub.write(20, stored(w, 20), false).kind, "saved")
		handOn(w, hub, 20)
		Expect.equal(inboxCount(w, 20), 1, "a write that did not apply it never removes it")
		local next = become(w, "HUB2")
		next.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.release(20)
		Expect.equal(stored(w, 20).Ranked.MMR, settledCopy(seeded, r, 20, MMR).Ranked.MMR)
		Expect.equal(inboxCount(w, 20), 0)
	end,

	["6. ownership changes twice, then a third server consumes: exactly once"] = function()
		local w = world()
		local seeded = rankedProfile()
		local first = heldElsewhere(w, 20, seeded, "HUB")
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		handOn(w, first, 20)
		local second = RecordStore.otherServer(w.store, w.clock, "MATCH2")
		Expect.equal(second.acquire(20).kind, "acquired")
		handOn(w, second, 20)
		local third = become(w, "HUB3")
		third.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.save(20)
		-- The second relay of the same match (a retry from the match server) is a no-op now.
		SettlementRelay.relay(RecordStore.sender(w.store, w.clock), r, 20, {
			level = 12,
			graduated = true,
		}, MMR, w.clock.now(), nil)
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		ProfileService.release(20)
		local expected = settledCopy(seeded, r, 20, MMR)
		Expect.equal(stored(w, 20).Ranked.MMR, expected.Ranked.MMR)
		Expect.equal(stored(w, 20).Ranked.PlacementsPlayed, 1)
		Expect.deepEqual(third.observed, { "applied", "applied" }, "second one a ledger no-op")
	end,

	["7. a stale server that applied the message in memory can never land it; the new owner does"] = function()
		local w = world()
		local seeded = rankedProfile()
		w.store.seed(20, seeded)
		local stale = become(w, "STALE")
		stale.harness.present[20] = true
		local profile = ProfileService.load(20)
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		SettlementRelay.relay(RecordStore.sender(w.store, w.clock), r, 20, {
			level = 12,
			graduated = true,
		}, MMR, w.clock.now(), nil)
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		Expect.truthy(profile.Ranked.MMR < 500, "applied in memory on the stale server")
		-- It freezes past the lease; another server takes the profile over.
		w.clock.advance(ProfileStoreConfig.STALE_AFTER_SECONDS + 1)
		local thief = RecordStore.otherServer(w.store, w.clock, "THIEF")
		local taken = thief.acquire(20)
		Expect.equal(taken.kind, "acquired")
		Expect.truthy(taken.inbox[SettlementRelay.messageId(MATCH)], "the message is still there")
		Expect.falsy(ProfileService.save(20), "the stale server's write is refused")
		Expect.equal(ProfileService.status(20), "lost")
		Expect.equal(stored(w, 20).Ranked.MMR, 500, "nothing it applied landed")
		handOn(w, thief, 20)
		local owner = become(w, "OWNER")
		owner.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.release(20)
		Expect.equal(stored(w, 20).Ranked.MMR, settledCopy(seeded, r, 20, MMR).Ranked.MMR)
		Expect.equal(stored(w, 20).Ranked.PlacementsPlayed, 1)
	end,

	["7b. old match server writing after a takeover: its commit fails, the relay settles once"] = function()
		local w = world()
		local seeded = rankedProfile()
		w.store.seed(20, seeded)
		local match = become(w, "MATCH")
		ProfileService.load(20) -- absent, lock free: a settlement-only session
		Expect.equal(ProfileService.status(20), "active")
		-- The match server stalls; the player's Hub takes the profile over.
		w.clock.advance(ProfileStoreConfig.STALE_AFTER_SECONDS + 1)
		local hub = RecordStore.otherServer(w.store, w.clock, "HUB")
		Expect.equal(hub.acquire(20).kind, "acquired")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local outcome =
			PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		Expect.equal(outcome.route, "relayed")
		Expect.equal(outcome.detail, "uncommitted:queued")
		Expect.equal(stored(w, 20).Ranked.MMR, 500, "the old server's write never landed")
		handOn(w, hub, 20)
		local owner = become(w, "OWNER")
		owner.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.release(20)
		Expect.equal(stored(w, 20).Ranked.MMR, settledCopy(seeded, r, 20, MMR).Ranked.MMR)
		Expect.equal(stored(w, 20).Ranked.PlacementsPlayed, 1)
	end,

	["8. clients cannot reach, forge or redirect a settlement"] = function()
		-- No intent can carry a result or what it pays, and no settlement intent exists.
		local forbidden = {
			matchId = true,
			result = true,
			entries = true,
			placement = true,
			score = true,
			rp = true,
			mmr = true,
			xp = true,
			coins = true,
			rewards = true,
			messageId = true,
		}
		for intent, schema in Intents.SCHEMAS do
			for field in schema do
				Expect.falsy(forbidden[field], intent .. " carries " .. field)
			end
		end
		local hub = Fakes.platform({ role = "Match" })
		hub.join(1)
		for _, intent in { "match.settle", "settlement.relay", "profile.message", "ranked.abandon" } do
			Expect.equal(hub.request(1, intent, {}).code, "REQUEST_INVALID", intent)
		end
		-- Only frozen server results, and only for a player in them, can be relayed.
		local raw = Fixtures.result(
			"Ranked",
			{ finisher(21, 80), abandoner(20) },
			{ matchId = MATCH }
		)
		local send = RecordStore.sender(RecordStore.new(), Fakes.clock())
		Expect.errors(function()
			SettlementRelay.relay(send, raw, 20, { level = 12, graduated = true }, MMR, 0, nil)
		end, "unfrozen result")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		Expect.errors(function()
			SettlementRelay.relay(send, r, 99, { level = 12, graduated = true }, MMR, 0, nil)
		end, "player not in the match")
		local w = world()
		local match = become(w, "MATCH")
		Expect.errors(function()
			PlayerSettlement.settle(match.settler, { result = raw :: any, userId = 20 })
		end, "router refuses unfrozen results")

		-- Messages that do not hold up are consumed without effect: a tampered result, a body filed
		-- under another match's id, a result for a different player.
		local seeded = rankedProfile()
		w.store.seed(20, seeded)
		local deliver = RecordStore.sender(w.store, w.clock)
		local tampered = SettlementRelay.encode(r, { level = 12, graduated = true }, MMR, 0, nil)
		tampered.result.entries[1].placement = 2
		deliver(20, SettlementRelay.messageId(MATCH), SettlementRelay.KIND, tampered)
		local other = result("Ranked", { finisher(21, 80), abandoner(20) }, "m-relay-other")
		deliver(
			20,
			SettlementRelay.messageId("m-relay-stale"),
			SettlementRelay.KIND,
			SettlementRelay.encode(other, { level = 12, graduated = true }, MMR, 0, nil)
		)
		local strangers = result("Ranked", { finisher(31, 80), abandoner(32) }, "m-relay-strangers")
		deliver(
			20,
			SettlementRelay.messageId("m-relay-strangers"),
			SettlementRelay.KIND,
			SettlementRelay.encode(strangers, { level = 12, graduated = true }, nil, 0, nil)
		)
		local owner = become(w, "OWNER")
		owner.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.release(20)
		table.sort(owner.observed)
		Expect.deepEqual(owner.observed, {
			"dropped:invalidResult",
			"dropped:matchIdMismatch",
			"dropped:notInMatch",
		})
		Expect.deepEqual(stored(w, 20), seeded, "nothing applied")
		Expect.equal(inboxCount(w, 20), 0, "unusable messages do not occupy the inbox")
	end,

	["9. a Ranked abandoner already in the Hub cannot dodge the penalty: charged exactly once"] = function()
		local w = world()
		local seeded = rankedProfile(800)
		local hub = heldElsewhere(w, 20, seeded)
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), finisher(22, 40), abandoner(20) })
		local request = { result = r, userId = 20, ranked = MMR }
		-- Settled at the end, re-sent by a retry, and re-sent again after the owner changed.
		PlayerSettlement.settle(match.settler, request)
		PlayerSettlement.settle(match.settler, request)
		handOn(w, hub, 20)
		local owner = become(w, "OWNER")
		owner.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.save(20)
		SettlementRelay.relay(RecordStore.sender(w.store, w.clock), r, 20, {
			level = 12,
			graduated = true,
		}, MMR, w.clock.now(), nil)
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		ProfileService.release(20)
		Expect.deepEqual(owner.observed, { "applied", "applied" }, "the replay was a no-op")
		local expected = settledCopy(seeded, r, 20, MMR)
		local delta = expected.Ranked.MMR - 800
		Expect.truthy(delta < 0, "abandon penalty")
		Expect.equal(stored(w, 20).Ranked.MMR, 800 + delta, "charged once")
		Expect.truthy(
			stored(w, 20).Entitlements[MatchSettlement.keys(MATCH).rp],
			"the RP ledger key landed with it"
		)
		Expect.equal(stored(w, 20).MatchHistory[1].RatingDelta, delta)
	end,

	["10. an excused player is never settled; a no-show and a leaver are charged through the relay"] = function()
		local r = RankedRoster.new({
			matchId = MATCH,
			matchType = "Ranked",
			modeId = "keep_the_pumpkin",
			mapId = "crooked_suburb",
			seasonId = "S1",
			expectedPlayers = { 20, 21, 22, 23 },
			capacity = 4,
			joinPolicy = "closed",
			loadTimeoutSeconds = 45,
			countdownSeconds = 5,
			reconnectWindowSeconds = 90,
			minPlayersToStart = 2,
		}, 0)
		for _, userId in { 20, 21 } do
			RankedRoster.arrive(r, userId, 1)
		end
		Expect.truthy(RankedRoster.excuse(r, 22), "22's teleport failed before arriving")
		RankedRoster.lock(r, 50) -- 23 still loading; never arrives
		local function member(userId: number, leftAt: number?): any
			return {
				userId = userId,
				actorId = userId,
				monster = "werewolf",
				attack = "pounce",
				joinedAt = 100,
				leftAt = leftAt,
			}
		end
		-- 24 left before the lock: never locked in, never part of the result.
		local members = {
			[20] = member(20, 200),
			[21] = member(21),
			[24] = { userId = 24, actorId = 24, monster = "", attack = "", joinedAt = 0 },
		}
		local tracker = PossessionTracker.new()
		local stats = PossessionTracker.stats(tracker, 21)
		stats.grabs, stats.possession, stats.score = 2, 30, 30
		local entries = ResultRoster.collect(members, r, 400, 340, function()
			return { monster = "ghost", attack = "phase_glide" }
		end)
		local built = KeepThePumpkinResult.build({
			matchId = MATCH,
			matchType = "Ranked",
			beginner = false,
			map = "crooked_suburb",
			seasonId = "S1",
			startedAt = 100,
			endedAt = 340,
			completion = "timer",
			roster = entries,
			tracker = tracker,
		})
		Expect.equal(MatchResult.entryFor(built, 22), nil, "excused: no entry, no penalty")
		Expect.equal(MatchResult.entryFor(built, 24), nil, "pre-lock leaver: not settled")
		Expect.falsy((MatchResult.entryFor(built, 20) :: any).finished, "leaver")
		Expect.falsy((MatchResult.entryFor(built, 23) :: any).finished, "no-show")

		local w = world()
		for _, userId in { 20, 22, 23 } do
			heldElsewhere(w, userId, rankedProfile(), "HUB-" .. userId)
		end
		local match = become(w, "MATCH")
		for _, entry in built.entries do
			PlayerSettlement.settle(match.settler, { result = built, userId = entry.userId })
		end
		Expect.errors(function()
			PlayerSettlement.settle(match.settler, { result = built, userId = 22 })
		end, "an excused player cannot be settled at all")
		Expect.equal(inboxCount(w, 22), 0, "nothing ever reaches the excused player")
		Expect.equal(stored(w, 22).Ranked.MMR, 500)
		Expect.equal(inboxCount(w, 20), 1, "leaver relayed")
		Expect.equal(inboxCount(w, 23), 1, "no-show relayed")
	end,

	["11. Custom grants nothing official, relayed or not"] = function()
		local w = world()
		local seeded = rankedProfile()
		local hub = heldElsewhere(w, 20, seeded)
		local match = become(w, "MATCH")
		local custom = result("Custom", { finisher(21, 80), finisher(20, 70) })
		local writes = w.store.writes
		local outcome = PlayerSettlement.settle(match.settler, { result = custom, userId = 20 })
		Expect.equal(outcome.route, "skipped")
		Expect.equal(w.store.writes, writes, "no load, no relay, no write")
		Expect.equal(inboxCount(w, 20), 0)
		-- Even a Custom body that reached an inbox pays nothing.
		RecordStore.sender(w.store, w.clock)(
			20,
			SettlementRelay.messageId(MATCH),
			SettlementRelay.KIND,
			SettlementRelay.encode(custom, { level = 12, graduated = true }, nil, 0, nil)
		)
		handOn(w, hub, 20)
		local owner = become(w, "OWNER")
		owner.harness.present[20] = true
		ProfileService.load(20)
		ProfileService.release(20)
		local data = stored(w, 20)
		Expect.equal(data.Progression.LifetimeXP, seeded.Progression.LifetimeXP)
		Expect.equal(data.Wallet.Coins, seeded.Wallet.Coins)
		Expect.equal(data.CareerStats.Matches, seeded.CareerStats.Matches)
		Expect.equal(#data.MatchHistory, 0)
		Expect.equal(data.PlaytimeRewards.Seconds, 0)
		Expect.equal(owner.boardWrites, 0)
	end,

	["12. the post-match step never duplicates on relay retries or re-deliveries"] = function()
		local w = world()
		local seeded = ProfileSchema.default()
		Fakes.rankedReady(seeded)
		-- A finisher who left during the outro and reached the Hub before settlement ran.
		local hub = heldElsewhere(w, 30, seeded)
		local match = become(w, "MATCH")
		local r = result("Casual", { finisher(30, 90), finisher(31, 20) })
		PlayerSettlement.settle(match.settler, { result = r, userId = 30 })
		PlayerSettlement.settle(match.settler, { result = r, userId = 30 })
		handOn(w, hub, 30)
		local owner = become(w, "OWNER")
		owner.harness.present[30] = true
		local profile = ProfileService.load(30)
		ProfileService.save(30)
		local snapshot = ProfileSession.copy(profile)
		local boards = owner.boardWrites
		Expect.truthy(snapshot.PlaytimeRewards.Seconds > 0, "active match time credited")
		Expect.truthy(boards > 0, "boards written once")
		Expect.truthy(RewardLedger.has(profile, PostMatch.boardsKey(MATCH)))
		-- The match server retries after the message was consumed, and a local re-send arrives.
		SettlementRelay.relay(RecordStore.sender(w.store, w.clock), r, 30, {
			level = 12,
			graduated = true,
		}, nil, w.clock.now(), nil)
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		SettlementRelay.relay(ProfileService.sendMessage, r, 30, {
			level = 12,
			graduated = true,
		}, nil, w.clock.now(), nil)
		ProfileService.save(30)
		Expect.equal(owner.boardWrites, boards, "no leaderboard write repeated")
		Expect.equal(profile.PlaytimeRewards.Seconds, snapshot.PlaytimeRewards.Seconds)
		Expect.equal(profile.Wallet.Coins, snapshot.Wallet.Coins)
		Expect.equal(profile.Progression.LifetimeXP, snapshot.Progression.LifetimeXP)
		Expect.deepEqual(profile.Challenges, snapshot.Challenges)
		Expect.deepEqual(profile.MonsterMastery, snapshot.MonsterMastery)
		Expect.equal(profile.CareerStats.Matches, 1)
		Expect.equal(#profile.MatchHistory, 1)
	end,

	["an absent player settled here costs one write after the acquire: the release stores it"] = function()
		-- Found in Studio on the real DataStore: commit then release on one key queued the second
		-- request (DataStore writes to one key are rate limited). The release alone is durable.
		local w = world()
		local seeded = rankedProfile()
		w.store.seed(20, seeded)
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local writes = w.store.writes
		local outcome =
			PlayerSettlement.settle(match.settler, { result = r, userId = 20, ranked = MMR })
		Expect.equal(outcome.route, "local")
		Expect.equal(outcome.detail, "released")
		Expect.truthy(outcome.durable)
		Expect.equal(w.store.writes, writes + 2, "acquire + one releasing write")
		Expect.equal(w.store.record(20).Session, nil)
		Expect.equal(stored(w, 20).Ranked.MMR, settledCopy(seeded, r, 20, MMR).Ranked.MMR)
		-- A failed releasing write falls back to the relay (never lost, never doubled).
		w.store.seed(22, rankedProfile())
		ProfileService.load(22)
		w.store.failWrites = true
		local failed = PlayerSettlement.settle(match.settler, {
			result = result("Ranked", { finisher(21, 80), abandoner(22) }, "m-relay-0003"),
			userId = 22,
			ranked = MMR,
		})
		w.store.failWrites = false
		Expect.equal(failed.route, "pending", "store refused both the release and the relay")
		Expect.falsy(failed.durable)
	end,

	["reconnect race: the player rejoins the match server while the relay is in flight"] = function()
		local w = world()
		local seeded = rankedProfile()
		local hub = heldElsewhere(w, 20, seeded)
		local match = become(w, "MATCH")
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local request = { result = r, userId = 20, ranked = MMR }
		Expect.equal(PlayerSettlement.settle(match.settler, request).route, "relayed")
		-- They come back to this server; the Hub lets go and this server loads them (and with it
		-- the inbox message). A late local settle of the same match is then a ledger no-op.
		handOn(w, hub, 20)
		match.harness.present[20] = true
		local profile = ProfileService.load(20)
		local again = PlayerSettlement.settle(match.settler, request)
		Expect.equal(again.route, "local")
		Expect.truthy(again.summary and again.summary.alreadySettled)
		ProfileService.release(20)
		Expect.equal(profile.Ranked.MMR, settledCopy(seeded, r, 20, MMR).Ranked.MMR)
		Expect.equal(stored(w, 20).Ranked.PlacementsPlayed, 1)
		Expect.deepEqual(match.observed, { "applied" })
	end,

	["a fresh server consumes a relay only once its post-match step is ready"] = function()
		local w = world()
		local seeded = ProfileSchema.default()
		Fakes.rankedReady(seeded)
		local hub = heldElsewhere(w, 30, seeded)
		local match = become(w, "MATCH")
		local r = result("Casual", { finisher(30, 90), finisher(31, 20) })
		PlayerSettlement.settle(match.settler, { result = r, userId = 30 })
		handOn(w, hub, 30)
		local owner = become(w, "OWNER")
		owner.ready = false -- the platform is still starting
		owner.harness.present[30] = true
		local profile = ProfileService.load(30)
		Expect.equal(profile.Progression.LifetimeXP, 0, "not applied, not half-applied")
		ProfileService.save(30)
		Expect.equal(inboxCount(w, 30), 1, "kept in storage")
		owner.ready = true
		w.clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		ProfileService.autosave()
		Expect.truthy(profile.Progression.LifetimeXP > 0)
		Expect.truthy(profile.PlaytimeRewards.Seconds > 0, "with its post-match step")
		ProfileService.save(30)
		Expect.equal(inboxCount(w, 30), 0)
	end,

	["a settlement body from a newer server waits for a server that can read it"] = function()
		local w = world()
		w.store.seed(30, ProfileSchema.default())
		local r = result("Casual", { finisher(30, 90), finisher(31, 20) })
		local body = SettlementRelay.encode(r, { level = 12, graduated = true }, nil, 0, nil)
		body.v = SettlementRelay.VERSION + 1
		RecordStore.sender(w.store, w.clock)(
			30,
			SettlementRelay.messageId(MATCH),
			SettlementRelay.KIND,
			body
		)
		local owner = become(w, "OWNER")
		owner.harness.present[30] = true
		ProfileService.load(30)
		ProfileService.release(30)
		Expect.equal(inboxCount(w, 30), 1)
		Expect.equal(stored(w, 30).Progression.LifetimeXP, 0)
	end,

	["the relay pays what the match server would have: its modifiers travel, clamped"] = function()
		local r = result("Casual", { finisher(30, 90), finisher(31, 20) })
		local body = SettlementRelay.encode(
			r,
			{ level = 12, graduated = true },
			nil,
			0,
			{ xp = 1.5, coins = 1, mastery = 1, passXp = 1 }
		)
		local decoded = SettlementRelay.decode(body)
		Expect.equal(decoded and decoded.modifiers and decoded.modifiers.xp, 1.5)
		body.modifiers.coins = 50 -- a broken value can never exceed the live bounds
		local clamped = SettlementRelay.decode(body)
		Expect.equal(clamped and clamped.modifiers and clamped.modifiers.coins, RewardModifiers.MAX)
		body.modifiers.xp = "lots"
		local dropped = SettlementRelay.decode(body)
		Expect.equal(dropped and dropped.modifiers, nil, "unusable modifiers fall back")
	end,

	["a relayed Ranked result from a season the profile already closed never touches the new one"] = function()
		local profile = rankedProfile(900)
		profile.Ranked.History = { { SeasonId = "S1", PeakRank = "Gold I", FinalRating = 1400 } }
		profile.Ranked.SeasonId = "S2"
		local r = result("Ranked", { finisher(21, 80), abandoner(20) })
		local summary = MatchSettlement.settle(profile, r, 20, {
			level = 12,
			graduated = true,
		}, MMR, 0, nil)
		Expect.truthy(summary.seasonClosed)
		Expect.equal(summary.ranked, nil)
		Expect.equal(profile.Ranked.MMR, 900)
		Expect.equal(profile.Ranked.SeasonId, "S2", "never written back to S1")
		Expect.truthy(RewardLedger.has(profile, MatchSettlement.keys(MATCH).rp), "settled once")
		-- The same match in the current season still settles normally.
		local current = rankedProfile(900)
		local line = MatchSettlement.settle(current, r, 20, {
			level = 12,
			graduated = true,
		}, MMR, 0, nil).ranked
		Expect.truthy(line and line.rated and line.delta < 0)
	end,

	["placeholder profiles never claim, spend, queue, graduate or save"] = function()
		local w = world()
		local server = become(w, "HUB")
		local hub = Fakes.platform({
			clock = w.clock,
			profiles = ProfileService.port(),
			flags = { dailyRewards = true },
		})
		local function refused(userId: number, label: string)
			for _, intent in { "reward.daily", "graduation.complete", "query.hub" } do
				Expect.equal(
					hub.request(userId, intent, {}).code,
					"PROFILE_NOT_READY",
					label .. " " .. intent
				)
			end
			Expect.equal(
				hub.request(userId, "unlock.attack", { attackId = "hex_gust" }).code,
				"PROFILE_NOT_READY",
				label .. " unlock"
			)
			Expect.falsy(hub.request(userId, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
			Expect.falsy((ProfileService.port().update(userId, function(p)
				p.Wallet.Coins += 1000
				return nil
			end)))
			Expect.falsy(ProfileService.save(userId), label .. " save")
			Expect.falsy(ProfileService.commit(userId), label .. " commit")
		end

		-- Still loading: another live server holds the session; requests arrive meanwhile.
		local seeded = ProfileSchema.default()
		seeded.Wallet.Coins = 300
		local hubOwner = heldElsewhere(w, 70, seeded, "OTHER")
		server.harness.present[70] = true
		hub.ctx.players.join(70)
		local checked = false
		server.harness.onWait = function()
			if not checked then
				checked = true
				Expect.equal(ProfileService.status(70), "loading")
				refused(70, "loading")
				handOn(w, hubOwner, 70)
			end
		end
		ProfileService.load(70)
		server.harness.onWait = nil
		Expect.truthy(checked)
		Expect.equal(ProfileService.status(70), "active")
		Expect.equal(stored(w, 70).Wallet.Coins, 300)

		-- Unavailable: the store is down while loading; the placeholder is a default, never saved.
		server.harness.present[71] = true
		hub.ctx.players.join(71)
		w.store.down = true
		local placeholder = ProfileService.load(71)
		w.store.down = false
		Expect.equal(ProfileService.status(71), "unavailable")
		placeholder.Wallet.Coins = 99_999
		refused(71, "unavailable")
		Expect.equal(w.store.record(71), nil, "nothing written")

		-- Read-only: a profile from a newer schema.
		local newer = ProfileSchema.default()
		newer.Version = ProfileSchema.VERSION + 1
		newer.Wallet.Coins = 40
		w.store.seed(72, newer)
		server.harness.present[72] = true
		hub.ctx.players.join(72)
		local writes = w.store.writes
		ProfileService.load(72)
		Expect.equal(ProfileService.status(72), "readOnly")
		Expect.equal(hub.request(72, "reward.daily", {}).code, "PROFILE_NOT_READY")
		Expect.equal(
			hub.request(72, "unlock.attack", { attackId = "hex_gust" }).code,
			"PROFILE_NOT_READY"
		)
		Expect.equal(hub.request(72, "graduation.complete", {}).code, "PROFILE_NOT_READY")
		local queued = hub.request(72, "ranked.queue", { modeId = "keep_the_pumpkin" })
		Expect.falsy(queued.ok, "a read-only profile is never Ranked-eligible")
		Expect.falsy(ProfileService.save(72))
		Expect.equal(w.store.writes, writes, "never written")
		Expect.equal(stored(w, 72).Wallet.Coins, 40)
	end,
}
