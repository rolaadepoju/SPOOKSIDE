--!strict
-- The launch pass manifest (Seasons/PassCatalog): explicit identities, real content, the
-- premium-sellable gate, owner-set windows, and the season-end archive of earned rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local BattlePass = require(Shared.Seasons.BattlePass)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local PassConfig = require(Shared.Economy.PassConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SeasonCatalog = require(Shared.Seasons.SeasonCatalog)

local MM = PassCatalog.MIDNIGHT_MAIL

-- The manifest with every row finished, as it will be once the art lands.
local function finishedCatalog(): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if LaunchCatalog.has(item, "PASS") and item.art ~= "FINAL" then
			item.art = "FINAL"
			if item.kind == "skin" then
				item.previewRef = "SS_Test_" .. item.id .. "_FBX"
			end
		end
	end
	return LaunchCatalog.new(def)
end

return {
	["Midnight Mail is a 30-tier manifest of real pass items, premium on every tier"] = function()
		Expect.equal(PassConfig.TIERS, 30)
		Expect.equal(PassConfig.XP_PER_TIER, 2400)
		Expect.deepEqual(PassCatalog.validate(MM), {})
	end,

	["the pass has its own identity, separate from the Ranked season"] = function()
		for _, season in SeasonCatalog.SEASONS do
			Expect.truthy(season.id ~= MM.seasonKey, "pass key never reuses a season id")
			Expect.truthy(season.rankedSeasonId ~= MM.seasonKey)
		end
		Expect.equal(PassCatalog.bySeasonKey(MM.seasonKey), MM)
		Expect.equal(PassCatalog.get("midnight_mail"), MM)
	end,

	["pass items are earned on the pass only: no price, no crate"] = function()
		for _, row in MM.rows do
			for _, id in { row.free, row.premium } do
				if id then
					local item = LaunchCatalog.DEFAULT.byId[id] :: any
					Expect.deepEqual(item.acquisition, { "PASS" })
					Expect.equal(item.coins, nil)
					Expect.equal(item.robux, nil)
					Expect.falsy(item.crateEligible)
				end
			end
		end
	end,

	["premium cannot be sold while any premium row is unfinished, or without a product"] = function()
		local missing = PassCatalog.unfinishedPremium(MM)
		Expect.truthy(#missing > 0, "the fitted skins, emotes and poses are not finished yet")
		Expect.falsy(PassCatalog.premiumSellable(MM, 123456))
		local finished = finishedCatalog()
		Expect.deepEqual(PassCatalog.unfinishedPremium(MM, finished), {})
		Expect.falsy(PassCatalog.premiumSellable(MM, 0, finished), "no product: not for sale")
		Expect.truthy(PassCatalog.premiumSellable(MM, 123456, finished))
	end,

	["an unfinished row grants nothing (never an invisible id)"] = function()
		local pass = PassCatalog.build(MM)
		Expect.equal(pass.tiers[1].premium, nil, "Dead Letter Clerk is not finished")
		Expect.deepEqual(pass.tiers[2].premium, { cosmetics = { "title_mm_postmarked" } })
		Expect.equal(pass.tiers[5].free and pass.tiers[5].free.coins, 100)
		for _, tier in pass.tiers do
			for _, rewards in { tier.free, tier.premium } do
				for _, id in rewards and rewards.cosmetics or {} do
					local item = LaunchCatalog.DEFAULT.byId[id]
					Expect.truthy(item and CosmeticReadiness.isFinished(item), id)
				end
			end
		end
	end,

	["no owner date means no pass is running and nothing expires"] = function()
		Expect.equal(PassCatalog.window(0, 0), nil)
		Expect.falsy(PassCatalog.running(nil, 1e9))
		local window = PassCatalog.window(1000, 1000 + 56 * 86400)
		Expect.truthy(PassCatalog.running(window, 2000))
		Expect.truthy(PassCatalog.salesOpen(window, 2000, 3600))
		Expect.falsy(PassCatalog.salesOpen(window, 1000 + 56 * 86400 - 60, 3600), "sales close")
		Expect.truthy(PassCatalog.running(window, 1000 + 56 * 86400 - 60), "the pass still runs")
	end,

	["season end archives earned, unclaimed rewards once; unreached tiers stay unearned"] = function()
		local catalog = finishedCatalog()
		local pass = PassCatalog.build(MM, catalog)
		local profile = ProfileSchema.default()
		BattlePass.ensureSeason(profile, pass)
		profile.BattlePass.XP = 3 * PassConfig.XP_PER_TIER
		profile.BattlePass.Premium = true
		profile.BattlePass.ClaimedFree["1"] = true -- claimed by hand earlier
		local granted = PassCatalog.archiveEarned(profile, MM, catalog, 100)
		Expect.equal(#granted, 4, "premium 1-3 and free 3 (free 1 was claimed, free 2 is empty)")
		Expect.truthy(profile.Inventory.Cosmetics["title_mm_postmarked"])
		Expect.falsy(profile.Inventory.Cosmetics["badge_mm_wax_seal"], "tier 4 not reached")
		Expect.deepEqual(PassCatalog.archiveEarned(profile, MM, catalog, 200), {}, "idempotent")
	end,

	["without premium the archive grants only the free track"] = function()
		local catalog = finishedCatalog()
		local pass = PassCatalog.build(MM, catalog)
		local profile = ProfileSchema.default()
		BattlePass.ensureSeason(profile, pass)
		profile.BattlePass.XP = 1 * PassConfig.XP_PER_TIER
		local granted = PassCatalog.archiveEarned(profile, MM, catalog, 100)
		Expect.deepEqual(granted, { BattlePass.claimKey(MM.seasonKey, 1, "free") })
	end,
}
