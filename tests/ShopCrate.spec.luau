--!strict
-- The Curiosity Shop v2, slice F (CRATES): the odds slip (disclosed BEFORE the confirm step, from
-- the server's own odds), ONE Coin price per view, the OPEN ticket in every state, the confirm
-- card, the request id and the calm error words, the restricted and empty-pool counters, and the
-- layout on every test device. The catalog is built exactly as StoreHandlers.catalog builds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local Crate = require(Shared.Meta.Crate)
local CrateRevealView = require(Shared.UX.CrateRevealView)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ShopCrateView = require(Shared.UX.ShopCrateView)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local UiLayout = require(Shared.UX.UiLayout)

local CATALOG = LaunchCatalog.DEFAULT

local function profileOf(coins: number, vampire: boolean): any
	local profile: any = ProfileSchema.default()
	for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
		profile.Inventory.Monsters[id] = true
	end
	if vampire then
		profile.Inventory.Monsters.vampire = true
	end
	profile.Wallet.Coins = coins
	profile.Progression.Level = 5
	return profile
end

-- `store.catalog`'s answer, built the way StoreHandlers.catalog builds it.
local function catalogOf(profile: any, restricted: boolean?): { [string]: any }
	local view: any = LaunchStore.view(profile, CATALOG)
	local facts = Crate.factsFrom(profile)
	view.crate = {
		priceCoins = Crate.PRICE_COINS,
		restricted = restricted == true,
		canOpen = restricted ~= true and Crate.canOpen(facts, CATALOG),
		odds = if restricted == true then nil else Crate.odds(facts, CATALOG),
	}
	return view
end

local function shopOf(catalog: { [string]: any }?): ShopSceneView.View
	return ShopSceneView.build(
		{ store = { preview = true, coins = true }, profile = { coins = 1000 } },
		{ vampire = true, catalog = catalog }
	)
end

local CRATES: ShopSceneView.State = { category = "crates", pack = "POCKET" }

local function ownEverything(profile: any)
	local facts = Crate.factsFrom(profile)
	local unowned = Crate.pools(facts, CATALOG)
	for _, item in unowned do
		profile.Inventory.Cosmetics[item.id] = true
	end
end

local function textOf(view: ShopCrateView.View): string
	local parts = ShopCrateView.allText(view)
	for _, line in ShopCrateView.summary(view) do
		table.insert(parts, line)
	end
	return table.concat(parts, "\n")
end

return {
	["without a crate in the catalog the tag keeps its coming-soon sign"] = function()
		local view = shopOf(nil)
		local category = ShopSceneView.category(view, "crates") :: ShopSceneView.Category
		Expect.equal(category.state, "soon")
		Expect.falsy(view.crate.present)
		Expect.falsy(ShopSceneView.crateOn(view, CRATES))
		local noCrate = catalogOf(profileOf(1000, true))
		noCrate.crate = nil
		Expect.equal((ShopSceneView.category(shopOf(noCrate), "crates") :: any).state, "soon")
	end,

	["the CRATES tag goes live when the catalog reports the crate with a pool"] = function()
		local catalog = catalogOf(profileOf(1000, true))
		local view = shopOf(catalog)
		local category = ShopSceneView.category(view, "crates") :: ShopSceneView.Category
		Expect.equal(category.state, "live")
		Expect.truthy(view.crate.canOpen)
		Expect.truthy(view.crate.pool > 0)
		Expect.truthy(ShopSceneView.crateOn(view, CRATES))
		Expect.falsy(ShopSceneView.crateOn(view, ShopSceneView.initial()))
		-- the slip names the trunk with one calm line and never a price
		local slip = ShopSceneView.slip(view, CRATES, nil) :: ShopSceneView.Slip
		Expect.equal(slip.name, "The Wardrobe Trunk")
		Expect.equal(slip.kicker, "CRATE")
		Expect.falsy(slip.coinsText)
		Expect.falsy(string.find(slip.line, "300"))
		Expect.equal(ShopSceneView.hero(view, CRATES).kind, "none")
		Expect.falsy(ShopSceneView.sign(view, CRATES))
	end,

	["the odds slip discloses the pool, the skipped, equal chance, the version and every item"] = function()
		local profile = profileOf(1000, true)
		local catalog = catalogOf(profile)
		local view = ShopCrateView.build(catalog)
		local odds = Crate.odds(Crate.factsFrom(profile), CATALOG)
		Expect.equal(view.pool, odds.pool)
		Expect.equal(view.skipped, odds.skippedOwned)
		Expect.equal(view.version, odds.manifestVersion)
		local slip = ShopCrateView.oddsSlip(view)
		local text = table.concat(slip.lines, "\n")
		Expect.truthy(string.find(text, tostring(odds.pool) .. " item", 1, true))
		Expect.truthy(string.find(text, "equally likely", 1, true))
		Expect.truthy(string.find(text, "already own are skipped", 1, true))
		Expect.truthy(string.find(text, "Odds list v" .. tostring(odds.manifestVersion), 1, true))
		-- every item's own percentage, taken from the server's basis points
		Expect.equal(#slip.rows, #odds.entries)
		local total = 0
		for index, row in slip.rows do
			Expect.equal(row.id, odds.entries[index].id)
			Expect.equal(row.bps, odds.entries[index].bps)
			Expect.truthy(string.find(row.percentText, "%.%d+%%$") ~= nil, row.percentText)
			Expect.truthy(row.name ~= ShopCrateView.UNKNOWN_ITEM, row.id .. " has a catalog name")
			total += row.bps
		end
		Expect.equal(total, 10000)
	end,

	["owned items are named as skipped and shrink the pool"] = function()
		local fresh = ShopCrateView.build(catalogOf(profileOf(1000, true)))
		local profile = profileOf(1000, true)
		local facts = Crate.factsFrom(profile)
		local unowned = Crate.pools(facts, CATALOG)
		profile.Inventory.Cosmetics[unowned[1].id] = true
		local after = ShopCrateView.build(catalogOf(profile))
		Expect.equal(after.pool, fresh.pool - 1)
		Expect.equal(after.skipped, fresh.skipped + 1)
		Expect.truthy(
			string.find(table.concat(ShopCrateView.summary(after), "\n"), "left out", 1, true)
		)
		for _, row in after.rows do
			Expect.truthy(row.id ~= unowned[1].id, "an owned item is not in the odds list")
		end
	end,

	["percent text keeps at least one decimal and the exact digits"] = function()
		Expect.equal(ShopCrateView.percentText(1000), "10.0%")
		Expect.equal(ShopCrateView.percentText(833), "8.33%")
		Expect.equal(ShopCrateView.percentText(834), "8.34%")
		Expect.equal(ShopCrateView.percentText(2500), "25.0%")
		Expect.equal(ShopCrateView.percentText(10000), "100.0%")
		Expect.equal(ShopCrateView.percentText(5), "0.05%")
	end,

	["ONE Coin price per view: the ticket's, never the slip's or the odds'"] = function()
		local view = ShopCrateView.build(catalogOf(profileOf(1000, true)))
		local idle = ShopCrateView.idle()
		Expect.equal(ShopCrateView.priceCount(view, idle), 1)
		local ticket = ShopCrateView.ticket(view, idle) :: ShopCrateView.Ticket
		Expect.equal(ticket.priceText, "300")
		Expect.equal(ticket.label, "OPEN")
		Expect.truthy(ticket.enabled)
		local counter = table.concat(ShopCrateView.oddsSlip(view).lines, "\n")
			.. ShopCrateView.slip(view).line
		Expect.falsy(string.find(counter, "300"))
		Expect.falsy(string.find(counter, "Coin"))
		-- the confirm card restates it once, on its own layer
		local confirm = ShopCrateView.confirm(view)
		Expect.equal(confirm.priceText, "300")
		Expect.falsy(string.find(table.concat(confirm.lines, "\n"), "300"))
	end,

	["too few Coins: the price shows, OPEN is dimmed, one calm line"] = function()
		local view = ShopCrateView.build(catalogOf(profileOf(120, true)))
		Expect.falsy(view.affordable)
		local ticket = ShopCrateView.ticket(view, ShopCrateView.idle()) :: ShopCrateView.Ticket
		Expect.equal(ticket.state, "short")
		Expect.equal(ticket.priceText, "300")
		Expect.falsy(ticket.enabled)
		Expect.equal(ShopCrateView.slip(view).line, "Not enough Coins yet.")
		Expect.equal(ShopCrateView.priceCount(view, ShopCrateView.idle()), 1)
	end,

	["an opening in flight reads WAITING and cannot be pressed twice"] = function()
		local view = ShopCrateView.build(catalogOf(profileOf(1000, true)))
		local ticket = ShopCrateView.ticket(view, ShopCrateView.working()) :: ShopCrateView.Ticket
		Expect.equal(ticket.state, "busy")
		Expect.equal(ticket.label, "WAITING")
		Expect.falsy(ticket.enabled)
	end,

	["an empty pool: no ticket, no price, the calm line, the tag stays live"] = function()
		local profile = profileOf(1000, true)
		ownEverything(profile)
		local catalog = catalogOf(profile)
		local view = shopOf(catalog)
		local crate = view.crate
		Expect.equal(crate.pool, 0)
		Expect.truthy(crate.skipped > 0)
		Expect.falsy(crate.canOpen)
		Expect.equal((ShopSceneView.category(view, "crates") :: any).state, "live")
		Expect.equal(ShopCrateView.ticket(crate, ShopCrateView.idle()), nil)
		Expect.equal(ShopCrateView.priceCount(crate, ShopCrateView.idle()), 0)
		Expect.equal(ShopCrateView.slip(crate).line, CrateRevealView.NOTHING_LEFT)
		local slip = ShopCrateView.oddsSlip(crate)
		Expect.equal(#slip.rows, 0)
		Expect.equal(slip.lines[1], CrateRevealView.NOTHING_LEFT)
	end,

	["a restricted player sees no crate, no odds and no ticket, only a plain sign"] = function()
		local catalog = catalogOf(profileOf(1000, true), true)
		local view = shopOf(catalog)
		local crate = view.crate
		Expect.truthy(crate.restricted)
		Expect.falsy(crate.live)
		Expect.falsy(crate.canOpen)
		Expect.equal(#crate.rows, 0)
		Expect.equal(ShopCrateView.ticket(crate, ShopCrateView.idle()), nil)
		local category = ShopSceneView.category(view, "crates") :: ShopSceneView.Category
		Expect.equal(category.state, "closed")
		Expect.equal(category.signTitle, ShopCrateView.RESTRICTED_TITLE)
		Expect.truthy(string.find(category.signLine :: string, "bought directly", 1, true))
		Expect.falsy(ShopSceneView.crateOn(view, CRATES))
	end,

	["the pending request id is reused only for a SERVICE_UNAVAILABLE retry"] = function()
		local fresh = ShopCrateView.requestFor(nil, "shop-aaa")
		Expect.equal(fresh, "shop-aaa")
		local pending = { itemId = ShopCrateView.PENDING_KEY, requestId = fresh }
		Expect.equal(ShopCrateView.requestFor(pending, "shop-bbb"), "shop-aaa")
		Expect.truthy(ShopCrateView.keepPending("SERVICE_UNAVAILABLE"))
		Expect.falsy(ShopCrateView.keepPending("INSUFFICIENT_COINS"))
		Expect.falsy(ShopCrateView.keepPending(nil))
	end,

	["refusals are calm paper lines, never a code"] = function()
		for _, code in
			{
				"INSUFFICIENT_COINS",
				"NOTHING_TO_ROLL",
				"RANDOM_ITEMS_RESTRICTED",
				"FEATURE_DISABLED",
				"SERVICE_UNAVAILABLE",
				"REQUEST_INVALID",
				"SOMETHING_NEW",
			}
		do
			local text = ShopCrateView.errorText(code)
			Expect.truthy(#text > 0)
			Expect.falsy(string.find(text, "_", 1, true), code)
		end
		local failed = ShopCrateView.failed("INSUFFICIENT_COINS")
		Expect.equal(failed.phase, "failed")
		Expect.equal(failed.message, "Not enough Coins yet.")
	end,

	["the counter's words keep the crate rules: no casino, rarity or pressure language"] = function()
		for _, catalog in
			{
				catalogOf(profileOf(1000, true)),
				catalogOf(profileOf(50, true)),
				catalogOf(profileOf(1000, true), true),
			}
		do
			local text = string.lower(textOf(ShopCrateView.build(catalog)))
			for _, word in CrateRevealView.BANNED_COPY do
				Expect.falsy(string.find(text, "%f[%a]" .. word .. "%f[%A]"), word)
			end
			for _, word in { "rarity", "legendary", "epic", "pity", "streak", "limited", "hurry" } do
				Expect.falsy(string.find(text, "%f[%a]" .. word .. "%f[%A]"), word)
			end
		end
	end,

	["the confirm card restates the odds line and offers OPEN and NOT YET"] = function()
		local view = ShopCrateView.build(catalogOf(profileOf(1000, true)))
		local confirm = ShopCrateView.confirm(view)
		Expect.equal(confirm.open, "OPEN")
		Expect.equal(confirm.back, "NOT YET")
		Expect.deepEqual(confirm.lines, ShopCrateView.summary(view))
		Expect.truthy(string.find(table.concat(confirm.lines, "\n"), "equally likely", 1, true))
	end,

	["the counter and the confirm card hold on every test device and UI size"] = function()
		local view = shopOf(catalogOf(profileOf(1000, true)))
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local c = UiLayout.canvasFor(device, setting)
				local l = ShopSceneView.layout(c, view)
				for _, mode in { "crates", "crateConfirm" } do
					local problems = ShopSceneView.layoutProblems(c, l, mode :: any)
					Expect.deepEqual(
						problems,
						{},
						device.name
							.. " at "
							.. tostring(setting)
							.. " ("
							.. mode
							.. "): "
							.. table.concat(problems, "; ")
					)
				end
				Expect.truthy(
					l.odds.w >= 150 and l.odds.h >= 100,
					device.name .. " odds slip has room"
				)
			end
		end
	end,
}
