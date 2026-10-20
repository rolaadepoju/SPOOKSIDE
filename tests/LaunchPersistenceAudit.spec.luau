--!strict
-- Launch persistence audit: properties that must hold for real players' data and that no other
-- spec pins on its own.
--   * every historical schema version loads to the current one with nothing lost, nothing granted
--     and no field the readers cannot use; a newer schema is never touched;
--   * a pending starter choice, legacy owners and old rank names survive the chain;
--   * a server that is shutting down never loses a settlement (it goes through the inbox) and the
--     next owner applies it exactly once;
--   * a crate request id can neither be re-rolled by a retry nor re-run after its receipt aged out;
--   * a reward claim is acknowledged only after the save (the claim and its grant are one mutation,
--     so a lost write loses both and can never pay twice).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local Shared = ReplicatedStorage.Shared
local LaunchStore = require(Shared.Meta.LaunchStore)
local MatchResult = require(Shared.Match.MatchResult)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedMath = require(Shared.Ranked.RankedMath)
local PlayerSettlement = require(Server.Match.PlayerSettlement)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileSession = require(Server.Profile.ProfileSession)
local SettlementRelay = require(Server.Profile.SettlementRelay)

-- The odds snapshot the shop would show right now (the server refuses OPEN without it).
local function crateOdds(hub: any, userId: number?): string?
	local answer = hub.request(userId or 1, "store.catalog", {})
	local odds = nil
	if answer.ok then
		for _, block in answer.data.crates.lineup do
			if block.id == "curio" then
				odds = block.odds
			end
		end
	end
	return if odds then odds.snapshot else nil
end

local FOUR = { "werewolf", "witch", "ghost", "skeleton" }
local COINS = 777

-- A profile as the schema of `version` stored it: the current default with everything introduced
-- after `version` removed (or in its old shape), and the player's real data filled in.
local function storedAt(version: number): any
	local p: any = ProfileSchema.default()
	p.Version = version
	p.Wallet.Coins = COINS
	p.Progression = { Level = 6, XP = 120, LifetimeXP = 9000 }
	p.Inventory.Cosmetics.banner_moon = true
	p.Inventory.Attacks.pounce = true
	p.Entitlements["purchase:rcpt-old"] = { Source = "purchase", At = 5, Summary = "" }
	p.Entitlements["match:m-old:base"] = { Source = "match", At = 6, Summary = "xp=10" }
	p.MonsterMastery.werewolf = { XP = 400, Level = 3, Claimed = { ["2"] = true } }
	p.Challenges.Daily = { PeriodId = "2026-10-01", Progress = { q1 = 2 }, Claimed = { q0 = true } }
	p.Beginner = { Graduated = true, GraduatedAt = 77, MatchesPlayed = 12 }
	p.Ranked.MMR = 1480
	if version < 2 then
		p.Onboarding = nil
	elseif version == 2 then
		-- What migration 2 wrote: every pre-tutorial profile is marked complete.
		p.Onboarding = {
			TutorialVersionCompleted = 1,
			TutorialRewardVersionClaimed = 1,
			CompletedAt = 0,
			Grandfathered = true,
		}
	end
	if version < 8 and p.Onboarding then
		p.Onboarding.HubPointerVersionSeen = nil -- added by migration 8
	end
	if version < 3 then
		p.Roster = nil
	else
		-- Roster-era players: one starter owned, the rest locked behind levels.
		p.Inventory.Monsters = { ghost = true }
		p.Roster = { Unlocked = { ghost = "starter" }, Grandfathered = false }
	end
	if version < 4 then
		p.Store = nil
	else
		p.Store.Receipts["robux:old-1"] =
			{ Result = "granted", At = 9, Kind = "coinPack", Ref = "pack_small" }
	end
	if version < 5 then
		p.FirstOfDay = nil
	end
	if version < 6 then
		-- The RP / Night Fare model.
		p.Ranked = {
			MMR = 1480,
			RP = 640,
			Rank = "Wick",
			PeakRank = "Crowned",
			PlacementsPlayed = 9,
			History = { { SeasonId = "S0", PeakRank = "Wick", RPDelta = 4 } },
		}
	else
		-- The version 6 ladder; version 7 and later store the canonical names.
		p.Ranked.Rank = if version >= 7 then "Master" else "Haunted"
		p.Ranked.PeakRank = if version >= 7 then "Nightmare" else "Crowned"
		p.Ranked.PlacementsPlayed = 5
	end
	return p
