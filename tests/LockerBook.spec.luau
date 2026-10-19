--!strict
-- The Locker book (Screens/Hub/LockerBook over UX/LockerBookView, UX/MonsterSelectView and
-- UX/RosterView): own / equip / customize, not a storefront. All ten monsters sit in one roster with
-- no pages and continuous focus, a locked monster is previewable and points at the Shop, and the
-- wardrobe lists only what the player owns.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local LockerBookView = require(Shared.UX.LockerBookView)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterSelectView = require(Shared.UX.MonsterSelectView)
local RosterView = require(Shared.UX.RosterView)

-- A `store.catalog` answer in miniature: the Vampire's two skins (one owned), a universal result
-- pose proven for two monsters, two Vampire emotes and an unowned Witch skin.
local function catalog(): any
	return {
		coins = 900,
		level = 5,
		monsters = {},
		equipped = {
			vampire = { skin = "vampire_skin_alt", emote2 = "vampire_emote_coin" },
			witch = {},
		},
		items = {
			{
				id = "vampire_skin_alt",
				kind = "skin",
				monsterId = "vampire",
				displayName = "Moonlit Cut",
				owned = true,
			},
			{
				id = "vampire_skin_gold",
				kind = "skin",
				monsterId = "vampire",
				displayName = "Gilded",
				owned = false,
			},
			{
				id = "witch_skin_ember",
				kind = "skin",
				monsterId = "witch",
				displayName = "Ember Hat",
				owned = false,
			},
			{
				id = "vampire_emote_coin",
				kind = "emote",
				monsterId = "vampire",
				displayName = "Cape Flourish",
				owned = true,
			},
			{
				id = "vampire_emote_bow",
				kind = "emote",
				monsterId = "vampire",
				displayName = "Deep Bow",
				owned = true,
			},
			{
				id = "pose_shared",
				kind = "resultPose",
				displayName = "Victory Lean",
				owned = true,
				compatibility = { "vampire", "mummy" },
			},
		},
	}
end

