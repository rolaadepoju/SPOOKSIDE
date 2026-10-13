--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local MatchResult = require(Shared.Match.MatchResult)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)
local StatsRecorder = require(Shared.Profile.StatsRecorder)

local function result(matchType: string, placement: number): MatchResult.Result
	return {
		matchId = "m-test-0001",
		matchType = matchType :: any,
		mode = "keep_the_pumpkin",
		map = "crooked_suburb",
		startedAt = 100,
		endedAt = 340,
		entries = {
			{
				userId = 7,
				placement = placement,
				score = 30,
				team = 0,
				monster = "ghost",
				attack = "phase_glide",
				possession = 30,
				longestPossession = 12,
				grabs = 4,
				steals = 2,
				recoveries = 1,
				forcedDrops = 1,
				chargedThrows = 1,
				bursts = 1,
				participated = true,
				finished = true,
			},
		},
	}
end

return {
	["a missing profile loads as a fresh default"] = function()
		local loaded = ProfileMigrations.load(nil)
		Expect.equal(loaded.profile.Version, ProfileSchema.VERSION)
		Expect.equal(loaded.readOnly, false)
		Expect.equal(loaded.profile.Progression.Level, 1)
	end,

	["the scaffold's version-0 shape migrates and keeps coins"] = function()
		local loaded = ProfileMigrations.load({ version = 0, coins = 250 })
		Expect.equal(loaded.migratedFrom, 0)
		Expect.equal(loaded.profile.Version, 1)
		Expect.equal(loaded.profile.Wallet.Coins, 250)
	end,

	["reconcile fills new fields but never overwrites data or drops catalog keys"] = function()
		local stored = ProfileSchema.default() :: any
		stored.Wallet.Coins = 99
		stored.Inventory.Skins["future_skin"] = true
		stored.BattlePass = nil -- pretend an older save lacked it
		local loaded = ProfileMigrations.load(stored)
		Expect.equal(loaded.profile.Wallet.Coins, 99)
		Expect.truthy(loaded.profile.Inventory.Skins["future_skin"])
		Expect.equal(loaded.profile.BattlePass.XP, 0)
	end,

	["a newer-than-known profile is read-only and untouched"] = function()
		local loaded = ProfileMigrations.load({ Version = ProfileSchema.VERSION + 1, Mystery = 1 })
		Expect.truthy(loaded.readOnly)
		Expect.equal((loaded.profile :: any).Mystery, 1)
	end,

	["every migration step exists"] = function()
		Expect.equal(ProfileMigrations.COUNT, ProfileSchema.VERSION)
	end,

	["reward grants are idempotent and keep provenance"] = function()
		local profile = ProfileSchema.default()
		local key = RewardLedger.matchKey("m-1", 7)
		Expect.truthy(RewardLedger.grant(profile, key, "match", { xp = 120, coins = 40 }, 10))
		Expect.falsy(RewardLedger.grant(profile, key, "match", { xp = 120, coins = 40 }, 11))
		Expect.equal(profile.Progression.LifetimeXP, 120)
		Expect.equal(profile.Wallet.Coins, 40)
		Expect.equal(profile.Entitlements[key].Source, "match")
		Expect.truthy(
			RewardLedger.grant(
				profile,
				"group:rolaworks:join",
				"group",
				{ coins = 100, cosmetics = { "banner_rolaworks" } },
				12
			)
		)
		Expect.truthy(profile.Inventory.Cosmetics["banner_rolaworks"])
		Expect.errors(function()
			RewardLedger.grant(profile, "x", "match", { coins = -5 }, 13)
		end)
		Expect.errors(function()
			RewardLedger.grant(profile, "y", "hacked" :: any, { coins = 5 }, 13)
		end)
	end,

	["casual results feed Career and Casual only"] = function()
		local profile = ProfileSchema.default()
		local written = StatsRecorder.record(profile, result("Casual", 1), 7)
		Expect.deepEqual(written, { "Career", "Casual" })
		Expect.equal(profile.CareerStats.Wins, 1)
		Expect.equal(profile.CasualStats.Steals, 2)
		Expect.equal(profile.RankedStats.Matches, 0)
		Expect.equal(profile.CareerStats.PerMonster.ghost.Seconds, 240)
		Expect.equal(profile.MatchHistory[1].RPDelta, nil)
	end,

	["ranked results feed Career and Ranked, with the RP delta in history"] = function()
		local profile = ProfileSchema.default()
		local written = StatsRecorder.record(profile, result("Ranked", 3), 7, 26)
		Expect.deepEqual(written, { "Career", "Ranked" })
		Expect.equal(profile.RankedStats.Top3, 1)
		Expect.equal(profile.CasualStats.Matches, 0)
		Expect.equal(profile.MatchHistory[1].RPDelta, 26)
	end,

	["custom results record nothing at all"] = function()
		local profile = ProfileSchema.default()
		Expect.deepEqual(StatsRecorder.record(profile, result("Custom", 1), 7), {})
		Expect.equal(profile.CareerStats.Matches, 0)
		Expect.equal(#profile.MatchHistory, 0)
	end,

	["match history is capped"] = function()
		local profile = ProfileSchema.default()
		for _ = 1, ProfileSchema.MATCH_HISTORY_LIMIT + 5 do
			StatsRecorder.record(profile, result("Casual", 2), 7)
		end
		Expect.equal(#profile.MatchHistory, ProfileSchema.MATCH_HISTORY_LIMIT)
	end,
}
