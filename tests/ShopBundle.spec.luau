--!strict
-- The BUNDLES shelf (UX/ShopBundleView): nothing fabricated. No bundle data is "No bundles on sale
-- yet"; a bundle shows exactly what the catalog says; a saving only when the server gives the
-- separate total; a Robux BUY only with a product; owned pieces named, never repriced.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local ShopBundleView = require(Shared.UX.ShopBundleView)
local ShopSceneView = require(Shared.UX.ShopSceneView)

local function bundle(over: { [string]: any }?): { [string]: any }
	local base: { [string]: any } = {
		id = "bundle_moonlit",
		name = "Moonlit Set",
		items = {
			{ id = "moonlit_vampire_skin", name = "Moonlit Vampire", owned = false },
			{ id = "moonlit_nameplate", name = "Moonlit Tag", owned = false },
			{ id = "moonlit_frame", name = "Moonlit Frame", owned = false },
		},
		robuxPrice = 299,
		productId = 7001, -- TEST ONLY
		canBuy = true,
	}
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

local function viewWith(bundles: { any }?): ShopSceneView.View
	local catalog: { [string]: any } = { items = {}, monsters = {}, coins = 100 }
	if bundles then
		catalog.bundles = bundles
	end
	return ShopSceneView.build(
		{ store = { preview = true, coins = true }, profile = { coins = 100 } },
		{ catalog = catalog }
	)
end

