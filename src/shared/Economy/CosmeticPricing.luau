--!strict
-- Coin price bands for cosmetics (docs/architecture/ECONOMY.md §11). PLANNING bands, not a
-- catalog: real items, their tier and any Robux storefront price are decided with the content
-- (Figma/Blender) and product. Coin prices and Robux prices are separate models; nothing here
-- implies a Robux price, and no cosmetic can carry gameplay power (Catalog/CosmeticCatalog).
--
-- Each band is { min, max } Coins. Sized against the simulated baseline earn rate (a regular
-- player earns roughly 3,000-3,500 Coins a week): a title is a session or two, a standard skin
-- about two weeks, a premium-looking earnable skin about a month.

local Tuning = require(script.Parent.Tuning)

export type Band = { min: number, max: number }

local BANDS: { [string]: Band } = {
	Title = { min = 500, max = 1000 },
	ProfileBadge = { min = 500, max = 1000 },
	Banner = { min = 750, max = 1500 },
	Emote = { min = 1500, max = 2500 },
	PumpkinSkin = { min = 2000, max = 3500 },
	VictoryPose = { min = 2500, max = 4000 },
	PodiumEffect = { min = 3000, max = 5000 },
	AttackVFX = { min = 3000, max = 5000 },
	SkinRecolor = { min = 2000, max = 3000 },
	SkinStandard = { min = 4000, max = 6000 },
	SkinPremiumEarnable = { min = 8000, max = 12000 },
}

return Tuning.deepFreeze({
	BANDS = BANDS,
	-- Hard ceiling on any single Coin price (CoinSpend refuses more): a typo cannot create a
	-- price nobody can pay or a sink that wipes a wallet.
	MAX_COIN_PRICE = 50000,

	STATUS = {
		BANDS = "PLACEHOLDER",
		MAX_COIN_PRICE = "TUNABLE",
	},
})