end

local function setup()
	ProfileService.resetForTests()
	local clock = Fakes.clock(10_000)
	local store = RecordStore.new()
	local harness = RecordStore.environment(store, clock)
	ProfileService.configure(harness.env)
	return store, clock, harness
end

local function casualResult(userIds: { number }, matchId: string): MatchResult.Result
	local entries = {}
	for index, userId in userIds do
		table.insert(entries, Fixtures.entry(userId, { score = 100 - index }))
	end
	return MatchResult.freeze(Fixtures.result("Casual", entries, { matchId = matchId }))
end

local function relayReady(clock: any)
	ProfileService.handle(
		SettlementRelay.KIND,
		SettlementRelay.handler({
			pass = function()
				return nil
			end,
			after = function() end,
			now = clock.now,
		})
	)
end

local function crateHub(coins: number)
	local hub = Fakes.platform({
		launchCatalog = Fakes.finishedLaunchCatalog(),
		role = "Hub",
		flags = { launchStore = true },
	})
	local profile: any = hub.join(1, function(p)
		p.Wallet.Coins = coins
		p.Progression.Level = 5
	end)
	return hub, profile
end

local function cosmeticCount(profile: any): number
	local count = 0
	for _ in profile.Inventory.Cosmetics do
		count += 1
	end
	return count
end

