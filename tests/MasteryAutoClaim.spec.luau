--!strict
-- Earned Mastery rewards reach the player without a request (Meta/LaunchStore.claimLitMastery): a
-- match that lights a candle claims its rewards in settlement, and the store catalog claims any lit
-- candle still unclaimed (lit on another server, by a DEV command or before claims were automatic)
-- before it answers. Each candle is claimed once; an unowned monster's candles are never claimed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local Shared = ReplicatedStorage.Shared
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local MatchResult = require(Shared.Match.MatchResult)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = LaunchCatalog.DEFAULT
local PLAYER = { level = 8, graduated = true }

local function atCandles(profile: any, monsterId: string, candles: number)
	local xp = if candles <= 0 then 0 else MonsterMastery.thresholdFor(candles) :: number
	profile.MonsterMastery[monsterId] = { XP = xp, Level = candles + 1, Claimed = {} }
end

return {
	["every lit candle of an owned monster is claimed once, with its rewards in the inventory"] = function()
		local profile: any = ProfileSchema.default()
		profile.Inventory.Monsters.ghost = true
		atCandles(profile, "ghost", 9)
		Expect.truthy(LaunchStore.masteryPending(profile, CATALOG))
		local granted = LaunchStore.claimLitMastery(profile, CATALOG, 1000)
		Expect.equal(#granted, 9, "one reward per candle 1-9")
		for _, id in
			{ "ghost_stamp", "ghost_emote_mastery", "ghost_idle_mastery", "ghost_ready_mastery" }
		do
			Expect.truthy(profile.Inventory.Cosmetics[id], id .. " is owned")
		end
		Expect.falsy(profile.Inventory.Cosmetics.ghost_skin_mastered, "candle 10 is not lit")
		for candle = 1, 9 do
			Expect.truthy(LaunchStore.masteryClaimed(profile, "ghost", candle))
		end
		Expect.falsy(LaunchStore.masteryPending(profile, CATALOG))
		Expect.equal(#LaunchStore.claimLitMastery(profile, CATALOG, 1001), 0, "never twice")
		-- A claimed reward equips on its own monster.
		local equip =
			LaunchStore.equip(profile, CATALOG, "readyAnim", "ghost_ready_mastery", "ghost")
		Expect.truthy(equip.ok, tostring((equip :: any).reason))
	end,

	["an unowned monster's candles are never claimed"] = function()
		local profile: any = ProfileSchema.default()
		atCandles(profile, "vampire", 3)
		Expect.falsy(LaunchStore.masteryPending(profile, CATALOG))
		Expect.equal(#LaunchStore.claimLitMastery(profile, CATALOG, 1000), 0)
		Expect.falsy(profile.Inventory.Cosmetics.vampire_stamp)
	end,

	["a match that lights a candle grants its rewards in settlement, once"] = function()
		local profile: any = ProfileSchema.default()
		profile.Inventory.Monsters.witch = true
		-- One XP short of candle 1, so this round lights it.
		local threshold = MonsterMastery.thresholdFor(1) :: number
		profile.MonsterMastery.witch = { XP = threshold - 1, Level = 1, Claimed = {} }
		local entry = Fixtures.entry(7, { monster = "witch", score = 40, possession = 40 })
		local result = MatchResult.freeze(Fixtures.result("Casual", {
			entry,
			Fixtures.entry(8, { score = 10, possession = 10 }),
		}, { matchId = "m-autoclaim-01" }))
		local summary = MatchSettlement.settle(profile, result, 7, PLAYER, nil, 1)
		Expect.truthy(
			summary.mastery and summary.mastery.candlesAfter >= 1,
			"the round lit candle 1"
		)
		Expect.truthy(summary.masteryRewards, "the rewards are reported")
		Expect.truthy(profile.Inventory.Cosmetics.witch_stamp, "the candle-1 stamp is owned")
		Expect.truthy(LaunchStore.masteryClaimed(profile, "witch", 1))
		local again = MatchSettlement.settle(profile, result, 7, PLAYER, nil, 2)
		Expect.truthy(again.alreadySettled)
		Expect.equal(again.masteryRewards, nil, "a replay grants nothing")
	end,

	["the store catalog claims candles lit elsewhere before it answers"] = function()
		local hub = Fakes.platform({
			launchCatalog = CATALOG,
			role = "Hub",
			flags = { launchStore = true },
		})
		local p: any = hub.join(1, function(prof)
			prof.Progression.Level = 5
			prof.Inventory.Monsters.witch = true
			atCandles(prof, "witch", 3)
		end)
		Expect.falsy(p.Inventory.Cosmetics.witch_title_mastery, "not claimed yet")
		local answer = hub.request(1, "store.catalog", {})
		Expect.truthy(answer.ok, tostring(answer.code))
		local owned = false
		for _, item in answer.data.items do
			if item.id == "witch_title_mastery" then
				owned = item.owned == true
			end
		end
		Expect.truthy(owned, "the candle-3 title shows as owned in the same answer")
		Expect.truthy(p.Inventory.Cosmetics.witch_title_mastery)
		Expect.truthy(LaunchStore.masteryClaimed(p, "witch", 3))
	end,

	["buying a monster claims the candles it lit before it was owned"] = function()
		local profile: any = ProfileSchema.default()
		profile.Progression.Level = 8
		profile.Wallet.Coins = 5000
		atCandles(profile, "vampire", 2)
		Expect.falsy(LaunchStore.masteryPending(profile, CATALOG), "not owned: nothing pending")
		local bought = LaunchStore.buyMonster(profile, CATALOG, "req-vamp-1", "vampire", 1000)
		Expect.truthy(bought.ok, tostring((bought :: any).reason))
		Expect.truthy(profile.Inventory.Cosmetics.vampire_stamp, "candle 1 claimed at purchase")
		Expect.truthy(LaunchStore.masteryClaimed(profile, "vampire", 2))
		Expect.falsy(LaunchStore.masteryPending(profile, CATALOG))
	end,
}
