--!strict
-- Cosmetic ownership/equip and the attack unlock economy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local CosmeticInventory = require(Shared.Meta.CosmeticInventory)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local RewardClaim = require(Shared.Entitlements.RewardClaim)

local CATALOG = CosmeticCatalog.new({
	{
		id = "title_rookie",
		category = "Title",
		displayName = "Rookie",
		status = "live",
		sources = {},
		starter = true,
	},
	{
		id = "banner_moon",
		category = "Banner",
		displayName = "Moon",
		status = "live",
		sources = { "battlePass" },
	},
	{
		id = "emote_wave",
		category = "Emote",
		displayName = "Wave",
		status = "live",
		sources = { "shop" },
	},
	{
		id = "vfx_pounce_ink",
		category = "AttackVFX",
		displayName = "Ink Pounce",
		status = "live",
		sources = { "mastery" },
		attack = "pounce",
	},
	{
		id = "pose_future",
		category = "VictoryPose",
		displayName = "Soon",
		status = "planned",
		sources = { "event" },
	},
})

-- A fixture "earned" attack for the unlock rules (no production attack is invented).
local FIXTURE = {
	id = "fixture_swipe",
	displayName = "Fixture",
	description = "",
	monster = "werewolf",
	behavior = "Pounce",
	tunables = {},
	carrier = "normal",
	unlock = { kind = "earned", mastery = 3, coins = 500 },
	trial = true,
	status = "live",
}
local function lookup(id: string): any
	return if id == FIXTURE.id then FIXTURE else nil
end

