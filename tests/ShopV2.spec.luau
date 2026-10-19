--!strict
-- The Curiosity Shop v2 (docs/design/SHOP_PRESENTATION_V2.md, slices A landing and B Coins): the
-- kit contract and its validator, pack selection, ONE price per view with the official Robux
-- glyph, the ticket's states, confirmation only on the server's push or a risen balance, the
-- coming-soon signs, the desktop and phone layouts over the projected tray, and the controller map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CoinPacks = require(Shared.Economy.CoinPacks)
local CoinShopView = require(Shared.UX.CoinShopView)
local Crate = require(Shared.Meta.Crate)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local FocusGraph = require(Shared.UX.FocusGraph)
local ShopKitContract = require(Shared.UX.ShopKitContract)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local UiLayout = require(Shared.UX.UiLayout)

local function hub(coins: boolean, balance: number?): { [string]: any }
	return {
		store = { preview = true, coins = coins },
		profile = { coins = balance or 120 },
	}
end

local function viewOf(coins: boolean, vampire: boolean?): ShopSceneView.View
	return ShopSceneView.build(hub(coins), { vampire = vampire })
end

-- The shop with the server's catalog for a player who owns the launch four plus the Vampire and
-- has the crate open (the catalog is built the way StoreHandlers.catalog builds it).
local function fullView(): ShopSceneView.View
	local profile: any = ProfileSchema.default()
	for _, id in { "werewolf", "witch", "ghost", "skeleton", "vampire" } do
		profile.Inventory.Monsters[id] = true
	end
	profile.Wallet.Coins = 1000
	profile.Progression.Level = 5
	local catalog: any = LaunchStore.view(profile, LaunchCatalog.DEFAULT)
	local facts = Crate.factsFrom(profile)
	catalog.crate = {
		priceCoins = Crate.PRICE_COINS,
		restricted = false,
		canOpen = Crate.canOpen(facts, LaunchCatalog.DEFAULT),
		odds = Crate.odds(facts, LaunchCatalog.DEFAULT),
	}
	return ShopSceneView.build(hub(true), { vampire = false, catalog = catalog })
end

local function havingAll(): { [string]: boolean }
	local have: { [string]: boolean } = {}
	for _, name in ShopKitContract.required() do
		have[name] = true
	end
	return have
end

local function text(value: any): string
	return if typeof(value) == "string" then value else ""
end

local function allStrings(...: any): string
	local out = {}
	for _, value in { ... } do
		if typeof(value) == "table" then
			for _, inner in value do
				table.insert(out, text(inner))
			end
		end
	end
	return table.concat(out, "\n")
end

