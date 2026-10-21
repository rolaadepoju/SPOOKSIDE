--!strict
-- Two Shop rules: (A) the candle-10 MASTERED (Night-Gold) skin of every monster is shelved as a LOCKED,
-- previewable goal (no price, no ticket, no equip; the server refuses it until earned and claimed), and
-- (B) the emote slot limit (4, or 6 with Emote Wheel+) reaches the Shop view, so slots 5 and 6 are
-- used, show as equipped, and quick-equip fills the first EMPTY valid slot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local LaunchStore = require(Shared.Meta.LaunchStore)
local MasteryConfig = require(Shared.Economy.MasteryConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)
local ShopSceneView = require(Shared.UX.ShopSceneView)

local CATALOG = Fakes.finishedLaunchCatalog()
local MONSTERS = {
	"werewolf",
	"witch",
	"ghost",
	"skeleton",
	"vampire",
	"mummy",
	"patchwork",
	"scarecrow",
	"gargoyle",
	"slime",
}
local STARTERS = { "werewolf", "witch", "ghost", "skeleton" }
local EMOTE = "vampire_emote_coin"

local function profileOf(owned: { string }): any
	local profile: any = ProfileSchema.default()
	for _, id in owned do
		profile.Inventory.Monsters[id] = true
	end
	profile.Wallet.Coins = 100000
	profile.Progression.Level = 5
	return profile
end

local function setMastery(profile: any, monster: string, candles: number)
	local xp = if candles == 0 then 0 else MasteryConfig.LEVEL_XP[candles]
	profile.MonsterMastery[monster] = { XP = xp, Level = candles + 1, Claimed = {} }
end

local function viewOf(profile: any, emoteSlots: number?): ShopSceneView.View
	return ShopSceneView.build({ store = { preview = true, coins = true } }, {
		vampire = true,
		catalog = LaunchStore.view(profile, CATALOG),
		emoteSlots = emoteSlots,
	})
end

local function entryOf(view: ShopSceneView.View, id: string): ShopCosmeticsView.Entry
	return ShopCosmeticsView.find(view.cosmetics, id) :: ShopCosmeticsView.Entry
end

