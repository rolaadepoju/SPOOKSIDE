--!strict
-- Live economy levers: bounded, server-only, official-match-only, never RP, never per player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)

local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local EventCatalog = require(Shared.LiveOps.EventCatalog)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardModifiers = require(Shared.LiveOps.RewardModifiers)

local PLAYER = { level = 12, graduated = true }
local NOW = 20398 * 86400

local function lobby(matchType: string, id: string)
	return MatchResult.freeze(Fixtures.result(matchType, {
		Fixtures.entry(1, { grabs = 2, steals = 2, possession = 30, score = 30 }),
		Fixtures.entry(2, { grabs = 1 }),
	}, { matchId = id }))
end

local EVENT = {
	id = "double_weekend",
	displayName = "Double Weekend",
	startsAt = NOW - 10,
	endsAt = NOW + 10,
	bonus = { xp = 1.0, coins = 0.5, passXp = 1.0 },
}

return {
	["live scales are validated, bounded and fall back safely"] = function()
		local config, problems = LiveConfig.resolve(nil, {
			["economy.xpScale"] = 1.25,
			["economy.coinScale"] = -3, -- negative: refused
			["economy.passXpScale"] = 50, -- absurd: refused
		}, nil)
		Expect.equal(config.settings.economy.xpScale, 1.25)
		Expect.equal(config.settings.economy.coinScale, 1)
		Expect.equal(config.settings.economy.passXpScale, 1)
		Expect.equal(#problems, 2)
		-- Unknown economy knobs (an RP multiplier, a Premium bonus) do not exist to be set.
		local _, more = LiveConfig.resolve(nil, {
			["economy.rpScale"] = 2,
			["economy.premiumBonus"] = 2,
		}, nil)
		Expect.equal(#more, 2)
	end,

	["modifiers combine scales and running events, then clamp"] = function()
		local config = LiveConfig.resolve(nil, { ["economy.xpScale"] = 1.5 }, { "double_weekend" })
		local m = RewardModifiers.forMatch(config, { EVENT :: any }, "Casual", NOW)
		Expect.equal(m.xp, RewardModifiers.MAX) -- 1.5 x 2 clamps to the ceiling
		Expect.equal(m.coins, 1.5)
		Expect.equal(m.passXp, 2)
		-- The event is off unless live config lists it, and outside its window.
		local off = RewardModifiers.forMatch(LiveConfig.default(), { EVENT :: any }, "Casual", NOW)
		Expect.truthy(RewardModifiers.isNone(off))
		local late = RewardModifiers.forMatch(config, { EVENT :: any }, "Casual", NOW + 3600)
		Expect.equal(late.xp, 1.5)
		Expect.truthy(
			RewardModifiers.isNone(
				RewardModifiers.forMatch(config, { EVENT :: any }, "Custom", NOW)
			)
		)
		Expect.deepEqual(EventCatalog.validate({ EVENT :: any }), {})
	end,

	["modifiers scale official match rewards but never RP"] = function()
		local config =
			LiveConfig.resolve(nil, { ["economy.xpScale"] = 1.5, ["economy.coinScale"] = 0.5 }, nil)
		local m = RewardModifiers.forMatch(config, {}, "Ranked", NOW)
		local plain, scaled = ProfileSchema.default(), ProfileSchema.default()
		local result = lobby("Ranked", "m-live-ranked")
		local a = MatchSettlement.settle(plain, result, 1, PLAYER, { mmrByUser = {} }, NOW)
		local b = MatchSettlement.settle(
			scaled,
			result,
			1,
			PLAYER,
			{ mmrByUser = {} },
			NOW,
			{ modifiers = m }
		)
		local ra, rb = a.rewards :: any, b.rewards :: any
		Expect.equal(rb.xp, math.floor(ra.xp * 1.5 + 1e-9))
		Expect.truthy(rb.coins <= math.ceil(ra.coins * 0.5))
		Expect.equal(plain.Ranked.Matches, scaled.Ranked.Matches)
		Expect.equal(plain.Ranked.MMR, scaled.Ranked.MMR)
		-- Analytics records the modifier that was applied.
		local events = EconomyAnalytics.forSettlement(result, 1, b)
		Expect.equal(events[1].payload.xpModifier, 1.5)
		Expect.equal(events[1].payload.coinModifier, 0.5)
		Expect.equal(EconomyAnalytics.forSettlement(result, 1, a)[1].payload.xpModifier, nil)
	end,

	["clients see the live scales but cannot set them"] = function()
		local view = LiveConfig.clientView(LiveConfig.default())
		Expect.equal(view.settings["economy.xpScale"], 1)
	end,
}
