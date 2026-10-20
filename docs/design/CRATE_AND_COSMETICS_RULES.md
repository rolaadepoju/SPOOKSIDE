# Crate and cosmetics rules

Design rules for cosmetic crates, the single catalog and the ten-candle Mastery ladder, for the ten-monster launch roster. DESIGN only: no crate, manifest or acquisition type exists in code yet. Back to [[00_HOME]]. Prices: [LAUNCH_ECONOMY_PROPOSAL](../balance/LAUNCH_ECONOMY_PROPOSAL.md). Kits: [LAUNCH_ROSTER_KIT_MATRIX](LAUNCH_ROSTER_KIT_MATRIX.md). Existing monetization rules: [[MONETIZATION_GROUNDWORK]], [[ECONOMY]].

**This document needs an owner decision before any of it is built.** `MONETIZATION_GROUNDWORK` §2 currently says: do not sell Coins ("until ECONOMY §18 decides otherwise") and never sell paid random rewards, and §1.4 says "no loot boxes or paid random rewards" for the 9-15 audience. The launch direction here (Coins purchasable with Robux, crates opened with Coins) reverses both. §9 lists exactly what changes. Tags: **PROPOSED** unless stated.

**Locked owner decisions (2026-10-15):** a crate costs **300 Coins** (was 400) and holds cosmetics only. Direct Coin cosmetic price bands, by production value, desirability and scope (not fake rarity): small profile/simple cosmetics **100-175**; emotes and lighter animations **175-300**; better standard skins and result poses **300-500** (`Economy/CosmeticPricing.BANDS`, points in `LaunchCatalogPricing.COSMETIC_COINS`). Mastery rewards can never be bought with Coins or Robux and can never come from crates (spec-enforced; `CosmeticCatalog.validate` refuses a `mastery` source combined with `shop` or `premium`). Monsters are not crate items and are not cosmetics: monsters 5-10 are a flat 600 Coins at Level 5+ ([[ECONOMY]] §9.6).

## 1. Crates hold cosmetics only

