--!strict
-- Earned identity cosmetics that follow from facts already on the profile (owner launch directive
-- 2026-10-19): Ranked accomplishments and the free First Night title. Never sold, never rolled,
-- never bundled (LaunchCatalog validates RANKED / FIRST_NIGHT items as earned-only).
--
-- `reconcile` is idempotent: each item is granted once under its own permanent ledger key
-- (`identity:<itemId>`), so calling it after every settlement, claim or load is safe. It runs from
-- Meta/Milestones.grantReached, the hook both server paths that move progress already call.
-- An earned identity is never taken away (a season reset of the visible rank keeps the title).

local Shared = script.Parent.Parent
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedMath = require(Shared.Ranked.RankedMath)
local RewardLedger = require(Shared.Profile.RewardLedger)
local FirstNight = require(script.Parent.FirstNight)

export type Rule = {
	itemId: string,
	source: RewardLedger.Source,
	earned: (profile: ProfileSchema.Profile) -> boolean,
}

local function peakAtLeast(rank: string): (profile: ProfileSchema.Profile) -> boolean
	local need = RankedMath.rankOrder(rank)
	assert(need > 0, "unknown rank " .. rank)
	return function(profile: ProfileSchema.Profile): boolean
		return RankedMath.rankOrder(profile.Ranked.PeakRank) >= need
	end
end

local RULES: { Rule } = {
	{
		itemId = "title_ranked_placed",
		source = "rankedSeason",
		earned = function(profile: ProfileSchema.Profile): boolean
			return profile.Ranked.PlacementsPlayed >= RankedMath.CONFIG.PLACEMENTS
		end,
	},
	{ itemId = "title_ranked_gold", source = "rankedSeason", earned = peakAtLeast("Gold III") },
	{
		itemId = "title_ranked_diamond",
		source = "rankedSeason",
		earned = peakAtLeast("Diamond III"),
	},
	{ itemId = "title_ranked_master", source = "rankedSeason", earned = peakAtLeast("Master") },
	{ itemId = "title_first_night", source = "event", earned = FirstNight.earned },
}

local IdentityGrants = {}

IdentityGrants.RULES = RULES

function IdentityGrants.key(itemId: string): string
	return "identity:" .. itemId
end

-- Grants every earned identity not yet granted. Returns the item ids granted now.
function IdentityGrants.reconcile(
	profile: ProfileSchema.Profile,
	-- The catalog to check ids against (nil: trust the rule list, whose ids LaunchCatalog's spec
	-- pins). Not required at load, so economy simulations with other Mastery shapes can run it.
	catalog: { byId: { [string]: any } }?,
	now: number
): { string }
	local granted = {}
	for _, rule in RULES do
		if (catalog and catalog.byId[rule.itemId] == nil) or not rule.earned(profile) then
			continue
		end
		if
			RewardLedger.grant(profile, IdentityGrants.key(rule.itemId), rule.source, {
				cosmetics = { rule.itemId },
			}, now)
		then
			table.insert(granted, rule.itemId)
		end
	end
	return granted
end

return table.freeze(IdentityGrants)
