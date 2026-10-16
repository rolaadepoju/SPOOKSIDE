--!strict
-- PROPOSED launch catalog pricing (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md). NOT wired into
-- gameplay: nothing requires this module except the headless spec and the balance simulation
-- (tools/balance, scenario `launchEconomy`). Every tuned number is PROPOSED: a candidate for owner
-- review and playtest, never final, and not part of EconomyConfig.DOMAINS until the owner approves
-- it.
--
-- Rules this proposal assumes (owner direction for the ten-monster launch roster):
--   * Monsters 1-4 (werewolf, witch, ghost, skeleton) unlock by level and are never priced
--     (RosterUnlockConfig, LOCKED). Monsters 5-10 are bought with Coins only.
--   * Coins are earned in play AND purchasable with Robux packs (Developer Products, later).
--   * All ten monsters are sidegrades: price is collection, not power.
--   * Mastery rewards are earned only and have no price here (MASTERY_ONLY).

local Tuning = require(script.Parent.Tuning)

export type CoinPack = { id: string, robux: number, baseCoins: number, bonusPct: number }

-- Coin monsters in launch-roster order. Their prices are by PURCHASE NUMBER, not by monster: the
-- n-th coin monster a player buys costs MONSTER_LADDER[n] whichever monster it is, so no monster
-- is "the expensive one" and a player may collect in any order.
local COIN_MONSTERS = { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" }

return Tuning.deepFreeze({
	COIN_MONSTERS = COIN_MONSTERS,
	-- Coins for the 1st..6th coin monster bought (escalating). Targets: the 1st in about 30-45
	-- minutes of normal play, each later one in about 45-90.
	MONSTER_LADDER = { 450, 520, 600, 680, 760, 840 },

	-- Cosmetic Coin prices: one proposed point inside each CosmeticPricing band.
	COSMETIC_COINS = {
		Title = 600,
		ProfileBadge = 700,
		Banner = 900,
		Emote = 1600,
		SkinRecolor = 2200,
		PumpkinSkin = 2400,
		AnimationCosmetic = 2000, -- READY / Select / social idle animation packs
		VictoryPose = 2800,
		AttackVFX = 3500,
		SkinStandard = 4500,
	},
	-- Cosmetic kinds that are earned through Mastery only: no Coin price, no Robux price.
	MASTERY_ONLY = { "MasteredSkin", "MasteryPose", "MasteryShrine", "MasteryStamp" },

	-- One crate opening, paid in Coins. Cosmetics only, never a monster or anything with power.
	CRATE_COINS = 400,

	-- Robux -> Coins packs (Developer Products, not built). Base rate 10 Coins per Robux; the
	-- bonus rises with pack size. Never final, and not live until the owner decides that Coins
	-- may be sold at all (docs/architecture/ECONOMY.md section 18).
	BASE_COINS_PER_ROBUX = 10,
	COIN_PACKS = {
		{ id = "SMALL", robux = 50, baseCoins = 500, bonusPct = 0 },
		{ id = "MEDIUM", robux = 150, baseCoins = 1500, bonusPct = 10 },
		{ id = "LARGE", robux = 400, baseCoins = 4000, bonusPct = 20 },
		{ id = "HUGE", robux = 800, baseCoins = 8000, bonusPct = 30 },
	} :: { CoinPack },

	STATUS = {
		COIN_MONSTERS = "LOCKED",
		MONSTER_LADDER = "PROPOSED",
		COSMETIC_COINS = "PROPOSED",
		MASTERY_ONLY = "PROPOSED",
		CRATE_COINS = "PROPOSED",
		BASE_COINS_PER_ROBUX = "PROPOSED",
		COIN_PACKS = "PROPOSED",
	},
})