return {
	["the Locker roster is the same ten, in one logical list with continuous focus"] = function()
		local selection = MonsterSelectView.newSelection(nil, "werewolf")
		local entries = MonsterSelectView.rail(selection)
		Expect.equal(#entries, 10)
		Expect.equal(#MonsterCatalog.playable(), 10)
		-- The Locker's own room (inside a book sheet) still gives every monster a rect.
		for _, room in { { 732, 420 }, { 560, 300 }, { 330, 300 } } do
			local layout = MonsterSelectView.rosterLayout(room[1], room[2], 10, { maxCardH = 150 })
			Expect.equal(#layout.rects, 10)
		end
		local at: string? = entries[1].id
		for index = 1, 10 do
			Expect.equal(at, entries[index].id)
			at = MonsterSelectView.neighbor(at, "right", 5)
		end
		Expect.equal(at, entries[1].id)
	end,

	["a locked Coin monster in the Locker is previewable: 600 Coins and a Shop action, no buying"] = function()
		local view = { level = 5, monsters = {} }
		local lock = RosterView.lockInfo(view, "mummy", true)
		Expect.equal(lock.price, 600)
		Expect.equal(lock.line, "600 Coins")
		Expect.truthy(lock.shop)
		Expect.equal(lock.shopText, "Unlock in Shop")
		local state = LockerBookView.state(false, false, false, lock.line)
		Expect.equal(state.tone, "locked")
		Expect.falsy(state.canEquip, "a locked monster cannot be equipped")
		Expect.equal(state.text, "600 Coins")
	end,

	["owned, equipped and in-round states keep EQUIP honest"] = function()
		Expect.truthy(LockerBookView.state(true, false, false).canEquip)
		Expect.equal(LockerBookView.state(true, true, false).tone, "equipped")
		Expect.falsy(LockerBookView.state(true, true, false).canEquip)
		Expect.falsy(LockerBookView.state(true, false, true).canEquip, "no hot-swap in a round")
	end,

	["the wardrobe lists only owned skins, with Default first and the worn one active"] = function()
		local wardrobe = LockerBookView.build(catalog(), "vampire") :: LockerBookView.Cosmetics
		local skin = wardrobe.rows[1]
		Expect.equal(skin.slot, "skin")
		Expect.equal(skin.current, "Moonlit Cut")
		Expect.equal(#skin.choices, 2, "Default and the one owned skin")
		Expect.equal(skin.choices[1].id, nil)
		Expect.equal(skin.choices[1].name, "Default")
		Expect.falsy(skin.choices[1].active)
		Expect.equal(skin.choices[2].id, "vampire_skin_alt")
		Expect.truthy(skin.choices[2].active)
		Expect.equal(skin.note, nil)
		-- An unowned skin never appears.
		for _, choice in skin.choices do
			Expect.truthy(choice.id ~= "vampire_skin_gold")
		end
	end,

	["an empty slot says so briefly; nothing is invented"] = function()
		local wardrobe = LockerBookView.build(catalog(), "witch") :: LockerBookView.Cosmetics
		local skin = wardrobe.rows[1]
		Expect.equal(skin.current, "Default")
		Expect.equal(#skin.choices, 1)
		Expect.equal(skin.note, "None owned yet")
		Expect.equal(wardrobe.emotes.note, "None owned yet")
		for _, slot in wardrobe.emotes.slots do
			Expect.equal(slot.name, "Empty")
			Expect.equal(slot.itemId, nil)
		end
		Expect.equal(#wardrobe.emotes.spare, 0)
	end,

	["emotes: the worn one fills its slot, the other waits as a spare for the first free slot"] = function()
		local wardrobe = LockerBookView.build(catalog(), "vampire") :: LockerBookView.Cosmetics
		local emotes = wardrobe.emotes
		Expect.equal(#emotes.slots, 4)
		Expect.equal(emotes.slots[2].itemId, "vampire_emote_coin")
		Expect.equal(emotes.slots[2].name, "Cape Flourish")
		Expect.equal(emotes.slots[1].name, "Empty")
		Expect.equal(#emotes.spare, 1)
		Expect.equal(emotes.spare[1].id, "vampire_emote_bow")
		Expect.equal(emotes.freeSlot, "emote1")
	end,

	["a universal item shows only on the monsters it is proven for"] = function()
		local vampire = LockerBookView.build(catalog(), "vampire") :: LockerBookView.Cosmetics
		local witch = LockerBookView.build(catalog(), "witch") :: LockerBookView.Cosmetics
		local function poseRow(w: LockerBookView.Cosmetics): LockerBookView.Row
			for _, row in w.rows do
				if row.slot == "resultPose" then
					return row
				end
			end
			error("no result pose row")
		end
		Expect.equal(#poseRow(vampire).choices, 2)
		Expect.equal(poseRow(vampire).choices[2].name, "Victory Lean")
		Expect.equal(#poseRow(witch).choices, 1, "Witch is not in its compatibility list")
	end,

	["the equip request names slot, item and monster only; Default clears the slot"] = function()
		Expect.deepEqual(
			LockerBookView.equipRequest("vampire", "skin", "vampire_skin_alt"),
			{ slot = "skin", itemId = "vampire_skin_alt", monsterId = "vampire" }
		)
		local clear = LockerBookView.equipRequest("vampire", "skin", nil)
		Expect.equal(clear.itemId, nil)
		Expect.equal(clear.slot, "skin")
		local itemId, name = LockerBookView.look(catalog(), "vampire")
		Expect.equal(itemId, "vampire_skin_alt")
		Expect.equal(name, "Moonlit Cut")
		local plain, plainName = LockerBookView.look(catalog(), "witch")
		Expect.equal(plain, nil)
		Expect.equal(plainName, "Default")
		Expect.equal(LockerBookView.build(nil, "vampire"), nil, "no catalog yet: no wardrobe")
	end,

	["the identity shelf lists only owned, finished profile items with their worn state"] = function()
		local answer: any = {
			profileEquipped = { title = "title_gravedigger", banner = "banner_tea_stain" },
			items = {
				{
					id = "title_gravedigger",
					kind = "title",
					displayName = "Gravedigger",
					owned = true,
				},
				{ id = "title_night_owl", kind = "title", displayName = "Night Owl", owned = true },
				{
					id = "title_moth_collector",
					kind = "title",
					displayName = "Moth",
					owned = false,
				},
				{
					id = "nameplate_moth_wing",
					kind = "nameplate",
					displayName = "Moth Wing",
					owned = true,
					previewRef = "style:moth_wing",
				},
				{
					id = "banner_tea_stain",
					kind = "banner",
					displayName = "Tea Stain",
					owned = true,
					previewRef = "style:tea_stain",
				},
				{
					id = "badge_unfinished",
					kind = "badge",
					displayName = "Unfinished",
					owned = true,
					finished = false,
				},
				{ id = "vampire_skin_alt", kind = "skin", displayName = "Skin", owned = true },
			},
		}
		local view = LockerBookView.identity(answer) :: LockerBookView.Identity
		Expect.truthy(view.any)
		Expect.equal(view.emptyLine, nil)
		Expect.deepEqual(
			{ view.rows[1].slot, view.rows[2].slot, view.rows[3].slot, view.rows[4].slot },
			{ "title", "nameplate", "banner", "badge" }
		)
		local titles = view.rows[1]
		Expect.equal(#titles.items, 2, "the unowned title is not listed")
		Expect.equal(titles.items[1].name, "Gravedigger")
		Expect.truthy(titles.items[1].active)
		Expect.falsy(titles.items[2].active)
		Expect.equal(titles.current, "Gravedigger")
		Expect.equal(titles.currentId, "title_gravedigger")
		Expect.equal(titles.items[1].style, nil, "a plain title has no style")
		Expect.equal(view.rows[2].items[1].style, "moth_wing")
		Expect.equal(view.rows[2].current, "None")
		Expect.equal(view.rows[3].items[1].style, "tea_stain")
		Expect.equal(#view.rows[4].items, 0, "an unfinished item is not offered")
		Expect.equal(view.rows[4].note, "None owned yet")
		Expect.equal(LockerBookView.identity(nil), nil, "no catalog yet")
	end,

	["an empty identity shelf says so and points at the Shop"] = function()
		local view =
			LockerBookView.identity({ items = {}, profileEquipped = {} }) :: LockerBookView.Identity
		Expect.falsy(view.any)
		Expect.truthy(string.find(view.emptyLine :: string, "Shop", 1, true) ~= nil)
		Expect.truthy(string.find(view.shopLine, "Shop", 1, true) ~= nil)
	end,

	["the identity equip request has no monster; the worn item offers Unequip"] = function()
		Expect.deepEqual(
			LockerBookView.identityEquipRequest("banner", "banner_tea_stain"),
			{ slot = "banner", itemId = "banner_tea_stain" }
		)
		Expect.equal(LockerBookView.identityEquipRequest("banner", nil).itemId, nil)
		local worn = { id = "t", name = "T", kind = "title", active = true }
		local spare = { id = "u", name = "U", kind = "title", active = false }
		Expect.deepEqual(LockerBookView.identityAction(worn), { label = "Unequip", itemId = nil })
		Expect.deepEqual(LockerBookView.identityAction(spare), { label = "Equip", itemId = "u" })
	end,
}
