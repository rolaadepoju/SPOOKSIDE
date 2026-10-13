--!strict
-- CONSERVATIVE: the baseline candidate with every faucet about 20% tighter and attack prices
-- about 20% higher (simulation only). Use it to see how far the targets move if playtests show
-- the candidate is too generous.
return {
	MatchRewardConfig = { BASE_COINS = 16, OBJECTIVE_COINS_PER_XP = 0.15 },
	ChallengeConfig = {
		CLASSES = {
			easyDaily = { period = "daily", count = 1, rewards = { coins = 20, xp = 30 } },
			normalDaily = { period = "daily", count = 1, rewards = { coins = 30, xp = 50 } },
			hardDaily = { period = "daily", count = 1, rewards = { coins = 50, xp = 70 } },
			weekly = { period = "weekly", count = 3, rewards = { coins = 120, xp = 200 } },
		},
	},
	MetaRewardConfig = {
		PLAYTIME_MILESTONES = {
			{ id = "m10", seconds = 600, rewards = { coins = 35 } },
			{ id = "m25", seconds = 1500, rewards = { coins = 30 } },
			{ id = "m45", seconds = 2700, rewards = { coins = 30 } },
			{ id = "m90", seconds = 5400, rewards = { coins = 40 } },
		},
	},
	AttackEconomy = {
		BANDS = {
			early = { mastery = 4, coins = 2400 },
			mid = { mastery = 6, coins = 4800 },
			specialist = { mastery = 8, coins = 8400 },
		},
	},
}
