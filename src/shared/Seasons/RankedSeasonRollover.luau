--!strict
-- Moving a profile into a new Ranked season (RANKED_SYSTEM.md §4). The RP formula is untouched
-- (Ranked/RankedMath); this only handles the boundary:
--
--   * the finished season is appended to `Ranked.History` (season id, peak rank, final RP), so
--     historical seasons stay readable forever;
--   * RP soft-resets to a share of the old RP (TUNABLE), capped so nobody starts above the cap;
--   * hidden MMR compresses toward the middle (TUNABLE);
--   * rank and peak rank are recomputed for the new season; placement count restarts.
--
-- Idempotent: a profile already in `newSeasonId` is left alone, so a retried load never resets
-- twice. Runs on the server when a profile loads (or at the first Ranked action) in a new season.

local Shared = script.Parent.Parent
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedMath = require(Shared.Ranked.RankedMath)

local CONFIG = table.freeze({
	RP_KEEP = 0.5, -- share of last season's RP carried over
	RP_CAP = 1200, -- carried RP never starts above this (TUNABLE)
	MMR_MIDDLE = 1000,
	MMR_KEEP = 0.75, -- distance from the middle kept
	HISTORY_LIMIT = 20,
})

local RankedSeasonRollover = {}

RankedSeasonRollover.CONFIG = CONFIG

function RankedSeasonRollover.rollover(profile: ProfileSchema.Profile, newSeasonId: string): boolean
	local ranked = profile.Ranked
	if ranked.SeasonId == newSeasonId then
		return false
	end
	if ranked.SeasonId ~= nil then
		table.insert(ranked.History, 1, {
			SeasonId = ranked.SeasonId :: string,
			PeakRank = ranked.PeakRank,
			FinalRP = ranked.RP,
		})
		while #ranked.History > CONFIG.HISTORY_LIMIT do
			table.remove(ranked.History)
		end
	end
	ranked.RP = math.min(CONFIG.RP_CAP, math.floor(ranked.RP * CONFIG.RP_KEEP))
	ranked.MMR = math.floor(CONFIG.MMR_MIDDLE + (ranked.MMR - CONFIG.MMR_MIDDLE) * CONFIG.MMR_KEEP)
	ranked.Rank = RankedMath.rankFor(ranked.RP)
	ranked.PeakRank = ranked.Rank
	ranked.PlacementsPlayed = 0
	ranked.SeasonId = newSeasonId
	return true
end

-- A finished season's record, for history screens and season reward eligibility.
function RankedSeasonRollover.history(
	profile: ProfileSchema.Profile,
	seasonId: string
): { SeasonId: string, PeakRank: string, FinalRP: number }?
	for _, record in profile.Ranked.History do
		if record.SeasonId == seasonId then
			return record
		end
	end
	return nil
end

return table.freeze(RankedSeasonRollover)
