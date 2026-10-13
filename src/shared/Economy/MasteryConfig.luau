--!strict
-- Monster Mastery curve and reward plan (docs/architecture/ECONOMY.md §6). Read by
-- Meta/MonsterMastery (levels) and Match/MatchRewards (Mastery XP per match).
--
-- Mastery rewards attachment, never power: its rewards are cosmetics, titles, banners, badges and
-- attack ELIGIBILITY (an attack still costs Coins, Meta/AttackUnlocks). REWARD_PLAN is planning
-- data for content design (which kinds of reward each level is meant to carry), not a grant list.

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	-- Cumulative Mastery XP for levels 2..N (level 1 at 0).
	-- Early levels gate the first attack bands quickly; late levels are a long-term attachment goal.
	LEVEL_XP = { 500, 1250, 2250, 3500, 5000, 7500, 10500, 14500, 20000 },
	-- Mastery XP for the monster played, as a share of the match's account XP.
	MATCH_SHARE = 1.0,
	-- AttackEligibility levels match Economy/AttackEconomy's bands (EconomyConfig.validate).
	REWARD_PLAN = {
		[2] = { "Banner" },
		[3] = { "Title" },
		[4] = { "AttackEligibility", "ProfileBadge" },
		[5] = { "Emote" },
		[6] = { "AttackEligibility", "Skin" },
		[7] = { "Title", "Banner" },
		[8] = { "AttackEligibility", "VictoryPose" },
		[9] = { "PodiumEffect" },
		[10] = { "Skin", "Title", "ProfileBadge" },
	},

	STATUS = {
		LEVEL_XP = "BASELINE_CANDIDATE",
		MATCH_SHARE = "BASELINE_CANDIDATE",
		REWARD_PLAN = "PLACEHOLDER",
	},
})
