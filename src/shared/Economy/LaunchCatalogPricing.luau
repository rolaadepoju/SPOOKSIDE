--!strict
-- Launch catalog pricing (docs/balance/LAUNCH_ECONOMY_PROPOSAL.md). Wired into gameplay: it is
-- required by Catalog/LaunchCatalog, Catalog/MonsterCatalog, Meta/MonsterStore, Meta/Crate,
-- UX/CoinShopView (and, DEV only, server/Profile/DevLaunchMonsterProfile), as
-- well as the headless specs and the balance simulation (tools/balance, scenario
-- `launchEconomy`). It is not part of EconomyConfig.DOMAINS. The rules below are OWNER-LOCKED;
-- the numbers still carry a tuning status because the sims are not telemetry.
--
-- Rules (owner decisions, canonical):
--   * Monsters 1-4 (werewolf, witch, ghost, skeleton) unlock by level and are never priced
--     (RosterUnlockConfig, LOCKED). Monsters 5-10 are bought with Coins only.
--   * Monsters 5-10 become purchasable only at Level 5 (Hub, after graduation): never at Level 4.
--   * Coins earned in Levels 1-4 carry into the Hub; graduation never resets them.
--   * All six Coin monsters cost one FLAT price (no purchase-order ladder).
--   * Coins are earned in play AND purchasable with Robux (Economy/CoinPacks, prototype data).
--   * All ten monsters are sidegrades: price is collection, not power.
--   * Mastery rewards are earned only: never bought with Coins or Robux, never from crates.

local Tuning = require(script.Parent.Tuning)

local COIN_MONSTERS = { "vampire", "mummy", "patchwork", "scarecrow", "gargoyle", "slime" }

-- A pumpkin skin (Tallow, Inkwell, Patchwork: docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md section 1).
-- 400 Coins sits mid-band (the locked PumpkinSkin band is 300-500): above a monster Coin finish (300,
-- SkinRecolor) because the pumpkin is the most-watched object in a match and an account-wide piece
-- that outlives any monster swap, and below the standard skin point (500) because under the
-- viewer-own rule (Shared/Pumpkin/PumpkinSkins) only its owner sees it in play. TUNABLE from shop data.
local PUMPKIN_SKIN_COINS = 400

return Tuning.deepFreeze({
	COIN_MONSTERS = COIN_MONSTERS,
	-- The Coin price of every launch pumpkin skin (also COSMETIC_COINS.PumpkinSkin).
	PUMPKIN_SKIN_COINS = PUMPKIN_SKIN_COINS,
	-- The account level at which the Coin monsters can first be bought (Hub, after graduation).
	STORE_MIN_LEVEL = 5,
	-- Flat price of each Coin monster. Six of them: 3,600 Coins for the whole roster.
	MONSTER_COINS = 600,

	-- Cosmetic Coin prices: one point inside each CosmeticPricing band (production value,
	-- desirability and scope; never fake rarity).
	COSMETIC_COINS = {
		Title = 100, -- small profile / simple cosmetics: 100-175
		ProfileBadge = 125,
		Banner = 150,
		Emote = 200, -- emotes / lighter animations: 175-300
		AnimationCosmetic = 250, -- READY / Select / social idle animation packs
		SkinRecolor = 300, -- better standard skins / result poses: 300-500
		PumpkinSkin = PUMPKIN_SKIN_COINS,
		VictoryPose = 400,
		AttackVFX = 450,
		SkinStandard = 500,
	},
	-- The Curio Shop identity collection (titles, nameplates, banners, badges bought with Coins
	-- alone, never rolled): four production tiers INSIDE the locked 100-175 bands, by how much
	-- drawn work the look carries (a text title < a plain plate < a patterned frame). The tier a
	-- piece sits in is its catalog row's `tier` (Catalog/LaunchCatalog seed).
	IDENTITY_TIERS = {
		text = 100, -- a title: its words only
		plain = 125, -- a plain plate or stamp, one device
		ornate = 150, -- a shaped plate, a seal, a patterned frame
		showpiece = 175, -- a frame with a full pattern field and a gilt edge
	},
	-- Cosmetic kinds that are earned through Mastery only: no Coin price, no Robux price, and
	-- never in a crate.
	MASTERY_ONLY = { "MasteredSkin", "MasteryPose", "MasteryShrine", "MasteryStamp" },
	-- Cosmetic kinds a crate may roll (cosmetics only: never a monster, never Mastery rewards).
	CRATE_ELIGIBLE = {
		"Title",
		"ProfileBadge",
		"Banner",
		"Emote",
		"AnimationCosmetic",
		"SkinRecolor",
		"PumpkinSkin",
		"VictoryPose",
		"AttackVFX",
	},

	-- One crate opening, paid in Coins. Cosmetics only, never a monster or anything with power.
	-- CRATE_COINS is the CURIO TRUNK's price (the first and broadest crate; kept for the callers
	-- written when there was one crate). The lineup's own prices are CRATE_PRICES.
	CRATE_COINS = 300,
	-- The crate lineup (owner decision 2026-10-20, docs/design/CRATE_FAMILY.md): one price per crate
	-- type. The Seasonal Parcel is not for sale (no price). The retired Wardrobe Trunk has none.
	CRATE_PRICES = {
		curio = 300, -- broad cosmetic pool
		monster = 350, -- targeted at one owned monster
		parcel = 200, -- identity pool (titles, nameplates, banners, badges)
	},
	-- The Monster Trunk opens only while the chosen monster still has at least this many unowned
	-- eligible cosmetics; below it the trunk is disabled with a reason (a pool of 1-2 would be a
	-- near-certain pick, not a surprise worth 350 Coins).
	CRATE_MONSTER_MIN_POOL = 3,

	-- The Robux price band of a premium skin (a Developer Product per universe, Economy/ProductIds):
	-- 99-199 R$ (lead decision 2026-10-18). Curtain Call, the first premium skin, is 149.
	PREMIUM_SKIN_ROBUX = { min = 99, max = 199 },
	CURTAIN_CALL_ROBUX = 149,

	STATUS = {
		COIN_MONSTERS = "LOCKED",
		STORE_MIN_LEVEL = "LOCKED",
		MONSTER_COINS = "LOCKED",
		COSMETIC_COINS = "PROPOSED", -- the bands are locked; the point inside each is PROPOSED
		PUMPKIN_SKIN_COINS = "TUNABLE", -- inside the locked 300-500 PumpkinSkin band
		IDENTITY_TIERS = "PROPOSED", -- inside the locked bands; tuned from the shop's sales data
		MASTERY_ONLY = "LOCKED",
		CRATE_ELIGIBLE = "PROPOSED",
		CRATE_COINS = "LOCKED",
		CRATE_PRICES = "LOCKED", -- owner-specified lineup prices
		CRATE_MONSTER_MIN_POOL = "TUNABLE",
		PREMIUM_SKIN_ROBUX = "LOCKED",
		CURTAIN_CALL_ROBUX = "LOCKED",
	},
})
