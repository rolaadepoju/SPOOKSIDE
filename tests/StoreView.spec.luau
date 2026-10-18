--!strict
-- The Curiosity Shop PROTOTYPE (UX/StoreView, docs/architecture/STORE_PROTOTYPE.md): closed unless
-- the server's storePreview flag is on (OFF by default); only categories real content supports;
-- OWNED / EQUIPPED / LOCKED / UNAVAILABLE kept apart; never a Robux price and never an enabled
-- purchase; the mirror compares the preview with what the monster wears now; the layout holds on
-- every test device; the controller contract is sound.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SkinCatalog = require(Shared.Catalog.SkinCatalog)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local StoreView = require(Shared.UX.StoreView)
local UiLayout = require(Shared.UX.UiLayout)

local function liveSkinCount(): number
	local n = 0
	for _, monster in MonsterCatalog.playable() do
		n += #SkinCatalog.forMonster(monster.id)
	end
	return n
end

-- A Hub view with the shop open: Witch equipped, Werewolf and Witch owned, the rest locked.
local function openState(extra: { [string]: any }?): { [string]: any }
	local state: { [string]: any } = {
		store = { preview = true },
		locker = {
			loadout = { Monster = "witch", Skin = "witch_default", PerMonster = {}, Cosmetics = {} },
			roster = {
				owned = { "werewolf", "witch" },
				monsters = {
					{ id = "werewolf", owned = true },
					{ id = "witch", owned = true },
					{ id = "ghost", owned = false, unlockLevel = 3 },
					{ id = "skeleton", owned = false, unlockLevel = 5 },
				},
			},
			skins = {},
			cosmetics = {},
		},
	}
	for key, value in extra or {} do
		state[key] = value
	end
	return state
end

local function allItems(view: StoreView.View): { StoreView.Item }
	local out = {}
	for _, category in view.categories do
		for _, item in category.items do
			table.insert(out, item)
		end
	end
	return out
end

