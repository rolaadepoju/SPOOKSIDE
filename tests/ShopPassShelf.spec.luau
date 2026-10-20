--!strict
-- The Patron shelf (UX/ShopPassShelfView, UX/ShopMerchView): the Game Passes staged as objects on
-- the Patron plinth. Entitlement states, the benefit previews (3 to 8 outfits, 4 to 6 emote slots,
-- 3 to 6 shelf slots, the four Night Patron pieces), the prompt rule (never when owned or id 0), the
-- looks-and-convenience-only wording, the rail tag, and the merchandising contract (scenery inside
-- the room, inside the budget, one mesh many instances).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local GamePassCatalog = require(Shared.Catalog.GamePassCatalog)
local ShopMerchView = require(Shared.UX.ShopMerchView)
local ShopPassShelfView = require(Shared.UX.ShopPassShelfView)
local ShopSceneView = require(Shared.UX.ShopSceneView)

local function state(owned: { [string]: boolean }, ids: { [string]: number }): { [string]: any }
	local rows = {}
	for _, pass in GamePassCatalog.PASSES do
		local id = ids[pass.id] or 0
		table.insert(rows, {
			id = pass.id,
			name = pass.displayName,
			description = pass.description,
			benefits = pass.benefits,
			robux = pass.robux,
			owned = owned[pass.id] == true,
			forSale = id > 0,
			gamePassId = if id > 0 and owned[pass.id] ~= true then id else 0,
		})
	end
	return {
		store = { preview = true, coins = true },
		passes = { passes = rows, base = { presets = 3, emoteSlots = 4, showcase = 3 } },
	}
end

local ALL = { night_patron = 11, wardrobe_plus = 12, emote_wheel_plus = 13, showcase_plus = 14 }

