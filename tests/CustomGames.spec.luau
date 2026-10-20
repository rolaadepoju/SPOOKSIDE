--!strict
-- Custom Games: config validation, codes, registry and the no-progression rule.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local CustomGameCode = require(Shared.CustomGames.CustomGameCode)
local CustomGameConfig = require(Shared.CustomGames.CustomGameConfig)
local CustomGameRegistry = require(Shared.CustomGames.CustomGameRegistry)
local Eligibility = require(Shared.Match.Eligibility)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local StatsRecorder = require(Shared.Profile.StatsRecorder)

local LIVE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

local function config(overrides: { [string]: any }?)
	local raw: { [string]: any } = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" }
	for key, value in overrides or {} do
		raw[key] = value
	end
	return CustomGameConfig.parse(raw, 42)
end

return {
	["player cap is 2-16"] = function()
		Expect.deepEqual(CustomGameConfig.validate(config({ maxPlayers = 16 }) :: any, LIVE), {})
		Expect.deepEqual(CustomGameConfig.validate(config({ maxPlayers = 2 }) :: any, LIVE), {})
		Expect.equal(#CustomGameConfig.validate(config({ maxPlayers = 17 }) :: any, LIVE), 1)
		Expect.equal(#CustomGameConfig.validate(config({ maxPlayers = 1 }) :: any, LIVE), 1)
		local c = config({ maxPlayers = 8 }) :: CustomGameConfig.CustomGameConfig
		Expect.falsy(CustomGameConfig.canStart(c, 1))
		Expect.truthy(CustomGameConfig.canStart(c, 2))
		Expect.falsy(CustomGameConfig.canStart(c, 9))
	end,

	["invalid mode, map and option ranges are rejected"] = function()
		Expect.equal(
			CustomGameConfig.validate(config({ modeId = "deathmatch" }) :: any, LIVE)[1],
			"mode unavailable"
		)
		-- Planned modes are not playable as Customs until they ship.
		Expect.equal(
			CustomGameConfig.validate(config({ modeId = "pumpkin_hoard" }) :: any, LIVE)[1],
			"mode unavailable"
		)
		-- Capture is live, but only on a map that hosts it (Crooked Suburb is Keep-only).
		Expect.equal(
			CustomGameConfig.validate(config({ modeId = "capture_the_pumpkin" }) :: any, LIVE)[1],
			"map unavailable for mode"
		)
		Expect.equal(
			CustomGameConfig.validate(config({ mapId = "no_such_map" }) :: any, LIVE)[1],
			"map unavailable for mode"
		)
		Expect.equal(
			CustomGameConfig.validate(
				config({ mapId = "greybox_arena" }) :: any,
				LiveConfig.default()
			)[1],
			"map unavailable for mode"
		)
		Expect.equal(#CustomGameConfig.validate(config({ roundTime = 5 }) :: any, LIVE), 1)
		Expect.equal(#CustomGameConfig.validate(config({ scoreTarget = 9999 }) :: any, LIVE), 1)
		Expect.equal(
			#CustomGameConfig.validate(
				config({ teams = { teamCount = 2, teamSize = 8 } }) :: any,
				LIVE
			),
			1
		)
		local fuseOff = LiveConfig.resolve(
			{ litFuse = false },
			{ ["custom.allowDevMaps"] = true },
			nil
		)
		Expect.equal(CustomGameConfig.validate(config() :: any, fuseOff)[1], "litFuse disabled")
		Expect.deepEqual(CustomGameConfig.validate(config({ litFuse = false }) :: any, fuseOff), {})
	end,

	["parse rejects wrong types and ignores unknown fields; the host id is the server's"] = function()
		Expect.equal(config({ maxPlayers = "16" }), nil)
		Expect.equal(config({ roundTime = 120.5 }), nil)
		Expect.equal(config({ privacy = "public-ish" }), nil)
		Expect.equal(CustomGameConfig.parse("x", 1), nil)
		local parsed =
			config({ hostUserId = 7, accessCode = "secret", rewardsEnabled = true }) :: any
		Expect.equal(parsed.hostUserId, 42)
		Expect.equal(parsed.accessCode, nil)
		Expect.equal(parsed.rewardsEnabled, nil)
	end,

	["codes normalize forgivingly and reject anything else"] = function()
		Expect.equal(CustomGameCode.normalize(" 7xq 4mp "), "7XQ4MP")
		Expect.equal(CustomGameCode.normalize("7XQ-4MP"), "7XQ4MP")
		Expect.equal(CustomGameCode.normalize("7xq4mp"), "7XQ4MP")
		Expect.equal(CustomGameCode.normalize("7XQ4M0"), nil) -- 0 is ambiguous, never issued
		Expect.equal(CustomGameCode.normalize("7XQ4MP2"), nil)
		Expect.equal(CustomGameCode.normalize("7XQ4M"), nil)
		Expect.equal(CustomGameCode.normalize(string.rep("A", 500)), nil)
		Expect.equal(CustomGameCode.normalize(12345), nil)
		Expect.equal(CustomGameCode.display("7XQ4MP"), "7XQ 4MP")
		local code = CustomGameCode.generate(Random.new(3), function()
			return false
		end)
		Expect.truthy(code and CustomGameCode.normalize(code) == code)
		Expect.equal(#(code :: string), CustomGameCode.LENGTH)
	end,

	["codes resolve server-side; the public view never carries the access code"] = function()
		local registry = CustomGameRegistry.new()
		local entry = CustomGameRegistry.create(
			registry,
			config({ maxPlayers = 4 }) :: any,
			"7XQ4MP",
			"custom-match-1",
			"ACCESS-SECRET",
			LIVE,
			0
		)
		Expect.truthy(entry)
		local destination = CustomGameRegistry.resolve(registry, "7xq-4mp", 10)
		Expect.equal(destination and destination.accessCode, "ACCESS-SECRET")
		local view = CustomGameRegistry.publicView(entry :: any) :: any
		Expect.equal(view.accessCode, nil)
		Expect.equal(view.code, "7XQ4MP")

		local _, invalid = CustomGameRegistry.resolve(registry, "!!!", 10)
		Expect.equal(invalid, "invalidCode")
		local _, missing = CustomGameRegistry.resolve(registry, "222222", 10)
		Expect.equal(missing, "notFound")
		CustomGameRegistry.update(registry, "7XQ4MP", "lobby", 4, LIVE, 20)
		local _, full = CustomGameRegistry.resolve(registry, "7XQ4MP", 21)
		Expect.equal(full, "full")
		CustomGameRegistry.update(registry, "7XQ4MP", "closed", 0, LIVE, 30)
		local _, closed = CustomGameRegistry.resolve(registry, "7XQ4MP", 31)
		Expect.equal(closed, "closed")
		Expect.equal(CustomGameRegistry.prune(registry, 40), 1)
	end,

	["friends-only Customs refuse non-friends even with the code"] = function()
		local registry = CustomGameRegistry.new()
		CustomGameRegistry.create(
			registry,
			config({ privacy = "friends" }) :: any,
			"7XQ4MP",
			"custom-match-1",
			"A",
			LIVE,
			0
		)
		local _, why = CustomGameRegistry.resolve(registry, "7XQ4MP", 1)
		Expect.equal(why, "friendsOnly")
		Expect.truthy(CustomGameRegistry.resolve(registry, "7XQ4MP", 1, true))
	end,

	["registry refuses invalid configs, taken codes and hosts over the limit"] = function()
		local registry = CustomGameRegistry.new()
		local _, bad = CustomGameRegistry.create(
			registry,
			config({ maxPlayers = 30 }) :: any,
			"7XQ4MP",
			"custom-match-1",
			"A",
			LIVE,
			0
		)
		Expect.equal(bad, "invalidConfig")
		Expect.truthy(
			CustomGameRegistry.create(
				registry,
				config() :: any,
				"7XQ4MP",
				"custom-match-1",
				"A",
				LIVE,
				0
			)
		)
		local _, limit = CustomGameRegistry.create(
			registry,
			config() :: any,
			"8XQ4MP",
			"custom-match-2",
			"B",
			LIVE,
			0
		)
		Expect.equal(limit, "hostLimit")
		local _, forged = CustomGameRegistry.create(
			registry,
			config() :: any,
			"9xq4mp",
			"custom-match-3",
			"C",
			LIVE,
			0
		)
		Expect.equal(forged, "invalidCode")
	end,

	["Custom can never become progression-eligible"] = function()
		for _, channel in ProgressionPolicy.CHANNELS do
			Expect.falsy(ProgressionPolicy.allowsMatch("Custom", channel), channel)
			Expect.falsy(
				ProgressionPolicy.allows({ matchType = "Custom", place = "Hub" }, channel),
				channel
			)
		end
		Expect.falsy(ProgressionPolicy.isProgressionEligible("Custom"))
		Expect.truthy(ProgressionPolicy.isProgressionEligible("Casual"))
		Expect.truthy(ProgressionPolicy.allowsMatch("Ranked", "RP"))
		Expect.falsy(ProgressionPolicy.allowsMatch("Casual", "RP"))
		Expect.falsy(ProgressionPolicy.allows({ place = "Hub" }, "PlaytimeRewards"))
		Expect.falsy(ProgressionPolicy.allows({ place = "Hub" }, "XP"))
	end,

	["a Custom result settles nothing end to end"] = function()
		local result = MatchResult.freeze(Fixtures.result("Custom", {
			Fixtures.entry(1, { score = 45, possession = 45 }),
			Fixtures.entry(2, { score = 10 }),
		}))
		local profile = ProfileSchema.default()
		local summary =
			MatchSettlement.settle(profile, result, 1, { level = 20, graduated = true }, nil, 0)
		Expect.falsy(summary.grants.official)
		Expect.equal(profile.Progression.XP, 0)
		Expect.equal(profile.Wallet.Coins, 0)
		Expect.equal(profile.CareerStats.Matches, 0)
		Expect.equal(#profile.MatchHistory, 0)
		Expect.equal(next(profile.Entitlements), nil)
		Expect.deepEqual(StatsRecorder.record(profile, result, 1), {})
		Expect.falsy(
			Eligibility.evaluate(result, result.entries[1], { level = 20, graduated = true }).official
		)
	end,
}
