--!strict
-- The Coins tab of the Curiosity Shop (docs/architecture/LAUNCH_STORE.md): the dev-only switch
-- that turns the shop and receipts on, the server push that confirms a SAVED grant, the pack ids
-- coming from CoinPacks, the five tiles, and the purchase flow that never awards Coins from the
-- prompt result.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local CoinPackReceipts = require(Shared.Meta.CoinPackReceipts)
local CoinPacks = require(Shared.Economy.CoinPacks)
local CoinShopView = require(Shared.UX.CoinShopView)
local DevStoreSwitch = require(Server.Platform.DevStoreSwitch)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local LiveConfig = require(Shared.Flags.LiveConfig)
local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local ReceiptRouter = require(Server.Platform.ReceiptRouter)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local StoreView = require(Shared.UX.StoreView)
local UiLayout = require(Shared.UX.UiLayout)

local function request(name: string?, attribute: boolean, devStore: boolean?, studio: boolean?): any
	return {
		isStudio = studio == true,
		environmentName = name,
		environmentDevStore = devStore,
		attribute = attribute,
	}
end

-- A live config with the three store flags switched OFF (the live kill switch), the state the dev
-- switch exists to override.
local function darkConfig(): LiveConfig.Config
	return (
		LiveConfig.resolve({ storePreview = false, launchStore = false, launchReceipts = false })
	)
end

local function launchFlagsOn(config: LiveConfig.Config): boolean
	return config.flags.storePreview == true
		and config.flags.launchStore == true
		and config.flags.launchReceipts == true
end

local function receiptSetup()
	local ctx = Fakes.context()
	local profile: any = ctx.profiles.add(5, function(p)
		p.Wallet.Coins = 100
	end)
	local env: any = {
		products = {},
		isCosmetic = function()
			return false
		end,
	}
	return ctx, profile, env
end

local function hubState(coins: boolean, balance: number?): { [string]: any }
	return { store = { preview = true, coins = coins }, profile = { coins = balance } }
end