- A crate can contain only cosmetic catalog items (§4). Never a monster, attack, Coin amount, XP, Mastery XP, candle, level, Battle Pass tier, boost or anything with a gameplay number.
- **The lineup (owner decision 2026-10-20; details and pool sizes in [CRATE_FAMILY](CRATE_FAMILY.md)).** Curio Trunk 300 (broad cosmetics: skins, emotes, poses, titles, badges), Monster Trunk 350 (the player picks one OWNED monster, only that monster's cosmetics, never a monster, disabled while fewer than 3 are left for it), Paper & Ink Parcel 200 (identity: titles, nameplates, banners, badges, stamps), Seasonal Parcel (not for sale until a launch-season pool exists outside the Battle Pass). The retired Wardrobe Trunk is no longer sold. No crate ever holds a Mastery, Ranked, Level, First Night, Game Pass or Battle Pass (PASS) reward. Each crate has its own pool filter, price, manifest version and odds snapshot; the snapshot names the crate (and the monster), so a slip for one crate cannot open another.
- **Owned-monster filter (by cosmetic scope, see §4).** A MONSTER_SPECIFIC item (a skin, an Inkwork, an ability VFX, a pose, a personality emote) is eligible only if the player owns that monster. A UNIVERSAL item (titles, badges, banners, nameplates) is eligible when its `compatibility` (if any) names an owned monster. A THEME_SET piece follows its own fit. A player who owns four monsters never rolls a Gargoyle skin.
- **Only finished art.** A crate grants what it rolls, so only items whose art is FINAL (uploaded under RolaWorks and seen in game) are eligible; PLANNED stubs and AUTHORED-but-unuploaded art never come out (Meta/Crate.isEligible; lead decision 2026-10-16 after the Studio odds slip listed placeholder items). When nothing finished is eligible for a player, the CRATES tag stays "Coming soon".
- **Duplicate protection (prefer unowned).** Build the eligible set, subtract what the player owns. While any unowned eligible item remains, a duplicate is never rolled. Rarity weights are then applied over only the tiers that still hold an unowned item (the weights of the remaining tiers are scaled up proportionally). The UI says so in plain words ("Items you already own are skipped"). When the unowned set is empty, the crate cannot be opened and nothing is charged ("You own everything this crate can give you").
- No pity counters, no streak bonuses, no "limited time" countdowns, no fake scarcity, no purchase prompts during a match or the tutorial.
- The roll is server-side. The grant, the charge and the roll record share one idempotency key (`crate:<openId>`), so a retry or a reconnect never double-charges or double-grants (same pattern as `Meta/CoinSpend`).

## 2. Odds manifest format

One manifest per crate, versioned, in shared data (replicated, never secret; the server owns the RNG). The UI renders the odds from this table and nowhere else, so what the player reads is what the server uses.

```lua
-- PROPOSED shape
{
	crateId = "crate_candlelit_01",
	manifestVersion = 1,           -- bumped on ANY change to odds or contents
	priceCoins = 300,              -- LaunchCatalogPricing.CRATE_PRICES (LOCKED: curio 300, monster 350, parcel 200)
	eligibility = { monsterAgnostic = true, requiresOwnedMonster = true },
	duplicatePolicy = "preferUnowned",
	-- Weights are integers out of 10000 (basis points) so percentages are exact.
	tiers = {
		{ id = "Common",    weight = 6500, items = { "<catalogId>", ... } },
		{ id = "Uncommon",  weight = 2500, items = { ... } },
		{ id = "Rare",      weight = 900,  items = { ... } },
		{ id = "Legendary", weight = 100,  items = { ... } },
	},
}
```

- Weights sum to 10000 (spec-checked). Each item's own odds are `tier weight / number of items in the tier`, shown as a percentage to at least one decimal.
- The tier weights above are an example for the shape only; the numbers are PROPOSED and need a content pass.
- A manifest change bumps `manifestVersion`. Every opening logs `{ openId, userId, crateId, manifestVersion, result, wasDuplicateFallback=false }`, so any dispute can be answered from the log.

## 3. Policy gating, odds disclosure, and the restricted fallback

Because Coins can be bought with Robux, a crate opened with Coins is a **paid random item**: treat every opening that way, whatever Coins the player spends (earned or bought). Do not try to separate "earned Coins" from "bought Coins".

- **Policy check.** Call `PolicyService:GetPolicyInfoForPlayerAsync(player)` on the server and read `ArePaidRandomItemsRestricted`. It yields, so call it once on join and cache the result for the session; re-check it at the moment of an opening. If the call errors or the field is missing, treat the player as restricted (fail closed).
- **Restricted players:** the crate button, the crate page and every crate odds screen are hidden or disabled with a plain message; no Coins are charged for a crate; the server refuses `OpenCrate` regardless of what the client sent. They keep full access to everything else.
- **Numerical odds disclosure (hard UI requirement).** The crate screen shows, before the confirm button, the full numerical odds (every tier, and every item's own percentage), the Coin price, the duplicate rule and the manifest version, as text on the same screen (not behind a tooltip, not an image). It is accessible text, readable on mobile, and generated from the manifest. The opening request carries the pool size the player saw; if the pool changed since, the server refuses (`CRATE_ODDS_CHANGED`, nothing charged) and the odds are shown again, so no roll ever uses odds the player did not see. Confirm the current wording and requirements of Roblox's paid-random-item policy with the owner before launch.
- **Direct-purchase alternative for every crate item.** Every item that appears in a crate must also have a direct acquisition path (COINS or ROBUX, §4), shown on its own catalog page, at a price the owner sets. A restricted player buys the item directly instead of opening the crate. A catalog validation rule: any entry with a `CRATE` source and no `COINS` or `ROBUX` source is invalid. The direct price should be at least the expected cost of a duplicate-protected set and never so low that it makes the crate pointless (open question for the owner).
- **Child-audience posture.** The audience includes ages 9-15. Keep Robux prices explicit and plain, show Coin packs with a clear Robux price, avoid urgency, and keep spending confirmable (one tap, then a plain confirmation dialog that names the price).

## 4. One catalog, seven acquisition types

Every sellable or grantable cosmetic is one entry in one catalog (extending `CosmeticCatalog` and `SkinCatalog`, which already carry `sources`). Each entry lists one or more acquisition sources. The existing `Source` strings map onto these types (for example `shop` becomes COINS or ROBUX, `mastery` becomes MASTERY).

| Type | Granted by | Rules |
|---|---|---|
| **COINS** | `Meta/CoinSpend.spend` (Coins debited and item granted in one transaction) | price within `CosmeticPricing` bands; `MAX_COIN_PRICE` ceiling |
| **ROBUX** | a Developer Product through `MarketplaceService:PromptProductPurchase`; the grant happens only in the server's `MarketplaceService.ProcessReceipt` | price shown in Robux; one ledger key per receipt; the client button only opens Roblox's prompt |
| **MASTERY** | the Mastery system lights a candle for that monster | earned only: no Coin price, no Robux price, no crate, no bundle |
| **CRATE** | a crate opening (§1-3) | cosmetics only; must also have a COINS or ROBUX source |
| **EVENT** | a time-windowed event grant | never sold for a countdown; retired items stay owned |
| **GAMEPASS** | a game pass through `MarketplaceService:PromptGamePassPurchase`, verified on the server with `MarketplaceService:UserOwnsGamePassAsync` | cosmetic content only; a pass never changes a number and never grants a monster, an attack or progression |
| **BUNDLE** | one Developer Product (or Coin price) granting a fixed list of catalog ids | contents shown in full before purchase; owned parts are skipped and never charged twice; never random |

Entry shape (PROPOSED):

```lua
{
	id = "skin_vampire_velvet",       -- stable, never renamed or reused
	kind = "SkinStandard",            -- CosmeticPricing band key
	monster = "vampire",              -- optional: requires that monster
	rarity = "Rare",
	gameplay = false,                 -- always false (see §5), spec-enforced
	sources = {
		{ type = "COINS", price = 500 },    -- inside the 300-500 skin band
		{ type = "CRATE", crateId = "crate_candlelit_01" },
	},
}
```

### Cosmetic scope (BUILT in `Catalog/LaunchCatalog`, locked 2026-10-16)

Every `LaunchCatalog` item declares a `scope`. The rules live in one module (`validate`, `usableBy`, `canEquip`, `scopeLabel`); no screen, handler or crate re-implements them.

| Scope | Meaning | Required fields | Examples |
|---|---|---|---|
| **UNIVERSAL** | usable by every compatible OWNED monster | no `monsterId`; optional `compatibility` (the monsters whose rig is proven); REQUIRED for socialIdle, selectAnim, readyAnim, resultPose and emote | profile frames (banner), titles, nameplates, compatible emotes, some result effects and READY stamps, generic social animations |
| **MONSTER_SPECIFIC** | one monster only | `monsterId` | skins, Inkwork, ability VFX, body-specific idles, Select and Top Keepers poses, anatomy-dependent READY animations, personality emotes ("Skeleton collapses into bones"), every Mastery reward |
| **THEME_SET** | a group of pieces across monsters | `themeId`; each piece is itself universal (no `monsterId`) or monster-specific (`monsterId`) with its own fitted implementation | MOONLIT FORMAL: Vampire skin, Witch skin, Skeleton pose, universal nameplate, universal frame |

Rules (all in `LaunchCatalog.validate`; each is spec-enforced in `CosmeticScope.spec`):

- A MONSTER_SPECIFIC item without a `monsterId` is rejected. A UNIVERSAL item with a `monsterId` is rejected. A THEME_SET piece without a `themeId` is rejected, and a `themeId` on a non-theme item is rejected.
- A skin, Inkwork or ability VFX is NEVER universal, and a THEME_SET mesh piece still names its monster. A mesh or material is never universally wearable; a theme is a marketing group of separately fitted pieces, not a shared asset.
- A universal animation must list the monsters whose rig it is proven for in `compatibility` (unknown, duplicate or empty entries are rejected; `compatibility` on a monster-specific item is rejected).
- A Mastery item must be MONSTER_SPECIFIC, with no price, no Robux and no crate flag (unchanged).

Behaviour (centralised):

- `canEquip(item, monsterId, ownership)`: a universal item on any compatible OWNED monster; a specific item (or monster-fitted theme piece) only on its own monster. Reasons: `MONSTER_NOT_OWNED`, `WRONG_MONSTER`, `INCOMPATIBLE`. `LaunchStore.equip` calls it (the two wrong-monster reasons surface as `WRONG_SLOT`).
- `usableBy(item, ownership)`: does the player own at least one monster the item fits. Used by `buyCosmetic`, the shop view (`MONSTER_NOT_OWNED`) and the crate.
- **Crate pool** = eligible UNIVERSAL items whose compatibility is met by an owned monster + MONSTER_SPECIFIC items for OWNED monsters only + THEME_SET pieces by their own fit (a Vampire piece only with the Vampire). Duplicate protection still prefers unowned; the odds are computed over the same pool. A crate never rolls a monster-specific item for a monster the player does not own.
- `scopeLabel(item)` (pure, for the shop): `UNIVERSAL`, `VAMPIRE ONLY`, `MOONLIT FORMAL SET · VAMPIRE` (a universal theme piece reads `... SET · UNIVERSAL`). `store.catalog` rows carry `scope`, `scopeLabel`, `themeId` and `compatibility`.

Field map to the shape above: `equippableSlot` is the item's `kind` (slot via `LaunchCatalog.slotKind`), `previewAsset` is `previewRef` (PLANNED items carry none), `acquisition`, `coins`, `robux`, `candle` and `crateEligible` are unchanged.

## 5. Cosmetics never change gameplay

A cosmetic changes how a thing looks, sounds or animates, never its hitbox, collision, timing, cooldown, range, speed, damage tier, telegraph readability, carry offset or any number. Specifically: ability VFX packs keep the same duration, silhouette footprint and telegraph timing as the default (a reskin may not hide or shrink the warning an opponent needs); emotes and poses never move the character body in a way that alters the hull; no cosmetic is allowed to reduce the visibility of the pumpkin or a telegraph for other players. Enforced in the catalog (`gameplay = false`), reviewed at art sign-off, and covered by the existing rule that nothing in `CosmeticCatalog` carries a stat.

## 6. The ten-candle Mastery ladder

Every monster has ten Mastery candles (`MasteryConfig`, LOCKED). Candles 1-9 keep the existing XP curve (500, 1250, 2250, 3500, 5000, 7500, 10500, 14500, 20000); candle 10 is 36000 (see ECONOMY §6). Mastery rewards are **earned only**: no Coins, no Robux, no crate, and no price. Losing players still progress (match XP pays everyone who played genuinely; no AFK farming, per the anti-farm rules). The PROPOSED reward ladder for each monster, replacing the loose `REWARD_PLAN`:

| Candle | Reward | Notes |
|---|---|---|
| 1 | **Stamp** | a collectible stamp for the monster in the Locker book |
| 2 | **Emote** | one monster-specific emote |
| 3 | **Title** | a short profile title |
| 4 | **Inkwork** | FINISHED (2026-10-20): a Midnight Paper & Ink frame over the monster portrait on the profile card (recipes `IdentityStyles.INKWORKS`, `style:mastery_inkwork_<monster>`: monster corner devices, hatch style, mat, Mastery candle seal), equipped in the Locker "Inkwork" row |
| 5 | **Result pose** | a postmatch podium pose (milestone candle) |
| 6 | **Social idle** | a Hub idle animation |
| 7 | **Badge** | a profile badge |
| 8 | **Ability VFX** | FINISHED (2026-10-20): a data-driven recolour of the monster's one attack effect (`Catalog/MasteryVfx`, `vfx:<monster>`), not a new mesh. The server publishes the verified equipped item as the body's `mvx` attribute (`CosmeticLook.vfxFor`); `Presentation/MasteryVfx` reads it when an effect is created, so there is no per-frame cost. Threat telegraphs keep their standard colours. Equipped in the Locker "Attack effect" row |
| 9 | **READY / Select animation** | the monster's Monster Select / READY animation |
| 10 | **MASTERED skin + pose + completed shrine** | the capstone: a Mastered skin, a Mastered pose and the completed candle shrine |

These are cosmetic; none of them gates or buffs an attack, and attack eligibility is a separate matter (ECONOMY §7).

**Profile meta.** The profile shows two counters: **Roster X/10** (monsters owned out of ten; the launch four count from the start, Coin monsters as bought) and **Mastery XX/100** (total candles lit across the ten monsters, 0-100).

## 7. Roblox APIs this design relies on

Only these are cited: `PolicyService:GetPolicyInfoForPlayerAsync` (field `ArePaidRandomItemsRestricted`), `MarketplaceService.ProcessReceipt` (server grant callback), `MarketplaceService:PromptProductPurchase`, `MarketplaceService:PromptGamePassPurchase` and `MarketplaceService:UserOwnsGamePassAsync`. Any other platform call is out of scope here and must be verified before use.

## 8. What this does not do

No store UI, no manifest data, no crate content, no Developer Products and no code are created by this change. `LaunchCatalogPricing` holds PROPOSED numbers only and is not wired into gameplay.

## 9. Conflicts with the current locked docs (owner must decide)

1. `MONETIZATION_GROUNDWORK` §2: "Coins (until ECONOMY §18 decides otherwise): no Coin products." This proposal sells Coin packs. ECONOMY §18's first open question ("Can Coins ever be bought with Robux?") must be answered yes, and the Premium pass track still pays no Coins.
2. `MONETIZATION_GROUNDWORK` §1.4 and §2: "No loot boxes or paid random rewards." Crates opened with Coins are paid random items. Either the rule is reversed with the gating in §3, or crates are dropped and every item is direct-purchase only.
3. `MONETIZATION_GROUNDWORK` §2 and ECONOMY §9.5 say the launch four are never sold; they stay unpriced here. But monsters 5-10 are bought with Coins, which can be bought with Robux, so they are effectively purchasable with Robux (sidegrades, not power). "No Robux-only gameplay power" still holds because every one is also earnable with Coins in about seven hours of play; whether that is acceptable is an owner call.
4. The launch four are unlocked by level (RosterUnlockConfig, LOCKED) and stay free; the six Coin monsters are the only monsters with a price.
