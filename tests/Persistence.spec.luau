--!strict
-- Session-locked persistence (Profile/ProfileSession + ProfileService) under failure: duplicate
-- servers, stale and dead leases, store outages and retries, shutdown, read-only and damaged
-- records, absent-player settlement through the inbox, and purchases that must never be
-- acknowledged before a durable write. Server "A" is ProfileService; other servers are modelled by
-- running the protocol transforms on the same fake store (tests/Fakes/RecordStore).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local MatchResult = require(ReplicatedStorage.Shared.Match.MatchResult)
local MatchSettlement = require(ReplicatedStorage.Shared.Profile.MatchSettlement)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local RewardLedger = require(ReplicatedStorage.Shared.Profile.RewardLedger)
local ArrivalRouter = require(Server.Platform.ArrivalRouter)
local PurchaseEntitlements = require(Server.Platform.PurchaseEntitlements)
local PlatformServer = require(Server.Platform.PlatformServer)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileSession = require(Server.Profile.ProfileSession)
local ProfileStoreConfig = require(Server.Profile.ProfileStoreConfig)
local SettlementRelay = require(Server.Profile.SettlementRelay)

local function setup()
	ProfileService.resetForTests()
	local clock = Fakes.clock(10_000)
	local store = RecordStore.new()
	local harness = RecordStore.environment(store, clock)
	ProfileService.configure(harness.env)
	return store, clock, harness
end

local function sessionOf(store: any, userId: number): any
	local record = store.record(userId)
	return record and record.Session
end

local function casualResult(userIds: { number }, matchId: string?): MatchResult.Result
	local entries = {}
	for index, userId in userIds do
		table.insert(entries, Fixtures.entry(userId, { score = 100 - index }))
	end
	return MatchResult.freeze(
		Fixtures.result("Casual", entries, { matchId = matchId or "m-test-0001" })
	)
end

local function relayHandler(afterCalls: { number }?)
	return SettlementRelay.handler({
		pass = function()
			return nil
		end,
		after = function(_result, userId)
			if afterCalls then
				table.insert(afterCalls, userId)
			end
		end,
		now = function()
			return 20_000
		end,
	})
end

