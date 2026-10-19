--!strict
-- The cosmetic crate (Meta/Crate core, LaunchStore.openCrate, store.openCrate): eligibility,
-- owned-monster filtering, duplicate protection, exact disclosed odds, the paid-random policy
-- (fail closed, direct-purchase fallback), exactly-once opening and the flag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Crate = require(Shared.Meta.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

-- The odds snapshot the shop would show right now (the server refuses OPEN without it).
local function crateOdds(hub: any, userId: number?): string?
	local answer = hub.request(userId or 1, "store.catalog", {})
	local odds = answer.ok and answer.data.crate and answer.data.crate.odds
	return if odds then odds.snapshot else nil
end

-- The crate's mechanics roll from finished art (Fakes.finishedLaunchCatalog); the shipped catalog's
-- own crate content is pinned by "only finished art can come out of a crate" below.
local CATALOG = Fakes.finishedLaunchCatalog()
local FOUR = { "werewolf", "witch", "ghost", "skeleton" }

local function facts(monsters: { string }, items: { string }?): Crate.Facts
	local ownedMonsters, ownedItems = {}, {}
	for _, id in monsters do
		ownedMonsters[id] = true
	end
	for _, id in items or {} do
		ownedItems[id] = true
	end
	return { ownedMonsters = ownedMonsters, ownedItems = ownedItems }
end

-- A scripted random source: returns the queued indices, then 1.
local function scripted(indices: { number }): Crate.Rng
	local at = 0
	return {
		NextInteger = function(_self: any, low: number, high: number): number
			at += 1
			return math.clamp(indices[at] or 1, low, high)
		end,
	}
end

local function profile(coins: number, monsters: { string }?): any
	local p: any = ProfileSchema.default()
	for _, id in monsters or FOUR do
		p.Inventory.Monsters[id] = true
	end
	p.Wallet.Coins = coins
	p.Progression.Level = 5
	return p
end

local function ids(items: { LaunchCatalog.Item }): { string }
	local out = {}
	for _, item in items do
		table.insert(out, item.id)
	end
	return out
end

local function platform(coins: number, opts: { [string]: any }?)
	local options = opts or {}
	local hub = Fakes.platform({
		launchCatalog = CATALOG,
		role = "Hub",
		flags = { launchStore = options.flagOn ~= false },
		policy = options.policy,
	})
	local p: any = hub.join(1, function(prof)
		prof.Wallet.Coins = coins
		prof.Progression.Level = 5
	end)
	return hub, p
end

return {
	["eligible: crate items for OWNED monsters plus profile cosmetics, never Mastery"] = function()
		local unowned = Crate.pools(facts(FOUR), CATALOG)
		for _, item in unowned do
			Expect.truthy(item.crateEligible, item.id)
			Expect.falsy(LaunchCatalog.has(item, "MASTERY"), item.id)
			if item.monsterId then
				Expect.truthy(
					table.find(FOUR, item.monsterId),
					item.id .. " needs an owned monster"
				)
			end
		end
		-- 4 monsters x 2 Coin cosmetics + 21 universal identity cosmetics (8 titles, 4 badges, 5
		-- banners, 4 nameplates) + the MOONLIT FORMAL pieces that fit an owned monster (Witch skin,
		-- Skeleton pose, universal nameplate and frame; the Vampire skin is out without the Vampire).
		Expect.equal(#unowned, 4 * 2 + 21 + 4)
		local listed = ids(unowned)
		Expect.falsy(
			table.find(listed, "vampire_emote_coin"),
			"no Vampire items without the Vampire"
		)
		Expect.falsy(table.find(listed, "nameplate_harvest_event"), "event items are not in crates")
		Expect.falsy(table.find(listed, "werewolf_skin_premium"), "premium items are not in crates")
	end,

	["owning more monsters widens the pool; a Mastery or non-crate item is never eligible"] = function()
		local six = Crate.pools(
			facts({ "werewolf", "witch", "ghost", "skeleton", "vampire", "slime" }),
			CATALOG
		)
		-- + the five MOONLIT FORMAL pieces (Vampire and Witch skins, Skeleton pose, nameplate, frame).
		Expect.equal(#six, 6 * 2 + 21 + 5)
		local f = facts(FOUR)
		local fake: any = {
			id = "x",
			kind = "emote",
			monsterId = "werewolf",
			acquisition = { "CRATE", "COINS" },
			crateEligible = true,
			candle = 3,
			art = "PLANNED",
		}
		Expect.falsy(Crate.isEligible(f, fake), "a candle makes it a Mastery reward")
		fake.candle = nil
		fake.acquisition = { "MASTERY" }
		Expect.falsy(Crate.isEligible(f, fake))
		fake.acquisition = { "CRATE", "COINS" }
		fake.crateEligible = false
		Expect.falsy(Crate.isEligible(f, fake))
	end,

	["duplicate protection: owned items never roll while any unowned remains"] = function()
		local all = Crate.pools(facts(FOUR), CATALOG)
		local ownedAllButOne = {}
		for index = 2, #all do
			table.insert(ownedAllButOne, all[index].id)
		end
		local f = facts(FOUR, ownedAllButOne)
		for pick = 1, 20 do
			Expect.equal((Crate.roll(f, CATALOG, scripted({ pick }))), all[1].id)
		end
		-- The pool and the odds agree.
		local odds = Crate.odds(f, CATALOG)
		Expect.equal(odds.pool, 1)
		Expect.equal(odds.entries[1].id, all[1].id)
		Expect.equal(odds.entries[1].bps, 10000)
		Expect.equal(odds.skippedOwned, #all - 1)
	end,

	["the roll is deterministic with an injected rng and uses every pool position"] = function()
		local f = facts(FOUR)
		local pool = Crate.pools(f, CATALOG)
		for index = 1, #pool do
			Expect.equal((Crate.roll(f, CATALOG, scripted({ index }))), pool[index].id)
		end
		local a = Crate.roll(f, CATALOG, Random.new(99))
		local b = Crate.roll(f, CATALOG, Random.new(99))
		Expect.equal(a, b)
	end,

	["odds are exact, sum to 1, and are generated from the same pool the roll uses"] = function()
		for _, owned in
			{
				FOUR,
				{ "werewolf" },
				{ "werewolf", "witch", "ghost", "skeleton", "vampire", "mummy", "slime" },
			}
		do
			local f = facts(owned)
			local odds = Crate.odds(f, CATALOG)
			Expect.equal(odds.manifestVersion, 1)
			Expect.equal(odds.priceCoins, 300)
			Expect.equal(odds.duplicatePolicy, "preferUnowned")
			local pool = Crate.pools(f, CATALOG)
			Expect.equal(#odds.entries, #pool)
			local sum, bps = 0, 0
			for index, entry in odds.entries do
				Expect.equal(entry.id, pool[index].id)
				sum += entry.probability
				bps += entry.bps
			end
			Expect.near(sum, 1, 1e-9, "probabilities sum to 1")
			Expect.equal(bps, 10000, "basis points sum to exactly 10000")
		end
	end,

	["odds with every eligible item owned are empty and the crate cannot open"] = function()
		local pool = Crate.pools(facts(FOUR), CATALOG)
		local f = facts(FOUR, ids(pool))
		Expect.equal(#Crate.odds(f, CATALOG).entries, 0)
		Expect.falsy(Crate.canOpen(f, CATALOG))
		local item, why = Crate.roll(f, CATALOG, scripted({ 1 }))
		Expect.equal(item, nil)
		Expect.equal(why, "NOTHING_TO_ROLL")
	end,

	["every crate item has a direct-purchase alternative"] = function()
		for _, item in CATALOG.items do
			if item.crateEligible then
				Expect.truthy(
					LaunchCatalog.has(item, "COINS") or LaunchCatalog.has(item, "ROBUX"),
					item.id
				)
				Expect.truthy(item.coins ~= nil or item.robux ~= nil, item.id)
			end
		end
	end,

	["policy decision fails closed on any doubt"] = function()
		Expect.falsy(Crate.restrictedFromPolicy(true, { ArePaidRandomItemsRestricted = false }))
		Expect.truthy(Crate.restrictedFromPolicy(true, { ArePaidRandomItemsRestricted = true }))
		Expect.truthy(Crate.restrictedFromPolicy(false, nil), "the call failed")
		Expect.truthy(Crate.restrictedFromPolicy(false, { ArePaidRandomItemsRestricted = false }))
		Expect.truthy(Crate.restrictedFromPolicy(true, {}), "field missing")
		Expect.truthy(Crate.restrictedFromPolicy(true, nil))
		Expect.truthy(Crate.restrictedFromPolicy(true, "oops"))
	end,

	["opening: 300 Coins, a cosmetic for an owned monster, history recorded"] = function()
		local p = profile(1000)
		local result = LaunchStore.openCrate(p, CATALOG, "o1", scripted({ 1 }), 50)
		Expect.truthy(result.ok)
		Expect.equal(result.spent, 300)
		Expect.equal(p.Wallet.Coins, 700)
		local item = CATALOG.byId[result.ref :: string]
		Expect.truthy(item and item.crateEligible)
		Expect.truthy(p.Inventory.Cosmetics[result.ref :: string])
		Expect.equal(p.Store.Crate.Opened, 1)
		Expect.equal(p.Store.Crate.LastAt, 50)
		Expect.deepEqual(p.Store.Crate.Recent, { result.ref })
		-- The crate gave no monster and no Coins back.
		for _, id in { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" } do
			Expect.falsy(p.Inventory.Monsters[id])
		end
	end,

	["exactly once: a replayed request id returns the same item and never charges again"] = function()
		local p = profile(1000)
		local first = LaunchStore.openCrate(p, CATALOG, "o1", scripted({ 3 }), 1)
		local again = LaunchStore.openCrate(p, CATALOG, "o1", scripted({ 7 }), 2)
		Expect.truthy(again.ok)
		Expect.truthy(again.replay)
		Expect.equal(again.ref, first.ref, "same item")
		Expect.equal(p.Wallet.Coins, 700)
		Expect.equal(p.Store.Crate.Opened, 1)
		-- Same id for a different kind of purchase is refused.
		Expect.equal(
			LaunchStore.buyCosmetic(p, CATALOG, "o1", "title_gravedigger", 3).reason,
			"REQUEST_REUSED"
		)
	end,

	["repeated openings never duplicate while unowned items remain"] = function()
		local pool = #Crate.pools(facts(FOUR), CATALOG)
		local p = profile(300 * pool)
		local seen: { [string]: boolean } = {}
		for index = 1, pool do
			local result = LaunchStore.openCrate(p, CATALOG, "o" .. index, Random.new(index), index)
			Expect.truthy(result.ok, tostring(result.reason) .. " at " .. index)
			Expect.falsy(seen[result.ref :: string], "duplicate " .. tostring(result.ref))
			seen[result.ref :: string] = true
		end
		Expect.equal(p.Wallet.Coins, 0)
		-- Everything is now owned: refused BEFORE charging (the wallet is also empty, so the
		-- refusal must be NOTHING_TO_ROLL, not INSUFFICIENT_COINS).
		local refused = LaunchStore.openCrate(p, CATALOG, "o99", Random.new(1), 20)
		Expect.equal(refused.reason, "NOTHING_TO_ROLL")
		p.Wallet.Coins = 900
		Expect.equal(
			LaunchStore.openCrate(p, CATALOG, "o100", Random.new(1), 21).reason,
			"NOTHING_TO_ROLL"
		)
		Expect.equal(p.Wallet.Coins, 900, "all-owned fallback charges nothing")
	end,

	["insufficient Coins is refused without charging or rolling"] = function()
		local p = profile(299)
		local calls = 0
		local rng: Crate.Rng = {
			NextInteger = function(_self: any, low: number, _high: number): number
				calls += 1
				return low
			end,
		}
		Expect.equal(LaunchStore.openCrate(p, CATALOG, "o1", rng, 1).reason, "INSUFFICIENT_COINS")
		Expect.equal(calls, 0, "no roll before the balance check")
		Expect.equal(p.Wallet.Coins, 299)
		Expect.equal(p.Store.Crate.Opened, 0)
	end,

	["the crate opening persists across a reload"] = function()
		local p = profile(600)
		local result = LaunchStore.openCrate(p, CATALOG, "o1", Random.new(5), 1)
		local reloaded: any = ProfileMigrations.load(p).profile
		Expect.truthy(reloaded.Inventory.Cosmetics[result.ref :: string])
		Expect.equal(reloaded.Wallet.Coins, 300)
		Expect.equal(reloaded.Store.Crate.Opened, 1)
		local replay = LaunchStore.openCrate(reloaded, CATALOG, "o1", Random.new(6), 2)
		Expect.truthy(replay.replay)
		Expect.equal(replay.ref, result.ref)
	end,

	["store.openCrate: flag OFF refuses, flag ON opens and acknowledges after the save"] = function()
		local off = platform(1000, { flagOn = false })
		Expect.equal(
			off.request(1, "store.openCrate", { requestId = "o1", oddsSnapshot = crateOdds(off) }).code,
			"FEATURE_DISABLED"
		)
		local hub, p = platform(1000)
		local result =
			hub.request(1, "store.openCrate", { requestId = "o1", oddsSnapshot = crateOdds(hub) })
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(result.data.spent, 300)
		Expect.equal(p.Wallet.Coins, 700)
		Expect.truthy(hub.ctx.profiles.commits >= 1)
		Expect.equal(hub.ctx.analytics.count("store_purchase"), 1)
		local replay =
			hub.request(1, "store.openCrate", { requestId = "o1", oddsSnapshot = crateOdds(hub) })
		Expect.truthy(replay.ok)
		Expect.equal(replay.data.replay, true)
		Expect.equal(p.Wallet.Coins, 700)
		Expect.equal(
			hub.ctx.analytics.count("store_purchase"),
			1,
			"a replay is not a second purchase"
		)
	end,

	["a restricted player gets RANDOM_ITEMS_RESTRICTED, is charged nothing and is pointed to direct purchase"] = function()
		local policy = Fakes.policy({ [1] = true })
		local hub, p = platform(1000, { policy = policy })
		local result =
			hub.request(1, "store.openCrate", { requestId = "o1", oddsSnapshot = crateOdds(hub) })
		Expect.falsy(result.ok)
		Expect.equal(result.code, "RANDOM_ITEMS_RESTRICTED")
		Expect.truthy(result.data.useDirectPurchase)
		Expect.equal(p.Wallet.Coins, 1000)
		Expect.equal(p.Store.Crate.Opened, 0)
		Expect.equal(p.Store.Receipts["req:o1"], nil)
		-- They still buy any crate item directly.
		local direct = hub.request(
			1,
			"store.buyCosmetic",
			{ requestId = "d1", itemId = "werewolf_emote_coin" }
		)
		Expect.truthy(direct.ok, tostring(direct.code))
		-- The catalog hides odds and the crate for them.
		local view = hub.request(1, "store.catalog", {}).data
		Expect.truthy(view.crate.restricted)
		Expect.equal(view.crate.odds, nil)
		Expect.falsy(view.crate.canOpen)
	end,

	["a failing PolicyService call is treated as restricted (fail closed)"] = function()
		local policy = Fakes.policy()
		policy.down = true
		local hub, p = platform(1000, { policy = policy })
		local result =
			hub.request(1, "store.openCrate", { requestId = "o1", oddsSnapshot = crateOdds(hub) })
		Expect.equal(result.code, "RANDOM_ITEMS_RESTRICTED")
		Expect.equal(p.Wallet.Coins, 1000)
	end,

	["store.catalog discloses the numerical odds to an unrestricted player"] = function()
		local hub = platform(1000)
		local view = hub.request(1, "store.catalog", {}).data
		Expect.falsy(view.crate.restricted)
		Expect.equal(view.crate.priceCoins, 300)
		local odds = view.crate.odds
		Expect.equal(#odds.entries, #Crate.pools(facts(FOUR), CATALOG))
		local bps = 0
		for _, entry in odds.entries do
			bps += entry.bps
		end
		Expect.equal(bps, 10000)
	end,

	["an all-owned crate through the intent charges nothing"] = function()
		local hub, p = platform(1000)
		for _, item in Crate.pools(Crate.factsFrom(p), CATALOG) do
			p.Inventory.Cosmetics[item.id] = true
		end
		local result =
			hub.request(1, "store.openCrate", { requestId = "o1", oddsSnapshot = crateOdds(hub) })
		Expect.equal(result.code, "CRATE_NOTHING_TO_ROLL")
		Expect.equal(p.Wallet.Coins, 1000)
	end,

	["a roll never uses odds the player was not shown: a stale snapshot is refused, nothing charged"] = function()
		local hub, p = platform(1000)
		local shown = crateOdds(hub) :: string
		Expect.truthy(shown ~= nil)
		-- An item leaves the pool after the odds were shown (bought directly, say).
		local first = Crate.pools(Crate.factsFrom(p), CATALOG)[1]
		p.Inventory.Cosmetics[first.id] = true
		local stale = hub.request(1, "store.openCrate", { requestId = "s1", oddsSnapshot = shown })
		Expect.equal(stale.code, "CRATE_ODDS_CHANGED")
		Expect.equal(p.Wallet.Coins, 1000, "nothing charged")
		-- No snapshot at all is refused too.
		local blind = hub.request(1, "store.openCrate", { requestId = "s0" })
		Expect.equal(blind.code, "CRATE_ODDS_CHANGED")
		Expect.equal(p.Wallet.Coins, 1000, "nothing charged")
		-- The re-shown odds open normally.
		local fresh = crateOdds(hub) :: string
		Expect.truthy(fresh ~= shown)
		local ok = hub.request(1, "store.openCrate", { requestId = "s2", oddsSnapshot = fresh })
		Expect.truthy(ok.ok, tostring(ok.code))
		Expect.equal(p.Wallet.Coins, 1000 - Crate.PRICE_COINS)
		-- A malformed snapshot is refused by the intent schema.
		local bad =
			hub.request(1, "store.openCrate", { requestId = "s3", oddsSnapshot = "no spaces!" })
		Expect.falsy(bad.ok)
		Expect.equal(p.Wallet.Coins, 1000 - Crate.PRICE_COINS)
	end,

	["an equal-size pool with different items changes the snapshot"] = function()
		local entriesA = {
			{ id = "a", probability = 0.5, bps = 5000 },
			{ id = "b", probability = 0.5, bps = 5000 },
		}
		local entriesB = {
			{ id = "a", probability = 0.5, bps = 5000 },
			{ id = "c", probability = 0.5, bps = 5000 },
		}
		local snapA = Crate.snapshotOf(1, 300, "preferUnowned", entriesA)
		local snapB = Crate.snapshotOf(1, 300, "preferUnowned", entriesB)
		Expect.truthy(snapA ~= snapB, "same size, different items")
		Expect.equal(snapA, Crate.snapshotOf(1, 300, "preferUnowned", { entriesA[2], entriesA[1] }))
		Expect.truthy(snapA ~= Crate.snapshotOf(2, 300, "preferUnowned", entriesA), "manifest")
		Expect.truthy(snapA ~= Crate.snapshotOf(1, 301, "preferUnowned", entriesA), "price")
	end,

	["only finished art can come out of a crate (the shipped catalog)"] = function()
		-- Studio review 2026-10-16: the odds slip listed 15 placeholder (PLANNED) items.
		local shipped = LaunchCatalog.DEFAULT
		local everyone: any = {
			ownedMonsters = {
				werewolf = true,
				witch = true,
				ghost = true,
				skeleton = true,
				vampire = true,
			},
			ownedItems = {},
		}
		for _, item in shipped.items do
			if Crate.isEligible(everyone, item) then
				Expect.equal(item.art, "FINAL", item.id .. " can roll, so its art must be final")
			end
			if item.art ~= "FINAL" then
				Expect.falsy(Crate.isEligible(everyone, item), item.id)
			end
		end
		-- A launch-four player rolls the finished universal identity collection: at least eight
		-- useful unowned possibilities before depletion (launch directive), none of them Vampire.
		local four: any = {
			ownedMonsters = { werewolf = true, witch = true, ghost = true, skeleton = true },
			ownedItems = {},
		}
		Expect.truthy(Crate.canOpen(four, shipped))
		local starter = Crate.pools(four, shipped)
		Expect.truthy(#starter >= 8, "a fresh starter owner has at least eight possibilities")
		for _, item in starter do
			Expect.truthy(item.monsterId ~= "vampire", item.id)
		end
	end,
}
