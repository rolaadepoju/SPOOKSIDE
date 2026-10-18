--!strict
-- Robux -> Coins packs: the single source of truth for the Coin packs' names, Coins and Robux prices
-- (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md §3.5, assets/monetization/products.json). Coins bought
-- with Robux are ordinary Coins; they buy the same sidegrade monsters and cosmetics, never power
-- and never Mastery rewards. The server grants them only through ProcessReceipt (ReceiptRouter,
-- Meta/CoinPackReceipts), and only while the `launchReceipts` flag is on.
--
-- Ladder (2026-10-16): Coins per Robux never drops as packs grow (6.12, 6.57, 7.03, 7.52, 8.01;
-- locked by tests/LaunchMonetization.spec). Cheapest route to the full post-graduation roster
-- (3,600 Coins) is one HAUL, R$499.
--
-- PRODUCT IDS ARE PER UNIVERSE (Economy/ProductIds, the only file that holds one). `PACKS` is the
-- ladder with each pack's id for the universe this place runs in (game.GameId; Studio's unpublished
-- places and the headless specs get the private dev ids). A pack whose id is 0 there is NOT FOR
-- SALE there: the shop hides it and ProcessReceipt never maps it.
-- `ProductIds.resolvePacks(CoinPacks.LADDER, universe)` resolves any universe (specs, the boot log).
-- The names, Coins and Robux are the same in every universe. Changing a price means changing it
-- here AND on the product in Creator Hub, in every universe.

local ProductIds = require(script.Parent.ProductIds)
local Tuning = require(script.Parent.Tuning)

export type Pack = ProductIds.Pack

-- The ladder, without ids (the same in every universe).
local LADDER: { ProductIds.Rung } = {
	{ id = "POCKET", coins = 300, robux = 49 },
	{ id = "POUCH", coins = 650, robux = 99 },
	{ id = "STASH", coins = 1750, robux = 249 },
	{ id = "HAUL", coins = 3750, robux = 499 },
	{ id = "VAULT", coins = 8000, robux = 999 },
}

-- The ladder with each pack's product id in the universe this place runs in.
local PACKS = ProductIds.resolvePacks(LADDER, ProductIds.currentUniverse())

local byId: { [string]: Pack } = {}
for _, pack in PACKS do
	byId[pack.id] = pack
end

return Tuning.deepFreeze({
	LADDER = LADDER,
	PACKS = PACKS,
	BY_ID = byId,

	STATUS = {
		LADDER = "PROPOSED",
		PACKS = "PROPOSED",
		BY_ID = "PROPOSED",
	},
})
