--!strict
-- The Curiosity Shop's launch organisation: a SHORT top rail (FEATURED, MONSTERS, COSMETICS,
-- CRATES, COINS, BUNDLES) with a COSMETICS sub-rail (Skins, Emotes, Animations / Poses, Titles &
-- Tags, Profile Flair); the identity shelves (real, finished items only, an account-wide profile
-- slot with no monster); the crate's direct-purchase disclosure and its way to the shelves; the
-- honest BUNDLES shelf; and the layouts of the new strips on every test device.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local Shared = ReplicatedStorage.Shared
local Crate = require(Shared.Meta.Crate)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)
local ShopCrateView = require(Shared.UX.ShopCrateView)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local UiLayout = require(Shared.UX.UiLayout)

local function hub(): { [string]: any }
	return { store = { preview = true, coins = true }, profile = { coins = 1000 } }
end

local OWNED_MONSTERS = { "werewolf", "witch", "ghost", "skeleton", "vampire" }

-- The catalog as StoreHandlers.catalog builds it.
local function catalogFor(profile: any, restricted: boolean?): { [string]: any }
	local catalog: any = LaunchStore.view(profile, Fixtures.vampireOnlySkins())
	local facts = Crate.factsFrom(profile)
	catalog.crates = {
		restricted = restricted == true,
		lineup = Crate.lineupView(facts, Fixtures.vampireOnlySkins(), restricted == true),
	}
	for _, item in catalog.items do
		item.robuxProductId = 0
	end
	return catalog
end

local function profileOf(coins: number?, monsters: { string }?): any
	local profile: any = ProfileSchema.default()
	for _, id in monsters or OWNED_MONSTERS do
		profile.Inventory.Monsters[id] = true
	end
	profile.Wallet.Coins = coins or 1000
	profile.Progression.Level = 5
	return profile
end

local function viewOf(catalog: { [string]: any }?, day: number?): ShopSceneView.View
	return ShopSceneView.build(hub(), { catalog = catalog, day = day })
end

local function ids(list: { { id: string } }): { string }
	local out = {}
	for _, entry in list do
		table.insert(out, entry.id)
	end
	return out
end

local function stateOf(category: ShopSceneView.CategoryId): ShopSceneView.State
	return { category = category, pack = ShopSceneView.FEATURED_PACK }
end

