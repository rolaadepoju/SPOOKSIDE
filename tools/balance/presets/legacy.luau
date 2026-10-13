--!strict
-- LEGACY: the first-pass placeholder economy as it stood before the baseline candidate
-- (branch base d599a20), kept for before/after comparisons. Placement maps the old "top three
-- plus upper half" table onto the 16-slot curve, exact for full lobbies. No time or engagement
-- scaling, so it shows the farming the candidate closes. Rules that changed in code (playtime
-- credited from active match time, challenge classes) apply to both; only values differ.
return {
	MatchRewardConfig = {
		BASE_COINS = 20,
		TIME_SCALED = 0,
		ENGAGEMENT = { FLOOR = 1 },
		PLACEMENT_XP = { 60, 40, 25, 10, 10, 10, 10, 10, 0, 0, 0, 0, 0, 0, 0, 0 },
		PLACEMENT_COINS = { 25, 15, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
		XP_PER_RECOVERY = 0,
		OBJECTIVE_COINS_PER_XP = 0,
	},
	AccountProgression = { LEVEL_TABLE = { 300, 375, 450, 525, 600, 675, 750, 825, 900 } },
	MasteryConfig = {
		LEVEL_XP = { 500, 1250, 2250, 3500, 5000, 7000, 9500, 12500, 16000 },
		REWARD_PLAN = {
			[3] = { "AttackEligibility", "Title" },
			[5] = { "AttackEligibility", "Skin" },
		},
	},
	PassConfig = {
		MATCH_SHARE = 0.5,
		XP_PER_TIER = 1000,
		CHALLENGE_XP = { easyDaily = 0, normalDaily = 0, hardDaily = 0, weekly = 0 },
	},
	MetaRewardConfig = {
		DAILY_SEQUENCE = {
			{ coins = 50 },
			{ coins = 60 },
			{ xp = 100 },
			{ coins = 80 },
			{ coins = 90 },
			{ xp = 150 },
			{ coins = 150 },
		},
		PREMIUM = { monthly = { coins = 150 }, welcome = { coins = 100 } },
		PLAYTIME_MILESTONES = {
			{ id = "m10", seconds = 600, rewards = { coins = 25 } },
			{ id = "m30", seconds = 1800, rewards = { coins = 50 } },
			{ id = "m60", seconds = 3600, rewards = { coins = 75 } },
			{ id = "m120", seconds = 7200, rewards = { xp = 200 } },
		},
	},
	AttackEconomy = {
		BANDS = {
			early = { mastery = 3, coins = 1500 },
			mid = { mastery = 5, coins = 3000 },
			specialist = { mastery = 8, coins = 5000 },
		},
	},
}
