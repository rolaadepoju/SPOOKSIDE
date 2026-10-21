--!strict
-- The Curiosity Shop v2, slice F (CRATES): the lineup counter (Curio Trunk, Monster Trunk, Paper &
-- Ink Parcel, Seasonal Parcel COMING SOON), each crate's own price, pool description and
-- eligibility, the Monster Trunk's monster picker and its honest disabled reasons, the odds slip
-- (disclosed BEFORE the confirm step, from the server's own odds), ONE Coin price per view, the OPEN
-- ticket in every state, the confirm card, the request id and the calm error words, the restricted
-- and empty-pool counters, and the layout on every test device. The catalog is built exactly as
-- StoreHandlers.catalog builds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local Crate = require(Shared.Meta.Crate)
local CrateRevealView = require(Shared.UX.CrateRevealView)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ShopCrateView = require(Shared.UX.ShopCrateView)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local UiLayout = require(Shared.UX.UiLayout)

local SHIPPED = LaunchCatalog.DEFAULT
local FINISHED = Fakes.finishedLaunchCatalog() -- every crate item finished: the Monster Trunk can open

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
local function catalogOf(
	profile: any,
	restricted: boolean?,
	catalog: LaunchCatalog.Catalog?
): { [string]: any }
	local source = catalog or SHIPPED
	local view: any = LaunchStore.view(profile, source)
	view.crates = {
		restricted = restricted == true,
		lineup = Crate.lineupView(Crate.factsFrom(profile), source, restricted == true),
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
	for _, crateType in { "curio", "parcel" } do
		for _, item in Crate.pools(facts, SHIPPED, { crateType = crateType }) do
			profile.Inventory.Cosmetics[item.id] = true
		end
	end
end

local function textOf(view: ShopCrateView.View): string
	local parts = ShopCrateView.allText(view)
	for _, line in ShopCrateView.summary(view) do
		table.insert(parts, line)
	end
	return table.concat(parts, "\n")
end

-- The state with `crateId` (and, for the Monster Trunk, a monster) picked on the CRATES counter.
local function pick(
	view: ShopSceneView.View,
	crateId: string,
	monsterId: string?
): ShopSceneView.State
	local st = ShopSceneView.selectItem(view, CRATES, crateId)
	if monsterId then
		st = ShopSceneView.selectMonster(view, st, monsterId)
	end
	return st
end

return {
	["without a lineup in the catalog the CRATES shelf is hidden (no dead tag)"] = function()
		local view = shopOf(nil)
		Expect.equal(ShopSceneView.category(view, "crates"), nil)
		Expect.falsy(view.crates.present)
		Expect.falsy(ShopSceneView.crateOn(view, CRATES))
		local noCrate = catalogOf(profileOf(1000, true))
		noCrate.crates = nil
		Expect.equal(ShopSceneView.category(shopOf(noCrate), "crates"), nil)
	end,

	["the CRATES tag goes live with the lineup: the Curio Trunk first, the slip names it and never a price"] = function()
		local catalog = catalogOf(profileOf(1000, true))
		local view = shopOf(catalog)
		local category = ShopSceneView.category(view, "crates") :: ShopSceneView.Category
		Expect.equal(category.state, "live")
		Expect.truthy(ShopSceneView.crateOn(view, CRATES))
		Expect.falsy(ShopSceneView.crateOn(view, ShopSceneView.initial()))
		Expect.equal(ShopSceneView.crateId(view, CRATES), "curio")
		local crate = ShopSceneView.crateView(view, CRATES)
		Expect.truthy(crate.canOpen)
		Expect.truthy(crate.pool > 0)
		Expect.equal(crate.price, 300)
		local slip = ShopSceneView.slip(view, CRATES, nil) :: ShopSceneView.Slip
		Expect.equal(slip.name, "THE CURIO TRUNK")
		Expect.equal(slip.kicker, "CRATE")
		Expect.falsy(slip.coinsText)
		Expect.falsy(string.find(slip.line, "300"))
		-- the crate's own model stands on the stage; no cosmetic sign over it
		local hero = ShopSceneView.hero(view, CRATES)
		Expect.equal(hero.kind, "crate")
		Expect.equal(hero.crateType, "curio")
		Expect.equal(hero.framing, "stage")
		Expect.falsy(ShopSceneView.sign(view, CRATES))
	end,

	["the lineup is one product each: name, price, pool description, eligibility"] = function()
		local view = shopOf(catalogOf(profileOf(1000, true), nil, FINISHED))
		local rows = ShopSceneView.rows(view, CRATES)
		local tags = {}
		for _, row in rows do
			table.insert(tags, row.name)
		end
		Expect.deepEqual(
			tags,
			{ "Curio Trunk", "Monster Trunk", "Paper & Ink Parcel", "Seasonal Parcel" }
		)
		Expect.equal(rows[4].quiet, true, "the unsold crate reads quieter")
		local expect = {
			curio = { price = 300, name = "THE CURIO TRUNK", model = "curio" },
			monster = { price = 350, name = "THE MONSTER TRUNK", model = "monster" },
			parcel = { price = 200, name = "THE PAPER & INK PARCEL", model = "parcel" },
		}
		for id, e in expect do
			local st = pick(view, id)
			local crate = ShopSceneView.crateView(view, st)
			Expect.equal(crate.crateType, id)
			Expect.equal(crate.price, e.price, id)
			Expect.equal(crate.crateName, e.name, id)
			Expect.truthy(#crate.poolLine > 20, id .. " says what it holds")
			Expect.equal(ShopSceneView.hero(view, st).crateType, e.model, id)
			-- one calm slip each, naming the crate, never a price
			local slip = ShopSceneView.slip(view, st, nil) :: ShopSceneView.Slip
			Expect.equal(slip.name, e.name)
			Expect.falsy(string.find(slip.line, tostring(e.price)))
		end
		-- the "possible items" preview: what can come out, by kind
		local curio = ShopSceneView.crateView(view, pick(view, "curio"))
		Expect.truthy(string.find(curio.kindsLine :: string, "titles", 1, true))
		Expect.truthy(string.find(curio.kindsLine :: string, "badges", 1, true))
		Expect.falsy(
			string.find(curio.kindsLine :: string, "nameplate", 1, true),
			"not a Curio kind"
		)
		local parcel = ShopSceneView.crateView(view, pick(view, "parcel"))
		Expect.truthy(string.find(parcel.kindsLine :: string, "nameplates", 1, true))
		Expect.truthy(string.find(parcel.kindsLine :: string, "banners", 1, true))
		for _, row in parcel.rows do
			Expect.truthy(row.kindLabel ~= nil, row.id .. " names its kind")
		end
	end,

	["the Seasonal Parcel is COMING SOON: a stamp, no price, no ticket, no odds"] = function()
		local view = shopOf(catalogOf(profileOf(1000, true)))
		local st = pick(view, "seasonal")
		local crate = ShopSceneView.crateView(view, st)
		Expect.truthy(crate.soon)
		Expect.falsy(crate.canOpen)
		Expect.equal(crate.reason, "COMING_SOON")
		Expect.equal(ShopCrateView.ticket(crate, ShopCrateView.idle()), nil)
		Expect.equal(ShopCrateView.priceCount(crate, ShopCrateView.idle()), 0)
		Expect.equal(#crate.rows, 0)
		local slip = ShopSceneView.slip(view, st, nil) :: ShopSceneView.Slip
		Expect.equal(slip.stamp, "COMING SOON")
		Expect.truthy(string.find(slip.line, "Coming soon", 1, true))
		-- its model still stands on the stage
		Expect.equal(ShopSceneView.hero(view, st).crateType, "seasonal")
		Expect.equal(ShopCrateView.oddsSlip(crate).lines[1], crate.reasonLine)
	end,

	["Monster Trunk: the picker lists the OWNED monsters with an honest state; each opens on the shipped catalog"] = function()
		local profile = profileOf(1000, true)
		local view = shopOf(catalogOf(profile))
		local st = pick(view, "monster")
		local choices = ShopSceneView.monsterChoices(view, st)
		Expect.equal(#choices, 5, "the four plus the Vampire, owned only")
		for _, choice in choices do
			Expect.truthy(choice.canOpen, choice.id)
		end
		local crate = ShopSceneView.crateView(view, st)
		Expect.truthy(crate.canOpen)
		Expect.equal(crate.pool, 5) -- skin, emote, social idle, READY, result pose
		Expect.equal(crate.price, 350)
		Expect.truthy(ShopCrateView.ticket(crate, ShopCrateView.idle()))
		-- Depleted on purpose: three of the Werewolf's five owned leaves two, under the minimum; the
		-- player is told why and pointed to the shelves.
		for _, id in { "werewolf_idle_coin", "werewolf_ready_coin", "werewolf_pose_coin" } do
			profile.Inventory.Cosmetics[id] = true
		end
		local after = shopOf(catalogOf(profile))
		local wst = ShopSceneView.selectMonster(after, pick(after, "monster"), "werewolf")
		local wcrate = ShopSceneView.crateView(after, wst)
		Expect.falsy(wcrate.canOpen)
		Expect.equal(wcrate.reason, "POOL_TOO_SMALL")
		Expect.truthy(string.find(wcrate.reasonLine :: string, "needs at least 3", 1, true))
		Expect.truthy(string.find(wcrate.reasonLine :: string, "Buy them directly", 1, true))
		Expect.equal(ShopCrateView.ticket(wcrate, ShopCrateView.idle()), nil)
		-- the other crates have no picker
		Expect.equal(#ShopSceneView.monsterChoices(view, pick(view, "curio")), 0)
	end,

	["Monster Trunk: a player who owns no monster is told so, not asked to pick from an empty row"] = function()
		local profile: any = profileOf(1000, false)
		profile.Inventory.Monsters = {}
		local view = shopOf(catalogOf(profile))
		local st = pick(view, "monster")
		Expect.equal(#ShopSceneView.monsterChoices(view, st), 0)
		local crate = ShopSceneView.crateView(view, st)
		Expect.falsy(crate.canOpen)
		Expect.equal(crate.reason, "NO_MONSTERS")
		Expect.equal(ShopCrateView.summary(crate)[1], ShopCrateView.NO_MONSTER_LINE)
		Expect.equal(ShopCrateView.ticket(crate, ShopCrateView.idle()), nil)
	end,

	["Monster Trunk: with a pool at the minimum it opens for the chosen monster and the request names it"] = function()
		local profile = profileOf(1000, false)
		-- the Werewolf's three Collection clips owned: its trunk is down to two (skin, emote)
		for _, id in { "werewolf_idle_coin", "werewolf_ready_coin", "werewolf_pose_coin" } do
			profile.Inventory.Cosmetics[id] = true
		end
		local view = shopOf(catalogOf(profile, nil, FINISHED))
		local st = pick(view, "monster")
		-- the first usable monster is preselected (the Witch: six items)
		Expect.equal(ShopSceneView.crateMonster(view, st), "witch")
		local crate = ShopSceneView.crateView(view, st)
		Expect.truthy(crate.canOpen)
		Expect.equal(crate.monsterId, "witch")
		Expect.equal(crate.monsterName, "Witch")
		Expect.equal(crate.pool, 6)
		Expect.equal(crate.price, 350)
		local slip = ShopSceneView.slip(view, st, nil) :: ShopSceneView.Slip
		Expect.truthy(string.find(slip.line, "For Witch", 1, true))
		Expect.deepEqual(
			ShopCrateView.request(crate),
			{ crateType = "monster", monsterId = "witch" }
		)
		Expect.equal(
			ShopCrateView.confirm(crate).title,
			"Open the trunk for Witch?",
			"the monster is clearly shown on the confirm card"
		)
		-- another monster: a different pool, a different snapshot, an honest disabled state
		local werewolf = ShopSceneView.selectMonster(view, st, "werewolf")
		local wcrate = ShopSceneView.crateView(view, werewolf)
		Expect.equal(wcrate.monsterId, "werewolf")
		Expect.falsy(wcrate.canOpen)
		Expect.equal(wcrate.reason, "POOL_TOO_SMALL")
		Expect.truthy(wcrate.snapshot ~= crate.snapshot)
		Expect.truthy(string.find(wcrate.reasonLine :: string, "Werewolf has only 2", 1, true))
		-- a monster the player does not own cannot be picked
		Expect.equal(ShopSceneView.selectMonster(view, st, "vampire"), st)
		-- the pending request id is kept per crate AND monster
		local pending = { itemId = ShopCrateView.pendingKey(crate), requestId = "shop-aaa" }
		Expect.equal(ShopCrateView.requestFor(pending, "shop-bbb", crate), "shop-aaa")
		Expect.equal(ShopCrateView.requestFor(pending, "shop-bbb", wcrate), "shop-bbb")
		Expect.equal(
			ShopCrateView.requestFor(
				pending,
				"shop-bbb",
				ShopSceneView.crateView(view, pick(view, "curio"))
			),
			"shop-bbb"
		)
	end,

	["the odds slip discloses the pool, the skipped, equal chance, the version and every item (each crate)"] = function()
		for _, crateId in { "curio", "parcel" } do
			local profile = profileOf(1000, true)
			local catalog = catalogOf(profile)
			local view = shopOf(catalog)
			local crate = ShopSceneView.crateView(view, pick(view, crateId))
			local odds = Crate.odds(Crate.factsFrom(profile), SHIPPED, { crateType = crateId })
			Expect.equal(crate.pool, odds.pool)
			Expect.equal(crate.skipped, odds.skippedOwned)
			Expect.equal(crate.version, odds.manifestVersion)
			Expect.equal(crate.snapshot, odds.snapshot)
			local slip = ShopCrateView.oddsSlip(crate)
			local text = table.concat(slip.lines, "\n")
			Expect.truthy(string.find(text, tostring(odds.pool) .. " item", 1, true))
			Expect.truthy(string.find(text, "equally likely", 1, true))
			Expect.truthy(string.find(text, "already own are skipped", 1, true))
			Expect.truthy(
				string.find(text, "Odds list v" .. tostring(odds.manifestVersion), 1, true)
			)
			Expect.equal(#slip.rows, #odds.entries)
			local total = 0
			for index, row in slip.rows do
				Expect.equal(row.id, odds.entries[index].id)
				Expect.equal(row.bps, odds.entries[index].bps)
				Expect.truthy(string.find(row.percentText, "%.%d+%%$") ~= nil, row.percentText)
				Expect.truthy(
					row.name ~= ShopCrateView.UNKNOWN_ITEM,
					row.id .. " has a catalog name"
				)
				total += row.bps
			end
			Expect.equal(total, 10000)
		end
	end,

	["owned items are named as skipped and shrink the pool"] = function()
		local fresh = ShopCrateView.build(catalogOf(profileOf(1000, true)))
		local profile = profileOf(1000, true)
		local facts = Crate.factsFrom(profile)
		local unowned = Crate.pools(facts, SHIPPED, { crateType = "curio" })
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

	["ONE Coin price per view: the ticket's, never the slip's or the odds' (each crate its own)"] = function()
		local idle = ShopCrateView.idle()
		for crateId, price in { curio = "300", parcel = "200" } do
			local view = ShopCrateView.build(catalogOf(profileOf(1000, true)), crateId)
			Expect.equal(ShopCrateView.priceCount(view, idle), 1)
			local ticket = ShopCrateView.ticket(view, idle) :: ShopCrateView.Ticket
			Expect.equal(ticket.priceText, price)
			Expect.equal(ticket.label, "OPEN")
			Expect.truthy(ticket.enabled)
			local counter = table.concat(ShopCrateView.oddsSlip(view).lines, "\n")
				.. ShopCrateView.slip(view).line
			Expect.falsy(string.find(counter, price))
			Expect.falsy(string.find(counter, "Coin"))
			-- the confirm card restates it once, on its own layer
			local confirm = ShopCrateView.confirm(view)
			Expect.equal(confirm.priceText, price)
			Expect.falsy(string.find(table.concat(confirm.lines, "\n"), price))
		end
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
		-- the Parcel is cheaper: 250 Coins buy it, not the Curio Trunk
		local parcel = ShopCrateView.build(catalogOf(profileOf(250, true)), "parcel")
		Expect.truthy(parcel.affordable)
		Expect.falsy(ShopCrateView.build(catalogOf(profileOf(250, true)), "curio").affordable)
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
		local crate = ShopSceneView.crateView(view, CRATES)
		Expect.equal(crate.pool, 0)
		Expect.truthy(crate.skipped > 0)
		Expect.falsy(crate.canOpen)
		Expect.equal(crate.reason, "NOTHING_TO_ROLL")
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
		local crate = ShopSceneView.crateView(view, CRATES)
		Expect.truthy(crate.restricted)
		Expect.falsy(crate.live)
		Expect.falsy(crate.canOpen)
		Expect.equal(#crate.rows, 0)
		Expect.equal(ShopCrateView.ticket(crate, ShopCrateView.idle()), nil)
		for _, id in { "curio", "monster", "parcel" } do
			local other = ShopSceneView.crateView(view, pick(view, id))
			Expect.falsy(other.canOpen, id)
		end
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
				"CRATE_UNAVAILABLE",
				"NOT_FOR_SALE",
				"MONSTER_NOT_OWNED",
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
		local views = {}
		for _, catalog in
			{
				catalogOf(profileOf(1000, true)),
				catalogOf(profileOf(50, true)),
				catalogOf(profileOf(1000, true), true),
				catalogOf(profileOf(1000, false), nil, FINISHED),
			}
		do
			for _, crateId in { "curio", "monster", "parcel", "seasonal" } do
				table.insert(views, ShopCrateView.build(catalog, crateId))
			end
		end
		table.insert(
			views,
			ShopCrateView.build(
				catalogOf(profileOf(1000, false), nil, FINISHED),
				"monster",
				"witch"
			)
		)
		for _, view in views do
			local text = string.lower(textOf(view))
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

	["the counter and the confirm card hold on every test device and UI size (with the picker row)"] = function()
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
				Expect.truthy(l.picker.w >= 100, device.name .. " picker has room")
			end
		end
	end,
}
