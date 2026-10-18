--!strict
-- What a player may see of their own Ranked standing (the Hub's Ranked tab, query.player). Pure,
-- built by the server from the loaded profile. Never the raw hidden rating: only the visible rank,
-- placement progress and how far through the current division the rating sits.

local Shared = script.Parent.Parent
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SeasonCatalog = require(Shared.Seasons.SeasonCatalog)
local RankedMath = require(script.Parent.RankedMath)

export type Summary = {
	rank: string, -- "Unranked" or a ladder name
	peakRank: string,
	placementsPlayed: number,
	placementsTotal: number,
	placed: boolean, -- placements complete: `rank` is a ladder rank
	-- Progress through the current division (only once placed): points into it of `span`, and
	-- the rank above it (nil at the top band).
	progress: { into: number, span: number, fraction: number }?,
	nextRank: string?,
	matches: number, -- rated matches this season
	wins: number,
	topFinishes: number,
	seasonId: string?,
	seasonName: string?,
}

local RankedSummary = {}

function RankedSummary.forProfile(profile: ProfileSchema.Profile, seasonId: string?): Summary
	local ranked = profile.Ranked
	local placed = ranked.PlacementsPlayed >= RankedMath.CONFIG.PLACEMENTS
	local rank = RankedMath.visibleRank(ranked.MMR, ranked.PlacementsPlayed)
	local progress = nil
	local nextRank = nil
	if placed then
		progress = RankedMath.progress(ranked.MMR)
		local order = RankedMath.rankOrder(rank)
		local above = RankedMath.LADDER[order + 1]
		nextRank = above and above.name
	end
	local season = seasonId and SeasonCatalog.get(SeasonCatalog.SEASONS, seasonId)
	return {
		rank = rank,
		peakRank = ranked.PeakRank,
		placementsPlayed = ranked.PlacementsPlayed,
		placementsTotal = RankedMath.CONFIG.PLACEMENTS,
		placed = placed,
		progress = progress,
		nextRank = nextRank,
		matches = ranked.Matches,
		wins = ranked.Wins,
		topFinishes = ranked.TopFinishes,
		seasonId = seasonId,
		seasonName = season and season.displayName,
	}
end

return table.freeze(RankedSummary)
