--!strict
-- The single authoritative answer to "what does this player get from this match?"
-- (PLAYER_DATA_AND_PROGRESSION.md §7). Settlement, stats and presentation all ask here; no other
-- module decides eligibility. Combines the reward matrix (RewardRules) with the facts that can
-- withhold it: an aborted match, an abandon, participation, and Beginner farming.

local AccountProgression = require(script.Parent.Parent.Economy.AccountProgression)
local MatchResult = require(script.Parent.MatchResult)
local MatchTypes = require(script.Parent.MatchTypes)
local ProgressionPolicy = require(script.Parent.Parent.Meta.ProgressionPolicy)
local RewardRules = require(script.Parent.RewardRules)

export type Grants = {
	official: boolean,
	xp: boolean,
	coins: boolean,
	mastery: boolean,
	battlePassXp: boolean,
	challenges: boolean,
	careerStats: boolean,
	casualStats: boolean,
	rankedStats: boolean,
	rp: boolean,
	leaderboards: boolean,
	history: boolean,
	-- Why something was withheld (for logs and support), empty when everything allowed is granted.
	reasons: { string },
}

-- Facts about the player that are not in the result.
export type PlayerContext = {
	level: number,
	graduated: boolean, -- left the Beginner experience
}

local Eligibility = {}

-- Levels 1-4 (LOCKED); level 5 graduates.
Eligibility.BEGINNER_MAX_LEVEL = AccountProgression.GRADUATION_LEVEL - 1

local function none(reason: string): Grants
	return {
		official = false,
		xp = false,
		coins = false,
		mastery = false,
		battlePassXp = false,
		challenges = false,
		careerStats = false,
		casualStats = false,
		rankedStats = false,
		rp = false,
		leaderboards = false,
		history = false,
		reasons = { reason },
	}
end

function Eligibility.evaluate(
	result: MatchResult.Result,
	entry: MatchResult.Entry,
	player: PlayerContext
): Grants
	local matchType: MatchTypes.MatchType = result.matchType
	-- Meta/ProgressionPolicy is the one rule (a Custom feeds no channel at all).
	if not ProgressionPolicy.isProgressionEligible(matchType) then
		return none("custom matches grant no progression")
	end
	if result.completion == "aborted" then
		return none("match aborted")
	end
	-- Graduated players are refused. A player who reached Level 5 mid-session (a match or a
	-- claim) is "graduation pending" and still earns from the Beginner match they are in; the
	-- Beginner place never admits them to another one (BeginnerRuntime routes them to the Hub).
	-- Past Level 5 even a pending player is refused, which bounds a stuck hand-off.
	if
		result.beginner
		and (player.graduated or player.level > Eligibility.BEGINNER_MAX_LEVEL + 1)
	then
		return none("graduated players cannot earn in the Beginner experience")
	end

	local reasons = {}
	local rule = function(reward: RewardRules.Reward): boolean
		return RewardRules.grants(matchType, reward)
	end
	local grants: Grants = {
		official = true,
		xp = rule("XP"),
		coins = rule("Coins"),
		mastery = rule("Mastery"),
		battlePassXp = rule("BattlePassXP"),
		challenges = rule("Challenges"),
		careerStats = rule("CareerStats"),
		casualStats = rule("CasualStats"),
		rankedStats = rule("RankedStats"),
		rp = rule("RP"),
		leaderboards = rule("Leaderboards"),
		history = rule("MatchHistory"),
		reasons = reasons,
	}

	-- Abandoning or not taking part earns nothing. Ranked still settles RP (the abandon penalty,
	-- the participation clamp and the Night Fare apply) and records the match in Ranked stats.
	local earns = entry.finished and entry.participation == "active"
	if not earns then
		table.insert(reasons, if entry.finished then "insufficient participation" else "abandoned")
		grants.xp = false
		grants.coins = false
		grants.mastery = false
		grants.battlePassXp = false
		grants.challenges = false
		grants.leaderboards = false
		if matchType ~= "Ranked" then
			grants.careerStats = false
			grants.casualStats = false
		end
	end
	return grants
end

return table.freeze(Eligibility)
