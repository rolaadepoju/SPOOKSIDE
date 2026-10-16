--!strict
-- PROTOTYPE Robux -> Coins packs (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md). Data-driven
-- development definitions ONLY: `productId` is 0 (a placeholder), never a real Developer Product
-- id, and nothing here creates, publishes or sells anything. Coins bought with Robux are
-- ordinary Coins; they buy the same sidegrade monsters and cosmetics, never power and never
-- Mastery rewards. The server will own the purchase flow (ProcessReceipt) when it is built.
--
-- COIN PACK PRICING: REQUIRES FINAL ECONOMY / STORE REVIEW (owner, 2026-10-16). These values are
-- NOT approved: the middle packs give worse value than POUCH and the six-monster roster can be
-- shortcut for about R$387. Never create Developer Products from them; retune after the real
-- monsters and the Shop exist.

local Tuning = require(script.Parent.Tuning)

export type Pack = { id: string, coins: number, robux: number, productId: number }

local PACKS: { Pack } = {
	{ id = "POCKET", coins = 450, robux = 49, productId = 0 },
	{ id = "POUCH", coins = 1250, robux = 129, productId = 0 },
	{ id = "STASH", coins = 2750, robux = 299, productId = 0 },
	{ id = "HAUL", coins = 5000, robux = 549, productId = 0 },
	{ id = "VAULT", coins = 8000, robux = 799, productId = 0 },
}

local byId: { [string]: Pack } = {}
for _, pack in PACKS do
	byId[pack.id] = pack
end

return Tuning.deepFreeze({
	PACKS = PACKS,
	BY_ID = byId,

	PRICING_REVIEW = "REQUIRES FINAL ECONOMY / STORE REVIEW",

	STATUS = {
		PACKS = "PROPOSED",
		BY_ID = "PROPOSED",
	},
})
