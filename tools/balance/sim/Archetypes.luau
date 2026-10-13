--!strict
-- Synthetic player archetypes for the balance simulations. Every number is a modelling guess
-- (NEEDS TELEMETRY); the point is to compare tunings across a spread of plausible players, not to
-- predict a real population. Skill is a population percentile (0.5 = median player).
--
--   daysPerWeek        expected play days per week (each day independently, so weeks vary)
--   matches            matches per play day, inclusive range
--   dailyClaim         chance the player claims the Daily reward on a play day
--   challengeDiligence chance a completed challenge gets claimed (it can be claimed later too)
--   rankedShare        share of matches queued as Ranked once Ranked unlocks
--   monsterStyle       "main" (one monster), "rotate" (all four evenly), "explore" (favourite
--                      half the time)
--   behaviour          MatchModel behaviour for bad-faith archetypes

export type Archetype = {
	id: string,
	label: string,
	skill: number,
	skillSd: number,
	daysPerWeek: number,
	matches: { number },
	dailyClaim: number,
	challengeDiligence: number,
	playtimeClaim: number,
	rankedShare: number,
	monsterStyle: "main" | "rotate" | "explore",
	premium: boolean,
	groupMember: boolean,
	behaviour: string,
	firstDayMatches: { number }?, -- a longer first session for new players
	custom: boolean?, -- plays only Custom matches
	idleHubHours: number?, -- AFK-jiggling in the Hub instead of playing
	claimSpam: number?, -- repeats every claim request this many times
}

local function make(def: { [string]: any }): Archetype
	local base: { [string]: any } = {
		skillSd = 0.08,
		dailyClaim = 0.9,
		challengeDiligence = 0.8,
		playtimeClaim = 0.9,
		rankedShare = 0,
		monsterStyle = "explore",
		premium = false,
		groupMember = false,
		behaviour = "normal",
	}
	for key, value in def do
		base[key] = value
	end
	return table.freeze(base) :: any
end

local Archetypes = {}

Archetypes.LEGIT = table.freeze({
	make({
		id = "new",
		label = "New / beginner",
		skill = 0.25,
		daysPerWeek = 3,
		matches = { 3, 6 },
		firstDayMatches = { 6, 10 },
		dailyClaim = 0.7,
		challengeDiligence = 0.5,
		playtimeClaim = 0.6,
	}),
	make({
		id = "casual",
		label = "Casual",
		skill = 0.4,
		daysPerWeek = 3,
		matches = { 3, 6 },
		dailyClaim = 0.8,
		challengeDiligence = 0.6,
	}),
	make({ id = "regular", label = "Regular", skill = 0.5, daysPerWeek = 5.5, matches = { 7, 12 } }),
	make({
		id = "engaged",
		label = "Engaged",
		skill = 0.6,
		daysPerWeek = 6.5,
		matches = { 14, 22 },
		dailyClaim = 1,
		challengeDiligence = 1,
		playtimeClaim = 1,
		rankedShare = 0.3,
	}),
	make({
		id = "highSkill",
		label = "High skill",
		skill = 0.92,
		skillSd = 0.04,
		daysPerWeek = 5.5,
		matches = { 8, 14 },
		rankedShare = 0.5,
		monsterStyle = "main",
	}),
	make({
		id = "grinder",
		label = "Grinder",
		skill = 0.65,
		daysPerWeek = 7,
		matches = { 35, 50 },
		dailyClaim = 1,
		challengeDiligence = 1,
		playtimeClaim = 1,
		rankedShare = 0.3,
		monsterStyle = "rotate",
	}),
	make({
		id = "rankedFocused",
		label = "Ranked-focused",
		skill = 0.7,
		daysPerWeek = 5.5,
		matches = { 8, 14 },
		rankedShare = 0.85,
		monsterStyle = "main",
	}),
	make({
		id = "mixed",
		label = "Mixed Casual + Ranked",
		skill = 0.55,
		daysPerWeek = 5,
		matches = { 7, 12 },
		rankedShare = 0.4,
		monsterStyle = "rotate",
	}),
	make({
		id = "premiumRegular",
		label = "Regular with Premium + group",
		skill = 0.5,
		daysPerWeek = 5.5,
		matches = { 7, 12 },
		premium = true,
		groupMember = true,
	}),
})

-- Bad-faith players. They are simulated with the same production rules; the report checks what
-- each one actually earns against a legitimate player with the same time spent.
Archetypes.ABUSE = table.freeze({
	make({
		id = "afk",
		label = "AFK in matches",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 20, 20 },
		behaviour = "afk",
	}),
	make({
		id = "minMotion",
		label = "Minimum-motion farmer",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 20, 20 },
		behaviour = "minMotion",
	}),
	make({
		id = "objectiveAvoider",
		label = "Objective avoider",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 20, 20 },
		behaviour = "objectiveAvoider",
	}),
	make({
		id = "joinSniper",
		label = "Join-in-progress sniper",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 20, 20 },
		behaviour = "joinSniper",
	}),
	make({
		id = "reconnect",
		label = "Reconnect / retry farmer",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 20, 20 },
		behaviour = "reconnect",
	}),
	make({
		id = "customFarmer",
		label = "Custom game farmer",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 30, 30 },
		custom = true,
	}),
	make({
		id = "playtimeFarmer",
		label = "Playtime farmer (Hub idle with anti-AFK)",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 0, 0 },
		idleHubHours = 6,
	}),
	make({
		id = "claimSpammer",
		label = "Reward-claim spammer",
		skill = 0.5,
		daysPerWeek = 7,
		matches = { 8, 8 },
		claimSpam = 25,
	}),
})

function Archetypes.get(id: string): Archetype?
	for _, list in { Archetypes.LEGIT, Archetypes.ABUSE } do
		for _, archetype in list do
			if archetype.id == id then
				return archetype
			end
		end
	end
	return nil
end

-- Population mix for the Monte Carlo (weights; NEEDS TELEMETRY).
Archetypes.POPULATION = table.freeze({
	{ id = "new", weight = 0.25 },
	{ id = "casual", weight = 0.3 },
	{ id = "regular", weight = 0.2 },
	{ id = "engaged", weight = 0.1 },
	{ id = "highSkill", weight = 0.04 },
	{ id = "grinder", weight = 0.03 },
	{ id = "rankedFocused", weight = 0.03 },
	{ id = "mixed", weight = 0.05 },
})

return table.freeze(Archetypes)
