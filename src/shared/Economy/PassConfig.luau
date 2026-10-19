--!strict
-- Battle Pass progression shape (docs/architecture/ECONOMY.md §8). Seasons/BattlePass owns claims;
-- this module holds the curve every season's pass is built from (`Seasons/PassBuilder`) and the
-- Pass XP sources. Both tracks are cosmetic/progression only, and owning the Premium track never
-- changes how fast Pass XP is earned.

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	-- Launch pass (owner directive 2026-10-19): 30 tiers at a flat 2,400 Pass XP (72,000 total).
	-- A pacing CANDIDATE, checked by the balance simulations, not a verified completion forecast.
	TIERS = 30,
	XP_PER_TIER = 2400, -- flat: every tier costs the same, so late tiers never feel like a wall
	-- Pass XP from an official match, as a share of its account XP.
	-- 1.4 (2026-10-19 rebalance): matches are about half of a regular player's Pass XP, so challenges
	-- supplement play instead of carrying it (archetypes sim: regular tier 25 by day 30, 30 by the end).
	MATCH_SHARE = 1.4,
	-- Pass XP paid with a claimed challenge, by challenge class (Economy/ChallengeConfig).
	CHALLENGE_XP = {
		easyDaily = 200,
		normalDaily = 300,
		hardDaily = 450,
		weekly = 1000,
	},
	SEASON_DAYS = 56, -- planning length used by the simulations; real dates are SeasonCatalog data
	-- Coins on the Free track: `coins` on every `every`-th tier. The Premium track pays no Coins
	-- while "can Coins be bought with Robux" is UNRESOLVED (a paid track paying Coins would be
	-- exactly that).
	FREE_TRACK_COINS = { every = 5, coins = 100 },

	STATUS = {
		TIERS = "LOCKED",
		XP_PER_TIER = "PROPOSED",
		MATCH_SHARE = "PROPOSED",
		CHALLENGE_XP = "PROPOSED",
		SEASON_DAYS = "PLACEHOLDER",
		FREE_TRACK_COINS = "PLACEHOLDER",
	},
})
