--!strict
-- The reward matrix (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §7) as data. Reward, stat
-- and leaderboard code asks this module instead of branching on match types, so Custom can never
-- become a farming route by accident.

local MatchTypes = require(script.Parent.MatchTypes)

export type Reward =
	"XP"
	| "Coins"
	| "Mastery"
	| "BattlePassXP"
	| "Challenges"
	| "CareerStats"
	| "CasualStats"
	| "RankedStats"
	| "RP"
	| "Leaderboards"
	| "MatchHistory"

local MATRIX: { [MatchTypes.MatchType]: { [Reward]: boolean } } = {
	Casual = {
		XP = true,
		Coins = true,
		Mastery = true,
		BattlePassXP = true,
		Challenges = true,
		CareerStats = true,
		CasualStats = true,
		RankedStats = false,
		RP = false,
		Leaderboards = true,
		MatchHistory = true,
	},
	Ranked = {
		XP = true,
		Coins = true,
		Mastery = true,
		BattlePassXP = true,
		Challenges = true,
		CareerStats = true,
		CasualStats = false,
		RankedStats = true,
		RP = true,
		Leaderboards = true,
		MatchHistory = true,
	},
	Custom = {},
}
for _, row in MATRIX do
	table.freeze(row)
end
table.freeze(MATRIX)

local RewardRules = {}

function RewardRules.grants(matchType: MatchTypes.MatchType, reward: Reward): boolean
	local row = MATRIX[matchType]
	return row ~= nil and row[reward] == true
end

-- Official matches feed progression of any kind. Custom never does.
function RewardRules.isOfficial(matchType: MatchTypes.MatchType): boolean
	return matchType == "Casual" or matchType == "Ranked"
end

return table.freeze(RewardRules)