return {
	["every pass for sale is on the shelf with its benefit preview"] = function()
		local view = ShopPassShelfView.build(state({}, ALL))
		Expect.equal(#view.entries, 4)
		Expect.falsy(view.loading)
		local night = ShopPassShelfView.find(view, "night_patron") :: ShopPassShelfView.Entry
		Expect.equal(night.benefit.kind, "identity")
		Expect.deepEqual(night.benefit.itemIds, {
			"title_night_patron",
			"nameplate_night_patron",
			"banner_night_patron",
			"badge_night_patron",
		})
		local wardrobe = ShopPassShelfView.find(view, "wardrobe_plus") :: ShopPassShelfView.Entry
		Expect.equal(wardrobe.benefit.from, 3)
		Expect.equal(wardrobe.benefit.to, 8)
		Expect.equal(#wardrobe.benefit.chips, 8)
		Expect.equal(ShopPassShelfView.compare(wardrobe.benefit), "3 \u{2192} 8 saved outfits")
		local emotes = ShopPassShelfView.find(view, "emote_wheel_plus") :: ShopPassShelfView.Entry
		Expect.equal(emotes.benefit.from, 4)
		Expect.equal(emotes.benefit.to, 6)
		Expect.truthy(string.find(emotes.benefit.caption, "base wheel keeps working", 1, true))
		local extra = 0
		for _, chip in emotes.benefit.chips do
			extra += if chip.extra then 1 else 0
		end
		Expect.equal(extra, 2, "the base wheel is four, the pass adds two")
		local showcase = ShopPassShelfView.find(view, "showcase_plus") :: ShopPassShelfView.Entry
		Expect.equal(showcase.benefit.from, 3)
		Expect.equal(showcase.benefit.to, 6)
	end,

	["the ticket never prompts when the pass is owned or has no id"] = function()
		local view = ShopPassShelfView.build(state({ wardrobe_plus = true }, ALL))
		local owned = ShopPassShelfView.find(view, "wardrobe_plus") :: ShopPassShelfView.Entry
		local ticket = ShopPassShelfView.ticket(owned, false)
		Expect.truthy(ticket.owned)
		Expect.falsy(ticket.enabled)
		Expect.equal(ticket.label, "OWNED")
		Expect.equal(owned.stamp, "OWNED")
		local open = ShopPassShelfView.find(view, "night_patron") :: ShopPassShelfView.Entry
		Expect.truthy(ShopPassShelfView.ticket(open, false).enabled)
		Expect.equal(ShopPassShelfView.ticket(open, false).label, "GET")
		Expect.falsy(ShopPassShelfView.ticket(open, true).enabled, "no second prompt while waiting")
		-- id 0: hidden unless owned, and never promptable
		local partial = ShopPassShelfView.build(state({}, { night_patron = 11 }))
		Expect.equal(#partial.entries, 1)
		local none = ShopPassShelfView.build(state({}, {}))
		Expect.equal(#none.entries, 0)
		local ownedNoId = ShopPassShelfView.build(state({ showcase_plus = true }, {}))
		Expect.equal(#ownedNoId.entries, 1)
		Expect.falsy((ownedNoId.entries[1] :: ShopPassShelfView.Entry).canGet)
	end,

	["the shelf says nothing until the server's passes arrive, then lists what is real"] = function()
		local loading = ShopPassShelfView.build({ store = {} })
		Expect.truthy(loading.loading)
		Expect.falsy(ShopPassShelfView.available({}))
		Expect.truthy(ShopPassShelfView.available(state({}, ALL)))
	end,

	["pass copy promises looks and convenience only, never power"] = function()
		local view = ShopPassShelfView.build(state({}, ALL))
		for _, entry in view.entries do
			local texts = { entry.name, entry.description, entry.benefit.caption, entry.status }
			for _, line in entry.benefits do
				table.insert(texts, line)
			end
			for _, text in texts do
				local lower = string.lower(text)
				for _, word in GamePassCatalog.FORBIDDEN_WORDS do
					Expect.falsy(string.find(lower, word, 1, true), entry.id .. " says " .. word)
				end
			end
		end
	end,

	["previous and next wrap through the passes"] = function()
		Expect.equal(ShopPassShelfView.step(1, -1, 4), 4)
		Expect.equal(ShopPassShelfView.step(4, 1, 4), 1)
		Expect.equal(ShopPassShelfView.step(2, 1, 4), 3)
		Expect.equal(ShopPassShelfView.countText(2, 4), "2 OF 4")
	end,

	["the PATRON tag joins the rail only with a pass to show, and opens the passes shelf"] = function()
		local without = ShopSceneView.build({ store = { preview = true } }, nil)
		Expect.equal(ShopSceneView.category(without, "passes"), nil)
		local view = ShopSceneView.build(state({}, ALL), nil)
		local category = ShopSceneView.category(view, "passes")
		Expect.truthy(category ~= nil)
		Expect.equal((category :: any).label, "Patron")
		local st = ShopSceneView.selectGroup(view, ShopSceneView.initial(), "passes")
		Expect.equal(st.category, "passes")
		Expect.truthy(ShopSceneView.passesOn(view, st))
		Expect.falsy(ShopSceneView.passesOn(view, ShopSceneView.initial()))
		Expect.equal(ShopSceneView.hero(view, st).kind, "none", "the shelf draws its own display")
		local last = ShopSceneView.topRail(view)
		Expect.equal(last[#last].id, "passes")
	end,

	["the merchandising contract holds: pieces known, scenery in the room and budget, meshes reused"] = function()
		Expect.deepEqual(ShopMerchView.validate(), {})
		Expect.truthy(ShopMerchView.sceneryTriangles() <= ShopMerchView.SCENERY_BUDGET)
		Expect.truthy(#ShopMerchView.SCENERY > #ShopMerchView.sceneryPieces())
		-- the scenery covers the owner's list of room dressing
		local groups: { [string]: boolean } = {}
		for _, placement in ShopMerchView.SCENERY do
			groups[placement.group] = true
		end
		for _, group in
			{
				"wardrobe",
				"titles",
				"profile",
				"coins",
				"crates",
				"pass",
				"emotes",
				"patron",
				"shelving",
				"parcels",
				"signs",
				"light",
			}
		do
			Expect.truthy(groups[group], "scenery group " .. group)
		end
	end,

	["every pass stands on the plinth with props, framed by a camera that fits them"] = function()
		for _, pass in GamePassCatalog.PASSES do
			local props = ShopMerchView.passProps(pass.id)
			Expect.truthy(#props >= 1, pass.id)
			local wide = ShopMerchView.passShot(pass.id, 1.9)
			local narrow = ShopMerchView.passShot(pass.id, 0.9)
			Expect.truthy(wide.distance > 2 and wide.distance < 40, pass.id .. " distance")
			Expect.truthy(narrow.distance >= wide.distance, "a narrow viewport steps back")
			-- a prop stays inside the plinth's rim
			for _, prop in props do
				local piece = ShopMerchView.piece(prop.piece) :: ShopMerchView.Piece
				local half = piece.size[1] * prop.scale / 2
				Expect.truthy(
					math.abs(prop.u) + half <= 2.9,
					pass.id .. " " .. prop.piece .. " on the rim"
				)
			end
		end
	end,
}