return {
	["the flag is ON for launch, a live override shuts it, and the shop is shut without it"] = function()
		Expect.equal(FeatureFlags.DEFAULTS.storePreview, true)
		Expect.truthy(FeatureFlags.enabled(FeatureFlags.resolve(nil), "storePreview"))
		Expect.falsy(
			FeatureFlags.enabled(FeatureFlags.resolve({ storePreview = false }), "storePreview")
		)
		local closed = StoreView.build(nil)
		Expect.falsy(closed.open)
		Expect.equal(#closed.categories, 0)
		local state = openState({ store = { preview = false } })
		Expect.falsy(StoreView.build(state).open, "preview false keeps it shut")
		state.store = nil
		Expect.falsy(StoreView.build(state).open, "no store block keeps it shut")
	end,

	["the server's Hub view carries the flag and the owned skins, ON for launch"] = function()
		local hub = Fakes.platform({ role = "Hub", flags = { storePreview = false } })
		hub.join(1)
		local state = hub.request(1, "query.hub").data
		Expect.equal(state.store.preview, false)
		Expect.equal(typeof(state.locker.skins), "table")
		Expect.falsy(StoreView.build(state).open)

		local on = Fakes.platform({ role = "Hub" })
		on.join(2)
		local opened = on.request(2, "query.hub").data
		Expect.equal(opened.store.preview, true)
		local view = StoreView.build(opened)
		Expect.truthy(view.open)
		Expect.equal(#view.categories, 1, "only Monster Looks has content")
		Expect.equal(view.categories[1].id, "monsterLooks")
	end,

	["only categories real content supports: Monster Looks today, never Featured or Bundles"] = function()
		local view = StoreView.build(openState())
		Expect.equal(#view.categories, 1)
		Expect.equal(view.categories[1].id, "monsterLooks")
		Expect.equal(#view.categories[1].items, liveSkinCount())
		-- A live shop emote appears on its own shelf; a planned one does not.
		local catalog = CosmeticCatalog.new({
			{
				id = "emote_bow",
				category = "Emote",
				displayName = "Crooked Bow",
				status = "live",
				sources = { "shop" },
			},
			{
				id = "title_keeper",
				category = "Title",
				displayName = "Keeper",
				status = "planned",
				sources = { "shop" },
			},
		})
		local withEmote = StoreView.build(openState(), { catalog = catalog })
		local ids = {}
		for _, category in withEmote.categories do
			table.insert(ids, category.id)
		end
		Expect.deepEqual(ids, { "monsterLooks", "emotes" })
		for _, category in withEmote.categories do
			Expect.truthy(category.id ~= "featured" and category.id ~= "bundles")
		end
	end,

	["ownership states stay apart: equipped, owned, locked"] = function()
		local view = StoreView.build(openState())
		local byMonster: { [string]: StoreView.Item } = {}
		for _, item in allItems(view) do
			if item.monster and SkinCatalog.get(item.id) and SkinCatalog.get(item.id).starter then
				byMonster[item.monster] = item
			end
		end
		Expect.equal(byMonster.witch.state, "equipped")
		Expect.equal(byMonster.witch.stateLabel, "Equipped")
		-- The Werewolf's default look is what an owned Werewolf wears: equipped on that monster.
		Expect.equal(byMonster.werewolf.state, "equipped")
		Expect.equal(byMonster.ghost.state, "locked")
		Expect.equal(byMonster.skeleton.state, "locked")
		Expect.truthy(string.find(byMonster.skeleton.note, "5") ~= nil, "the unlock level shows")
	end,

	["a per-monster pick decides what is equipped; the default is then only owned"] = function()
		local state = openState()
		state.locker.loadout.PerMonster = { werewolf = { Skin = "werewolf_alt" } }
		Expect.equal(StoreView.wornSkin(state.locker, "werewolf"), "werewolf_alt")
		local item = StoreView.find(StoreView.build(state), "werewolf_default") :: StoreView.Item
		Expect.equal(item.state, "owned")
	end,

	["a switched-off look is unavailable, never sold"] = function()
		local view = StoreView.build(openState(), { disabled = {} })
		Expect.truthy(#allItems(view) > 0)
		-- Cosmetic flags: an emote behind an OFF flag is unavailable.
		local catalog = CosmeticCatalog.new({
			{
				id = "emote_wave",
				category = "Emote",
				displayName = "Wave",
				status = "live",
				sources = { "shop" },
				featureFlag = "emote_wave",
			},
		})
		local off =
			StoreView.build(openState(), { catalog = catalog, disabled = { emote_wave = true } })
		Expect.equal((StoreView.find(off, "emote_wave") :: StoreView.Item).state, "unavailable")
	end,

	["never a Robux price and never an enabled purchase"] = function()
		local catalog = CosmeticCatalog.new({
			{
				id = "emote_bow",
				category = "Emote",
				displayName = "Crooked Bow",
				status = "live",
				sources = { "shop" },
			},
		})
		for _, item in allItems(StoreView.build(openState(), { catalog = catalog })) do
			Expect.truthy(item.price.devOnly, item.id .. " price is a DEV ONLY placeholder")
			Expect.equal(item.price.text, StoreView.PRICE_PLACEHOLDER)
			Expect.falsy(string.find(item.price.text, "%d"), "no number in the price")
			Expect.falsy(string.find(item.price.text, "R%$"), "no Robux sign")
			Expect.falsy(string.find(string.lower(item.price.text), "robux"), "no Robux word")
			Expect.falsy(item.purchase.enabled, item.id .. " purchase disabled")
			Expect.equal(item.purchase.label, "Not available in this test")
			Expect.truthy(item.state ~= "futureSlot", "future slots are never drawn")
		end
	end,

	["future product slots are internal planning data only"] = function()
		local slots = StoreView.futureSlots()
		Expect.truthy(#slots >= #MonsterCatalog.playable())
		for _, slot in slots do
			Expect.equal(slot.status, "futureSlot")
			Expect.falsy(StoreView.find(StoreView.build(openState()), slot.slot))
		end
	end,

	["the mirror shows the preview and what the monster wears now"] = function()
		local state = openState()
		local view = StoreView.build(state)
		local first = StoreView.initial(view, state.locker) :: StoreView.Item
		Expect.equal(first.id, "witch_default", "opens on the equipped monster's look")
		local same = StoreView.mirror(first, state.locker)
		Expect.truthy(same.sameAsCurrent)
		Expect.equal(same.compare, "Wearing now")
		Expect.equal(same.kicker, "Preview · Equipped")
		state.locker.loadout.PerMonster = { witch = { Skin = "werewolf_default" } }
		local other = StoreView.mirror(first, state.locker)
		Expect.falsy(other.sameAsCurrent)
		Expect.equal(other.currentSkin, "werewolf_default")
		Expect.truthy(string.find(other.compare, "Wearing now: ", 1, true) == 1)
	end,

	["the shop layout holds on every test device and UI size"] = function()
		local axes: { [string]: boolean } = {}
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local canvas = UiLayout.canvasFor(device, setting)
				local layout = StoreView.layout(canvas)
				local problems = StoreView.layoutProblems(canvas, layout)
				Expect.deepEqual(
					problems,
					{},
					device.name
						.. " at "
						.. tostring(setting)
						.. ": "
						.. table.concat(problems, "; ")
				)
				Expect.equal(layout.compact, canvas.h < 760, device.name)
				axes[layout.shelfAxis] = true
			end
		end
		Expect.truthy(axes.x, "tags hang in a row on roomy canvases")
		Expect.truthy(axes.y, "tags hang in a column on short canvases")
	end,

	["the controller contract is sound: shelf first, B back to the Locker"] = function()
		local store = SliceFocusMaps.get("STORE-01") :: any
		Expect.truthy(store)
		Expect.equal(store.initialFocus, "shelf")
		Expect.truthy(store.nodes.shelf.group)
		Expect.equal(store.nodes.shelf.left, "mirror")
		Expect.equal(store.nodes.shelf.down, "action")
		Expect.equal(store.back.kind, "close")
		Expect.deepEqual(SliceFocusMaps.problems(), {})
	end,
}