return {
	["every monster's MASTERED skin is a locked goal: no price, no ticket, the candle named"] = function()
		local view = viewOf(profileOf(STARTERS))
		for _, monster in MONSTERS do
			local entry = entryOf(view, monster .. "_skin_mastered")
			Expect.truthy(entry ~= nil, monster)
			Expect.truthy(entry.masteredLocked, monster)
			Expect.equal(entry.shelf, "skins")
			Expect.falsy(entry.owned)
			Expect.falsy(entry.canBuy)
			Expect.equal(entry.coins, nil)
			Expect.equal(entry.robux, nil)
			Expect.equal(entry.productId, 0)
			local locked = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
			Expect.equal(locked.action, "viewMastery", monster)
			Expect.equal(locked.priceText, nil, monster)
			Expect.equal(locked.label, "VIEW MASTERY", monster)
			Expect.equal(ShopCosmeticsView.priceCount(entry, ShopCosmeticsView.idle()), 0)
			local line = ShopCosmeticsView.slip(entry, true).line
			Expect.truthy(
				string.find(line, ShopCosmeticsView.MASTERED_LOCKED_LINE, 1, true) == 1,
				line
			)
		end
		Expect.equal(ShopCosmeticsView.MASTERED_LOCKED_LINE, "MASTERED — Unlock at Candle 10")
	end,

	["a MASTERED skin of a monster not owned also says to unlock the monster; an owned one does not"] = function()
		local view = viewOf(profileOf(STARTERS))
		local unowned = ShopCosmeticsView.slip(entryOf(view, "gargoyle_skin_mastered"), true)
		Expect.equal(unowned.line, "MASTERED — Unlock at Candle 10\nUnlock the Gargoyle first.")
		local owned = ShopCosmeticsView.slip(entryOf(view, "ghost_skin_mastered"), true)
		Expect.equal(owned.line, "MASTERED — Unlock at Candle 10")
		Expect.equal(owned.stamp, "MASTERY")
	end,

	["only the MASTERED skin is a goal: the rest of the unowned Mastery ladder stays hidden"] = function()
		local view = viewOf(profileOf(STARTERS))
		for _, list in
			{
				view.cosmetics.skins,
				view.cosmetics.emotes,
				view.cosmetics.animations,
				view.cosmetics.tags,
				view.cosmetics.flair,
			}
		do
			for _, entry in list do
				if entry.acquire == "MASTERY" then
					Expect.truthy(entry.masteredLocked, entry.id)
					Expect.truthy(string.find(entry.id, "_skin_mastered", 1, true), entry.id)
				end
			end
		end
		-- Locked goals sit after anything the player can act on, and never reach FEATURED.
		local skins = view.cosmetics.skins
		local seenLocked = false
		for _, entry in skins do
			if entry.masteredLocked then
				seenLocked = true
			else
				Expect.falsy(seenLocked, "a locked goal came before " .. entry.id)
			end
		end
		for _, entry in view.cosmetics.featured do
			Expect.falsy(entry.masteredLocked)
		end
	end,

	["previewing a locked MASTERED skin sends nothing: no action on its ticket"] = function()
		local view = viewOf(profileOf(STARTERS))
		local st = ShopSceneView.selectItem(
			view,
			{ category = "skins", pack = "STASH" },
			"witch_skin_mastered"
		)
		local selected = ShopSceneView.entry(view, st) :: ShopCosmeticsView.Entry
		Expect.equal(selected.id, "witch_skin_mastered")
		-- Its only action leads to the Witch's Mastery track; nothing can be bought or worn.
		Expect.equal(
			(ShopCosmeticsView.ticket(selected, ShopCosmeticsView.idle()) :: any).action,
			"viewMastery"
		)
	end,

	["once earned and claimed the MASTERED skin is OWNED and equips as normal"] = function()
		local profile = profileOf(STARTERS)
		setMastery(profile, "witch", 10)
		Expect.truthy(LaunchStore.claimMastery(profile, CATALOG, "witch", 10, 1).ok)
		local entry = entryOf(viewOf(profile), "witch_skin_mastered")
		Expect.falsy(entry.masteredLocked)
		Expect.truthy(entry.owned)
		local ticket = ShopCosmeticsView.ticket(entry, ShopCosmeticsView.idle()) :: any
		Expect.equal(ticket.action, "equip")
		Expect.equal(ticket.label, "EQUIP NOW")
		Expect.truthy(
			LaunchStore.equip(profile, CATALOG, "skin", "witch_skin_mastered", "witch").ok
		)
		Expect.truthy(entryOf(viewOf(profile), "witch_skin_mastered").equipped)
	end,

	["server: an unearned MASTERED skin cannot be equipped, claimed early or bought"] = function()
		local profile = profileOf(STARTERS)
		-- Not earned (the view's locked state is only a hint; the equip intent decides).
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "witch_skin_mastered", "witch").reason,
			"MASTERY_NOT_EARNED"
		)
		setMastery(profile, "witch", 9)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "witch_skin_mastered", "witch").reason,
			"MASTERY_NOT_EARNED"
		)
		Expect.equal(
			LaunchStore.claimMastery(profile, CATALOG, "witch", 10, 1).reason,
			"MASTERY_NOT_EARNED"
		)
		-- Candle 10 lit but not claimed: still not wearable.
		setMastery(profile, "witch", 10)
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "witch_skin_mastered", "witch").reason,
			"NOT_OWNED"
		)
		-- A monster the player does not own.
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "skin", "gargoyle_skin_mastered", "gargoyle").reason,
			"MONSTER_NOT_OWNED"
		)
		Expect.equal(
			LaunchStore.buyCosmetic(profile, CATALOG, "m1", "witch_skin_mastered", 1).reason,
			"NOT_FOR_SALE"
		)
		Expect.falsy(LaunchStore.ownsItem(profile, "witch_skin_mastered"))
	end,

	["emote slots: owners fill the first EMPTY slot, including 5 and 6; non-owners keep four"] = function()
		local full4 = { emote1 = "a", emote2 = "b", emote3 = "c", emote4 = "d" }
		local profile = profileOf({ "werewolf", "witch", "ghost", "skeleton", "vampire" })
		local owner = entryOf(viewOf(profile, 6), EMOTE)
		Expect.equal(ShopCosmeticsView.slotFor(owner, {}, 6), "emote1")
		Expect.equal(ShopCosmeticsView.slotFor(owner, { emote1 = "a" }, 6), "emote2")
		-- A gap is filled before a later slot, never overwritten.
		Expect.equal(ShopCosmeticsView.slotFor(owner, { emote1 = "a", emote3 = "c" }, 6), "emote2")
		Expect.equal(ShopCosmeticsView.slotFor(owner, full4, 6), "emote5")
		Expect.equal(
			ShopCosmeticsView.slotFor(
				owner,
				{ emote1 = "a", emote2 = "b", emote3 = "c", emote4 = "d", emote5 = "e" },
				6
			),
			"emote6"
		)
		-- All six taken: a deliberate replace of emote1.
		local full6 =
			{ emote1 = "a", emote2 = "b", emote3 = "c", emote4 = "d", emote5 = "e", emote6 = "f" }
		Expect.equal(ShopCosmeticsView.slotFor(owner, full6, 6), "emote1")
		-- A non-owner (limit 4, or no limit given) never gets slot 5 or 6.
		Expect.equal(ShopCosmeticsView.slotFor(owner, full4, 4), "emote1")
		Expect.equal(ShopCosmeticsView.slotFor(owner, full4), "emote1")
		Expect.equal(ShopCosmeticsView.slotFor(owner, full4, nil), "emote1")
	end,

	["emote slots: an emote in slot 5 or 6 shows as equipped, and the limit reaches the built view"] = function()
		local profile = profileOf({ "werewolf", "witch", "ghost", "skeleton", "vampire" })
		Expect.truthy(LaunchStore.buyCosmetic(profile, CATALOG, "req-e", EMOTE, 1000).ok)
		-- Fill emote1-4 with other emotes' ids on the profile; the shop must offer emote5.
		local equipped: { [string]: string } = {}
		profile.Store.Equipped.vampire = equipped
		for index = 1, 4 do
			equipped["emote" .. index] = "filler_" .. index
		end
		Expect.equal(entryOf(viewOf(profile, 6), EMOTE).slot, "emote5")
		Expect.equal(entryOf(viewOf(profile, nil), EMOTE).slot, "emote1")
		Expect.equal(entryOf(viewOf(profile, 4), EMOTE).slot, "emote1")
		-- Server: with the pass emote5 is accepted; without it, SLOT_LOCKED.
		Expect.equal(
			LaunchStore.equip(profile, CATALOG, "emote5", EMOTE, "vampire", 4).reason,
			"SLOT_LOCKED"
		)
		Expect.truthy(LaunchStore.equip(profile, CATALOG, "emote5", EMOTE, "vampire", 6).ok)
		Expect.truthy(entryOf(viewOf(profile, 6), EMOTE).equipped)
		Expect.equal(entryOf(viewOf(profile, 6), EMOTE).slot, "emote5")
		-- And in slot 6.
		Expect.truthy(LaunchStore.equip(profile, CATALOG, "emote6", EMOTE, "vampire", 6).ok)
		equipped.emote5 = "filler_5"
		Expect.truthy(entryOf(viewOf(profile, 6), EMOTE).equipped)
	end,
}
