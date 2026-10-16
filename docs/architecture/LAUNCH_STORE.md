# Launch store, ownership and cosmetics infrastructure

Server-authoritative infrastructure for the ten-monster launch store, cosmetics, Mastery claims, the cosmetic crate and Robux Coin-pack receipts. It is DATA-DRIVEN, TESTED and BEHIND FEATURE FLAGS THAT ARE OFF. Nothing is player-visible: no UI, no previews, no reveals, no real products. Back to [[00_HOME]]. Rules: [CRATE_AND_COSMETICS_RULES](../design/CRATE_AND_COSMETICS_RULES.md), prices: [LAUNCH_ECONOMY_PROPOSAL](../balance/LAUNCH_ECONOMY_PROPOSAL.md), economy: [[ECONOMY]], persistence: [[PERSISTENCE]], the earlier read-only prototype: [STORE_PROTOTYPE](STORE_PROTOTYPE.md).

## Locked rules (owner)

- Monsters 1-4 (Werewolf, Witch, Ghost, Skeleton) are progression unlocks and are never sold.
- Monsters 5-10 (Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime) cost a flat 600 Coins each, buyable at Level 5 and above. Coins carry over from before graduation.
- A crate costs 300 Coins and holds cosmetics only, filtered to owned monsters, with duplicate protection that prefers unowned items, numerical odds disclosed, PolicyService paid-random gating, a direct-purchase alternative for every crate item and a direct-purchase fallback for restricted players.
- Mastery rewards can never be bought with Coins or Robux and never come from crates. Cosmetics never change gameplay.
- Coin pack pricing REQUIRES FINAL REVIEW: every `productId` stays 0 and nothing calls MarketplaceService for real.

## Data model

Profile schema **v4** (migration 4, additive). Ownership reuses the existing sets; the new `Store` block holds only what they cannot.

| Field | Meaning |
|---|---|
| `Inventory.Monsters[id]` | ownership of all ten monsters (existing; legacy four kept by migration 3) |
| `Inventory.Cosmetics[id]` | owned cosmetics, a set (existing) |
| `Wallet.Coins` | the one Coin balance (existing); Coins earned before graduation carry over |
| `Store.Equipped[monster][slot]` | equipped cosmetic per monster per slot: skin, inkwork, socialIdle, selectAnim, readyAnim, resultPose, emote1-4, abilityVfx, stamp |
| `Store.ProfileEquipped[slot]` | profile cosmetics: nameplate, title, badge, banner |
| `Store.MasteryClaims[monster][candle]` | claimed Mastery rungs (earned by a lit candle, then claimed) |
| `Store.Receipts[id]` | idempotency records: `req:<requestId>` (newest 100 kept) and `robux:<PurchaseId>` (permanent) |
| `Store.Crate` | `Opened`, `LastAt`, `Recent` (last 20 results). There is no pity counter by design |
| `Entitlements` ledger | provenance keys `store:monster:<id>`, `store:cosmetic:<id>`, `store:mastery:<monster>:<candle>`, `crate:<requestId>`, `purchase:<PurchaseId>` |

Migration: `ProfileMigrations[4]` fills a missing `Store` and keeps a partial one. Nobody loses the original four, their Coins or any other field (`LaunchStoreProfile.spec`).

### Catalog

`src/shared/Catalog/LaunchCatalog.luau` is the unified catalog: ten monster entries plus every cosmetic item. Each item has `id`, `kind` (so its slot), `monsterId` (nil for profile cosmetics), `acquisition` (one or several of COINS / ROBUX / MASTERY / CRATE / EVENT / GAMEPASS / BUNDLE), `coins`, `robux` (`productId` always 0), `candle` for MASTERY items, `crateEligible`, `displayName`, `art` and `previewRef`. The seed is the PLAN as data, all art `PLANNED` with no asset ids: per monster the 11-item ten-candle Mastery ladder (stamp, emote, title, inkwork, result pose, social idle, badge, ability VFX, ready animation, MASTERED skin and pose), two Coin cosmetics (also in the crate) and one premium Robux concept; plus a few profile cosmetics. Prices are not invented here: Coin points come from `Economy/LaunchCatalogPricing.COSMETIC_COINS` and are validated against `Economy/CosmeticPricing.BANDS`.

`LaunchCatalog.validate` rejects: a MASTERY item with any price, a crate flag or another acquisition; a sale of monsters 1-4; a monster price other than 600 or an open level other than 5; a Coin price outside its band or on a never-sold kind; a Robux `productId` other than 0; a crate item without a direct-purchase alternative or of a non-rollable kind; unknown monsters or kinds; duplicate ids.

## Pure cores

| Module | Job |
|---|---|
| `Meta/LaunchStore` | `buyMonster`, `buyCosmetic`, `claimMastery`, `equip`, `openCrate`, `view`. Pure, takes a profile and the catalog |
| `Meta/Crate` | `pools`, `roll(facts, catalog, rng)`, `odds(facts, catalog)`, `restrictedFromPolicy` |
| `Meta/CoinPackReceipts` | productId to pack, `apply` a receipt once |
| `Meta/MonsterStore` | `canBuyMonster` (existing); the store reuses its reasons |
| `Meta/CoinSpend` | the existing ledger-first spend, reused for every Coin debit |

## Intents (Hub only, flag `launchStore`)

Registered in `Shared/Platform/Intents`, handled in `Server/Platform/Handlers/StoreHandlers`, rate limited in the `store` bucket (`query` for the read-only catalog), blocked in maintenance.