return {
	["every historical version loads to the current one: nothing lost, nothing granted, shape valid"] = function()
		for version = 1, ProfileSchema.VERSION - 1 do
			local raw = storedAt(version)
			local before = ProfileSession.copy(raw)
			local loaded = ProfileMigrations.load(raw)
			local label = "from v" .. version
			local p: any = loaded.profile
			Expect.deepEqual(raw, before, label .. ": the stored table is never mutated")
			Expect.equal(loaded.readOnly, false, label)
			Expect.equal(loaded.migratedFrom, version, label)
			Expect.equal(p.Version, ProfileSchema.VERSION, label)
			Expect.deepEqual(ProfileMigrations.shapeProblems(p), {}, label)
			Expect.equal(p.Wallet.Coins, COINS, label .. ": Coins")
			Expect.equal(p.Progression.LifetimeXP, 9000, label .. ": XP")
			Expect.equal(p.Progression.Level, 6, label .. ": level")
			Expect.truthy(p.Inventory.Cosmetics.banner_moon, label .. ": cosmetic ownership")
			Expect.truthy(p.Inventory.Attacks.pounce, label .. ": attack ownership")
			Expect.truthy(p.Entitlements["purchase:rcpt-old"], label .. ": purchase ledger")
			Expect.truthy(p.Entitlements["match:m-old:base"], label .. ": settlement ledger")
			Expect.equal(p.MonsterMastery.werewolf.XP, 400, label .. ": Mastery")
			Expect.truthy(p.MonsterMastery.werewolf.Claimed["2"], label .. ": Mastery claim")
			Expect.equal(p.Challenges.Daily.Progress.q1, 2, label .. ": quest progress")
			Expect.truthy(p.Challenges.Daily.Claimed.q0, label .. ": quest claim")
			Expect.truthy(p.Beginner.Graduated, label .. ": graduation")
			Expect.equal(p.Onboarding.HubPointerVersionSeen, 1, label .. ": no first-visit pointer")
			Expect.equal(p.Ranked.MMR, 1480, label .. ": rating")
			if version >= 4 then
				Expect.truthy(p.Store.Receipts["robux:old-1"], label .. ": receipts")
			end
			-- Rank names are always on the current ladder (or Unranked), never an old name.
			Expect.truthy(RankedMath.isRank(p.Ranked.Rank), label .. ": rank " .. p.Ranked.Rank)
			Expect.truthy(RankedMath.isRank(p.Ranked.PeakRank), label .. ": peak")
			Expect.truthy(
				RankedMath.rankOrder(p.Ranked.PeakRank) >= RankedMath.rankOrder(p.Ranked.Rank),
				label .. ": peak is never below the rank"
			)
			-- Loading what was loaded changes nothing (a second server reading a migrated save).
			local again = ProfileMigrations.load(p)
			Expect.equal(again.migratedFrom, ProfileSchema.VERSION, label)
			Expect.deepEqual(again.profile, p, label .. ": idempotent")
		end
	end,

	["legacy owners keep the original four; roster-era starters are not given the rest"] = function()
		for version = 1, 2 do
			local p: any = ProfileMigrations.load(storedAt(version)).profile
			for _, monster in FOUR do
				Expect.truthy(p.Inventory.Monsters[monster], "v" .. version .. " " .. monster)
				Expect.equal(p.Roster.Unlocked[monster], "legacy", monster)
			end
			Expect.equal(p.Roster.Grandfathered, true)
			Expect.equal(MonsterRoster.pending(p), nil, "nothing owed to a legacy owner")
			Expect.equal(p.Onboarding.Grandfathered, true, "never sent back through the tutorial")
		end
		for version = 3, ProfileSchema.VERSION - 1 do
			local p: any = ProfileMigrations.load(storedAt(version)).profile
			local owned = 0
			for _ in p.Inventory.Monsters do
				owned += 1
			end
			Expect.equal(owned, 1, "v" .. version .. " keeps exactly the starter")
			Expect.truthy(p.Inventory.Monsters.ghost)
			Expect.equal(p.Roster.Grandfathered, false)
		end
	end,

	["a pending starter choice survives migration, a save and a reload"] = function()
		local fresh: any = ProfileSchema.default()
		fresh.Onboarding.TutorialVersionCompleted = 1
		fresh.Onboarding.FirstMonsterChoice = "ghost" -- presentation only: nothing owned yet
		local pending = MonsterRoster.pending(fresh)
		Expect.truthy(pending and pending.kind == "starter")
		-- The same shape as it was stored one version earlier.
		local older = ProfileSession.copy(fresh)
		older.Version = ProfileSchema.VERSION - 1
		for _, profile in { ProfileMigrations.load(older).profile, fresh } do
			local store, _, harness = setup()
			store.seed(5, profile)
			harness.present[5] = true
			local live = ProfileService.load(5)
			local owed = MonsterRoster.pending(live)
			Expect.truthy(owed and owed.kind == "starter", "still owed after load")
			Expect.equal(next(live.Inventory.Monsters), nil, "nothing was chosen for the player")
			Expect.truthy(ProfileService.release(5))
			local reloaded = ProfileService.load(5)
			local again = MonsterRoster.pending(reloaded)
			Expect.truthy(again and again.kind == "starter", "still owed after save and reload")
		end
	end,

	["a newer-schema profile is never written, migrated or released over, whatever arrives"] = function()
		local store, clock, harness = setup()
		local future: any = ProfileSchema.default()
		future.Version = ProfileSchema.VERSION + 1
		future.Wallet.Coins = 4321
		future.FutureThing = { keep = "me" }
		store.seed(6, future)
		local before = ProfileSession.copy(store.record(6).Data)
		harness.present[6] = true
		relayReady(clock)
		local live = ProfileService.load(6)
		Expect.equal(ProfileService.status(6), "readOnly")
		live.Wallet.Coins = 1 -- an in-memory change on a read-only view
		Expect.equal(ProfileService.commit(6), false)
		Expect.equal(ProfileService.save(6), false)
		ProfileService.autosave()
		ProfileService.release(6)
		Expect.deepEqual(store.record(6).Data, before, "stored data untouched")
		Expect.equal(store.record(6).Session, nil, "no lease was ever taken")
	end,

	["shutdown: a settlement after the profile was released goes to the inbox and lands once"] = function()
		local store, clock, harness = setup()
		harness.present[50] = true
		relayReady(clock)
		ProfileService.load(50)
		local settler = PlayerSettlement.new({
			now = clock.now,
			isPresent = function(userId: number)
				return harness.present[userId] == true
			end,
			after = function() end,
			log = function() end,
		})
		-- BindToClose: loads stop and every profile is written and released first.
		for _, userId in ProfileService.beginShutdown() do
			ProfileService.release(userId)
		end
		Expect.equal(store.record(50).Session, nil)
		local result = casualResult({ 50, 51 }, "m-close-0001")
		local outcome = PlayerSettlement.settle(settler, { result = result, userId = 50 })
		Expect.equal(outcome.route, "relayed")
		Expect.truthy(outcome.durable, "the message carrying the settlement is in storage")
		Expect.equal(store.record(50).Data.Wallet.Coins, 0, "no write over the released profile")
		Expect.truthy(store.record(50).Inbox[SettlementRelay.messageId("m-close-0001")])
		-- The next server to own the profile applies it, once, however often it is re-sent.
		ProfileService.resetForTests()
		local harnessB = RecordStore.environment(store, clock, "B")
		ProfileService.configure(harnessB.env)
		relayReady(clock)
		harnessB.present[50] = true
		local live = ProfileService.load(50)
		local coins = live.Wallet.Coins
		Expect.truthy(coins > 0, "settlement applied on load")
		Expect.truthy(live.Entitlements["match:m-close-0001:base"])
		Expect.truthy(ProfileService.commit(50))
		Expect.equal(next(store.record(50).Inbox), nil, "consumed with the write that kept it")
		local resent = SettlementRelay.relay(
			ProfileService.sendMessage,
			result,
			50,
			{ level = 1, graduated = false },
			nil,
			clock.now(),
			nil
		)
		Expect.truthy(resent)
		Expect.equal(ProfileService.get(50).Wallet.Coins, coins, "a re-delivery pays nothing")
	end,

	["crate: a retry after a failed save replays the same roll and charges once"] = function()
		local hub, profile = crateHub(1000)
		hub.ctx.profiles.commitFails = true
		local first = hub.request(
			1,
			"store.openCrate",
			{ requestId = "c-save-1", oddsSnapshot = crateOdds(hub), crateType = "curio" }
		)
		Expect.falsy(first.ok, "not acknowledged before the save")
		local owned, coins = cosmeticCount(profile), profile.Wallet.Coins
		hub.ctx.profiles.commitFails = false
		local retry = hub.request(
			1,
			"store.openCrate",
			{ requestId = "c-save-1", oddsSnapshot = crateOdds(hub), crateType = "curio" }
		)
		Expect.truthy(retry.ok, tostring(retry.code))
		Expect.equal(retry.data.replay, true, "the same request is a replay, not a second roll")
		Expect.equal(profile.Wallet.Coins, coins, "charged once")
		Expect.equal(cosmeticCount(profile), owned, "granted once")
		Expect.equal(profile.Store.Crate.Opened, 1)
		Expect.equal(coins, 700)
	end,

	["crate: a request id whose receipt aged out can never be re-run"] = function()
		local hub, profile = crateHub(5000)
		Expect.truthy(
			hub.request(
				1,
				"store.openCrate",
				{ requestId = "c-old-1", oddsSnapshot = crateOdds(hub), crateType = "curio" }
			).ok
		)
		local coins, owned = profile.Wallet.Coins, cosmeticCount(profile)
		for index = 1, LaunchStore.MAX_REQUEST_RECEIPTS + 1 do
			LaunchStore.recordReceipt(
				profile,
				"req:filler" .. index,
				"cosmetic",
				"x",
				hub.ctx.clock.now() + index
			)
		end
		Expect.equal(
			profile.Store.Receipts[LaunchStore.requestKey("c-old-1")],
			nil,
			"the receipt was compacted away"
		)
		local again = hub.request(
			1,
			"store.openCrate",
			{ requestId = "c-old-1", oddsSnapshot = crateOdds(hub), crateType = "curio" }
		)
		Expect.falsy(again.ok, "the ledger key still refuses it")
		Expect.equal(profile.Wallet.Coins, coins, "nothing charged")
		Expect.equal(cosmeticCount(profile), owned, "nothing granted")
	end,

	["reward claims are acknowledged only after the save and never pay twice"] = function()
		local hub = Fakes.platform({ flags = { dailyRewards = true } })
		local profile: any = hub.join(1)
		hub.ctx.profiles.commitFails = true
		local lost = hub.request(1, "reward.daily", {})
		Expect.falsy(lost.ok, "a claim whose save failed is not reported done")
		Expect.equal(lost.code, "SERVICE_UNAVAILABLE")
		local coins = profile.Wallet.Coins
		hub.ctx.profiles.commitFails = false
		local retry = hub.request(1, "reward.daily", {})
		Expect.falsy(retry.ok, "the claim is on record in memory: it cannot pay a second time")
		Expect.equal(profile.Wallet.Coins, coins)
		Expect.equal(hub.ctx.profiles.dirty[1], true, "the autosave still lands the claim")
	end,
}
