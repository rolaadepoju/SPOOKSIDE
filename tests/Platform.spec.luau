--!strict
-- Feature flags and analytics contracts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Loadout = require(Shared.Catalog.Loadout)
local ModeCatalog = require(Shared.Modes.ModeCatalog)

return {
	["server overrides apply, bad values are ignored, unknown flags default on"] = function()
		local flags = FeatureFlags.resolve({ ranked = false, litFuse = "no", werewolf = false })
		Expect.falsy(FeatureFlags.enabled(flags, "ranked"))
		Expect.truthy(FeatureFlags.enabled(flags, "litFuse"))
		Expect.truthy(FeatureFlags.enabled(flags, "some_future_monster"))
		Expect.falsy(FeatureFlags.enabled(flags, "werewolf"))
	end,

	["the disabled set plugs into catalog checks"] = function()
		local off = FeatureFlags.disabledSet(FeatureFlags.resolve({}))
		Expect.truthy(off.mode_capture_the_pumpkin)
		Expect.truthy(ModeCatalog.isPlayable("keep_the_pumpkin", off))
		Expect.equal(
			Loadout.check(
				{ monster = "witch", attack = "hex_gust", skin = "witch_default" },
				{ attacks = {}, skins = {} },
				off
			),
			nil
		)
	end,

	["analytics payloads must match their contract"] = function()
		Expect.deepEqual(
			AnalyticsEvents.validate(
				"queue_matched",
				{ userId = 1, queue = "ranked_keep", waitSeconds = 42 }
			),
			{}
		)
		Expect.equal(
			#AnalyticsEvents.validate("queue_matched", { userId = 1, queue = "ranked_keep" }),
			1
		)
		Expect.equal(
			#AnalyticsEvents.validate(
				"queue_matched",
				{ userId = "1", queue = "x", waitSeconds = 1 }
			),
			1
		)
		Expect.equal(
			#AnalyticsEvents.validate(
				"queue_matched",
				{ userId = 1, queue = "x", waitSeconds = 1, email = "a" }
			),
			1
		)
		Expect.equal(#AnalyticsEvents.validate("made_up", {}), 1)
		Expect.deepEqual(
			AnalyticsEvents.validate("player_match_result", {
				matchId = "m",
				userId = 1,
				monster = "ghost",
				attack = "phase_glide",
				placement = 1,
				score = 45,
				possession = 45,
				participation = "active",
				ratingDelta = 40,
			}),
			{}
		)
	end,
}