return {
	["the dev switch can never enable outside the private dev universe or an environment-less Studio"] = function()
		local config = darkConfig()
		-- Production, any other name, a live unconfigured universe: ignored, whatever is asked.
		for _, name in { "production", "staging", "" } do
			for _, studio in { true, false } do
				local result = DevStoreSwitch.apply(config, request(name, true, true, studio))
				Expect.equal(result, config, "untouched in " .. name)
				Expect.falsy(DevStoreSwitch.allowed(studio, name))
			end
		end
		Expect.equal(DevStoreSwitch.apply(config, request(nil, true, true, false)), config)
		Expect.falsy(DevStoreSwitch.enabled(request(nil, true, true, false)))
		-- Nothing asked for: off even where it is allowed.
		Expect.falsy(launchFlagsOn(DevStoreSwitch.apply(config, request("private-dev", false))))
		Expect.falsy(launchFlagsOn(DevStoreSwitch.apply(config, request(nil, false, nil, true))))
		-- The launch build's code defaults are ON (the live config is the kill switch).
		Expect.equal(FeatureFlags.DEFAULTS.launchStore, true)
		Expect.equal(FeatureFlags.DEFAULTS.launchReceipts, true)
		Expect.equal(FeatureFlags.DEFAULTS.storePreview, true)
	end,

	["the dev switch turns the three flags on in the private dev universe and in environment-less Studio"] = function()
		local config = darkConfig()
		Expect.truthy(
			launchFlagsOn(DevStoreSwitch.apply(config, request("private-dev", true, nil, false)))
		)
		Expect.truthy(
			launchFlagsOn(DevStoreSwitch.apply(config, request("private-dev", false, true, false)))
		)
		Expect.truthy(
			launchFlagsOn(DevStoreSwitch.apply(config, request(nil, true, nil, true))),
			"Studio with no environment"
		)
		-- Only the environment's own field never opens another environment.
		Expect.falsy(
			launchFlagsOn(DevStoreSwitch.apply(config, request("production", false, true, true)))
		)
		-- Other flags are left alone.
		local result = DevStoreSwitch.apply(config, request("private-dev", true))
		Expect.equal(result.flags.maintenance, config.flags.maintenance)
		Expect.equal(result.flags.battlePass, config.flags.battlePass)
	end,

	["the committed PlaceConfig keeps the table store off for players (internal tester only)"] = function()
		for gameId in PlaceConfig do
			local env = PlaceDirectory.environmentFor(PlaceConfig, gameId) :: any
			if env.devStore == true then
				Expect.equal(env.name, "private-dev", "devStore only on private-dev")
			end
		end
		local dev = PlaceDirectory.environmentFor(PlaceConfig, 10770745836) :: any
		Expect.equal(dev.devStore, false)
		-- The receipt bind reads the switched flags (PlatformSystem binds from server.live.flags).
		local on = DevStoreSwitch.apply(darkConfig(), request("private-dev", false, true))
		local launch = ReceiptRouter.launchProducts(on.flags)
		Expect.truthy(ReceiptRouter.shouldBind({ products = {} } :: any, launch))
		local off = darkConfig()
		Expect.falsy(
			ReceiptRouter.shouldBind(
				{ products = {} } :: any,
				ReceiptRouter.launchProducts(off.flags)
			)
		)
	end,

	["the Hub view offers the Coins tab only while launchStore AND launchReceipts are on"] = function()
		local cases = {
			{ flags = {}, coins = true }, -- the launch defaults (ON)
			{ flags = { launchStore = false, launchReceipts = false }, coins = false },
			{ flags = { storePreview = true, launchReceipts = false }, coins = false },
			{ flags = { storePreview = true, launchStore = false }, coins = false },
			{
				flags = { storePreview = true, launchStore = true, launchReceipts = true },
				coins = true,
			},
		}
		for index, case in cases do
			local hub = Fakes.platform({ role = "Hub", flags = case.flags })
			hub.join(1)
			local state = hub.request(1, "query.hub").data
			Expect.equal(state.store.coins, case.coins, "case " .. tostring(index))
			Expect.equal(CoinShopView.build(state).open, case.coins, "case " .. tostring(index))
		end
	end,

	["the push confirms a grant only after the save"] = function()
		local ctx, profile, env = receiptSetup()
		local products = CoinPackReceipts.productMap()
		local pocket = CoinPacks.BY_ID.POCKET
		local savedAtSend = -1
		local send = ctx.push.send
		ctx.push.send = function(userId: number, topic: string, data: any)
			savedAtSend = ctx.profiles.commits
			send(userId, topic, data)
		end
		local receipt: any = { PlayerId = 5, ProductId = pocket.productId, PurchaseId = "R1" }
		-- A failed save: not processed, nothing pushed.
		ctx.profiles.commitFails = true
		Expect.equal((ReceiptRouter.process(ctx, env, products, receipt)), "notProcessed")
		Expect.equal(#ctx.push.sent, 0, "no push before the save")
		-- The retry saves, then pushes once.
		ctx.profiles.commitFails = false
		Expect.equal((ReceiptRouter.process(ctx, env, products, receipt)), "granted")
		Expect.equal(#ctx.push.sent, 1)
		Expect.equal(savedAtSend, 1, "the push was sent after the commit")
		local push = ctx.push.last(5, "store.coinsGranted")
		Expect.equal(push.packId, "POCKET")
		Expect.equal(push.coins, pocket.coins)
		Expect.equal(push.balance, 100 + pocket.coins, "the saved balance")
		Expect.equal(ReceiptRouter.PUSH_COINS_GRANTED, "store.coinsGranted")
		Expect.equal(profile.Wallet.Coins, 100 + pocket.coins, "granted once")
	end,

	["a second identical receipt grants once and the client flow confirms once"] = function()
		local ctx, profile, env = receiptSetup()
		local products = CoinPackReceipts.productMap()
		local pocket = CoinPacks.BY_ID.POCKET
		local receipt: any = { PlayerId = 5, ProductId = pocket.productId, PurchaseId = "R1" }
		Expect.equal((ReceiptRouter.process(ctx, env, products, receipt)), "granted")
		Expect.equal((ReceiptRouter.process(ctx, env, products, receipt)), "granted")
		Expect.equal(profile.Wallet.Coins, 100 + pocket.coins, "Coins granted exactly once")
		-- A re-delivery pushes again, flagged as a replay; a client with nothing pending ignores it.
		local last = ctx.push.last(5, "store.coinsGranted")
		Expect.equal(last.replay, true)
		Expect.equal(last.balance, 100 + pocket.coins)
		local idle = CoinShopView.idle()
		Expect.equal(CoinShopView.granted(idle, last), idle)
		-- An unknown product pushes nothing.
		local before = #ctx.push.sent
		local unknown: any = { PlayerId = 5, ProductId = 123456, PurchaseId = "R2" }
		Expect.equal((ReceiptRouter.process(ctx, env, products, unknown)), "notProcessed")
		Expect.equal(#ctx.push.sent, before)
	end,

	["the five tiles come from CoinPacks with the right numbers and the computed labels"] = function()
		local tiles = CoinShopView.tiles()
		Expect.equal(#tiles, 5)
		Expect.equal(#CoinPacks.PACKS, 5)
		local expected = {
			POCKET = { 300, 49 },
			POUCH = { 650, 99 },
			STASH = { 1750, 249 },
			HAUL = { 3750, 499 },
			VAULT = { 8000, 999 },
		}
		for index, tile in tiles do
			local pack = CoinPacks.PACKS[index]
			Expect.equal(tile.id, pack.id, "CoinPacks order")
			Expect.equal(tile.coins, expected[tile.id][1], tile.id)
			Expect.equal(tile.robux, expected[tile.id][2], tile.id)
			Expect.equal(tile.coins, pack.coins)
			Expect.equal(tile.robux, pack.robux)
			Expect.equal(tile.productId, pack.productId, "the id is read from CoinPacks")
			Expect.truthy(tile.productId > 0)
			local label = if tile.id == "VAULT"
				then "Best value"
				elseif tile.id == "HAUL" then "Roster value"
				else nil
			Expect.equal(tile.note, label, tile.id)
		end
		Expect.equal(tiles[1].coinsText, "300 Coins")
		Expect.equal(tiles[5].coinsText, "8,000 Coins")
		Expect.equal(tiles[5].priceText, "999 Robux")
		Expect.equal(tiles[1].name, "Pocket")
		-- A made-up pack table proves ids are never hard-coded in the view.
		local fake = CoinShopView.tiles({
			{ id = "AAA", coins = 100, robux = 10, productId = 42 },
			{ id = "BBB", coins = 500, robux = 20, productId = 43 },
		})
		Expect.equal(fake[1].productId, 42)
		Expect.equal(fake[2].productId, 43)
		Expect.equal(fake[2].note, "Best value")
		Expect.equal(fake[1].note, nil)
	end,

	["the Coins tab is closed unless the server says store.coins"] = function()
		local closed = CoinShopView.build(hubState(false, 10))
		Expect.falsy(closed.open)
		Expect.equal(#closed.tiles, 0)
		Expect.falsy(CoinShopView.build(nil).open)
		local open = CoinShopView.build(hubState(true, 125))
		Expect.truthy(open.open)
		Expect.equal(open.balance, 125)
		Expect.equal(#open.tiles, 5)
		Expect.equal((CoinShopView.find(open, "HAUL") :: any).coins, 3750)
	end,

	["a finished prompt never awards Coins: it only waits for the receipt"] = function()
		local flow = CoinShopView.begin(CoinShopView.idle(), "POCKET", 100)
		Expect.equal(flow.phase, "prompting")
		Expect.falsy(CoinShopView.canBuy(flow), "no second purchase while one is in flight")
		Expect.equal(CoinShopView.begin(flow, "VAULT", 100), flow)
		local waiting = CoinShopView.promptFinished(flow, true)
		Expect.equal(waiting.phase, "waiting")
		Expect.equal(waiting.coins, nil, "nothing awarded or shown")
		Expect.truthy(string.find(waiting.message, "receipt", 1, true) ~= nil)
		-- The same balance does not confirm; only a higher published balance does.
		Expect.equal(CoinShopView.balanceSeen(waiting, 100), waiting)
		Expect.equal(CoinShopView.balanceSeen(waiting, 50), waiting)
		local done = CoinShopView.balanceSeen(waiting, 400)
		Expect.equal(done.phase, "confirmed")
		Expect.equal(done.coins, 300)
		Expect.truthy(CoinShopView.canBuy(done))
		-- A balance rise is not a confirmation before the player has paid (still prompting).
		Expect.equal(CoinShopView.balanceSeen(flow, 9999), flow)
	end,

	["the server push confirms the flow, even before the prompt result"] = function()
		local flow = CoinShopView.begin(CoinShopView.idle(), "POCKET", 100)
		local early = CoinShopView.granted(flow, { packId = "POCKET", coins = 300, balance = 400 })
		Expect.equal(early.phase, "confirmed")
		Expect.equal(early.message, "+300 Coins. Thank you.")
		-- The late prompt result does not undo it.
		Expect.equal(CoinShopView.promptFinished(early, true), early)
		-- A push for another pack, or garbage, changes nothing.
		Expect.equal(CoinShopView.granted(flow, { packId = "VAULT", coins = 8000 }), flow)
		Expect.equal(CoinShopView.granted(flow, "nope"), flow)
		local waiting = CoinShopView.promptFinished(flow, true)
		Expect.equal(
			CoinShopView.granted(waiting, { packId = "POCKET", coins = 300 }).phase,
			"confirmed"
		)
	end,

	["a cancelled or failed prompt changes nothing and speaks calmly"] = function()
		local flow = CoinShopView.begin(CoinShopView.idle(), "POUCH", 100)
		local cancelled = CoinShopView.promptFinished(flow, false)
		Expect.equal(cancelled.phase, "cancelled")
		Expect.equal(cancelled.coins, nil)
		Expect.equal(cancelled.baseline, nil)
		Expect.truthy(string.find(cancelled.message, "Nothing changed", 1, true) ~= nil)
		Expect.truthy(CoinShopView.canBuy(cancelled), "the player can try again")
		local failed = CoinShopView.promptFailed(flow)
		Expect.equal(failed.phase, "failed")
		Expect.equal(failed.coins, nil)
		Expect.truthy(string.find(failed.message, "Nothing changed", 1, true) ~= nil)
		Expect.truthy(CoinShopView.canBuy(failed))
		-- Nothing in flight: a stray prompt result is ignored.
		local idle = CoinShopView.idle()
		Expect.equal(CoinShopView.promptFinished(idle, true), idle)
		Expect.equal(CoinShopView.promptFailed(idle), idle)
	end,

	["the waiting words soften with time but the state stays waiting"] = function()
		local waiting =
			CoinShopView.promptFinished(CoinShopView.begin(CoinShopView.idle(), "POCKET", 1), true)
		Expect.equal(CoinShopView.words(waiting, 1), waiting.message)
		Expect.equal(
			CoinShopView.words(waiting, CoinShopView.SLOW_SECONDS),
			CoinShopView.MESSAGES.slow
		)
		Expect.equal(waiting.phase, "waiting")
	end,

	["the Coins page layout holds on every test device and UI size"] = function()
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local canvas = UiLayout.canvasFor(device, setting)
				local shop = StoreView.layout(canvas, true)
				local shopProblems = StoreView.layoutProblems(canvas, shop)
				Expect.deepEqual(
					shopProblems,
					{},
					device.name
						.. " at "
						.. tostring(setting)
						.. " (tabs): "
						.. table.concat(shopProblems, "; ")
				)
				Expect.truthy(shop.tabs ~= nil)
				local layout = CoinShopView.layout(canvas, shop.body)
				local problems = CoinShopView.layoutProblems(canvas, layout)
				Expect.deepEqual(
					problems,
					{},
					device.name
						.. " at "
						.. tostring(setting)
						.. ": "
						.. table.concat(problems, "; ")
				)
				-- Without the Coins tab the header is unchanged.
				Expect.equal(StoreView.layout(canvas).tabs, nil)
			end
		end
	end,

	["the controller contracts for the Coins tab are sound"] = function()
		local coins = SliceFocusMaps.get("STORE-02") :: any
		Expect.truthy(coins)
		Expect.equal(coins.initialFocus, "packs")
		Expect.truthy(coins.nodes.packs.group)
		Expect.equal(coins.back.kind, "close")
		local looks = SliceFocusMaps.get("STORE-01") :: any
		Expect.equal(looks.nodes.coinsTab.left, "looksTab")
		Expect.deepEqual(SliceFocusMaps.problems(), {})
	end,
}
