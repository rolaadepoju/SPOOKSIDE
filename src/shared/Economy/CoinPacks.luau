--!strict
-- Robux -> Coins packs: the single source of truth for Coin Developer Products
-- (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md §3.5, assets/monetization/products.json). Coins bought
-- with Robux are ordinary Coins; they buy the same sidegrade monsters and cosmetics, never power
-- and never Mastery rewards. The server grants them only through ProcessReceipt (ReceiptRouter,
-- Meta/CoinPackReceipts), and only while the `launchReceipts` flag is on.
--
-- Ladder (2026-10-16): Coins per Robux never drops as packs grow (6.12, 6.57, 7.03, 7.52, 8.01).
-- Cheapest route to the full post-graduation roster (3,600 Coins) is one HAUL, R$499.
-- `productId` values are the real Developer Products in SPOOKSIDE DEV - Platform Test
-- (universe 10770745836, owner RolaWorks), created with fixed prices and Managed Pricing off.
-- Changing a price means changing it here AND on the product in Creator Hub.

local Tuning = require(script.Parent.Tuning)

export type Pack = { id: string, coins: number, robux: number, productId: number }

local PACKS: { Pack } = {
	{ id = "POCKET", coins = 300, robux = 49, productId = 3718880151 },
	{ id = "POUCH", coins = 650, robux = 99, productId = 3718880279 },
	{ id = "STASH", coins = 1750, robux = 249, productId = 3718880384 },
	{ id = "HAUL", coins = 3750, robux = 499, productId = 3718880495 },
	{ id = "VAULT", coins = 8000, robux = 999, productId = 3718880623 },
}

local byId: { [string]: Pack } = {}
for _, pack in PACKS do
	byId[pack.id] = pack
end

return Tuning.deepFreeze({
	PACKS = PACKS,
	BY_ID = byId,

	STATUS = {
		PACKS = "PROPOSED",
		BY_ID = "PROPOSED",
	},
})
