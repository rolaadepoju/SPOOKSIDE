--!strict
-- Monster Mastery curve and reward plan (docs/architecture/ECONOMY.md §6). Read by
-- Meta/MonsterMastery (candles and levels) and Match/MatchRewards (Mastery XP per match).
--
-- The ten candles (LOCKED, 2026-10-15): every monster has exactly CANDLES Mastery candles. Candle
-- n lights when the monster's cumulative Mastery XP reaches LEVEL_XP[n], so the candles lit are the
-- thresholds passed (0..CANDLES). The internal Mastery "level" that older data and the attack bands
-- use is candles lit + 1 (1..CANDLES + 1): level L is reached at LEVEL_XP[L - 1]. Players only
-- ever see candles.
--
-- Mastery rewards attachment, never power: its rewards are cosmetics, titles, banners, badges and
-- attack ELIGIBILITY (an attack still costs Coins, Meta/AttackUnlocks). REWARD_PLAN is planning
-- data for content design (which kinds of reward each level is meant to carry), not a grant list:
-- nothing in it is paid or shown to players until the content exists.

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	-- Candles per monster (product rule). LEVEL_XP has exactly this many thresholds.
	CANDLES = 10,
	-- Cumulative Mastery XP that lights candles 1..10 (= Mastery levels 2..11; level 1 at 0).
	-- Early candles gate the first attack bands quickly; candles 9 and 10 are long-term attachment
	-- goals. Simulated regular player (tools/balance, scenario mastery): a one-monster main lights
	-- the 9th candle in about five weeks and the 10th, the capstone, in about eight; a player who
	-- spreads play over the roster reaches 9 in a season and 10 well after it.
	LEVEL_XP = { 500, 1250, 2250, 3500, 5000, 7500, 10500, 14500, 20000, 36000 },
	-- Mastery XP for the monster played, as a share of the match's account XP.
	MATCH_SHARE = 1.0,
	-- Keyed by Mastery LEVEL (candle + 1). AttackEligibility levels match Economy/AttackEconomy's
	-- bands (EconomyConfig.validate). Level 11 (the tenth candle) has no planned content yet.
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
		CANDLES = "LOCKED",
		LEVEL_XP = "BASELINE_CANDIDATE",
		MATCH_SHARE = "BASELINE_CANDIDATE",
		REWARD_PLAN = "PLACEHOLDER",
	},
})
