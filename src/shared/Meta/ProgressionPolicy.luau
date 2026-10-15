--!strict
-- The ONE answer to "may this activity feed official progression?" for every meta system
-- (challenges, playtime rewards, leaderboards, Battle Pass XP, Mastery, stats). It extends the
-- match reward matrix (Match/RewardRules) with the non-match channels, so Customs can never
-- become a farming route by accident: there is no code path that grants a Custom anything.
--
-- LOCKED (PLAYER_DATA_AND_PROGRESSION.md §7): Custom grants no XP, Coins, RP, Mastery, Battle
-- Pass XP, challenge progress, Career/Casual/Ranked stats, playtime rewards or leaderboard credit.

local Shared = script.Parent.Parent
local MatchTypes = require(Shared.Match.MatchTypes)
local RewardRules = require(Shared.Match.RewardRules)

export type Channel =
	RewardRules.Reward -- XP, Coins, Mastery, BattlePassXP, Challenges, stats, RP, Leaderboards...
	| "PlaytimeRewards"

-- Where the activity happens. `matchType` is nil outside a match (Hub, Beginner free roam).
export type Activity = {
	matchType: MatchTypes.MatchType?,
	place: "Router" | "Tutorial" | "Beginner" | "Hub" | "Match",
}

local ProgressionPolicy = {}

ProgressionPolicy.CHANNELS = table.freeze({
	"XP",
	"Coins",
	"Mastery",
	"BattlePassXP",
	"Challenges",
	"CareerStats",
	"CasualStats",
	"RankedStats",
	"RP",
	"Leaderboards",
	"MatchHistory",
	"PlaytimeRewards",
} :: { Channel })

function ProgressionPolicy.allows(activity: Activity, channel: Channel): boolean
	local matchType = activity.matchType
	if matchType == "Custom" then
		return false -- the hard rule, checked first and unconditionally
	end
	if channel == "PlaytimeRewards" then
		-- Active time in official matches only (credited at settlement, Meta/PlaytimeRewards).
		-- Presence in the Hub or Beginner free roam never counts, nor does a Custom.
		if matchType == nil then
			return false
		end
		return RewardRules.isOfficial(matchType :: MatchTypes.MatchType)
	end
	if matchType == nil then
		return false -- every other channel is earned only from official matches
	end
	return RewardRules.grants(matchType :: MatchTypes.MatchType, channel :: RewardRules.Reward)
end

function ProgressionPolicy.allowsMatch(matchType: MatchTypes.MatchType, channel: Channel): boolean
	return ProgressionPolicy.allows({ matchType = matchType, place = "Match" }, channel)
end

-- True if this match type can feed any channel at all (false only for Custom).
function ProgressionPolicy.isProgressionEligible(matchType: MatchTypes.MatchType): boolean
	for _, channel in ProgressionPolicy.CHANNELS do
		if ProgressionPolicy.allowsMatch(matchType, channel :: Channel) then
			return true
		end
	end
	return false
end

return table.freeze(ProgressionPolicy)
