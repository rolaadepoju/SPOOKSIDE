--!strict
-- Shared builders for match-result specs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MatchResult = require(ReplicatedStorage.Shared.Match.MatchResult)

local Fixtures = {}

-- A returning player's profile: The First Knock is done (Onboarding version 1), so routing goes
-- by level exactly as before the tutorial existed. Returns the same profile.
function Fixtures.onboarded<T>(profile: T): T
	local onboarding = (profile :: any).Onboarding
	onboarding.TutorialVersionCompleted = 1
	onboarding.TutorialRewardVersionClaimed = 1
	return profile
end

function Fixtures.entry(userId: number, overrides: { [string]: any }?): MatchResult.Entry
	local entry: { [string]: any } = {
		userId = userId,
		placement = 0,
		score = 0,
		team = 0,
		monster = "werewolf",
		attack = "pounce",
		playedSeconds = 240,
		possession = 0,
		longestPossession = 0,
		grabs = 0,
		steals = 0,
		recoveries = 0,
		forcedDrops = 0,
		chargedThrows = 0,
		bursts = 0,
		modeStats = {},
		participation = "active",
		participated = true,
		finished = true,
	}
	for key, value in overrides or {} do
		entry[key] = value
	end
	return entry :: any
end

function Fixtures.result(
	matchType: string,
	entries: { MatchResult.Entry },
	overrides: { [string]: any }?
): MatchResult.Result
	local result: { [string]: any } = {
		matchId = "m-test-0001",
		matchType = matchType,
		beginner = false,
		mode = "keep_the_pumpkin",
		map = "crooked_suburb",
		seasonId = if matchType == "Ranked" then "S1" else nil,
		startedAt = 100,
		endedAt = 340,
		completion = "scoreTarget",
		entries = MatchResult.place(entries),
	}
	for key, value in overrides or {} do
		result[key] = value
	end
	return result :: any
end

return Fixtures