return {
	["timing constants keep the protocol's ordering guarantees"] = function()
		Expect.deepEqual(ProfileStoreConfig.problems(), {})
	end,

	["backend: Studio and unconfigured places never touch the DataStore by default"] = function()
		Expect.equal(
			ProfileStoreConfig.select({ isStudio = true, placeConfigured = true }).kind,
			"memory"
		)
		local isolated = ProfileStoreConfig.select({
			isStudio = true,
			placeConfigured = false,
			studioMode = "isolated",
		})
		Expect.equal(isolated.kind, "datastore")
		Expect.equal(isolated.scope, ProfileStoreConfig.STUDIO_SCOPE)
		Expect.equal(
			ProfileStoreConfig.select({ isStudio = false, placeConfigured = false }).kind,
			"memory"
		)
		local live = ProfileStoreConfig.select({ isStudio = false, placeConfigured = true })
		Expect.equal(live.kind, "datastore")
		Expect.equal(live.scope, nil)
		-- The private dev universe keeps its profiles under its own scope on live servers.
		local dev = ProfileStoreConfig.select({
			isStudio = false,
			placeConfigured = true,
			dataScope = "dev",
		})
		Expect.equal(dev.kind, "datastore")
		Expect.equal(dev.scope, "dev")
		-- In Studio the environment's scope never applies: memory, or "studio" when opted in.
		local studioDev = ProfileStoreConfig.select({
			isStudio = true,
			placeConfigured = true,
			studioMode = "isolated",
			dataScope = "dev",
		})
		Expect.equal(studioDev.scope, ProfileStoreConfig.STUDIO_SCOPE)
		Expect.equal(
			ProfileStoreConfig.select({ isStudio = true, placeConfigured = true, dataScope = "dev" }).kind,
			"memory"
		)
	end,

	["the Studio opt-in attribute accepts isolated or memory, never live"] = function()
		Expect.equal(ProfileStoreConfig.studioOverride("isolated"), "isolated")
		Expect.equal(ProfileStoreConfig.studioOverride("memory"), "memory")
		for _, value in { "live", "", 1, true, nil, "ISOLATED" } :: { any } do
			Expect.equal(ProfileStoreConfig.studioOverride(value), nil, tostring(value))
		end
		Expect.equal(ProfileStoreConfig.STUDIO_MODE, "memory", "the committed default stays memory")
	end,

	["a new player gets a locked record; release saves and frees it"] = function()
		local store, _, harness = setup()
		harness.present[1] = true
		local profile = ProfileService.load(1)
		Expect.equal(ProfileService.status(1), "active")
		Expect.equal(sessionOf(store, 1).Id, "A-1")
		profile.Wallet.Coins = 40
		ProfileService.release(1)
		local record = store.record(1)
		Expect.equal(record.Session, nil, "released")
		Expect.equal(record.Data.Wallet.Coins, 40)
		Expect.equal(ProfileService.status(1), nil)
	end,

	["teleport hand-off: the old server releases while we wait, no release request needed"] = function()
		local store, clock, harness = setup()
		harness.present[2] = true
		local hub = RecordStore.otherServer(store, clock, "HUB")
		hub.acquire(2)
		harness.onWait = function()
			harness.onWait = nil
			hub.write(2, ProfileSchema.default(), true)
		end
		ProfileService.load(2)
		Expect.equal(ProfileService.status(2), "active")
		Expect.equal(store.record(2).Release, nil, "no request was written")
		Expect.equal(sessionOf(store, 2).Id, "A-1")
	end,

	["duplicate server: a live owner is asked to let go and hands over on its next autosave"] = function()
		local store, clock, harness = setup()
		harness.present[3] = true
		local other = RecordStore.otherServer(store, clock, "B")
		other.acquire(3)
		local seeded = ProfileSchema.default()
		seeded.Wallet.Coins = 77
		local handed: any = nil
		harness.onWait = function()
			local record = store.record(3)
			if record.Release and not handed then
				handed = other.write(3, seeded, false) -- B's autosave sees the request
			end
		end
		local profile = ProfileService.load(3)
		Expect.equal(handed and handed.kind, "handedOver")
		Expect.equal(ProfileService.status(3), "active")
		Expect.equal(profile.Wallet.Coins, 77, "B's last save is what we load")
		Expect.equal(other.write(3, seeded, false).kind, "lost", "B can never write again")
	end,

	["crashed owner: an unanswered release request lets us take the session after the grace"] = function()
		local store, clock, harness = setup()
		harness.present[4] = true
		local crashed = RecordStore.otherServer(store, clock, "DEAD")
		crashed.acquire(4)
		local started = clock.now()
		ProfileService.load(4)
		Expect.equal(ProfileService.status(4), "active")
		local waited = clock.now() - started
		Expect.truthy(waited >= ProfileStoreConfig.RELEASE_GRACE_SECONDS, "waited out the grace")
		Expect.truthy(waited < ProfileStoreConfig.LOAD_MAX_WAIT_SECONDS, "within the load budget")
		local before = store.record(4).Data
		Expect.equal(crashed.write(4, { Version = 1, junk = true }, false).kind, "lost")
		Expect.deepEqual(store.record(4).Data, before, "the zombie write changed nothing")
	end,

	["stale lease: a lease past STALE_AFTER is taken on the first attempt"] = function()
		local store, clock, harness = setup()
		harness.present[5] = true
		RecordStore.otherServer(store, clock, "OLD").acquire(5)
		clock.advance(ProfileStoreConfig.STALE_AFTER_SECONDS + 1)
		ProfileService.load(5)
		Expect.equal(ProfileService.status(5), "active")
		Expect.equal(harness.waits, 0)
	end,

	["lost session: our next save refuses, reports the loss and leaves the new owner's data"] = function()
		local store, clock, harness = setup()
		harness.present[6] = true
		local lost: { string } = {}
		ProfileService.onSessionLost(function(userId, reason)
			table.insert(lost, userId .. ":" .. reason)
		end)
		local profile = ProfileService.load(6)
		clock.advance(ProfileStoreConfig.STALE_AFTER_SECONDS + 5) -- we stalled (frozen server)
		local thief = RecordStore.otherServer(store, clock, "C")
		Expect.equal(thief.acquire(6).kind, "acquired")
		local theirs = ProfileSchema.default()
		theirs.Wallet.Coins = 5
		thief.write(6, theirs, false)
		profile.Wallet.Coins = 999
		Expect.falsy(ProfileService.save(6))
		Expect.equal(ProfileService.status(6), "lost")
		Expect.deepEqual(lost, { "6:lost" })
		Expect.equal(store.record(6).Data.Wallet.Coins, 5)
		Expect.equal((ProfileService.port().get(6)), nil, "a lost profile is not served")
		Expect.falsy(ProfileService.port().commit(6))
	end,

	["save failure: commit retries with backoff and reports the truth"] = function()
		local store, _, harness = setup()
		harness.present[7] = true
		local profile = ProfileService.load(7)
		profile.Wallet.Coins = 10
		store.failNext(ProfileStoreConfig.COMMIT_ATTEMPTS - 1)
		Expect.truthy(ProfileService.commit(7), "succeeds on the last attempt")
		Expect.equal(store.record(7).Data.Wallet.Coins, 10)
		profile.Wallet.Coins = 20
		store.failNext(ProfileStoreConfig.COMMIT_ATTEMPTS)
		Expect.falsy(ProfileService.commit(7), "every attempt failed")
		Expect.equal(store.record(7).Data.Wallet.Coins, 10)
		Expect.truthy(ProfileService.save(7), "the next save carries the change")
		Expect.equal(store.record(7).Data.Wallet.Coins, 20)
	end,

	["outage during load: the player is unavailable, never handed a saveable default"] = function()
		local store, clock, harness = setup()
		harness.present[8] = true
		local stored = ProfileSchema.default()
		stored.Progression.Level = 9
		store.seed(8, stored)
		store.down = true
		local placeholder = ProfileService.load(8)
		Expect.equal(ProfileService.status(8), "unavailable")
		Expect.equal((ProfileService.port().get(8)), nil)
		placeholder.Wallet.Coins = 1
		Expect.falsy(ProfileService.save(8))
		Expect.falsy(ProfileService.port().commit(8))
		Expect.equal(store.record(8).Data.Progression.Level, 9, "stored data untouched")
		-- Recovery: after the retry window a load succeeds.
		store.down = false
		local _, retry = ProfileService.autosave()
		Expect.deepEqual(retry, {}, "not due yet")
		clock.advance(ProfileStoreConfig.UNAVAILABLE_RETRY_SECONDS)
		_, retry = ProfileService.autosave()
		Expect.deepEqual(retry, { 8 })
		Expect.equal(ProfileService.load(8).Progression.Level, 9)
		Expect.equal(ProfileService.status(8), "active")
	end,

	["routing while the profile is unavailable waits instead of routing a default"] = function()
		local store, _, harness = setup()
		harness.present[9] = true
		store.down = true
		ProfileService.load(9)
		local ctx: any = { profiles = ProfileService.port() }
		local decision = ArrivalRouter.decide(ctx, 9, "Router")
		Expect.equal(decision.action, "wait")
		Expect.equal(decision.reason, "profileNotReady")
	end,

	["shutdown: every session is released and no new load starts"] = function()
		local store, _, harness = setup()
		for userId = 10, 13 do
			harness.present[userId] = true
			ProfileService.load(userId).Wallet.Coins = userId
		end
		ProfileService.releaseAll()
		for userId = 10, 13 do
			local record = store.record(userId)
			Expect.equal(record.Session, nil)
			Expect.equal(record.Data.Wallet.Coins, userId)
		end
		Expect.equal(ProfileService.heldCount(), 0)
		harness.present[14] = true
		ProfileService.load(14)
		Expect.equal(ProfileService.status(14), "unavailable")
		Expect.equal(store.record(14), nil, "nothing written after close")
	end,

	["read-only newer profile: no session, no write, no updates"] = function()
		local store, _, harness = setup()
		harness.present[15] = true
		local newer = ProfileSchema.default() :: any
		newer.Version = ProfileSchema.VERSION + 1
		store.seed(15, newer)
		local writesBefore = store.writes
		ProfileService.load(15)
		Expect.equal(ProfileService.status(15), "readOnly")
		local _, readOnly = ProfileService.port().get(15)
		Expect.truthy(readOnly)
		Expect.falsy((ProfileService.port().update(15, function()
			return nil
		end)))
		ProfileService.release(15)
		Expect.equal(store.writes, writesBefore)
		Expect.equal(store.record(15).Session, nil)
	end,

	["damaged profile: the load fails, the session is freed and the data is left as stored"] = function()
		local store, _, harness = setup()
		harness.present[16] = true
		local damaged = ProfileSchema.default() :: any
		damaged.Progression = "corrupted"
		store.seed(16, damaged)
		ProfileService.load(16)
		local state, reason = ProfileService.status(16)
		Expect.equal(state, "unavailable")
		Expect.equal(reason, "migrationFailed")
		local record = store.record(16)
		Expect.equal(record.Data.Progression, "corrupted", "not overwritten")
		Expect.equal(record.Session, nil, "session freed")
	end,

	["corrupt record: never overwritten"] = function()
		local store, _, harness = setup()
		harness.present[17] = true
		store.raw(17, "not a record")
		ProfileService.load(17)
		Expect.equal(select(2, ProfileService.status(17)), "corruptRecord")
		Expect.equal(store.record(17), "not a record")
	end,

	["reconnect during load: a leave mid-load releases on arrival; the rejoin loads cleanly"] = function()
		local store, clock, harness = setup()
		harness.present[18] = true
		local hub = RecordStore.otherServer(store, clock, "HUB")
		hub.acquire(18)
		harness.onWait = function()
			harness.onWait = nil
			ProfileService.release(18) -- the player left while we were waiting
			hub.write(18, ProfileSchema.default(), true)
		end
		ProfileService.load(18)
		Expect.equal(ProfileService.status(18), nil, "released as soon as it landed")
		Expect.equal(store.record(18).Session, nil)
		ProfileService.load(18)
		Expect.equal(ProfileService.status(18), "active")
	end,

	["leaving while still waiting on another server stops the wait at once"] = function()
		local store, clock, harness = setup()
		harness.present[19] = true
		RecordStore.otherServer(store, clock, "HUB").acquire(19)
		harness.onWait = function()
			harness.onWait = nil
			ProfileService.release(19)
		end
		ProfileService.load(19)
		Expect.equal(ProfileService.status(19), nil)
		Expect.equal(harness.waits, 1, "no further retries for a player who left")
		Expect.equal(sessionOf(store, 19).Id, "HUB", "the owner keeps its session")
	end,

	["absent player owned elsewhere: a detached copy, never written; the result goes by inbox"] = function()
		local store, clock, harness = setup()
		local afterCalls = {}
		ProfileService.handle(SettlementRelay.KIND, relayHandler(afterCalls))
		local hub = RecordStore.otherServer(store, clock, "HUB")
		hub.acquire(20) -- the leaver is already playing in a Hub
		local writes = store.writes
		local detached = ProfileService.load(20) -- harness.present[20] is false
		Expect.equal(ProfileService.status(20), "detached")
		Expect.truthy(ProfileService.isReadOnly(20))
		Expect.equal(store.writes, writes, "no release request: the Hub keeps its player")
		local result = casualResult({ 21, 20 })
		MatchSettlement.settle(detached, result, 20, { level = 10, graduated = true }, nil, 1, nil)
		Expect.falsy(ProfileService.save(20))
		ProfileService.release(20)
		local ok, kind = SettlementRelay.relay(
			ProfileService.sendMessage,
			result,
			20,
			{ level = 10, graduated = true },
			nil,
			clock.now()
		)
		Expect.truthy(ok)
		Expect.equal(kind, "queued")
		local again = {
			SettlementRelay.relay(ProfileService.sendMessage, result, 20, {
				level = 10,
				graduated = true,
			}, nil, clock.now()),
		}
		Expect.deepEqual(again, { true, "duplicate" })
		-- The Hub leaves; this server owns the profile next and applies the message once.
		hub.write(20, store.record(20).Data or ProfileSchema.default(), true)
		harness.present[20] = true
		local profile = ProfileService.load(20)
		local key = MatchSettlement.keys(result.matchId).base
		Expect.truthy(RewardLedger.has(profile, key))
		local xp = profile.Progression.LifetimeXP
		Expect.truthy(xp > 0)
		Expect.deepEqual(afterCalls, { 20 })
		ProfileService.save(20)
		Expect.equal(next(store.record(20).Inbox), nil, "applied messages leave storage")
		ProfileService.release(20)
		Expect.equal(ProfileService.load(20).Progression.LifetimeXP, xp, "never applied twice")
	end,

	["the owner picks up inbox messages on autosave"] = function()
		local store, clock, harness = setup()
		ProfileService.handle(SettlementRelay.KIND, relayHandler())
		harness.present[22] = true
		local profile = ProfileService.load(22)
		local result = casualResult({ 22, 23 }, "m-test-0002")
		local body = SettlementRelay.encode(result, { level = 10, graduated = true }, nil, 1)
		store.update(ProfileSession.key(22), function(old)
			return (
				ProfileSession.deliver(
					old,
					"settle:m-test-0002",
					SettlementRelay.KIND,
					body,
					clock.now(),
					RecordStore.policy()
				)
			)
		end)
		clock.advance(ProfileStoreConfig.AUTOSAVE_SECONDS)
		local written = ProfileService.autosave()
		Expect.equal(written, 1)
		Expect.truthy(RewardLedger.has(profile, "match:m-test-0002:base"), "applied in memory")
		Expect.truthy(store.record(22).Inbox["settle:m-test-0002"], "still stored until written")
		ProfileService.save(22)
		Expect.equal(store.record(22).Inbox["settle:m-test-0002"], nil)
		Expect.truthy(store.record(22).Data.Entitlements["match:m-test-0002:base"])
	end,

	["sending to a profile this server owns applies it now and commits"] = function()
		local store, _, harness = setup()
		ProfileService.handle(SettlementRelay.KIND, relayHandler())
		harness.present[24] = true
		ProfileService.load(24)
		local result = casualResult({ 24, 25 }, "m-test-0003")
		local ok, kind = SettlementRelay.relay(
			ProfileService.sendMessage,
			result,
			24,
			{ level = 10, graduated = true },
			nil,
			1
		)
		Expect.truthy(ok)
		Expect.equal(kind, "applied")
		Expect.truthy(store.record(24).Data.Entitlements["match:m-test-0003:base"])
	end,

	["inbox is capped and unknown message kinds wait for a server that knows them"] = function()
		local store, clock, _ = setup()
		for i = 1, ProfileStoreConfig.INBOX_CAP do
			Expect.equal(
				select(2, ProfileService.sendMessage(26, "m" .. i, "future", {})),
				"queued"
			)
		end
		Expect.equal(select(2, ProfileService.sendMessage(26, "overflow", "future", {})), "full")
		clock.advance(1)
		store.failWrites = false
		ProfileService.load(26)
		ProfileService.save(26)
		local count = 0
		for _ in store.record(26).Inbox do
			count += 1
		end
		Expect.equal(count, ProfileStoreConfig.INBOX_CAP, "unknown kinds are kept, not dropped")
	end,

	["relay bodies are re-validated: a tampered result is refused"] = function()
		local result = casualResult({ 27, 28 })
		local body = SettlementRelay.encode(result, { level = 3, graduated = false }, {
			mmrByUser = { [27] = 1100, [28] = 900 },
		}, 1)
		local decoded = SettlementRelay.decode(body)
		Expect.truthy(decoded and table.isfrozen(decoded.result))
		Expect.equal(decoded and decoded.player.level, 3)
		Expect.equal(decoded and decoded.ranked and decoded.ranked.mmrByUser[27], 1100)
		body.result.entries[1].placement = 2 -- placements no longer match order
		local refused, why = SettlementRelay.decode(body)
		Expect.equal(refused, nil)
		Expect.equal(why, "invalidResult")
		Expect.equal(select(2, SettlementRelay.decode("junk")), "malformed")
	end,

	["duplicate PostMatch and duplicate settlement never pay twice across a save cycle"] = function()
		local store, _, harness = setup()
		harness.present[30] = true
		local profile = ProfileService.load(30)
		local result = casualResult({ 30, 31 }, "m-test-0004")
		local context = { level = 10, graduated = true }
		MatchSettlement.settle(profile, result, 30, context, nil, 1, nil)
		local coins = profile.Wallet.Coins
		ProfileService.release(30)
		local reloaded = ProfileService.load(30)
		local summary = MatchSettlement.settle(reloaded, result, 30, context, nil, 2, nil)
		Expect.truthy(summary.alreadySettled)
		Expect.equal(reloaded.Wallet.Coins, coins)
		Expect.truthy(store.record(30).Data.Entitlements["match:m-test-0004:base"])
	end,

	["purchases: no acknowledgement before a durable write, exactly one grant across retries"] = function()
		local store, clock, harness = setup()
		harness.present[40] = true
		ProfileService.load(40)
		local env = PlatformServer.defaultEnvironment()
		env.products = { [777] = { kind = "cosmetics", cosmetics = { "banner_test" } } }
		env.isCosmetic = function(id)
			return id == "banner_test"
		end
		local ctx = Fakes.context({ clock = clock, profiles = ProfileService.port() })
		local receipt = { PlayerId = 40, ProductId = 777, PurchaseId = "rcpt-40" }
		store.failWrites = true
		local decision, why = PurchaseEntitlements.process(ctx, env, receipt)
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "saveFailed")
		Expect.equal(store.record(40).Data, nil, "nothing durable yet: a new profile is unsaved")
		store.failWrites = false
		Expect.equal(PurchaseEntitlements.process(ctx, env, receipt), "granted")
		Expect.equal(PurchaseEntitlements.process(ctx, env, receipt), "granted", "redelivery")
		local granted = 0
		for key in store.record(40).Data.Entitlements do
			if key == "purchase:rcpt-40" then
				granted += 1
			end
		end
		Expect.equal(granted, 1)
		Expect.truthy(store.record(40).Data.Inventory.Cosmetics.banner_test)
	end,

	["purchases wait while the profile is unavailable or owned elsewhere"] = function()
		local store, clock, harness = setup()
		local env = PlatformServer.defaultEnvironment()
		env.products = { [777] = { kind = "cosmetics", cosmetics = { "banner_test" } } }
		env.isCosmetic = function(id)
			return id == "banner_test"
		end
		local ctx = Fakes.context({ clock = clock, profiles = ProfileService.port() })
		RecordStore.otherServer(store, clock, "HUB").acquire(41)
		ProfileService.load(41) -- absent: detached
		Expect.deepEqual({
			PurchaseEntitlements.process(
				ctx,
				env,
				{ PlayerId = 41, ProductId = 777, PurchaseId = "r" }
			),
		}, { "notProcessed", "profileNotLoaded" })
		harness.present[42] = true
		store.down = true
		ProfileService.load(42)
		Expect.deepEqual({
			PurchaseEntitlements.process(
				ctx,
				env,
				{ PlayerId = 42, ProductId = 777, PurchaseId = "s" }
			),
		}, { "notProcessed", "profileNotLoaded" })
	end,

	["ledger compaction keeps recent match keys and every permanent key"] = function()
		local profile = ProfileSchema.default()
		for i = 1, 30 do
			RewardLedger.grant(profile, string.format("match:m-%03d:base", i), "match", {}, i)
			RewardLedger.grant(profile, string.format("ranked:m-%03d:rp", i), "match", {}, i)
		end
		RewardLedger.grant(profile, "purchase:r-1", "purchase", {}, 0)
		RewardLedger.grant(profile, "daily:1", "dailyReward", {}, 0)
		RewardLedger.grant(profile, "rankedSeason:S1", "rankedSeason", {}, 0)
		Expect.equal(RewardLedger.compactMatchKeys(profile, 10), 50)
		Expect.truthy(RewardLedger.has(profile, "match:m-030:base"))
		Expect.truthy(RewardLedger.has(profile, "ranked:m-026:rp"))
		Expect.falsy(RewardLedger.has(profile, "match:m-025:base"))
		Expect.truthy(RewardLedger.has(profile, "purchase:r-1"))
		Expect.truthy(RewardLedger.has(profile, "daily:1"))
		Expect.truthy(RewardLedger.has(profile, "rankedSeason:S1"))
		Expect.equal(RewardLedger.compactMatchKeys(profile, 10), 0)
	end,

	["absent settlement for a player nobody owns takes and frees the session itself"] = function()
		local store, _, _ = setup()
		local profile = ProfileService.load(50) -- left the game entirely: lock is free
		Expect.equal(ProfileService.status(50), "active")
		local result = casualResult({ 50, 51 }, "m-test-0005")
		MatchSettlement.settle(profile, result, 50, { level = 10, graduated = true }, nil, 1, nil)
		Expect.truthy(ProfileService.save(50))
		ProfileService.release(50)
		Expect.equal(store.record(50).Session, nil)
		Expect.truthy(store.record(50).Data.Entitlements["match:m-test-0005:base"])
	end,

	["a detached player who then joins this server gets a real session"] = function()
		local store, clock, harness = setup()
		local hub = RecordStore.otherServer(store, clock, "HUB")
		hub.acquire(53)
		ProfileService.load(53)
		Expect.equal(ProfileService.status(53), "detached")
		hub.write(53, ProfileSchema.default(), true)
		harness.present[53] = true
		ProfileService.load(53)
		Expect.equal(ProfileService.status(53), "active")
		Expect.equal(sessionOf(store, 53).Id, "A-2")
	end,

	["autosave lets go of a settlement-only profile once the player is gone"] = function()
		local store, clock, _ = setup()
		ProfileService.load(52)
		clock.advance(31)
		ProfileService.autosave()
		Expect.equal(ProfileService.status(52), nil)
		Expect.equal(store.record(52).Session, nil)
	end,
}