return {
	["catalog validation catches bad content"] = function()
		Expect.deepEqual(CosmeticCatalog.validate(CATALOG.list :: any), {})
		Expect.equal(#CosmeticCatalog.validate({
			{ id = "x", category = "Hat", displayName = "", status = "live", sources = { "shop" } },
			{
				id = "y",
				category = "AttackVFX",
				displayName = "",
				status = "live",
				sources = { "shop" },
			},
			{ id = "y", category = "Title", displayName = "", status = "live", sources = {} },
		} :: any), 4)
		Expect.equal(CosmeticCatalog.slotCategory("Emote:2"), "Emote")
		Expect.equal(CosmeticCatalog.slotCategory("Emote:9"), nil)
		Expect.equal(CosmeticCatalog.slotCategory("Badge:1"), "ProfileBadge")
		Expect.equal(CosmeticCatalog.slotCategory("ProfileBadge"), nil)
		Expect.equal(CosmeticCatalog.slotCategory("Title"), "Title")
		Expect.equal(CosmeticCatalog.slotCategory("Hat"), nil)
	end,

	["equip needs ownership, the right slot and a live item; starters are owned by everyone"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(CosmeticInventory.equip(profile, CATALOG, "Title", "title_rookie"), nil)
		Expect.equal(CosmeticInventory.equip(profile, CATALOG, "Banner", "banner_moon"), "notOwned")
		profile.Inventory.Cosmetics.banner_moon = true
		Expect.equal(CosmeticInventory.equip(profile, CATALOG, "Title", "banner_moon"), "wrongSlot")
		Expect.equal(CosmeticInventory.equip(profile, CATALOG, "Banner", "banner_moon"), nil)
		profile.Inventory.Cosmetics.vfx_pounce_ink = true
		Expect.equal(
			CosmeticInventory.equip(profile, CATALOG, "AttackVFX:hex_gust", "vfx_pounce_ink"),
			"wrongSlot"
		)
		Expect.equal(
			CosmeticInventory.equip(profile, CATALOG, "AttackVFX:pounce", "vfx_pounce_ink"),
			nil
		)
		profile.Inventory.Cosmetics.pose_future = true
		Expect.equal(
			CosmeticInventory.equip(profile, CATALOG, "VictoryPose", "pose_future"),
			"unavailable"
		)
		Expect.equal(
			CosmeticInventory.equip(profile, CATALOG, "Nope", "banner_moon"),
			"unknownSlot"
		)
		Expect.equal(CosmeticInventory.equip(profile, CATALOG, "Banner", nil), nil)
		Expect.deepEqual(
			CosmeticInventory.equipped(profile, CATALOG),
			{ Title = "title_rookie", ["AttackVFX:pounce"] = "vfx_pounce_ink" }
		)
		-- A revoked item stops showing as equipped.
		profile.Inventory.Cosmetics.vfx_pounce_ink = nil
		Expect.deepEqual(CosmeticInventory.equipped(profile, CATALOG), { Title = "title_rookie" })
	end,

	["old profiles gain the cosmetic loadout without a version bump"] = function()
		local old = ProfileSchema.default() :: any
		old.Loadout.Cosmetics = nil
		local loaded = ProfileMigrations.load(old)
		Expect.deepEqual(loaded.profile.Loadout.Cosmetics, {})
	end,

	["attack unlock: Mastery AND Coins, debited once, replay refused"] = function()
		local profile = ProfileSchema.default()
		profile.Wallet.Coins = 700
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 0, lookup), "masteryTooLow")
		profile.MonsterMastery.werewolf = { XP = 1300, Level = 1, Claimed = {} }
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 0, lookup), nil)
		Expect.equal(profile.Wallet.Coins, 200)
		Expect.truthy(profile.Inventory.Attacks[FIXTURE.id])
		Expect.equal(profile.Entitlements["unlock:attack:fixture_swipe"].Source, "unlock")
		Expect.equal(AttackUnlocks.unlock(profile, FIXTURE.id, nil, 1, lookup), "alreadyOwned")
		Expect.equal(profile.Wallet.Coins, 200)
		local poor = ProfileSchema.default()
		poor.MonsterMastery.werewolf = { XP = 99999, Level = 1, Claimed = {} }
		poor.Wallet.Coins = 499
		Expect.equal(AttackUnlocks.unlock(poor, FIXTURE.id, nil, 0, lookup), "insufficientCoins")
		Expect.equal(poor.Wallet.Coins, 499)
	end,

	["starters are owned, unknown attacks refused, flags respected, trials are server-lent only"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(AttackUnlocks.unlock(profile, "pounce", nil, 0), "alreadyOwned")
		Expect.equal(AttackUnlocks.unlock(profile, "made_up", nil, 0), "unknownAttack")
		local flagged = table.clone(FIXTURE) :: any
		flagged.featureFlag = "attack_fixture"
		Expect.equal(
			AttackUnlocks.unlock(profile, FIXTURE.id, { attack_fixture = true }, 0, function()
				return flagged
			end),
			"unavailable"
		)
		local ownership = AttackUnlocks.ownership(profile, { pounce = true, made_up = true })
		Expect.deepEqual(ownership.trials, {}) -- pounce is not a trial attack; unknown ids are ignored
	end,

	["no reward source but Mastery may grant an attack"] = function()
		for _, source in { "premium", "group", "code", "battlePass", "purchase", "creator" } do
			Expect.equal(#RewardClaim.problems({ attacks = { "pounce" } }, false), 1, source)
		end
	end,

	["gateway: locker.equip and unlock.attack answer with codes"] = function()
		local env = Fakes.platform().server.env
		env.cosmetics = CATALOG
		local hub = Fakes.platform({ env = env })
		local profile = hub.join(1)
		Expect.truthy(
			hub.request(1, "locker.equip", { slot = "Title", cosmeticId = "title_rookie" }).ok
		)
		Expect.equal(
			hub.request(1, "locker.equip", { slot = "Banner", cosmeticId = "banner_moon" }).code,
			"COSMETIC_NOT_OWNED"
		)
		Expect.equal(
			hub.request(1, "locker.equip", { slot = "Hat", cosmeticId = "banner_moon" }).code,
			"COSMETIC_INVALID"
		)
		Expect.equal(hub.request(1, "unlock.attack", { attackId = "pounce" }).code, "ALREADY_OWNED")
		Expect.equal(
			hub.request(1, "unlock.attack", { attackId = "pounce", coins = 0 }).code,
			"REQUEST_INVALID"
		)
		Expect.equal(profile.Loadout.Cosmetics.Title, "title_rookie")
	end,
}
