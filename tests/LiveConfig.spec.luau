--!strict
-- Typed live config: defaults, validation and the client view.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local LiveConfig = require(Shared.Flags.LiveConfig)
local MapCatalog = require(Shared.Catalog.MapCatalog)

return {
	["defaults are safe and frozen"] = function()
		local config = LiveConfig.default()
		Expect.equal(config.settings.ranked.minLevel, 10)
		Expect.equal(config.settings.ranked.lobbyMax, 16)
		Expect.truthy(table.isfrozen(config.settings.ranked))
		Expect.errors(function()
			(config.settings.ranked :: any).minLevel = 1
		end)
		-- Unbuilt reward sources stay off until they are wired end to end: promo codes have no
		-- redemption UI yet. The membership extras (group nameplate, Premium accent) are claimed from
		-- the Rewards book's Membership section and are on.
		-- Promo codes are on (owner decision 2026-10-21); the codes themselves are server-only and
		-- MIDNIGHTMAIL waits for the public launch (tests/PromoCodes.spec).
		Expect.equal(config.flags.promoRewards, true, "promoRewards")
		for _, flag in { "premiumRewards", "groupRewards" } do
			Expect.equal(config.flags[flag], true, flag)
		end
		-- The launch retention sources are wired end to end (Rewards book, postmatch) and on.
		for _, flag in { "dailyRewards", "playtimeRewards", "challenges", "firstOfDayBonus" } do
			Expect.equal(config.flags[flag], true, flag)
		end
	end,

	["valid overrides apply; invalid ones are dropped and reported"] = function()
		local config, problems = LiveConfig.resolve(nil, {
			["ranked.minLevel"] = 12,
			["ranked.lobbyMax"] = 40, -- out of range
			["party.maxSize"] = 2.5, -- not an integer
			["custom.allowDevMaps"] = "yes", -- wrong type
			["made.up"] = 1,
		}, { "halloween_2026", 7 :: any })
		Expect.equal(config.settings.ranked.minLevel, 12)
		Expect.equal(config.settings.ranked.lobbyMax, 16)
		Expect.equal(config.settings.party.maxSize, 4)
		Expect.equal(config.settings.custom.allowDevMaps, false)
		Expect.equal(#problems, 5)
		Expect.truthy(LiveConfig.eventActive(config, "halloween_2026"))
	end,

	["cross-field rules fall back to defaults"] = function()
		local config, problems =
			LiveConfig.resolve(nil, { ["ranked.lobbyMin"] = 12, ["ranked.lobbyMax"] = 10 }, nil)
		Expect.equal(config.settings.ranked.lobbyMin, 4)
		Expect.equal(config.settings.ranked.lobbyTarget, 8)
		Expect.equal(config.settings.ranked.lobbyMax, 16)
		Expect.equal(#problems, 1)
		local timed, timing = LiveConfig.resolve(
			nil,
			{ ["ranked.targetAfterSeconds"] = 90, ["ranked.fillAfterSeconds"] = 30 },
			nil
		)
		Expect.equal(timed.settings.ranked.targetAfterSeconds, 20)
		Expect.equal(timed.settings.ranked.fillAfterSeconds, 50)
		Expect.equal(#timing, 1)
	end,

	["the client view carries only presentation-safe settings"] = function()
		local view = LiveConfig.clientView(LiveConfig.default())
		Expect.equal(view.settings["ranked.minLevel"], 10)
		Expect.equal(view.settings["party.maxSize"], 4)
		Expect.equal(view.settings["ranked.mmrWindowStart"], nil)
		Expect.equal(view.settings["premium.verifyMaxAgeSeconds"], nil)
	end,

	["map catalog: live maps are playable, dev maps only when allowed, flags switch off"] = function()
		Expect.truthy(MapCatalog.isPlayable("crooked_suburb", "keep_the_pumpkin"))
		Expect.falsy(MapCatalog.isPlayable("greybox_arena", "keep_the_pumpkin"))
		Expect.truthy(MapCatalog.isPlayable("greybox_arena", "keep_the_pumpkin", nil, true))
		Expect.falsy(MapCatalog.isPlayable("greybox_arena", "pumpkin_hoard", nil, true))
		Expect.falsy(
			MapCatalog.isPlayable(
				"greybox_arena",
				"keep_the_pumpkin",
				{ map_greybox_arena = true },
				true
			)
		)
	end,
}
