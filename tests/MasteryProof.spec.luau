--!strict
-- The Mastery reward proof (docs/launch/MASTERY_REWARD_PROOF.md): for every launch monster, every
-- candle's reward is a real, finished catalog row that is granted exactly once when the candle is
-- lit and claimed, lands in the inventory, equips into its own slot on its own monster only, and is
-- refused before the candle is lit. One spec walks all ten monsters × eleven rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = LaunchCatalog.DEFAULT

-- Candle → the reward suffixes on that rung (LaunchCatalog LADDER).
local RUNGS: { [number]: { string } } = {
	[1] = { "stamp" },
	[2] = { "emote_mastery" },
	[3] = { "title_mastery" },
	[4] = { "inkwork_mastery" },
	[5] = { "pose_mastery" },
	[6] = { "idle_mastery" },
	[7] = { "badge_mastery" },
	[8] = { "vfx_mastery" },
	[9] = { "ready_mastery" },
	[10] = { "pose_mastered", "skin_mastered" },
}

-- The slot an item of `kind` equips into (nil: shown on the profile, never worn).
local function slotFor(kind: string): string?
	if kind == "emote" then
		return "emote1"
	elseif kind == "stamp" then
		return nil
	end
	return kind
end

local function profileAt(monsterId: string, candles: number): any
	local profile: any = ProfileSchema.default()
	profile.Inventory.Monsters[monsterId] = true
	local xp = if candles <= 0 then 0 else MonsterMastery.thresholdFor(candles) :: number
	profile.MonsterMastery[monsterId] = { XP = xp, Level = candles + 1, Claimed = {} }
	return profile
end

return {
	["every monster's eleven Mastery rewards exist, are finished and earned only"] = function()
		local monsters = LaunchCatalog.monsterIds()
		Expect.equal(#monsters, 10)
		for _, monsterId in monsters do
			for candle, suffixes in RUNGS do
				for _, suffix in suffixes do
					local id = monsterId .. "_" .. suffix
					local item = CATALOG.byId[id]
					Expect.truthy(item, id .. " is in the catalog")
					local row = item :: LaunchCatalog.Item
					Expect.equal(row.candle, candle, id)
					Expect.equal(row.monsterId, monsterId, id)
					Expect.truthy(CosmeticReadiness.isFinished(row), id .. " is finished")
					Expect.deepEqual(row.acquisition, { "MASTERY" }, id .. " is earned only")
					Expect.falsy(row.crateEligible, id)
					Expect.equal(row.coins, nil, id .. " has no Coin price")
					Expect.equal(row.robux, nil, id .. " has no Robux price")
				end
			end
		end
	end,

	["a mastered profile claims each candle once and wears every reward in its own slot"] = function()
		for _, monsterId in LaunchCatalog.monsterIds() do
			local profile = profileAt(monsterId, MonsterMastery.CANDLES)
			for candle, suffixes in RUNGS do
				local claim = LaunchStore.claimMastery(profile, CATALOG, monsterId, candle, 1000)
				Expect.truthy(claim.ok, monsterId .. " candle " .. candle)
				local granted = table.clone((claim :: any).granted)
				table.sort(granted)
				local expected = {}
				for _, suffix in suffixes do
					table.insert(expected, monsterId .. "_" .. suffix)
				end
				table.sort(expected)
				Expect.deepEqual(granted, expected, monsterId .. " candle " .. candle .. " grants")
				-- Idempotent: a second claim grants nothing more.
				local again = LaunchStore.claimMastery(profile, CATALOG, monsterId, candle, 1001)
				Expect.falsy(again.ok)
				Expect.equal(again.reason, "ALREADY_CLAIMED")
				for _, id in expected do
					Expect.truthy(profile.Inventory.Cosmetics[id], id .. " owned")
					local item = CATALOG.byId[id] :: LaunchCatalog.Item
					local slot = slotFor(item.kind)
					if slot then
						local isProfile = select(2, LaunchCatalog.slotKind(slot))
						local worn = LaunchStore.equip(
							profile,
							CATALOG,
							slot,
							id,
							if isProfile then nil else monsterId
						)
						Expect.truthy(
							worn.ok,
							id .. " equips into " .. slot .. ": " .. tostring(worn.reason)
						)
					end
				end
			end
		end
	end,

	["one candle short: the MASTERED rung is refused, and wears nowhere else"] = function()
		for _, monsterId in LaunchCatalog.monsterIds() do
			local profile = profileAt(monsterId, MonsterMastery.CANDLES - 1)
			local refused = LaunchStore.claimMastery(profile, CATALOG, monsterId, 10, 1000)
			Expect.equal(refused.reason, "MASTERY_NOT_EARNED", monsterId)
			local skin = monsterId .. "_skin_mastered"
			Expect.falsy(LaunchStore.equip(profile, CATALOG, "skin", skin, monsterId).ok, skin)
			Expect.truthy(LaunchStore.claimMastery(profile, CATALOG, monsterId, 9, 1000).ok)
			-- The threshold crossed by one more point of Mastery XP: candle 10 claims once.
			profile.MonsterMastery[monsterId].XP = MonsterMastery.thresholdFor(10) :: number
			Expect.truthy(LaunchStore.claimMastery(profile, CATALOG, monsterId, 10, 1002).ok)
			Expect.truthy(LaunchStore.equip(profile, CATALOG, "skin", skin, monsterId).ok)
		end
		-- Another monster's MASTERED skin never fits.
		local profile = profileAt("witch", 10)
		profile.Inventory.Monsters.ghost = true
		Expect.truthy(LaunchStore.claimMastery(profile, CATALOG, "witch", 10, 1000).ok)
		Expect.falsy(LaunchStore.equip(profile, CATALOG, "skin", "witch_skin_mastered", "ghost").ok)
	end,
}
