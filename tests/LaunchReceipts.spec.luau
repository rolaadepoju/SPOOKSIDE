--!strict
-- Robux receipt architecture (Meta/CoinPackReceipts core, Platform/ReceiptRouter): idempotent by
-- PurchaseId, NotProcessedYet while the profile is not loaded, granted only after the save,
-- unknown products refused, and nothing bound while the flag is OFF or every productId is 0.
-- The product ids below are TEST-ONLY numbers inside the headless spec; no real product exists.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local CoinPackReceipts = require(Shared.Meta.CoinPackReceipts)
local CoinPacks = require(Shared.Economy.CoinPacks)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ReceiptRouter = require(game:GetService("ServerScriptService").Server.Platform.ReceiptRouter)

local TEST_PACKS: { CoinPackReceipts.Pack } = {
	{ id = "T_SMALL", coins = 450, robux = 49, productId = 9001 },
	{ id = "T_BIG", coins = 8000, robux = 799, productId = 9002 },
	{ id = "T_UNSET", coins = 100, robux = 10, productId = 0 },
}
local PRODUCTS = CoinPackReceipts.productMap(TEST_PACKS)

local function setup()
	local ctx = Fakes.context()
	local profile: any = ctx.profiles.add(5, function(p)
		p.Wallet.Coins = 100
	end)
	local env: any = {
		products = {},
		currentPass = nil,
		isCosmetic = function()
			return false
		end,
	}
	return ctx, profile, env
end

local function receipt(purchaseId: string, productId: number, player: number?): any
	return { PlayerId = player or 5, ProductId = productId, PurchaseId = purchaseId }
end

