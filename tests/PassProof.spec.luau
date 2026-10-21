--!strict
-- The Midnight Mail proof (docs/launch/PASS_REWARD_PROOF.md): the real 30-tier pass, both tracks,
-- built from the shipping catalog. Every configured reward exists, is finished and pass-only; tier
-- boundaries; several tiers in one grant; every free reward without Premium; Premium bought after
-- the tiers were earned; a replayed receipt; duplicate claims; every wearable reward equips.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local BattlePass = require(Shared.Seasons.BattlePass)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local LiveConfig = require(Shared.Flags.LiveConfig)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = LaunchCatalog.DEFAULT
local DEF = PassCatalog.MIDNIGHT_MAIL
local CONFIG = LiveConfig.resolve({ battlePass = true }, nil, nil)

local function ids(): { string }
	local out = {}
	for tier = 1, 30 do
		local row = DEF.rows[tier]
		if row and row.free then
			table.insert(out, row.free)
		end
		if row and row.premium then
			table.insert(out, row.premium)
		end
	end
	return out
end

-- The slot a pass item equips into (nil when it is not worn: a stamp).
local function slotFor(kind: string): string?
	if kind == "emote" then
		return "emote1"
	elseif kind == "stamp" then
		return nil
	end
	return kind
end

return {
	["Midnight Mail: thirty tiers, every reward real, finished and pass-only, 399 planned"] = function()
		Expect.deepEqual(PassCatalog.validate(DEF, CATALOG), {})
		Expect.deepEqual(PassCatalog.unfinishedPremium(DEF, CATALOG), {}, "every premium row ships")
		Expect.equal(DEF.premiumRobux, 399)
		for tier = 1, 30 do
			Expect.truthy(
				DEF.rows[tier] and DEF.rows[tier].premium,
				"tier " .. tier .. " has a premium reward"
			)
		end
		for _, id in ids() do
			local item = CATALOG.byId[id]
			Expect.truthy(item, id .. " is in the catalog")
			local row = item :: LaunchCatalog.Item
			Expect.truthy(CosmeticReadiness.isFinished(row), id .. " is finished")
			Expect.truthy(LaunchCatalog.has(row, "PASS"), id .. " is a pass reward")
			Expect.falsy(LaunchCatalog.has(row, "COINS"), id .. " is not sold for Coins")
			Expect.falsy(LaunchCatalog.has(row, "ROBUX"), id .. " is not sold for Robux")
			Expect.falsy(row.crateEligible, id .. " never rolls from a crate")
			Expect.falsy(row.kind == "monster", id .. " is never a monster")
		end
		-- Premium sells only with a product and every premium row finished.
		Expect.falsy(PassCatalog.premiumSellable(DEF, 0, CATALOG))
		Expect.truthy(PassCatalog.premiumSellable(DEF, 3720171610, CATALOG))
	end,

	["tier boundaries, several tiers in one grant, and the whole free track without Premium"] = function()
		local pass = PassCatalog.build(DEF, CATALOG)
		Expect.equal(#pass.tiers, 30)
		local profile: any = ProfileSchema.default()
		BattlePass.ensureSeason(profile, pass)
		local tenXp = pass.tiers[10].xp
		profile.BattlePass.XP = tenXp - 1
		Expect.equal(BattlePass.tierFor(pass, profile.BattlePass.XP), 9, "one point short")
		BattlePass.addXp(profile, pass, 1)
		Expect.equal(BattlePass.tierFor(pass, profile.BattlePass.XP), 10, "at the boundary")
		Expect.equal(
			BattlePass.claim(profile, pass, 11, "free", CONFIG, 1).reason,
			"tierLocked",
			"tier 11 not yet"
		)
		-- One big grant crosses many tiers at once.
		BattlePass.addXp(profile, pass, pass.tiers[30].xp - profile.BattlePass.XP)
		Expect.equal(BattlePass.tierFor(pass, profile.BattlePass.XP), 30)
		local coinsBefore = profile.Wallet.Coins
		for tier = 1, 30 do
			local free = pass.tiers[tier].free
			local claim = BattlePass.claim(profile, pass, tier, "free", CONFIG, 10)
			if free then
				Expect.truthy(claim.ok, "free tier " .. tier)
				Expect.equal(
					BattlePass.claim(profile, pass, tier, "free", CONFIG, 11).reason,
					"alreadyClaimed"
				)
			else
				Expect.equal(claim.reason, "noReward", "free tier " .. tier)
			end
			Expect.equal(
				BattlePass.claim(profile, pass, tier, "premium", CONFIG, 12).reason,
				"premiumRequired",
				"premium tier " .. tier
			)
		end
		Expect.truthy(profile.Wallet.Coins > coinsBefore, "the free track's Coins were paid")
		for tier = 1, 30 do
			local row = DEF.rows[tier]
			if row and row.free then
				Expect.truthy(profile.Inventory.Cosmetics[row.free], row.free .. " owned")
			end
		end
	end,

	["Premium bought after the tiers: every premium reward claims once; a replayed receipt adds nothing"] = function()
		local pass = PassCatalog.build(DEF, CATALOG)
		local profile: any = ProfileSchema.default()
		for _, monsterId in LaunchCatalog.monsterIds() do
			profile.Inventory.Monsters[monsterId] = true
		end
		BattlePass.addXp(profile, pass, pass.tiers[30].xp)
		Expect.truthy(BattlePass.grantPremium(profile, pass, "receipt-1", 100).ok)
		local replay = BattlePass.grantPremium(profile, pass, "receipt-1", 101)
		Expect.falsy(
			replay.ok and not (replay :: any).replay,
			"the same receipt never processes twice"
		)
		for tier = 1, 30 do
			Expect.truthy(
				BattlePass.claim(profile, pass, tier, "premium", CONFIG, 200).ok,
				"premium " .. tier
			)
			Expect.equal(
				BattlePass.claim(profile, pass, tier, "premium", CONFIG, 201).reason,
				"alreadyClaimed"
			)
		end
		-- Every wearable reward, free and premium, equips into its own slot.
		for tier = 1, 30 do
			BattlePass.claim(profile, pass, tier, "free", CONFIG, 300)
		end
		for _, id in ids() do
			Expect.truthy(profile.Inventory.Cosmetics[id], id .. " owned")
			local item = CATALOG.byId[id] :: LaunchCatalog.Item
			local slot = slotFor(item.kind)
			if slot then
				local isProfile = select(2, LaunchCatalog.slotKind(slot))
				local monster = if isProfile then nil else (item.monsterId or "witch")
				local worn = LaunchStore.equip(profile, CATALOG, slot, id, monster)
				Expect.truthy(
					worn.ok,
					id .. " equips into " .. slot .. ": " .. tostring(worn.reason)
				)
			end
		end
	end,
}
