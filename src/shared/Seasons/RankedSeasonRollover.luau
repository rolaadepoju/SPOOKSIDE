--!strict
-- Moving a profile into a new Ranked season (RANKED_SYSTEM.md §5). The rating math is untouched
-- (Ranked/RankedMath); this only handles the boundary:
--
--   * the finished season is appended to `Ranked.History` (season id, peak rank, final rating), so
--     historical seasons stay readable forever;
--   * the hidden rating compresses toward the start rating (TUNABLE share of the distance kept);
--   * every player plays 5 new placements: rank and peak go back to Unranked and this season's
--     counters (matches, wins, top finishes) restart.
--
-- Idempotent: a profile already in `newSeasonId` is left alone, so a retried load never resets
-- twice. Runs on the server when a profile loads (or at the first Ranked action) in a new season.

local Shared = script.Parent.Parent
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedMath = require(Shared.Ranked.RankedMath)

local CONFIG = table.freeze({
	RATING_MIDDLE = RankedMath.CONFIG.START_RATING,
	RATING_KEEP = 0.75, -- share of the distance from the middle carried into the new season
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
			FinalRating = ranked.MMR,
		})
		while #ranked.History > CONFIG.HISTORY_LIMIT do
			table.remove(ranked.History)
		end
	end
	ranked.MMR = math.floor(
		CONFIG.RATING_MIDDLE + (ranked.MMR - CONFIG.RATING_MIDDLE) * CONFIG.RATING_KEEP + 0.5
	)
	ranked.PlacementsPlayed = 0
	ranked.Matches = 0
	ranked.Wins = 0
	ranked.TopFinishes = 0
	ranked.Rank = RankedMath.CONFIG.UNRANKED
	ranked.PeakRank = RankedMath.CONFIG.UNRANKED
	ranked.SeasonId = newSeasonId
	return true
end

-- A finished season's record, for history screens and season reward eligibility.
function RankedSeasonRollover.history(
	profile: ProfileSchema.Profile,
	seasonId: string
): ProfileSchema.RankedSeasonRecord?
	for _, record in profile.Ranked.History do
		if record.SeasonId == seasonId then
			return record
		end
	end
	return nil
end

return table.freeze(RankedSeasonRollover)
