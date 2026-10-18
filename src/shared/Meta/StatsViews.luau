--!strict
-- Read models for the stats screens: one view per ecosystem (Career, Casual, Ranked; never
-- mixed, Custom never recorded), per-monster and per-mode breakdowns labelled through
-- Modes/ModePlatform so new modes and monsters need no code here, and the official match history.

local Shared = script.Parent.Parent
local ModePlatform = require(Shared.Modes.ModePlatform)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

export type Ecosystem = "Career" | "Casual" | "Ranked"

export type MonsterLine = {
	monster: string,
	matches: number,
	wins: number,
	winRate: number,
	hours: number,
}

export type ModeLine = {
	mode: string,
	matches: number,
	wins: number,
	top3: number,
	counters: { { key: string, labelKey: string, value: number } },
}

export type StatsView = {
	ecosystem: Ecosystem,
	matches: number,
	wins: number,
	top3: number,
	score: number,
	possessionHours: number,
	longestPossession: number,
	grabs: number,
	steals: number,
	forcedDrops: number,
	chargedThrows: number,
	fuseBursts: number,
	monsters: { MonsterLine },
	modes: { ModeLine },
}

local StatsViews = {}

local function hours(seconds: number): number
	return math.floor(seconds / 36) / 100
end

local function blockFor(
	profile: ProfileSchema.Profile,
	ecosystem: Ecosystem
): ProfileSchema.StatBlock
	if ecosystem == "Casual" then
		return profile.CasualStats
	elseif ecosystem == "Ranked" then
		return profile.RankedStats
	end
	return profile.CareerStats
end

function StatsViews.isEcosystem(value: unknown): boolean
	return value == "Career" or value == "Casual" or value == "Ranked"
end

function StatsViews.view(profile: ProfileSchema.Profile, ecosystem: Ecosystem): StatsView
	local block = blockFor(profile, ecosystem)
	local monsters: { MonsterLine } = {}
	for monster, line in block.PerMonster do
		table.insert(monsters, {
			monster = monster,
			matches = line.Matches,
			wins = line.Wins,
			winRate = if line.Matches > 0
				then math.floor(line.Wins / line.Matches * 1000) / 1000
				else 0,
			hours = hours(line.Seconds),
		})
	end
	table.sort(monsters, function(a, b)
		if a.matches ~= b.matches then
			return a.matches > b.matches
		end
		return a.monster < b.monster
	end)
	local modes: { ModeLine } = {}
	for mode, counters in block.PerMode do
		local platform = ModePlatform.get(mode)
		local lines = {}
		if platform then
			for _, counter in platform.counters do
				table.insert(lines, {
					key = counter.key,
					labelKey = counter.labelKey,
					value = counters[counter.key] or 0,
				})
			end
		end
		table.insert(modes, {
			mode = mode,
			matches = counters.Matches or 0,
			wins = counters.Wins or 0,
			top3 = counters.Top3 or 0,
			counters = lines,
		})
	end
	table.sort(modes, function(a, b)
		return a.mode < b.mode
	end)
	return {
		ecosystem = ecosystem,
		matches = block.Matches,
		wins = block.Wins,
		top3 = block.Top3,
		score = block.Score,
		possessionHours = hours(block.PossessionSeconds),
		longestPossession = block.LongestPossession,
		grabs = block.Grabs,
		steals = block.Steals,
		forcedDrops = block.ForcedDrops,
		chargedThrows = block.ChargedThrows,
		fuseBursts = block.FuseBursts,
		monsters = monsters,
		modes = modes,
	}
end

-- Recent official matches, newest first (Custom matches are never recorded).
function StatsViews.history(profile: ProfileSchema.Profile, limit: number?): { { [string]: any } }
	local out = {}
	for index = 1, math.min(limit or ProfileSchema.MATCH_HISTORY_LIMIT, #profile.MatchHistory) do
		local entry = profile.MatchHistory[index]
		table.insert(out, {
			matchId = entry.MatchId,
			matchType = entry.MatchType,
			mode = entry.Mode,
			map = entry.Map,
			at = entry.At,
			placement = entry.Placement,
			score = entry.Score,
			monster = entry.Monster,
			ratingDelta = entry.RatingDelta,
		})
	end
	return out
end

return table.freeze(StatsViews)
