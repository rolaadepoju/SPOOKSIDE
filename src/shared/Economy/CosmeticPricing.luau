--!strict
-- Coin price bands for cosmetics (docs/architecture/ECONOMY.md §11, docs/design/CRATE_AND_COSMETICS_RULES.md).
-- OWNER-LOCKED bands for direct Coin cosmetics, priced by production value, desirability and
-- scope (never fake rarity): small profile/simple cosmetics 100-175, emotes and lighter
-- animations 175-300, better standard skins and result poses 300-500. Real items and their tier
-- are decided with the content (Figma/Blender); nothing here implies a Robux price, and no
-- cosmetic can carry gameplay power (Catalog/CosmeticCatalog).
--
-- Each band is { min, max } Coins.

local Tuning = require(script.Parent.Tuning)

export type Band = { min: number, max: number }

local BANDS: { [string]: Band } = {
	-- Small profile / simple cosmetics.
	Title = { min = 100, max = 175 },
	ProfileBadge = { min = 100, max = 175 },
	Banner = { min = 100, max = 175 },
	-- Emotes and lighter animations.
	Emote = { min = 175, max = 300 },
	AnimationCosmetic = { min = 175, max = 300 },
	-- Better standard skins and result poses.
	SkinRecolor = { min = 300, max = 500 },
	PumpkinSkin = { min = 300, max = 500 },
	VictoryPose = { min = 300, max = 500 },
	PodiumEffect = { min = 300, max = 500 },
	AttackVFX = { min = 300, max = 500 },
	SkinStandard = { min = 300, max = 500 },
	-- Prestige looks are earned (Mastery) and never sold; this band only sizes the earning lane.
	SkinPremiumEarnable = { min = 8000, max = 12000 },
}

return Tuning.deepFreeze({
	BANDS = BANDS,
	-- Hard ceiling on any single Coin price (CoinSpend refuses more): a typo cannot create a
	-- price nobody can pay or a sink that wipes a wallet.
	MAX_COIN_PRICE = 50000,

	STATUS = {
		BANDS = "PROPOSED",
		MAX_COIN_PRICE = "TUNABLE",
	},
})
