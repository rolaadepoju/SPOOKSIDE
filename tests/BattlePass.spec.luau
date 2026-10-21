--!strict
-- Seasons and the Battle Pass.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local BattlePass = require(Shared.Seasons.BattlePass)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SeasonCatalog = require(Shared.Seasons.SeasonCatalog)

local CONFIG = LiveConfig.resolve({ battlePass = true }, nil, nil)

local function pass(seasonId: string): BattlePass.Pass
	return {
		id = "bp_" .. seasonId,
		seasonId = seasonId,
		tiers = {
			{ tier = 1, xp = 0, free = { coins = 50 } },
			{
				tier = 2,
				xp = 500,
				free = { coins = 50 },
				premium = { cosmetics = { "trail_candle" } },
			},
			{ tier = 3, xp = 1200, premium = { coins = 100 } },
		},
	}
end

local S1, S2 = pass("S1"), pass("S2")

local function fresh(xp: number)
	local profile = ProfileSchema.default()
	BattlePass.ensureSeason(profile, S1)
	profile.BattlePass.XP = xp
	return profile
end

return {
	["free rewards claim once the tier is reached; duplicates denied"] = function()
		local profile = fresh(600)
		Expect.truthy(BattlePass.claim(profile, S1, 2, "free", CONFIG, 0).ok)
		Expect.equal(BattlePass.claim(profile, S1, 2, "free", CONFIG, 1).reason, "alreadyClaimed")
		Expect.truthy(profile.Entitlements["bp:S1:2:free"])
	end,

	["claims before the tier are denied"] = function()
		local profile = fresh(100)
		Expect.equal(BattlePass.claim(profile, S1, 2, "free", CONFIG, 0).reason, "tierLocked")
		Expect.equal(BattlePass.claim(profile, S1, 9, "free", CONFIG, 0).reason, "unknownTier")
		Expect.equal(BattlePass.claim(profile, S1, 1, "premium", CONFIG, 0).reason, "noReward")
	end,

	["premium rewards need ownership; ownership comes from a receipt, once"] = function()
		local profile = fresh(1300)
		Expect.equal(
			BattlePass.claim(profile, S1, 3, "premium", CONFIG, 0).reason,
			"premiumRequired"
		)
		Expect.truthy(BattlePass.grantPremium(profile, S1, "receipt-abc", 1).ok)
		Expect.falsy(BattlePass.grantPremium(profile, S1, "receipt-abc", 2).ok)
		Expect.truthy(BattlePass.claim(profile, S1, 3, "premium", CONFIG, 3).ok)
		Expect.truthy(BattlePass.claim(profile, S1, 2, "premium", CONFIG, 3).ok)
		Expect.truthy(profile.Inventory.Cosmetics.trail_candle)
	end,

	["a stale or wrong season is denied and history is preserved across rollover"] = function()
		local profile = fresh(600)
		BattlePass.claim(profile, S1, 1, "free", CONFIG, 0)
		Expect.equal(BattlePass.claim(profile, S2, 1, "free", CONFIG, 0).reason, "wrongSeason")
		Expect.truthy(BattlePass.ensureSeason(profile, S2))
		Expect.equal(profile.BattlePass.XP, 0)
		Expect.falsy(profile.BattlePass.Premium)
		Expect.equal(BattlePass.claim(profile, S1, 2, "free", CONFIG, 5).reason, "wrongSeason")
		Expect.truthy(profile.Entitlements["bp:S1:1:free"]) -- the S1 record stays
		Expect.truthy(BattlePass.claim(profile, S2, 1, "free", CONFIG, 6).ok)
		Expect.falsy(BattlePass.ensureSeason(profile, S2))
	end,

	["tiers and progress"] = function()
		Expect.equal(BattlePass.tierFor(S1, 0), 1)
		Expect.equal(BattlePass.tierFor(S1, 1199), 2)
		local progress = BattlePass.progress(fresh(700), S1)
		Expect.equal(progress.tier, 2)
		Expect.equal(progress.nextTierXp, 1200)
		Expect.equal(BattlePass.progress(fresh(700), S2).xp, 0)
	end,

	["passes may never grant attacks (no pay-to-win)"] = function()
		Expect.deepEqual(BattlePass.validate(S1), {})
		local bad = pass("S9")
		bad.tiers[3].premium = { attacks = { "pounce" } }
		Expect.equal(#BattlePass.validate(bad), 1)
		bad.tiers[2].xp = 0
		Expect.equal(#BattlePass.validate(bad), 2)
	end,

	["no pass runs until the owner schedules its window (flag on, window unset)"] = function()
		local live = LiveConfig.default()
		Expect.truthy(live.flags.battlePass)
		-- An operator clearing the window (0 / 0) stops the pass; the shipped config runs Season 1.
		Expect.equal(PassCatalog.window(0, 0), nil)
		local settings = live.settings.battlePass
		local window = PassCatalog.window(settings.startsAt, settings.endsAt)
		Expect.truthy(window ~= nil, "Season 1 is scheduled")
		Expect.falsy(PassCatalog.running(window, settings.endsAt), "it ends at its end")
		-- A kill switch still refuses claims.
		local off = LiveConfig.resolve({ battlePass = false }, nil, nil)
		Expect.equal(BattlePass.claim(fresh(600), S1, 1, "free", off, 0).reason, "disabled")
	end,

	["season catalog validation and lookup"] = function()
		local seasons = {
			{
				id = "S1",
				displayName = "Season 1",
				startsAt = 0,
				endsAt = 100,
				battlePassId = "bp_S1",
				rankedSeasonId = "R1",
				eventIds = {},
			},
			{
				id = "S2",
				displayName = "Season 2",
				startsAt = 100,
				endsAt = 200,
				rankedSeasonId = "R2",
				eventIds = {},
			},
		}
		Expect.deepEqual(SeasonCatalog.validate(seasons), {})
		Expect.equal((SeasonCatalog.current(seasons, 150) :: any).id, "S2")
		Expect.equal(SeasonCatalog.current(seasons, 250), nil)
		seasons[2].startsAt = 50
		seasons[2].rankedSeasonId = "R1"
		Expect.equal(#SeasonCatalog.validate(seasons), 2)
		Expect.deepEqual(SeasonCatalog.validate(SeasonCatalog.SEASONS), {})
	end,
}