| Intent | Payload | Effect |
|---|---|---|
| `store.catalog` | none | read-only: the catalog with ownership, prices, `canBuy` and reasons, equipped, and the crate section (price, restricted flag, exact odds; odds withheld from restricted players) |
| `store.buyMonster` | `requestId`, `monsterId` | 600 Coins for monsters 5-10 at Level 5+ |
| `store.buyCosmetic` | `requestId`, `itemId` | Coin purchase of a COINS item for an owned monster |
| `store.equip` | `slot`, `itemId?`, `monsterId?` | owned items only; a Mastery reward must be earned and claimed |
| `store.claimMastery` | `monsterId`, `candle` | grants that rung once when the candle is lit |
| `store.openCrate` | `requestId` | 300 Coins, one cosmetic |

Payloads never carry a price, balance, level or ownership claim. Rejections use `ErrorCodes` (`fromReason("store", reason)`): `NOT_FOR_SALE`, `LEVEL_LOCKED` (from `LOCKED_UNTIL_GRADUATION`), `ALREADY_OWNED` (reason `OWNED`), `INSUFFICIENT_COINS`, `MONSTER_NOT_OWNED`, `MASTERY_NOT_EARNED`, `COSMETIC_NOT_OWNED`, `REWARD_ALREADY_CLAIMED`, `COSMETIC_INVALID`, `REQUEST_INVALID`, `RANDOM_ITEMS_RESTRICTED`, `CRATE_NOTHING_TO_ROLL`; `FEATURE_DISABLED` comes from the gateway while the flag is off. Analytics: `store_purchase` and `store_mastery_claimed`.

## Flags (both default OFF)

| Flag | Gates |
|---|---|
| `launchStore` | every `store.*` intent. Off: the gateway answers `FEATURE_DISABLED` and no handler code runs |
| `launchReceipts` | binding `ProcessReceipt` for launch Coin packs. Off, or while every `productId` is 0: nothing is bound and MarketplaceService is never touched |

## Idempotency

Every spend is exactly once:

1. A client request id is recorded as `Store.Receipts["req:<id>"]` in the same synchronous profile mutation as the debit and the grant. A retry returns the original result with `replay = true` and no second charge. The same id used for a different purchase is `REQUEST_INVALID`.
2. A per-thing ledger key (`store:monster:<id>`, `store:cosmetic:<id>`, `crate:<requestId>`) means a fresh request id still cannot buy an owned item twice.
3. Everything is validated first, then ledger grant, debit and receipt happen with nothing yielding in between (`CoinSpend` order). The handler acknowledges only after `profiles.commit` succeeds; on a failed save it answers `SERVICE_UNAVAILABLE`, the change stays in memory and the same request id replays safely.
4. Robux receipts are idempotent by PurchaseId (`robux:<id>` plus ledger `purchase:<id>`), granted only after the save, `NotProcessedYet` for an unloaded or read-only profile, an unknown product or a failed save (`Platform/ReceiptRouter`, `Meta/CoinPackReceipts`).

## Crate and policy

- Eligible items: `crateEligible`, `CRATE` acquisition, never MASTERY, monster items only for owned monsters, profile cosmetics always.
- Duplicate protection: only items the player does not own can roll. When none remain the crate is refused with `CRATE_NOTHING_TO_ROLL` BEFORE any charge.
- Odds are exact and uniform over the current pool (no hidden tiers, no fake rarity): `Crate.odds` returns each item's probability (sums to 1) and basis points (sum exactly 10000). The roll uses the same pool, so the disclosure is the truth. The random source is injected (`server.random`), so specs are deterministic.
- Policy: the `PolicyPort.paidRandomRestricted(userId)` port is backed by `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` under `pcall` (`RobloxServices.policy`). It FAILS CLOSED: no player, a failed call or a missing field all mean restricted. A restricted player gets `RANDOM_ITEMS_RESTRICTED` with `useDirectPurchase = true`, is never charged, sees no odds, and can buy every crate item directly.
- Because Coins can be bought with Robux, every opening is treated as a paid random item.

## Robux receipts

The pack table is `Economy/CoinPacks` (PROTOTYPE, final review pending); only packs with `productId > 0` map. All are 0, so the table is empty. The router is the single `ProcessReceipt` entry and still routes Battle Pass and cosmetic products to `PurchaseEntitlements`. Pack Coins are ordinary Coins (no power, no Mastery).

## Tests

`LaunchStoreProfile`, `LaunchCatalog`, `LaunchStore`, `Crate`, `LaunchReceipts` and `LaunchStoreJourney` specs cover: all ten ownership states, Coin earn and spend, insufficient balance, exactly-once monster purchase, persistence across reload, receipt idempotency, cosmetic ownership, skin and animation equip, Mastery claims and non-purchasability, crate eligibility, owned-monster filtering, duplicate protection, odds, policy fallback and legacy migration.

## NOT built

- Any UI: the store screen, crate screen, odds screen, confirmation and error states (Figma is the source of truth).
- 3D previews, unboxing reveals, equip presentation on characters (nothing reads `Store.Equipped` for rendering yet; a Locker integration is separate).
- Real art: every item is `PLANNED`; there are no asset ids or previews.
- Real products: no Developer Product exists, every `productId` is 0, no Gamepass, no Bundle or Event grant path (those acquisition types are only recorded in the catalog), no live Robux price approval.
- Wiring the two flags on, a live-config source for them, a `launchStore` rollout plan, and the owner decision reversing the older "no paid random rewards" wording in [[MONETIZATION_GROUNDWORK]].
- A Mastery-claim UX (claims are explicit intents; an auto-claim on level-up is a presentation decision).
- Per-monster cosmetic gating by the `featureFlag` of monsters not yet in `MonsterCatalog` (the six Coin monsters have no gameplay data yet; buying one only records ownership).
