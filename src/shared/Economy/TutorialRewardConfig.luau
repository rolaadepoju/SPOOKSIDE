--!strict
-- The First Knock's one-time welcome reward (docs/tutorial/THE_FIRST_KNOCK.md, docs/architecture/
-- ECONOMY.md). Paid exactly once per tutorial version through Entitlements/RewardClaim under the
-- ledger key `tutorial:v<version>` (Onboarding/Onboarding). Never Battle Pass XP or season
-- currency: the reward shape has no field for them.
--
-- The amounts are PLACEHOLDER and PENDING USER APPROVAL. They are deliberately modest, in line
-- with a single daily gift (50–150 Coins or 100–150 XP) and the Premium welcome (100 Coins).
-- The XP is a third of Level 1 → 2 (100 of 300 XP, Economy/AccountProgression): the welcome never
-- reaches Level 2 by itself, so the Level 2 monster choice is earned in Beginner play.
--
-- A title ("Freshly Haunted") is not granted: the cosmetic catalog has no title content and no
-- title display exists, so a granted title could never be shown or equipped
-- (Catalog/CosmeticCatalog.DEFAULT is empty).

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	-- The tutorial version whose reward these amounts are.
	WELCOME_VERSION = 1,
	WELCOME = { coins = 100, xp = 100 },

	STATUS = {
		WELCOME_VERSION = "LOCKED",
		WELCOME = "PLACEHOLDER",
	},
})