return {
	["every shipped pack has a real product id that maps to its Coins"] = function()
		local map = CoinPackReceipts.productMap()
		for _, pack in CoinPacks.PACKS do
			Expect.truthy(pack.productId > 0, pack.id)
			Expect.equal(map[pack.productId].coins, pack.coins, pack.id)
		end
		Expect.deepEqual(CoinPackReceipts.validate(CoinPacks.PACKS), {})
	end,

	["the launchReceipts kill switch (live override OFF) binds nothing, even with real product ids"] = function()
		Expect.equal(FeatureFlags.DEFAULTS.launchReceipts, true, "ON for the launch build")
		local flags = FeatureFlags.resolve({ launchReceipts = false })
		Expect.deepEqual(ReceiptRouter.launchProducts(flags, TEST_PACKS), {})
		local env: any = { products = {} }
		Expect.falsy(ReceiptRouter.shouldBind(env, ReceiptRouter.launchProducts(flags, TEST_PACKS)))
		-- Flag off with the shipped (real) ids: still nothing to bind.
		Expect.deepEqual(ReceiptRouter.launchProducts(flags), {})
		Expect.falsy(ReceiptRouter.shouldBind(env, ReceiptRouter.launchProducts(flags)))
		-- Flag on with the shipped ids: bound.
		local on = FeatureFlags.resolve({ launchReceipts = true })
		Expect.truthy(ReceiptRouter.shouldBind(env, ReceiptRouter.launchProducts(on)))
		-- Flag on with real ids: bound.
		Expect.truthy(ReceiptRouter.shouldBind(env, ReceiptRouter.launchProducts(on, TEST_PACKS)))
	end,

	["a pack maps its product id to its Coins; productId 0 packs never map"] = function()
		Expect.equal(PRODUCTS[9001].id, "T_SMALL")
		Expect.equal(PRODUCTS[9002].coins, 8000)
		Expect.equal(PRODUCTS[0], nil)
	end,

	["a receipt grants the pack's Coins once and saves before PurchaseGranted"] = function()
		local ctx, profile, env = setup()
		local decision, why = ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9001))
		Expect.equal(decision, "granted", tostring(why))
		Expect.equal(profile.Wallet.Coins, 550)
		Expect.equal(ctx.profiles.commits, 1, "saved before the decision")
		Expect.equal(profile.Store.Receipts["robux:P1"].Kind, "coinPack")
		Expect.equal(profile.Store.Receipts["robux:P1"].Ref, "T_SMALL")
		Expect.truthy(profile.Entitlements["purchase:P1"])
		Expect.equal(ctx.analytics.count("purchase_granted"), 1)
	end,

	["a duplicate receipt is acknowledged but never pays twice"] = function()
		local ctx, profile, env = setup()
		Expect.equal((ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9002))), "granted")
		Expect.equal(profile.Wallet.Coins, 8100)
		for _ = 1, 3 do
			Expect.equal(
				(ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9002))),
				"granted"
			)
		end
		Expect.equal(profile.Wallet.Coins, 8100, "paid once")
		Expect.equal(ctx.analytics.count("purchase_granted"), 1)
		-- A different PurchaseId is a different purchase.
		Expect.equal((ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P2", 9002))), "granted")
		Expect.equal(profile.Wallet.Coins, 16100)
	end,

	["an unloaded profile is NotProcessedYet and nothing is lost: it grants once the player is back"] = function()
		local ctx, _profile, env = setup()
		local decision, why = ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P9", 9001, 77))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "profileNotLoaded")
		-- A read-only profile (newer schema) is not ours to change either.
		ctx.profiles.add(8)
		ctx.profiles.readOnly[8] = true
		Expect.equal(
			(ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P8", 9001, 8))),
			"notProcessed"
		)
		-- The player comes back: Roblox re-delivers and it grants.
		local later: any = ctx.profiles.add(77)
		Expect.equal(
			(ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P9", 9001, 77))),
			"granted"
		)
		Expect.equal(later.Wallet.Coins, 450)
	end,

	["a failed save is NotProcessedYet; the retry does not double pay"] = function()
		local ctx, profile, env = setup()
		ctx.profiles.commitFails = true
		local decision, why = ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9001))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "saveFailed")
		Expect.equal(profile.Wallet.Coins, 550, "applied in memory, not acknowledged")
		ctx.profiles.commitFails = false
		Expect.equal((ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9001))), "granted")
		Expect.equal(profile.Wallet.Coins, 550, "the retry only re-saved")
		Expect.equal(ctx.profiles.commits, 1)
	end,

	["unknown products and malformed receipts are NotProcessedYet and change nothing"] = function()
		local ctx, profile, env = setup()
		local decision, why = ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 123456))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "unknownProduct")
		Expect.equal((ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 0))), "notProcessed")
		local bad = ReceiptRouter.process(ctx, env, PRODUCTS, receipt("", 9001))
		Expect.equal(bad, "notProcessed")
		local long = ReceiptRouter.process(ctx, env, PRODUCTS, receipt(string.rep("x", 101), 9001))
		Expect.equal(long, "notProcessed")
		Expect.equal(profile.Wallet.Coins, 100)
		Expect.equal(ctx.profiles.commits, 0)
		Expect.deepEqual(profile.Store.Receipts, {})
	end,

	["the receipt record survives a reload and still blocks a replay"] = function()
		local ctx, profile, env = setup()
		Expect.equal((ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9001))), "granted")
		local reloaded: any = ProfileMigrations.load(profile).profile
		Expect.equal(reloaded.Wallet.Coins, 550)
		Expect.truthy(CoinPackReceipts.applied(reloaded, "P1"))
		local outcome = CoinPackReceipts.apply(reloaded, PRODUCTS, receipt("P1", 9001), 5)
		Expect.truthy(outcome.replay)
		Expect.equal(reloaded.Wallet.Coins, 550)
	end,

	["Coins from a pack are ordinary Coins: they buy the same things and nothing else changes"] = function()
		local ctx, profile, env = setup()
		profile.Progression.Level = 5
		Expect.equal((ReceiptRouter.process(ctx, env, PRODUCTS, receipt("P1", 9002))), "granted")
		local LaunchStore = require(Shared.Meta.LaunchStore)
		local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
		Expect.truthy(LaunchStore.buyMonster(profile, LaunchCatalog.DEFAULT, "r1", "vampire", 1).ok)
		Expect.equal(profile.Wallet.Coins, 7500)
		Expect.equal(profile.Progression.XP, 0)
		Expect.deepEqual(profile.MonsterMastery, {})
	end,

	["pack data validation rejects shared product ids and bad coins"] = function()
		local problems = CoinPackReceipts.validate({
			{ id = "A", coins = 100, robux = 10, productId = 5 },
			{ id = "B", coins = 100, robux = 10, productId = 5 },
			{ id = "C", coins = 0, robux = 10, productId = 0 },
			{ id = "D", coins = 100, robux = 0, productId = 0 },
			{ id = "E", coins = 999999, robux = 10, productId = 0 },
		})
		Expect.equal(#problems, 4)
	end,

	["an existing PurchaseEntitlements product still routes to its own module"] = function()
		local ctx, _profile, env = setup()
		-- An empty cosmetics product is invalid there; the point is the route, not the grant.
		env.products = { [4242] = { kind = "cosmetics", cosmetics = { "x" } } }
		local decision, why = ReceiptRouter.process(ctx, env, PRODUCTS, receipt("Q1", 4242))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "unknownCosmetic", "handled by PurchaseEntitlements")
	end,

	-- Receipt lifecycle hardening (docs/architecture/LAUNCH_STORE.md, "Receipt incident 2026-10-16").
	["handle: an unknown product id is NotProcessedYet with one structured log line"] = function()
		local ctx, profile, env = setup()
		local lines: { string } = {}
		local options = {
			log = function(line: string)
				table.insert(lines, line)
			end,
		}
		local decision, why =
			ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("U1", 424242), options)
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "unknownProduct")
		Expect.equal(#lines, 1)
		Expect.truthy(string.find(lines[1], "purchaseId=U1", 1, true))
		Expect.truthy(string.find(lines[1], "productId=424242", 1, true))
		Expect.truthy(string.find(lines[1], "decision=notProcessed", 1, true))
		Expect.truthy(string.find(lines[1], "reason=unknownProduct", 1, true))
		Expect.equal(profile.Wallet.Coins, 100)
	end,

	["handle: a granted attempt logs every structured field"] = function()
		local ctx, _profile, env = setup()
		local lines: { string } = {}
		local options = {
			log = function(line: string)
				table.insert(lines, line)
			end,
		}
		Expect.equal(
			(ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("L1", 9001), options)),
			"granted"
		)
		Expect.equal(
			(ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("L1", 9001), options)),
			"granted"
		)
		for _, key in
			{
				"purchaseId=L1",
				"productId=9001",
				"playerId=5",
				"coins=450",
				"profileLoaded=true",
				"saveOk=true",
				"decision=granted",
				"reason=nil",
			}
		do
			Expect.truthy(string.find(lines[1], key, 1, true), key)
		end
		Expect.truthy(string.find(lines[1], "duplicate=false grantApplied=true", 1, true))
		Expect.truthy(string.find(lines[2], "duplicate=true grantApplied=false", 1, true))
	end,

	["handle: an absent player is NotProcessedYet and a late receipt grants when they return"] = function()
		local ctx, _profile, env = setup()
		local decision, why = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("A1", 9001, 31))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "profileNotLoaded")
		Expect.equal(ctx.profiles.commits, 0)
		-- Late: the same receipt is re-delivered after they rejoined and their profile loaded.
		ctx.players.here[31] = true
		local later: any = ctx.profiles.add(31)
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("A1", 9001, 31))), "granted")
		Expect.equal(later.Wallet.Coins, 450)
		Expect.equal(ctx.analytics.count("purchase_granted"), 1)
	end,

	["handle: a profile still loading for a present player is waited for, then granted"] = function()
		local ctx, _profile, env = setup()
		ctx.players.here[40] = true
		local slept = 0
		local options = {
			sleep = function(seconds: number)
				slept += seconds
				if slept >= 2 then
					ctx.profiles.add(40) -- the load finishes mid-wait
				end
			end,
		}
		local decision = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("W1", 9001, 40), options)
		Expect.equal(decision, "granted")
		Expect.equal(ctx.profiles.loaded[40].Wallet.Coins, 450)
		Expect.truthy(slept >= 2 and slept < ReceiptRouter.PROFILE_WAIT_SECONDS)
	end,

	["handle: a profile load that times out is NotProcessedYet after a bounded wait"] = function()
		local ctx, _profile, env = setup()
		ctx.players.here[41] = true
		local slept = 0
		local options = {
			waitSeconds = 3,
			sleep = function(seconds: number)
				slept += seconds
			end,
		}
		local decision, why =
			ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("W2", 9001, 41), options)
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "profileNotLoaded")
		Expect.equal(slept, 3)
		-- It loads afterwards: the re-delivery grants, exactly once.
		local profile: any = ctx.profiles.add(41)
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("W2", 9001, 41))), "granted")
		Expect.equal(profile.Wallet.Coins, 450)
	end,

	["handle: a read-only profile is never granted"] = function()
		local ctx, _profile, env = setup()
		local readOnly: any = ctx.profiles.add(9)
		ctx.profiles.readOnly[9] = true
		local decision, why = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("R1", 9001, 9))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "profileNotLoaded")
		Expect.equal(readOnly.Wallet.Coins, 0)
	end,

	["handle: a failed save is NotProcessedYet and the retry saves without paying twice"] = function()
		local ctx, profile, env = setup()
		ctx.profiles.commitFails = true
		local decision, why = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("S1", 9001))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "saveFailed")
		Expect.equal(ctx.push.last(5, ReceiptRouter.PUSH_COINS_GRANTED), nil, "no confirmation yet")
		Expect.equal(ctx.analytics.count("purchase_granted"), 0)
		ctx.profiles.commitFails = false
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("S1", 9001))), "granted")
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("S1", 9001))), "granted")
		Expect.equal(profile.Wallet.Coins, 550, "paid once")
	end,

	["handle: the same receipt after a reconnect (new session, same profile) pays once"] = function()
		local ctx, profile, env = setup()
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("C1", 9001))), "granted")
		-- The player leaves and rejoins: the same profile, a fresh server context around it.
		local again = Fakes.context({ profiles = ctx.profiles })
		again.players.here[5] = true
		Expect.equal((ReceiptRouter.handle(again, env, PRODUCTS, receipt("C1", 9001))), "granted")
		Expect.equal(profile.Wallet.Coins, 550)
		Expect.equal(again.analytics.count("purchase_granted"), 0, "a replay is not a new purchase")
	end,

	["handle: the same receipt after a simulated server restart pays once"] = function()
		local ctx, profile, env = setup()
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("X1", 9002))), "granted")
		-- A restart: only what was SAVED survives. A fresh router over the reloaded profile.
		local saved: any = ProfileMigrations.load(profile).profile
		local restarted = Fakes.context()
		restarted.profiles.loaded[5] = saved
		Expect.equal(
			(ReceiptRouter.handle(restarted, env, PRODUCTS, receipt("X1", 9002))),
			"granted"
		)
		Expect.equal(saved.Wallet.Coins, 8100)
		Expect.equal(restarted.profiles.commits, 1, "the replay re-saved")
	end,

	["handle: a prompt closed without a receipt grants nothing"] = function()
		local ctx, profile, env = setup()
		-- No receipt is ever delivered; a garbage delivery is refused without touching anything.
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, nil :: any)), "notProcessed")
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, {} :: any)), "notProcessed")
		Expect.equal(profile.Wallet.Coins, 100)
		Expect.equal(ctx.profiles.commits, 0)
		Expect.equal(#ctx.analytics.events, 0)
	end,

	["handle: a receipt before the shop UI is ready still grants; the failed push is ignored"] = function()
		local ctx, profile, env = setup()
		ctx.push.send = function()
			error("PlatformPush remote not ready")
		end
		local decision = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("E1", 9001))
		Expect.equal(decision, "granted")
		Expect.equal(profile.Wallet.Coins, 550)
		Expect.equal(ctx.profiles.commits, 1)
		Expect.equal(ctx.analytics.count("purchase_granted"), 1)
	end,

	["handle: an error thrown inside analytics cannot change the decision or lose the grant"] = function()
		local ctx, profile, env = setup()
		local lines: { string } = {}
		ctx.analytics.emit = function()
			error("analytics sink exploded")
		end
		local decision = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("E2", 9001), {
			log = function(line: string)
				table.insert(lines, line)
			end,
		})
		Expect.equal(decision, "granted")
		Expect.equal(profile.Wallet.Coins, 550)
		Expect.equal(ctx.profiles.commits, 1)
		Expect.truthy(profile.Store.Receipts["robux:E2"])
		Expect.equal(#lines, 2, "the decision line, then the follow-up failure")
		-- A re-delivery sends the confirmation (idempotent client side) and never pays again.
		ctx.analytics.emit = function() end
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("E2", 9001))), "granted")
		Expect.equal(profile.Wallet.Coins, 550)
		Expect.truthy(ctx.push.last(5, ReceiptRouter.PUSH_COINS_GRANTED))
	end,

	["handle: an error inside the decision path is NotProcessedYet, never thrown"] = function()
		local ctx, _profile, env = setup()
		ctx.profiles.get = function()
			error("profile bridge exploded")
		end
		local decision, why = ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("H1", 9001))
		Expect.equal(decision, "notProcessed")
		Expect.equal(why, "handlerError")
	end,

	["handle: two purchases close together are both granted once with the exact balance"] = function()
		local ctx, profile, env = setup()
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("T1", 9001))), "granted")
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("T2", 9001))), "granted")
		-- Roblox re-delivers both while the player is still buying.
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("T1", 9001))), "granted")
		Expect.equal((ReceiptRouter.handle(ctx, env, PRODUCTS, receipt("T2", 9001))), "granted")
		Expect.equal(profile.Wallet.Coins, 100 + 450 + 450)
		Expect.equal(ctx.analytics.count("purchase_granted"), 2)
	end,
}