return {
	-- Kit contract -------------------------------------------------------------------------------
	["the kit contract names every piece, sub-part and anchor and validates a kit"] = function()
		local names = {}
		for _, piece in ShopKitContract.PIECES do
			names[piece.name] = piece.kind
		end
		for _, expected in
			{
				"SHOP_Room",
				"SHOP_Counter",
				"SHOP_Coin_Pocket",
				"SHOP_Coin_Pouch",
				"SHOP_Coin_Stash",
				"SHOP_Coin_Haul",
				"SHOP_Coin_Vault",
				"SHOP_Coin_Single",
				"SHOP_PackTray",
				"SHOP_TagRail",
				"SHOP_Ticket",
				"SHOP_WaxSeal",
				"SHOP_Stage",
			}
		do
			Expect.truthy(names[expected], expected)
		end
		Expect.deepEqual(ShopKitContract.ANCHORS, {
			"HeroAnchor",
			"Slot1",
			"Slot2",
			"Slot3",
			"Slot4",
			"Slot5",
			"CameraMain",
			"CameraPhone",
		})
		-- Every CoinPacks id has a piece, in the tray's order.
		Expect.equal(#CoinPacks.PACKS, #ShopKitContract.PACK_ORDER)
		for index, pack in CoinPacks.PACKS do
			Expect.equal(ShopKitContract.PACK_ORDER[index], pack.id)
			Expect.truthy(ShopKitContract.pieceFor(pack.id), pack.id)
		end
		Expect.equal(
			ShopKitContract.subPartName("SHOP_Coin_Vault", "Spill"),
			"SHOP_Coin_Vault_Spill"
		)
		-- A kit with everything validates; dropping one name reports exactly it.
		Expect.deepEqual(ShopKitContract.missing(havingAll()), {})
		local have = havingAll()
		have.SHOP_Coin_Haul = nil
		have.Slot3 = nil
		Expect.deepEqual(ShopKitContract.missing(have), { "SHOP_Coin_Haul", "Slot3" })
		-- Sub-parts and paper pieces are optional.
		have = havingAll()
		Expect.deepEqual(ShopKitContract.missing(have), {})
	end,

	["the manifest validator accepts lists and maps and names what is missing"] = function()
		Expect.truthy(#ShopKitContract.validateManifest(nil) > 0)
		Expect.truthy(#ShopKitContract.validateManifest({}) > 0)
		local list: { string } = {}
		local map: { [string]: any } = {}
		for _, name in ShopKitContract.required() do
			table.insert(list, name)
			map[name] = { tris = 100 }
		end
		Expect.deepEqual(ShopKitContract.validateManifest({ pieces = list }), {})
		Expect.deepEqual(ShopKitContract.validateManifest({ pieces = map }), {})
		Expect.deepEqual(
			ShopKitContract.validateManifest({
				pieces = { "SHOP_Room" },
				anchors = { HeroAnchor = {} },
			})[1],
			"missing SHOP_Counter"
		)
	end,

	["the TEMP anchors put the hero and the tray on screen on every test device"] = function()
		local layout = ShopKitContract.TEMP_LAYOUT
		for _, device in UiLayout.DEVICES do
			local c = UiLayout.canvasFor(device, 1)
			local hero = ShopSceneView.hero(viewOf(true), { category = "coins", pack = "VAULT" })
			local camera = ShopSceneView.cameraFor(c, hero)
			local aspect = c.w / c.h
			local hx, hy = ShopKitContract.project(camera, aspect, layout.anchors.HeroAnchor)
			Expect.truthy(hx and hy, device.name)
			Expect.truthy((hx :: number) > 0.15 and (hx :: number) < 0.55, device.name .. " hero x")
			Expect.truthy((hy :: number) > 0.2 and (hy :: number) < 0.85, device.name .. " hero y")
			-- The tallest pack still fits under the top of the frame.
			local topX, topY = ShopKitContract.project(camera, aspect, {
				layout.anchors.HeroAnchor[1],
				layout.anchors.HeroAnchor[2] + layout.heroHeight.VAULT,
				layout.anchors.HeroAnchor[3],
			})
			Expect.truthy(topX and topY and (topY :: number) > 0.02, device.name .. " vault top")
			local last = 0
			for index = 1, 5 do
				local sx, sy = ShopKitContract.project(
					camera,
					aspect,
					layout.anchors[ShopKitContract.slotName(index)]
				)
				Expect.truthy(sx and sy, device.name .. " slot " .. index)
				Expect.truthy((sx :: number) > last, device.name .. " slots run left to right")
				Expect.truthy(
					(sx :: number) > 0.02 and (sx :: number) < 0.7,
					device.name .. " slot x"
				)
				Expect.truthy(
					(sy :: number) > 0.4 and (sy :: number) < 0.95,
					device.name .. " slot y"
				)
				last = sx :: number
			end
		end
	end,

	["every slot stays inside its hit target under every pack's camera adjust"] = function()
		local view = viewOf(true)
		local layout = ShopKitContract.TEMP_LAYOUT
		for _, device in UiLayout.DEVICES do
			local c = UiLayout.canvasFor(device, 1)
			local l = ShopSceneView.layout(c, view)
			local aspect = c.w / c.h
			for _, pack in ShopKitContract.PACK_ORDER do
				local hero = ShopSceneView.hero(view, { category = "coins", pack = pack })
				local camera = ShopSceneView.cameraFor(c, hero)
				for index, slot in l.tray do
					local x, y = ShopKitContract.project(
						camera,
						aspect,
						layout.anchors[ShopKitContract.slotName(index)]
					)
					Expect.truthy(x and y, "projected")
					local px, py = (x :: number) * c.w, (y :: number) * c.h
					Expect.truthy(
						px >= slot.x
							and px <= slot.x + slot.w
							and py >= slot.y
							and py <= slot.y + slot.h,
						string.format(
							"%s %s slot %d drifts out of its target",
							device.name,
							pack,
							index
						)
					)
				end
			end
		end
	end,

	-- Landing and categories ----------------------------------------------------------------------
	["the shelves are FEATURED, MONSTERS, SKINS, EMOTES, TITLES & TAGS, PROFILE FLAIR, CRATES, COINS, BUNDLES: shelves without real content are hidden"] = function()
		local function idsOf(view: ShopSceneView.View): { string }
			local ids = {}
			for _, category in view.categories do
				table.insert(ids, category.id)
			end
			return ids
		end
		-- Before the catalog arrives only the two always-real shelves exist: no dead tags.
		local bare = viewOf(true)
		Expect.deepEqual(idsOf(bare), { "featured", "coins" })
		for _, category in bare.categories do
			Expect.equal(category.state, "live", category.id)
		end
		-- With the server's catalog the real shelves join, in the owner's order. ANIMATIONS / POSES
		-- has no real launch content, so it stays hidden; BUNDLES is the honest "none on sale" sign.
		local full = fullView()
		Expect.deepEqual(idsOf(full), {
			"featured",
			"monsters",
			"skins",
			"emotes",
			"tags",
			"flair",
			"crates",
			"coins",
			"bundles",
		})
		for _, category in full.categories do
			if category.id == "bundles" then
				Expect.equal(category.state, "closed")
				Expect.equal(category.signTitle, "No bundles on sale yet")
			else
				Expect.equal(category.state, "live", category.id)
				Expect.equal(category.signTitle, nil, "no coming-soon signs")
			end
		end
		Expect.equal(ShopSceneView.railSignature(bare), "featured:live,coins:live")
		-- Nothing outside the owner's shelves can ever be on the rail.
		local allowed = {
			featured = true,
			monsters = true,
			skins = true,
			emotes = true,
			animations = true,
			tags = true,
			flair = true,
			crates = true,
			coins = true,
			bundles = true,
		}
		for _, category in full.categories do
			Expect.truthy(allowed[category.id], category.id)
		end
	end,

	["with the counter shut the Coins category is a paper sign"] = function()
		local view = viewOf(false)
		local coins = ShopSceneView.category(view, "coins") :: ShopSceneView.Category
		Expect.equal(coins.state, "closed")
		local st: ShopSceneView.State = { category = "coins", pack = "POCKET" }
		Expect.truthy(ShopSceneView.sign(view, st))
		Expect.equal((ShopSceneView.sign(view, st) :: any).title, ShopSceneView.CLOSED_SIGN)
		Expect.equal(ShopSceneView.hero(view, st).kind, "none")
		Expect.equal(ShopSceneView.ticket(view, st, CoinShopView.idle()), nil)
		-- And the whole shop is shut without the server's storePreview flag.
		Expect.falsy(ShopSceneView.build(nil).open)
		Expect.falsy(ShopSceneView.build({ store = { preview = false } }).open)
		Expect.truthy(viewOf(true).open)
	end,

	["the landing with nothing to feature shows the Coin pack, whatever the dev gate says"] = function()
		local landing = ShopSceneView.initial()
		Expect.equal(landing.category, "featured")
		local plain = ShopSceneView.hero(viewOf(true, false), landing)
		Expect.equal(plain.kind, "pack")
		Expect.equal(plain.packId, ShopSceneView.FEATURED_PACK)
		Expect.equal(plain.framing, "pack")
		-- The Vampire is a live launch monster: the dev gate no longer features it.
		local gated = ShopSceneView.hero(viewOf(true, true), landing)
		Expect.equal(gated.kind, "pack")
		Expect.equal(ShopSceneView.hero(viewOf(true, nil), landing).kind, "pack")
		-- The featured pack sells through the ticket.
		Expect.truthy(ShopSceneView.ticket(viewOf(true, false), landing, CoinShopView.idle()))
		-- A shelf with no real content is not on the rail at all: no tag, no sign, no hero.
		local hidden: ShopSceneView.State = { category = "crates", pack = "POCKET" }
		Expect.equal(ShopSceneView.category(viewOf(true), "crates"), nil)
		Expect.equal(ShopSceneView.hero(viewOf(true), hidden).kind, "none")
		Expect.equal(ShopSceneView.sign(viewOf(true), hidden), nil)
	end,

	-- Pack selection -------------------------------------------------------------------------------
	["selecting a pack swaps the hero without leaving the page"] = function()
		local view = viewOf(true)
		local st: ShopSceneView.State = { category = "coins", pack = "POCKET" }
		Expect.equal(ShopSceneView.hero(view, st).packId, "POCKET")
		Expect.truthy(ShopSceneView.hero(view, st).tray)
		for _, pack in CoinPacks.PACKS do
			local nextState = ShopSceneView.selectPack(view, st, pack.id)
			Expect.equal(nextState.category, "coins")
			Expect.equal(ShopSceneView.hero(view, nextState).packId, pack.id)
			Expect.equal(
				(ShopSceneView.slip(view, nextState) :: any).name,
				CoinShopView.tiles()[table.find(ShopKitContract.PACK_ORDER, pack.id) :: number].name
			)
		end
		-- An unknown pack or the same pack changes nothing.
		Expect.equal(ShopSceneView.selectPack(view, st, "NOPE"), st)
		Expect.equal(ShopSceneView.selectPack(view, st, "POCKET"), st)
		-- Switching category keeps the chosen pack.
		local there = ShopSceneView.selectCategory(view, st, "featured")
		Expect.equal(there.pack, "POCKET")
		Expect.equal(ShopSceneView.selectCategory(view, st, "nope" :: any), st)
		-- The camera adjust differs per pack (a pocket closer, a vault further).
		local a = ShopKitContract.TEMP_LAYOUT.adjust
		Expect.truthy(a.POCKET.dolly < a.VAULT.dolly)
	end,

	-- One price ------------------------------------------------------------------------------------
	["there is ONE price per view, on the ticket, with the Robux glyph"] = function()
		local view = viewOf(true)
		local flow = CoinShopView.idle()
		for _, pack in CoinPacks.PACKS do
			local st: ShopSceneView.State = { category = "coins", pack = pack.id }
			local slip = ShopSceneView.slip(view, st) :: ShopSceneView.Slip
			local ticket = ShopSceneView.ticket(view, st, flow) :: ShopSceneView.Ticket
			Expect.equal(ShopSceneView.priceCount(view, st, flow), 1)
			-- The slip: the name and the Coins, never a price.
			local slipText = allStrings(slip)
			Expect.falsy(string.find(string.lower(slipText), "robux", 1, true), "slip says Robux")
			Expect.falsy(
				string.find(slipText, ShopSceneView.ROBUX_GLYPH, 1, true),
				"slip has the glyph"
			)
			Expect.truthy(string.find(text(slip.coinsText), "Coins", 1, true))
			-- The ticket: the official glyph and the number alone.
			Expect.equal(ticket.glyph, utf8.char(0xE002))
			Expect.equal(ticket.glyph, ShopSceneView.ROBUX_GLYPH)
			Expect.truthy(string.match(ticket.priceText, "^[%d,]+$") ~= nil, ticket.priceText)
			Expect.equal(tonumber((string.gsub(ticket.priceText, ",", ""))), pack.robux)
			-- No Coins-per-Robux arithmetic and no product id anywhere in the strings.
			local words = string.lower(allStrings(slip, ticket))
			Expect.falsy(string.find(words, "per robux", 1, true))
			Expect.falsy(string.find(words, tostring(pack.productId), 1, true))
			Expect.falsy(string.find(words, "x2", 1, true))
			-- No discount theatre; a label only when the data computes it (UX/CoinShopView.labels).
			Expect.falsy(string.find(words, "off", 1, true), "no % OFF")
			Expect.falsy(string.find(words, "%", 1, true), "no percentages")
			Expect.falsy(string.find(words, "was ", 1, true), "no was-price")
			local computed = CoinShopView.labels(CoinPacks.PACKS)[pack.id]
			Expect.equal(slip.stamp, computed[1], pack.id .. " stamp is the computed label")
		end
		-- The signs carry no price at all; the featured pack has its one ticket.
		Expect.equal(
			ShopSceneView.priceCount(view, { category = "crates", pack = "POCKET" }, flow),
			0
		)
		Expect.equal(ShopSceneView.priceCount(viewOf(true, true), ShopSceneView.initial(), flow), 1)
	end,

	-- Ticket states ----------------------------------------------------------------------------------
	["the ticket is ready, busy while a purchase is in flight, and disabled when nothing can be bought"] = function()
		local view = viewOf(true)
		local st: ShopSceneView.State = { category = "coins", pack = "HAUL" }
		local flow = CoinShopView.idle()
		local ready = ShopSceneView.ticket(view, st, flow) :: ShopSceneView.Ticket
		Expect.equal(ready.state, "ready")
		Expect.truthy(ready.enabled)
		Expect.equal(ready.label, ShopSceneView.BUY)
		local prompting = CoinShopView.begin(flow, "HAUL", 120)
		local busy = ShopSceneView.ticket(view, st, prompting) :: ShopSceneView.Ticket
		Expect.equal(busy.state, "busy")
		Expect.falsy(busy.enabled)
		Expect.equal(busy.label, ShopSceneView.WAITING)
		local waiting = CoinShopView.promptFinished(prompting, true)
		Expect.equal((ShopSceneView.ticket(view, st, waiting) :: any).state, "busy")
		-- A cancel re-arms it.
		local cancelled = CoinShopView.promptFinished(prompting, false)
		Expect.equal((ShopSceneView.ticket(view, st, cancelled) :: any).state, "ready")
		-- A pack with no product in this universe (id 0) has no ticket and no price at all, and
		-- cannot be chosen; with nothing for sale the counter stays shut.
		local packs = {
			{ id = "POCKET", coins = 300, robux = 49, productId = 0 },
			{ id = "POUCH", coins = 650, robux = 99, productId = 77 },
		}
		local partial = ShopSceneView.build(hub(true), nil, packs)
		local unsold: ShopSceneView.State = { category = "coins", pack = "POCKET" }
		local fallback = ShopSceneView.ticket(partial, unsold, flow) :: ShopSceneView.Ticket
		Expect.equal(fallback.packId, "POUCH", "the ticket sells the pack on the pad, never POCKET")
		Expect.falsy(ShopSceneView.sellable(partial, "POCKET"))
		Expect.truthy(ShopSceneView.sellable(partial, "POUCH"))
		Expect.equal(ShopSceneView.selectPack(partial, unsold, "POCKET"), unsold)
		local hero = ShopSceneView.hero(partial, unsold)
		Expect.equal(hero.packId, "POUCH", "the hero falls back to a pack for sale")
		Expect.truthy((hero.hidden :: any).POCKET, "the unsold pack leaves the tray")
		local none = { { id = "POCKET", coins = 300, robux = 49, productId = 0 } }
		local shut = ShopSceneView.build(hub(true), nil, none)
		Expect.falsy(shut.coinsOpen, "no pack for sale: the counter is shut")
		Expect.equal(ShopSceneView.ticket(shut, unsold, flow), nil)
		-- A configured pack while the counter is shut is shown disabled, never a buy.
		local closed = ShopSceneView.build(hub(false))
		local dead = ShopSceneView.ticket(closed, ShopSceneView.initial(), flow)
		Expect.equal((dead :: ShopSceneView.Ticket).state, "disabled")
		-- The ticket buys exactly the Tile the backend built (the product id stays in CoinShopView).
		local tile = ShopSceneView.buyTile(view, st) :: CoinShopView.Tile
		Expect.equal(tile.id, "HAUL")
		Expect.truthy(tile.productId > 0)
	end,

	-- Confirmation -------------------------------------------------------------------------------------
	["the confirmation beat plays only on the server's push or a risen balance"] = function()
		local flow = CoinShopView.idle()
		local prompting = CoinShopView.begin(flow, "POUCH", 120)
		local waiting = CoinShopView.promptFinished(prompting, true)
		-- A purchased prompt is not a confirmation.
		Expect.equal(ShopSceneView.beat(prompting, waiting), nil)
		Expect.equal(ShopSceneView.beat(flow, prompting), nil)
		Expect.equal(ShopSceneView.note(waiting, 0).kind, "wait")
		-- The push confirms.
		local pushed = CoinShopView.granted(waiting, { packId = "POUCH", coins = 650 })
		Expect.equal(ShopSceneView.beat(waiting, pushed), "confirm")
		Expect.equal(ShopSceneView.note(pushed, 0).kind, "paid")
		Expect.equal(ShopSceneView.receipt(pushed), "650 Coins")
		-- So does a balance above the baseline, and not one at or below it.
		Expect.equal(ShopSceneView.beat(waiting, CoinShopView.balanceSeen(waiting, 120)), nil)
		Expect.equal(ShopSceneView.beat(waiting, CoinShopView.balanceSeen(waiting, 771)), "confirm")
		-- A push for another pack, or with no purchase in flight, does nothing.
		Expect.equal(
			ShopSceneView.beat(waiting, CoinShopView.granted(waiting, { packId = "VAULT" })),
			nil
		)
		Expect.equal(
			ShopSceneView.beat(flow, CoinShopView.granted(flow, { packId = "POUCH", coins = 650 })),
			nil
		)
		-- Once confirmed, a repeat of the same state does not replay the beat.
		Expect.equal(ShopSceneView.beat(pushed, pushed), nil)
	end,

	["a cancel or failure is one calm note and one knock, never the confirmation"] = function()
		local prompting = CoinShopView.begin(CoinShopView.idle(), "POCKET", 50)
		local cancelled = CoinShopView.promptFinished(prompting, false)
		Expect.equal(ShopSceneView.beat(prompting, cancelled), "knock")
		Expect.equal(ShopSceneView.note(cancelled, 0).kind, "calm")
		Expect.equal(ShopSceneView.note(cancelled, 0).text, CoinShopView.MESSAGES.cancelled)
		local failed = CoinShopView.promptFailed(prompting)
		Expect.equal(ShopSceneView.beat(prompting, failed), "knock")
		Expect.equal(ShopSceneView.note(failed, 0).text, CoinShopView.MESSAGES.failed)
		Expect.equal(ShopSceneView.receipt(cancelled), nil)
		Expect.equal(ShopSceneView.note(CoinShopView.idle(), 0).kind, "none")
		-- The slow words soften while waiting; the state does not change.
		local waiting = CoinShopView.promptFinished(prompting, true)
		Expect.equal(
			ShopSceneView.note(waiting, CoinShopView.SLOW_SECONDS + 1).text,
			CoinShopView.MESSAGES.slow
		)
	end,

	-- Layout ---------------------------------------------------------------------------------------------
	["the desktop and phone layouts hold on every test device and UI size"] = function()
		local view = fullView()
		local phones = 0
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local c = UiLayout.canvasFor(device, setting)
				local l = ShopSceneView.layout(c, view)
				local problems = ShopSceneView.layoutProblems(c, l)
				Expect.deepEqual(
					problems,
					{},
					device.name
						.. " at "
						.. tostring(setting)
						.. ": "
						.. table.concat(problems, "; ")
				)
				Expect.equal(#l.tray, 5)
				if l.phone then
					phones += 1
				end
			end
		end
		Expect.truthy(phones > 0, "the phone composition was exercised")
	end,

	["the phone composition is purpose-designed: a strip, the hero and one large ticket"] = function()
		local view = fullView()
		for _, device in UiLayout.DEVICES do
			local c = UiLayout.canvasFor(device, 1)
			local l = ShopSceneView.layout(c, view)
			if device.name:find("phone") then
				Expect.truthy(l.phone, device.name)
				Expect.equal(l.camera, "phone")
				Expect.truthy(l.ticket.w >= c.w * 0.4, device.name .. " ticket is large")
				Expect.truthy(l.ticket.w >= l.slip.w, device.name .. " ticket is the widest target")
				Expect.truthy(l.ticket.y > c.h * 0.5, device.name .. " ticket is along the bottom")
				-- The "more" nib shows exactly when the strip overflows (fewer real shelves may all fit).
				Expect.equal(
					l.railMore,
					ShopSceneView.railWidth(view, c) > l.rail.w,
					device.name .. " strip shows its more affordance only when it overflows"
				)
				-- The strip is one row across the top, wider than the slip column.
				Expect.truthy(l.rail.w > l.slip.w)
				Expect.truthy(l.rail.y <= l.close.y + 1)
			else
				Expect.falsy(l.phone, device.name)
				Expect.equal(l.camera, "main")
				-- The paper layer stays small: the rail is a thin strip (lead review 1).
				Expect.truthy(l.rail.h <= c.h * 0.08 + 1, device.name .. " rail height")
			end
			-- Touch targets keep their size.
			if c.touch then
				for index, slot in l.tray do
					Expect.truthy(
						math.min(slot.w, slot.h) * c.s >= UiLayout.TOUCH_MIN - 0.01,
						device.name .. " slot " .. index
					)
				end
			end
		end
	end,

	["the tray's slots do not collide with the paper layer"] = function()
		local view = viewOf(true)
		for _, device in UiLayout.DEVICES do
			local c = UiLayout.canvasFor(device, 1)
			local l = ShopSceneView.layout(c, view)
			for index, slot in l.tray do
				for _, other in { l.slip, l.ticket, l.rail, l.close, l.balance, l.note } do
					Expect.falsy(UiLayout.overlaps(slot, other), device.name .. " slot " .. index)
				end
			end
		end
	end,

	-- Controller ---------------------------------------------------------------------------------------------
	["the controller map runs rail, tray, ticket, with B to go back"] = function()
		local map = SliceFocusMaps.get("SHOP-01") :: any
		Expect.truthy(map)
		Expect.equal(map.initialFocus, "rail")
		Expect.equal(map.nodes.rail.down, "tray")
		Expect.equal(map.nodes.tray.up, "rail")
		Expect.equal(map.nodes.tray.down, "ticket")
		Expect.equal(map.nodes.ticket.up, "tray")
		Expect.truthy(map.nodes.rail.group)
		Expect.truthy(map.nodes.tray.group)
		Expect.equal(map.back.kind, "close")
		Expect.deepEqual(FocusGraph.problems(map), {})
		Expect.deepEqual(SliceFocusMaps.problems(), {})
	end,
}
