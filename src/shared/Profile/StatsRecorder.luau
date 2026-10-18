--!strict
-- Applies one frozen MatchResult entry to a profile's stat ecosystems and match history
-- (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §6–8). Which ecosystems a match feeds comes
-- from RewardRules, never from ad-hoc match-type checks, so a Custom match records nothing.
-- Call it inside the same idempotent grant as the match rewards (RewardLedger.matchKey).

local Shared = script.Parent.Parent
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RewardRules = require(Shared.Match.RewardRules)

local StatsRecorder = {}

local function apply(block: ProfileSchema.StatBlock, entry: MatchResult.Entry, mode: string)
	local won = entry.placement == 1
	local top3 = entry.placement <= 3
	block.Matches += 1
	block.Wins += if won then 1 else 0
	block.Top3 += if top3 then 1 else 0
	block.Score += entry.score
	block.PossessionSeconds += entry.possession
	block.LongestPossession = math.max(block.LongestPossession, entry.longestPossession)
	block.Grabs += entry.grabs
	block.Steals += entry.steals
	block.ForcedDrops += entry.forcedDrops
	block.ChargedThrows += entry.chargedThrows
	block.FuseBursts += entry.bursts

	local monster = block.PerMonster[entry.monster]
	if not monster then
		monster = { Seconds = 0, Matches = 0, Wins = 0 }
		block.PerMonster[entry.monster] = monster
	end
	monster.Seconds += entry.playedSeconds
	monster.Matches += 1
	monster.Wins += if won then 1 else 0

	-- One base pipeline for every mode: shared counters plus the mode's own (captures, returns,
	-- banked...), so a new mode needs no stat code.
	local perMode = block.PerMode[mode]
	if not perMode then
		perMode = {}
		block.PerMode[mode] = perMode
	end
	local function add(key: string, amount: number)
		perMode[key] = (perMode[key] or 0) + amount
	end
	add("Matches", 1)
	add("Wins", if won then 1 else 0)
	add("Top3", if top3 then 1 else 0)
	for key, amount in entry.modeStats do
		add(key, amount)
	end
end

-- Records `userId`'s result. Returns the ecosystems written (empty for Custom). `grants` is the
-- settlement's Match/Eligibility answer: a Casual player who was passive, absent or abandoned
-- feeds no Career or Casual stats (so idling can never count towards the Ranked unlock's Casual
-- matches); Ranked still records the match in Career and Ranked stats. Without `grants` only the
-- match-type matrix applies.
function StatsRecorder.record(
	profile: ProfileSchema.Profile,
	result: MatchResult.Result,
	userId: number,
	ratingDelta: number?,
	grants: Eligibility.Grants?
): { string }
	local written: { string } = {}
	local entry = MatchResult.entryFor(result, userId)
	if not entry or not RewardRules.isOfficial(result.matchType) then
		return written
	end
	local function allowed(reward: RewardRules.Reward, granted: boolean?): boolean
		return RewardRules.grants(result.matchType, reward) and (grants == nil or granted == true)
	end
	if allowed("CareerStats", grants and grants.careerStats) then
		apply(profile.CareerStats, entry, result.mode)
		table.insert(written, "Career")
	end
	if allowed("CasualStats", grants and grants.casualStats) then
		apply(profile.CasualStats, entry, result.mode)
		table.insert(written, "Casual")
	end
	if allowed("RankedStats", grants and grants.rankedStats) then
		apply(profile.RankedStats, entry, result.mode)
		table.insert(written, "Ranked")
	end
	if allowed("MatchHistory", grants and grants.history) then
		table.insert(profile.MatchHistory, 1, {
			MatchId = result.matchId,
			MatchType = result.matchType :: string,
			Mode = result.mode,
			Map = result.map,
			At = result.endedAt,
			Placement = entry.placement,
			Score = entry.score,
			Monster = entry.monster,
			RatingDelta = if result.matchType == "Ranked" then ratingDelta else nil,
		})
		while #profile.MatchHistory > ProfileSchema.MATCH_HISTORY_LIMIT do
			table.remove(profile.MatchHistory)
		end
	end
	return written
end

return table.freeze(StatsRecorder)