return {
	["no bundle data: the shelf is the honest sign and nothing is invented"] = function()
		local none = ShopBundleView.build(nil)
		Expect.equal(#none.bundles, 0)
		Expect.falsy(none.live)
		Expect.equal(#ShopBundleView.build({ items = {} }).bundles, 0)
		Expect.equal(#ShopBundleView.build({ bundles = {} }).bundles, 0)
		local view = viewWith(nil)
		local category = ShopSceneView.category(view, "bundles") :: ShopSceneView.Category
		Expect.equal(category.state, "closed")
		Expect.equal(category.signTitle, ShopBundleView.NONE_TITLE)
		Expect.equal(ShopBundleView.NONE_TITLE, "No bundles on sale yet")
	end,

	["malformed bundle rows are dropped whole"] = function()
		local view = ShopBundleView.build({
			bundles = {
				"nope",
				bundle({ id = 5 }),
				bundle({ name = 5 }),
				bundle({ robuxPrice = 0 }),
				bundle({ robuxPrice = "299" }),
				bundle({ items = {} }),
				bundle({ items = "none" }),
				bundle({ id = "ok" }),
			},
		})
		Expect.equal(#view.bundles, 1)
		Expect.equal(view.bundles[1].id, "ok")
	end,

	["a bundle shelf lists the bundles; a saving shows ONLY with the separate total"] = function()
		local view = viewWith({ bundle() })
		local category = ShopSceneView.category(view, "bundles") :: ShopSceneView.Category
		Expect.equal(category.state, "live")
		Expect.equal(category.signTitle, nil)
		local st: ShopSceneView.State = { category = "bundles", pack = "STASH" }
		local open = ShopSceneView.bundle(view, st) :: ShopBundleView.Bundle
		Expect.equal(open.id, "bundle_moonlit")
		local rows = ShopSceneView.rows(view, st)
		Expect.equal(#rows, 1)
		Expect.equal(rows[1].name, "Moonlit Set")
		local slip = ShopSceneView.slip(view, st) :: ShopSceneView.Slip
		Expect.equal(slip.kicker, "BUNDLE")
		Expect.equal(slip.name, "Moonlit Set")
		Expect.truthy(string.find(slip.line, "Moonlit Vampire", 1, true) ~= nil)
		Expect.falsy(string.find(slip.line, "Saves", 1, true), "no separateTotal: no saving")
		Expect.falsy(string.find(slip.line, "299", 1, true), "the price is the ticket's alone")
		-- With the server's separate total the saving is stated, from the numbers only.
		local priced = ShopBundleView.build({ bundles = { bundle({ separateTotal = 449 }) } })
		Expect.equal(priced.bundles[1].saving, 150)
		Expect.truthy(
			string.find(ShopBundleView.slip(priced.bundles[1]).line, "Saves 150 Robux", 1, true)
				~= nil
		)
		-- A separate total at or below the price is no saving, whatever it says.
		for _, total in { 299, 100 } do
			local flat = ShopBundleView.build({ bundles = { bundle({ separateTotal = total }) } })
			Expect.equal(flat.bundles[1].saving, nil)
			Expect.falsy(string.find(ShopBundleView.slip(flat.bundles[1]).line, "Saves", 1, true))
		end
	end,

	["a bundle is a Robux BUY only with a product; no product is Coming soon; owned has no ticket"] = function()
		local sellable = ShopBundleView.build({ bundles = { bundle() } }).bundles[1]
		local ticket = ShopBundleView.ticket(sellable, false) :: any
		Expect.equal(ticket.action, "robuxBuy")
		Expect.equal(ticket.currency, "robux")
		Expect.equal(ticket.priceText, "299")
		Expect.truthy(ticket.enabled)
		Expect.falsy((ShopBundleView.ticket(sellable, true) :: any).enabled)
		Expect.equal(ShopBundleView.offer(sellable).productId, 7001)
		-- No Developer Product in this universe: never a buy.
		local noProduct =
			ShopBundleView.build({ bundles = { bundle({ productId = 0 }) } }).bundles[1]
		Expect.equal(ShopBundleView.ticket(noProduct, false), nil)
		Expect.truthy(
			string.find(ShopBundleView.slip(noProduct).line, "Coming soon", 1, true) ~= nil
		)
		-- Every piece owned: OWNED, no ticket, no product offered to buy again.
		local all = bundle()
		for _, piece in all.items do
			piece.owned = true
		end
		local owned = ShopBundleView.build({ bundles = { all } }).bundles[1]
		Expect.truthy(owned.owned)
		Expect.equal(owned.productId, 0)
		Expect.equal(ShopBundleView.ticket(owned, false), nil)
		Expect.equal(ShopBundleView.slip(owned).stamp, "OWNED")
	end,

	["a partly owned bundle says so and never reprices"] = function()
		local part = bundle()
		part.items[1].owned = true
		local result = ShopBundleView.build({ bundles = { part } }).bundles[1]
		Expect.truthy(result.partiallyOwned)
		Expect.falsy(result.owned)
		Expect.equal(result.robuxPrice, 299)
		local slip = ShopBundleView.slip(result)
		Expect.truthy(string.find(slip.line, "You own 1 of 3", 1, true) ~= nil, slip.line)
		Expect.truthy(string.find(slip.line, "Moonlit Vampire (owned)", 1, true) ~= nil, slip.line)
		Expect.equal((ShopBundleView.ticket(result, false) :: any).priceText, "299")
	end,

	["BUY needs the server's canBuy AND a product; a partly owned bundle points to the pieces"] = function()
		-- Without canBuy there is no BUY, whatever the product id says.
		local unsure = ShopBundleView.build({ bundles = { bundle({ canBuy = false }) } }).bundles[1]
		Expect.equal(unsure.productId, 0)
		Expect.equal(ShopBundleView.ticket(unsure, false), nil)
		local missing = bundle()
		missing.canBuy = nil
		Expect.equal(
			ShopBundleView.ticket(ShopBundleView.build({ bundles = { missing } }).bundles[1], false),
			nil
		)
		-- Partly owned (the server answers canBuy false, PARTLY_OWNED): owned pieces named, the
		-- remaining pieces listed, no BUY, no refund or credit wording.
		local part = bundle({ canBuy = false, reason = "PARTLY_OWNED" })
		part.items[2].owned = true
		local result = ShopBundleView.build({ bundles = { part } }).bundles[1]
		Expect.truthy(result.partiallyOwned)
		Expect.equal(ShopBundleView.ticket(result, false), nil)
		local remaining = ShopBundleView.remaining(result)
		Expect.equal(#remaining, 2)
		Expect.equal(remaining[1].id, "moonlit_vampire_skin")
		local slip = ShopBundleView.slip(result)
		Expect.truthy(string.find(slip.line, "Moonlit Tag (owned)", 1, true) ~= nil, slip.line)
		Expect.truthy(
			string.find(slip.line, "Buy the remaining pieces separately.", 1, true) ~= nil
		)
		Expect.falsy(string.find(slip.line, "Coming soon", 1, true))
		for _, banned in { "refund", "credit", "discount", "deduct" } do
			Expect.falsy(string.find(string.lower(slip.line), banned, 1, true), banned)
		end
		Expect.equal(
			#ShopBundleView.remaining(ShopBundleView.build({ bundles = { bundle() } }).bundles[1]),
			0
		)
	end,

	["SHOP THE REMAINING PIECES leads to a missing piece's shelf only when one is on a shelf"] = function()
		local part = bundle({ canBuy = false, reason = "PARTLY_OWNED" })
		part.items[1].owned = true
		local catalog: { [string]: any } = {
			items = {},
			monsters = {},
			coins = 100,
			bundles = { part },
		}
		local view = ShopSceneView.build(
			{ store = { preview = true, coins = true }, profile = { coins = 100 } },
			{ catalog = catalog }
		)
		local st: ShopSceneView.State = { category = "bundles", pack = "STASH" }
		-- The pieces are not on any shelf here: no button, never a dead link.
		Expect.equal(ShopSceneView.piecesState(view, st), nil)
		Expect.equal(ShopSceneView.directState(view, st), nil)
	end,

	["choosing a bundle moves the selection; no discount, scarcity or timer copy exists"] = function()
		local second = bundle({ id = "bundle_two", name = "Two" })
		local view = viewWith({ bundle(), second })
		local st: ShopSceneView.State = { category = "bundles", pack = "STASH" }
		local next = ShopSceneView.selectItem(view, st, "bundle_two")
		Expect.equal((ShopSceneView.bundle(view, next) :: any).id, "bundle_two")
		Expect.equal(ShopSceneView.selectItem(view, st, "nope"), st)
		local words = {}
		for _, b in view.bundles.bundles do
			local slip = ShopBundleView.slip(b)
			table.insert(words, string.lower(slip.kicker .. " " .. slip.name .. " " .. slip.line))
		end
		table.insert(words, string.lower(ShopBundleView.NONE_TITLE .. ShopBundleView.NONE_LINE))
		local text = table.concat(words, "\n")
		for _, banned in
			{ "limited", "hurry", "% off", "discount", "last chance", "ends", "only today" }
		do
			Expect.falsy(string.find(text, banned, 1, true), banned)
		end
	end,

	["the value line claims a saving only from the server's separate total"] = function()
		local plain = ShopBundleView.build({ bundles = { bundle() } }).bundles[1]
		Expect.equal(ShopBundleView.valueLine(plain), nil, "no separateTotal: no claim")
		local priced = ShopBundleView.build({ bundles = { bundle({ separateTotal = 449 }) } })
		Expect.equal(ShopBundleView.valueLine(priced.bundles[1]), "Saves 150 Robux.")
		for _, total in { 299, 100, 0, -5 } do
			local flat = ShopBundleView.build({ bundles = { bundle({ separateTotal = total }) } })
			Expect.equal(ShopBundleView.valueLine(flat.bundles[1]), nil, tostring(total))
		end
		local all = bundle({ separateTotal = 449 })
		for _, piece in all.items do
			piece.owned = true
		end
		local owned = ShopBundleView.build({ bundles = { all } }).bundles[1]
		Expect.equal(ShopBundleView.valueLine(owned), nil, "an owned bundle claims nothing")
	end,

	["the real launch bundles claim no saving the catalog does not compute"] = function()
		local function owns(): boolean
			return false
		end
		for _, def in BundleCatalog.BUNDLES do
			local offer = BundleCatalog.offer(def, owns, 7001)
			local view = ShopBundleView.build({ bundles = { offer } })
			local line = ShopBundleView.valueLine(view.bundles[1])
			Expect.equal(line == nil, offer.separateTotal == nil, def.id)
		end
	end,

	["a bundle's pieces reach the showcase with the server's names and owned flags"] = function()
		local def = BundleCatalog.get("vampire_spotlight") :: BundleCatalog.Bundle
		local function owns(id: string): boolean
			return id == "vampire_emote_coin"
		end
		local view = ShopBundleView.build({ bundles = { BundleCatalog.offer(def, owns, 7001) } })
		local pieces = ShopBundleView.displayPieces(view.bundles[1], function(id: string)
			return LaunchCatalog.DEFAULT.byId[id] :: any
		end)
		Expect.equal(#pieces, #def.items)
		Expect.equal(#pieces, 5, "skin, emote, title, frame and seal")
		Expect.equal(pieces[1].kind, "skin")
		Expect.equal(pieces[1].monsterId, "vampire")
		Expect.truthy(pieces[1].premium)
		Expect.truthy(pieces[2].owned)
		Expect.falsy(pieces[1].owned)
		Expect.equal(pieces[3].kind, "title")
		Expect.equal(pieces[3].styleKey, "whisper")
		-- An item the catalog does not know is a plain card with the server's name.
		local unknown = ShopBundleView.displayPieces(view.bundles[1], function()
			return nil
		end)
		Expect.equal(unknown[1].kind, "other")
		Expect.equal(unknown[1].name, view.bundles[1].items[1].name)
	end,

	["the value breakdown names how each piece is otherwise sold and claims no saving it cannot prove"] = function()
		local lookup = function(id: string): any
			return LaunchCatalog.DEFAULT.byId[id]
		end
		local spotlight = BundleCatalog.get("vampire_spotlight") :: BundleCatalog.Bundle
		local view = ShopBundleView.build({
			bundles = {
				BundleCatalog.offer(spotlight, function(id: string)
					return id == "vampire_emote_coin"
				end, 7001),
			},
		})
		local sheet = ShopBundleView.breakdown(view.bundles[1], lookup)
		Expect.equal(sheet.count, 5)
		Expect.equal(sheet.countLine, "5 pieces, 1 owned")
		Expect.equal(sheet.rows[1].how, "149 Robux alone")
		Expect.equal(sheet.rows[2].how, "200 Coins alone")
		Expect.truthy(sheet.rows[3].exclusive)
		Expect.equal(sheet.rows[3].how, "Only in this bundle")
		Expect.equal(sheet.exclusiveCount, 3)
		Expect.equal(sheet.valueLine, "Some pieces are also sold apart. No saving is claimed.")
		-- every piece exclusive: said plainly, still no discount
		local candle = BundleCatalog.get("candlelight_patron") :: BundleCatalog.Bundle
		local cview = ShopBundleView.build({
			bundles = { BundleCatalog.offer(candle, function()
				return false
			end, 7002) },
		})
		local csheet = ShopBundleView.breakdown(cview.bundles[1], lookup)
		Expect.equal(csheet.exclusiveCount, csheet.count)
		Expect.equal(
			csheet.valueLine,
			"Every piece is sold only in this bundle. No saving is claimed."
		)
		-- a saving appears only with the server's separate total
		local saving = ShopBundleView.build({
			bundles = {
				{
					id = "x",
					name = "X",
					robuxPrice = 100,
					separateTotal = 160,
					canBuy = true,
					productId = 5,
					items = { { id = "title_gravedigger", name = "G", owned = false } },
				},
			},
		})
		Expect.equal(
			ShopBundleView.breakdown(saving.bundles[1], lookup).valueLine,
			"Saves 60 Robux."
		)
	end,
}