return {
	-- Structure ---------------------------------------------------------------------------------------
	["the top rail is short: FEATURED, MONSTERS, COSMETICS, CRATES, COINS, BUNDLES"] = function()
		local view = viewOf(catalogFor(profileOf()))
		Expect.deepEqual(
			ids(ShopSceneView.topRail(view)),
			{ "featured", "monsters", "cosmetics", "crates", "coins", "bundles" }
		)
		Expect.truthy(#ShopSceneView.topRail(view) <= 6)
		-- Sub-shelves never appear on the top rail.
		for _, tag in ShopSceneView.topRail(view) do
			Expect.falsy(
				tag.id == "skins" or tag.id == "emotes" or tag.id == "tags" or tag.id == "flair"
			)
		end
		-- COSMETICS leads to the sub-rail.
		Expect.deepEqual(
			ids(ShopSceneView.subRail(view)),
			{ "skins", "emotes", "animations", "tags", "flair" }
		)
		local labels = {}
		for _, category in ShopSceneView.subRail(view) do
			table.insert(labels, category.label)
		end
		Expect.deepEqual(
			labels,
			{ "Skins", "Emotes", "Animations / Poses", "Titles & Tags", "Profile Flair" }
		)
	end,

	["before the catalog arrives only FEATURED and COINS exist: no dead tags, no COSMETICS"] = function()
		local view = viewOf(nil)
		Expect.deepEqual(ids(ShopSceneView.topRail(view)), { "featured", "coins" })
		Expect.deepEqual(ShopSceneView.subRail(view), {})
	end,

	["COSMETICS opens the sub-shelf last used, else the first; selecting inside keeps the group lit"] = function()
		local view = viewOf(catalogFor(profileOf()))
		local landing = ShopSceneView.initial()
		local first = ShopSceneView.selectGroup(view, landing, "cosmetics")
		Expect.equal(first.category, "skins")
		Expect.equal(ShopSceneView.activeTop(first), "cosmetics")
		-- Choosing another sub-shelf, leaving, and coming back returns to it.
		local flair = ShopSceneView.selectCategory(view, first, "flair")
		Expect.equal(ShopSceneView.activeTop(flair), "cosmetics")
		local away = ShopSceneView.selectGroup(view, flair, "crates")
		Expect.equal(away.category, "crates")
		Expect.equal(ShopSceneView.activeTop(away), "crates")
		local back = ShopSceneView.selectGroup(view, away, "cosmetics")
		Expect.equal(back.category, "flair")
		-- Already inside COSMETICS: the same state (no churn).
		Expect.equal(ShopSceneView.selectGroup(view, flair, "cosmetics"), flair)
		-- A plain tag selects itself; an unknown shelf changes nothing.
		Expect.equal(ShopSceneView.selectGroup(view, flair, "coins").category, "coins")
		Expect.equal(ShopSceneView.selectGroup(viewOf(nil), landing, "cosmetics"), landing)
	end,

	["an empty sub-shelf is hidden, and COSMETICS goes with the last one"] = function()
		-- A player who owns no Coin monster: no emote shelf for the Vampire, but the locked MASTERED
		-- skins stand as goals on SKINS, and identity items are account-wide, so TITLES & TAGS and
		-- PROFILE FLAIR still stand.
		local view =
			viewOf(catalogFor(profileOf(1000, { "werewolf", "witch", "ghost", "skeleton" })))
		Expect.deepEqual(
			ids(ShopSceneView.subRail(view)),
			{ "skins", "animations", "tags", "flair" }
		)
		-- With no finished identity item, MASTERED skin or animation either, the whole group is hidden.
		local catalog = catalogFor(profileOf(1000, { "werewolf", "witch", "ghost", "skeleton" }))
		for _, item in catalog.items do
			if
				ShopCosmeticsView.isIdentityKind(item.kind)
				or item.candle == 10
				or item.kind == "socialIdle"
				or item.kind == "readyAnim"
				or item.kind == "resultPose"
			then
				item.finished = false
				item.art = "PLANNED"
			end
		end
		local bare = viewOf(catalog)
		Expect.deepEqual(ShopSceneView.subRail(bare), {})
		for _, tag in ShopSceneView.topRail(bare) do
			Expect.truthy(tag.id ~= "cosmetics")
		end
	end,

	-- Identity shelves -----------------------------------------------------------------------------------
	["titles and tags, profile flair: only finished, for-sale items (and owned ones) with real previews"] = function()
		local view = viewOf(catalogFor(profileOf()))
		Expect.truthy(#view.cosmetics.tags > 0)
		Expect.truthy(#view.cosmetics.flair > 0)
		for _, shelf in { view.cosmetics.tags, view.cosmetics.flair } do
			for _, entry in shelf do
				-- a pumpkin skin shares the flair shelf (it is not a profile identity item)
				Expect.truthy(entry.identity or entry.kind == "pumpkinSkin", entry.id)
				Expect.equal(entry.art, "FINAL", entry.id)
				-- Never an earned title nobody holds: it is for sale here or already owned.
				Expect.truthy(entry.sale == "coins" or entry.owned, entry.id)
				Expect.equal(entry.monsterId, "")
			end
		end
		-- The kinds land on their shelves.
		for _, entry in view.cosmetics.tags do
			Expect.truthy(entry.kind == "title" or entry.kind == "nameplate", entry.id)
		end
		for _, entry in view.cosmetics.flair do
			Expect.truthy(
				entry.kind == "banner" or entry.kind == "badge" or entry.kind == "pumpkinSkin",
				entry.id
			)
		end
		-- A ranked / level / event title the player does not hold is not on a shelf.
		Expect.equal(ShopCosmeticsView.find(view.cosmetics, "title_ranked_gold"), nil)
		Expect.equal(ShopCosmeticsView.find(view.cosmetics, "title_level_lamplighter"), nil)
		Expect.equal(ShopCosmeticsView.find(view.cosmetics, "nameplate_harvest_event"), nil)
		-- A held earned title can be worn from here and says how it was acquired.
		local held = profileOf()
		held.Inventory.Cosmetics.title_level_lamplighter = true
		local withHeld = viewOf(catalogFor(held))
		local entry = ShopCosmeticsView.find(withHeld.cosmetics, "title_level_lamplighter")
		Expect.truthy(entry ~= nil and entry.owned)
		Expect.equal((entry :: ShopCosmeticsView.Entry).acquire, "EARNED")
		Expect.equal(ShopCosmeticsView.slip(entry :: any, true).stamp, "EARNED")
		-- A PLANNED identity item (not finished) is never shown, even with a price.
		Expect.equal(ShopCosmeticsView.find(view.cosmetics, "moonlit_nameplate"), nil)
	end,

	["an identity item has an empty stage, a plate preview and a slip that never says Preview soon"] = function()
		local view = viewOf(catalogFor(profileOf()))
		local st = ShopSceneView.selectCategory(view, ShopSceneView.initial(), "tags")
		local entry = ShopSceneView.entry(view, st) :: ShopCosmeticsView.Entry
		Expect.truthy(entry.identity)
		local hero = ShopSceneView.hero(view, st)
		Expect.equal(hero.kind, "none")
		Expect.equal(hero.identityItem, entry.id)
		-- Even when the engine side says it cannot preview, an identity item has its own plate.
		local slip = ShopSceneView.slip(view, st, function()
			return false
		end) :: ShopSceneView.Slip
		Expect.equal(slip.tag, nil)
		Expect.equal(slip.name, entry.name)
		Expect.truthy(
			string.find(slip.kicker, "TITLE", 1, true) ~= nil
				or string.find(slip.kicker, "TAG", 1, true) ~= nil,
			slip.kicker
		)
		Expect.truthy(string.find(slip.kicker, "UNIVERSAL", 1, true) ~= nil, slip.kicker)
		Expect.equal(slip.stamp, "COINS")
		-- The type, scope, acquisition, and ONE price (the ticket's Coins) are all on screen.
		local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.currency, "coins")
		Expect.equal(ticket.action, "buy")
		Expect.truthy(ticket.priceText ~= nil)
		Expect.equal(ShopCosmeticsView.priceCount(entry, ShopCosmeticsView.idle()), 1)
		Expect.falsy(string.find(slip.line, tostring(entry.coins), 1, true))
	end,

	["EQUIP NOW on an identity item fills a profile slot and names no monster"] = function()
		local profile = profileOf()
		profile.Inventory.Cosmetics.title_gravedigger = true
		profile.Inventory.Cosmetics.banner_lantern_row = true
		local view = viewOf(catalogFor(profile))
		local title = ShopCosmeticsView.find(view.cosmetics, "title_gravedigger") :: any
		local ticket = ShopCosmeticsView.ticket(title, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "equip")
		Expect.deepEqual(ShopCosmeticsView.equipRequest(title), {
			slot = "title",
			itemId = "title_gravedigger",
			monsterId = nil,
		})
		local banner = ShopCosmeticsView.find(view.cosmetics, "banner_lantern_row") :: any
		Expect.equal(ShopCosmeticsView.equipRequest(banner).slot, "banner")
		Expect.equal(ShopCosmeticsView.equipRequest(banner).monsterId, nil)
		-- The server accepts exactly that request.
		local fresh = profileOf()
		fresh.Inventory.Cosmetics.title_gravedigger = true
		local result =
			LaunchStore.equip(fresh, Fixtures.vampireOnlySkins(), "title", "title_gravedigger", nil)
		Expect.truthy(result.ok, tostring(result.reason))
		-- Once equipped, the next catalog shows EQUIPPED.
		local after = viewOf(catalogFor(fresh))
		local worn = ShopCosmeticsView.find(after.cosmetics, "title_gravedigger") :: any
		Expect.truthy(worn.equipped)
		Expect.equal(
			(ShopCosmeticsView.ticket(worn, ShopCosmeticsView.idle()) :: any).state,
			"equipped"
		)
		-- A monster item still names its monster.
		local skin = ShopCosmeticsView.find(view.cosmetics, "vampire_skin_alt") :: any
		Expect.equal(ShopCosmeticsView.equipRequest(skin).monsterId, "vampire")
	end,

	["without Coins the item still shows its name, type, scope and price, with a dimmed ticket"] = function()
		local view = viewOf(catalogFor(profileOf(10)))
		local entry = ShopCosmeticsView.find(view.cosmetics, "title_gravedigger") :: any
		Expect.falsy(entry.canBuy)
		Expect.equal(entry.reason, "INSUFFICIENT_COINS")
		local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.state, "short")
		Expect.falsy(ticket.enabled)
		Expect.truthy(ticket.priceText ~= nil)
		local st = ShopSceneView.focusState(view, ShopSceneView.initial(), "title_gravedigger")
		Expect.truthy(st ~= nil)
		local slip = ShopSceneView.slip(view, st :: any) :: ShopSceneView.Slip
		Expect.equal(slip.name, entry.name)
		Expect.equal(slip.line, "Not enough Coins yet.")
		Expect.truthy(string.find(slip.kicker, "TITLE", 1, true) ~= nil)
	end,

	["a Hub focus on an identity item opens its sub-shelf with the item previewed"] = function()
		local view = viewOf(catalogFor(profileOf()))
		local focused = ShopSceneView.focusState(view, ShopSceneView.initial(), "badge_paper_moth")
		Expect.truthy(focused ~= nil)
		Expect.equal((focused :: any).category, "flair")
		Expect.equal((focused :: any).cosmetic, "flair")
		Expect.equal(ShopSceneView.activeTop(focused :: any), "cosmetics")
		Expect.equal((ShopSceneView.entry(view, focused :: any) :: any).id, "badge_paper_moth")
	end,

	["FEATURED can show identity items, with no discount, scarcity or timer words"] = function()
		local sawIdentity = false
		for day = 0, 60 do
			local view = viewOf(catalogFor(profileOf()), day)
			local st = ShopSceneView.initial()
			local entry = ShopSceneView.entry(view, st)
			if entry and entry.identity then
				sawIdentity = true
				local hero = ShopSceneView.hero(view, st)
				Expect.equal(hero.kind, "none")
				local slip = ShopSceneView.slip(view, st) :: ShopSceneView.Slip
				Expect.truthy(string.find(slip.kicker, "FEATURED TODAY", 1, true) ~= nil)
				local text = string.lower(slip.kicker .. " " .. slip.name .. " " .. slip.line)
				for _, word in { "limited", "hurry", "% off", "discount", "ends", "countdown" } do
					Expect.falsy(string.find(text, word, 1, true), word)
				end
			end
		end
		Expect.truthy(sawIdentity, "an identity item is featured on some day")
	end,

	-- Crates -----------------------------------------------------------------------------------------------
	["the crate says some items cost less bought directly, and names a way to the shelf"] = function()
		local view = viewOf(catalogFor(profileOf()))
		local st = stateOf("crates")
		local crate = ShopSceneView.crateView(view, st)
		-- True here: titles (100 Coins) are in the trunk and the crate costs 300.
		Expect.truthy(#crate.directIds > 0)
		for _, id in crate.directIds do
			local entry = ShopCosmeticsView.find(view.cosmetics, id)
			Expect.truthy(entry ~= nil and (entry.coins or math.huge) < crate.price, id)
		end
		local text = table.concat(ShopCrateView.oddsSlip(crate).lines, "\n")
		Expect.truthy(string.find(text, ShopCrateView.DIRECT_LINE, 1, true) ~= nil)
		-- No number: the slip never prints the price.
		Expect.falsy(string.find(ShopCrateView.DIRECT_LINE, "%d"))
		local target = ShopSceneView.directState(view, st)
		Expect.truthy(target ~= nil)
		Expect.truthy(ShopSceneView.activeTop(target :: any) == "cosmetics")
		Expect.truthy((target :: any).item ~= nil)
		-- The line is only printed when it is true.
		local catalog = catalogFor(profileOf())
		for _, item in catalog.items do
			if typeof(item.coins) == "number" then
				item.coins = Crate.PRICE_COINS + 50
			end
		end
		local dear = viewOf(catalog)
		Expect.equal(#ShopSceneView.crateView(dear, st).directIds, 0)
		Expect.falsy(
			string.find(
				table.concat(ShopCrateView.oddsSlip(ShopSceneView.crateView(dear, st)).lines, "\n"),
				ShopCrateView.DIRECT_LINE,
				1,
				true
			)
		)
		Expect.equal(ShopSceneView.directState(dear, st), nil)
	end,

	["a restricted player keeps direct purchase: the closed crate sign leads to the shelves"] = function()
		local view = viewOf(catalogFor(profileOf(), true))
		local crates = ShopSceneView.category(view, "crates") :: ShopSceneView.Category
		Expect.equal(crates.state, "closed")
		Expect.equal(crates.signTitle, ShopCrateView.RESTRICTED_TITLE)
		Expect.equal(
			#ShopSceneView.crateView(view, stateOf("crates")).rows,
			0,
			"no odds for a restricted player"
		)
		local target = ShopSceneView.directState(view, stateOf("crates"))
		Expect.truthy(target ~= nil)
		Expect.equal(ShopSceneView.activeTop(target :: any), "cosmetics")
	end,

	-- Bundles -----------------------------------------------------------------------------------------------
	["BUNDLES is the honest 'No bundles on sale yet' sign until the catalog lists bundles"] = function()
		local view = viewOf(catalogFor(profileOf()))
		local bundles = ShopSceneView.category(view, "bundles") :: ShopSceneView.Category
		Expect.equal(bundles.state, "closed")
		local sign = ShopSceneView.sign(view, stateOf("bundles")) :: any
		Expect.equal(sign.title, "No bundles on sale yet")
		Expect.equal(ShopSceneView.hero(view, stateOf("bundles")).kind, "none")
		Expect.equal(ShopSceneView.slip(view, stateOf("bundles")), nil)
		Expect.equal(ShopSceneView.bundle(view, stateOf("bundles")), nil)
	end,

	-- Layout ---------------------------------------------------------------------------------------------------
	["the sub-rail and the shelves button hold on every test device and UI size"] = function()
		local view = viewOf(catalogFor(profileOf()))
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local c = UiLayout.canvasFor(device, setting)
				local l = ShopSceneView.layout(c, view)
				for _, mode in { "wardrobe", "crates", "coins" } do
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
				-- The sub-rail sits under the top rail and left of the right-hand column.
				Expect.truthy(l.subRail.y >= l.rail.y + l.rail.h, device.name)
				Expect.truthy(l.subRail.x + l.subRail.w <= l.slip.x, device.name)
				-- Tags stay big enough to touch on a touch device.
				if c.touch then
					Expect.truthy(l.subRail.h * c.s >= UiLayout.TOUCH_MIN - 1, device.name)
					Expect.truthy(l.direct.h * c.s >= UiLayout.TOUCH_MIN - 1, device.name)
				end
			end
		end
	end,
}
