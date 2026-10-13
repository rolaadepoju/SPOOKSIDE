--!strict
-- Attack unlock economy (docs/architecture/ECONOMY.md §7). Attacks are sidegrades (LOCKED); an
-- earned attack needs a Monster Mastery level AND a Coin price (LOCKED pattern, DECISION_LOG
-- "Attack unlocks are Mastery plus Coins"). Bands keep future attacks on a few predictable price
-- points instead of one-off numbers per attack:
--
--   early       the first alternative for a monster: reachable while still learning it
--   mid         a second alternative for players who keep playing the monster
--   specialist  a niche option for dedicated players
--
-- Starter attacks are free and owned by everyone. No band can be paid with Robux, Premium, group
-- or promo rewards (Entitlements/RewardClaim refuses attacks from those sources), and every
-- earned attack keeps a Mastery gate of at least MIN_MASTERY, so no attack can be bought outright
-- even if Coins ever become purchasable (PRODUCT_BLUEPRINT.md §11, UNRESOLVED). Band checks live
-- in Meta/AttackUnlocks (`pricingProblems`).

local Tuning = require(script.Parent.Tuning)

export type Band = { mastery: number, coins: number }

local BANDS: { [string]: Band } = {
	early = { mastery = 4, coins = 2000 },
	mid = { mastery = 6, coins = 4000 },
	specialist = { mastery = 8, coins = 7000 },
}

return Tuning.deepFreeze({
	BANDS = BANDS,
	MIN_MASTERY = 2,
	-- Attack Trials: official matches one trial lends an unowned attack for (FUTURE).
	TRIAL_MATCHES = 3,

	STATUS = {
		BANDS = "BASELINE_CANDIDATE",
		MIN_MASTERY = "TUNABLE",
		TRIAL_MATCHES = "EXPERIMENTAL",
	},
})
