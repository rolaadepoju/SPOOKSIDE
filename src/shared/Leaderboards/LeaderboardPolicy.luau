--!strict
-- What a settled match writes to leaderboards, and how a board query maps to a storage key.
-- Pure: the OrderedDataStore / MemoryStore sorted-map adapter only executes the writes this
-- returns. Writes come from server-committed results and the server's profile, never from a
-- client value.
--
-- Keys: `lb:<boardId>[:<modeId>]:<window>:<bucket>` where bucket is `all`, `d<day>`, `w<week>` or
-- the Ranked season id. A Ranked board has no all-time key, so seasons never blend.

local Shared = script.Parent.Parent
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ProgressionPolicy = require(Shared.Meta.ProgressionPolicy)
local RankedMath = require(Shared.Ranked.RankedMath)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local LeaderboardCatalog = require(script.Parent.LeaderboardCatalog)

export type Write = {
	boardId: string,
	key: string,
	value: number,
	aggregate: LeaderboardCatalog.Aggregate,
}

export type Scope = "global" | "friends"

export type Query = {
	boardId: string,
	window: LeaderboardCatalog.Window,
	scope: Scope,
	modeId: string?,
	seasonId: string?, -- Ranked: which season (current or historical)
}

local LeaderboardPolicy = {}

function LeaderboardPolicy.bucket(
	window: LeaderboardCatalog.Window,
	now: number,
	seasonId: string?
): string?
	if window == "allTime" then
		return "all"
	elseif window == "daily" then
		return "d" .. RewardClaim.day(now)
	elseif window == "weekly" then
		return "w" .. RewardClaim.week(now)
	end
	return seasonId
end

function LeaderboardPolicy.key(
	boardId: string,
	modeId: string?,
	window: LeaderboardCatalog.Window,
	bucket: string
): string
	local board = if modeId then boardId .. ":" .. modeId else boardId
	return string.format("lb:%s:%s:%s", board, window, bucket)
end

local function ecosystemAllowed(
	def: LeaderboardCatalog.BoardDef,
	matchType: string,
	grants: Eligibility.Grants
): boolean
	if def.ecosystem == "Career" then
		return grants.careerStats
	elseif def.ecosystem == "Casual" then
		return matchType == "Casual" and grants.casualStats
	end
	return matchType == "Ranked" and grants.rankedStats
end

local function statValue(
	stat: LeaderboardCatalog.Stat,
	entry: MatchResult.Entry,
	profile: ProfileSchema.Profile
): number
	if stat == "Wins" or stat == "ModeWins" then
		return if entry.placement == 1 then 1 else 0
	elseif stat == "Top3" then
		return if entry.placement <= 3 then 1 else 0
	elseif stat == "Score" then
		return entry.score
	elseif stat == "PossessionSeconds" then
		return math.floor(entry.possession)
	elseif stat == "Level" then
		return profile.Progression.Level
	end
	return profile.Ranked.MMR
end

-- What the caller knows about this settlement beyond the result. `levelChanged = false` means the
-- settlement proved the account level did not move, so the level board (a `set` of the same
-- value) is skipped; nil (unknown, e.g. a replayed settlement) writes it.
export type Options = { levelChanged: boolean? }

-- The writes for one player's settled match. `grants` is the settlement's Eligibility result and
-- `profile` the player's profile after settlement (for set-boards: level, rating).
function LeaderboardPolicy.contributions(
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants,
	profile: ProfileSchema.Profile,
	now: number,
	options: Options?
): { Write }
	local levelChanged = if options then options.levelChanged else nil
	local writes: { Write } = {}
	if not ProgressionPolicy.allowsMatch(result.matchType, "Leaderboards") then
		return writes
	end
	local entry = MatchResult.entryFor(result, userId)
	if not entry then
		return writes
	end
	for _, def in LeaderboardCatalog.BOARDS do
		-- The current rating is shown even after an abandon (the board must reflect the loss),
		-- but only once placements are done (an Unranked player has no rank to show); every
		-- other board needs full leaderboard credit for this match.
		if def.stat == "Rating" then
			if
				not (result.matchType == "Ranked" and grants.rp)
				or profile.Ranked.PlacementsPlayed < RankedMath.CONFIG.PLACEMENTS
			then
				continue
			end
		elseif not grants.leaderboards or not ecosystemAllowed(def, result.matchType, grants) then
			continue
		end
		if def.stat == "Level" and levelChanged == false then
			continue -- same value as the last write: no request spent on it
		end
		local value = statValue(def.stat, entry, profile)
		if def.aggregate == "add" and value <= 0 then
			continue
		end
		local modeId = if def.perMode then result.mode else nil
		for _, window: LeaderboardCatalog.Window in def.windows do
			local bucket = LeaderboardPolicy.bucket(window, now, result.seasonId)
			if bucket then
				table.insert(writes, {
					boardId = def.id,
					key = LeaderboardPolicy.key(def.id, modeId, window, bucket),
					value = value,
					aggregate = def.aggregate,
				})
			end
		end
	end
	return writes
end

-- The level board writes after the account level changed outside a match (a claim that paid XP).
-- Matches report their own level change through `contributions`.
function LeaderboardPolicy.levelWrites(profile: ProfileSchema.Profile, now: number): { Write }
	local writes: { Write } = {}
	for _, def in LeaderboardCatalog.BOARDS do
		if def.stat ~= "Level" or def.perMode then
			continue
		end
		for _, window: LeaderboardCatalog.Window in def.windows do
			local bucket = LeaderboardPolicy.bucket(window, now, nil)
			if bucket then
				table.insert(writes, {
					boardId = def.id,
					key = LeaderboardPolicy.key(def.id, nil, window, bucket),
					value = profile.Progression.Level,
					aggregate = def.aggregate,
				})
			end
		end
	end
	return writes
end

-- The storage key a board query reads, or nil if the board does not offer that window. The
-- friends scope reads the same key filtered to the viewer's friend ids.
function LeaderboardPolicy.queryKey(query: Query, now: number): string?
	local def = LeaderboardCatalog.get(query.boardId)
	if not def or not LeaderboardCatalog.supports(def, query.window) then
		return nil
	end
	if (def.perMode == true) ~= (query.modeId ~= nil) then
		return nil
	end
	local bucket = LeaderboardPolicy.bucket(query.window, now, query.seasonId)
	if not bucket then
		return nil
	end
	return LeaderboardPolicy.key(def.id, query.modeId, query.window, bucket)
end

return table.freeze(LeaderboardPolicy)
