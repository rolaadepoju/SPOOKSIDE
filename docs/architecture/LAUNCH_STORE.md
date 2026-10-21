# Launch store, ownership and cosmetics infrastructure

Server-authoritative infrastructure for the ten-monster launch store, cosmetics, Mastery claims, the cosmetic crate and Robux Coin-pack receipts. It is DATA-DRIVEN, TESTED and behind feature flags that are ON for the launch build (2026-10-18, see [Launch monetization](#launch-monetization-2026-10-18)); each flag is a live kill switch. The five Coin-pack Developer Products exist in both the private dev and the production universe (`Economy/ProductIds`); there are no Robux products for cosmetics yet. Back to [[00_HOME]]. Rules: [CRATE_AND_COSMETICS_RULES](../design/CRATE_AND_COSMETICS_RULES.md), prices: [LAUNCH_ECONOMY_PROPOSAL](../balance/LAUNCH_ECONOMY_PROPOSAL.md), economy: [[ECONOMY]], persistence: [[PERSISTENCE]], the earlier read-only prototype: [STORE_PROTOTYPE](STORE_PROTOTYPE.md).

## Locked rules (owner)

- Monsters 1-4 (Werewolf, Witch, Ghost, Skeleton) are progression unlocks and are never sold.
- Monsters 5-10 (Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime) cost a flat 600 Coins each, buyable at Level 5 and above. Coins carry over from before graduation.
- Crates are a lineup (owner decision 2026-10-20, [CRATE_FAMILY](../design/CRATE_FAMILY.md)): the Curio Trunk 300 Coins, the Monster Trunk 350 Coins (one OWNED monster chosen; disabled under a 3-item pool) and the Paper & Ink Parcel 200 Coins; the Seasonal Parcel is COMING SOON (not for sale) and the Wardrobe Trunk is retired. Each holds cosmetics only, filtered to owned monsters, with its own pool filter, price, manifest version and odds snapshot, duplicate protection that prefers unowned items, numerical odds disclosed, PolicyService paid-random gating, a direct-purchase alternative for every crate item and a direct-purchase fallback for restricted players.
- Mastery rewards can never be bought with Coins or Robux and never come from crates. Cosmetics never change gameplay.
- Coin pack pricing REQUIRES FINAL REVIEW. The five packs map to real Developer Products in the PRIVATE dev universe only (`Economy/CoinPacks`); nothing is player-visible or bound unless the dev switch or a live `launchReceipts` flag turns it on. See [Dev enablement](#dev-enablement-private-dev-and-studio-only) and [The Coins tab](#the-coins-tab-curiosity-shop).

## Data model

Profile schema **v4** (migration 4, additive). Ownership reuses the existing sets; the new `Store` block holds only what they cannot.

| Field | Meaning |
|---|---|
| `Inventory.Monsters[id]` | ownership of all ten monsters (existing; legacy four kept by migration 3) |
| `Inventory.Cosmetics[id]` | owned cosmetics, a set (existing) |
| `Wallet.Coins` | the one Coin balance (existing); Coins earned before graduation carry over |
| `Store.Equipped[monster][slot]` | equipped cosmetic per monster per slot: skin, inkwork, socialIdle, selectAnim, readyAnim, resultPose, emote1-4, abilityVfx, stamp |
| `Store.ProfileEquipped[slot]` | profile cosmetics: nameplate, title, badge, banner |
| `Store.MasteryClaims[monster][candle]` | claimed Mastery rungs (earned by a lit candle, then claimed by the SERVER: in match settlement as the candle lights and before every `store.catalog` answer, `LaunchStore.claimLitMastery`; no screen sends `store.claimMastery`) |
| `Store.Receipts[id]` | idempotency records: `req:<requestId>` (newest 100 kept) and `robux:<PurchaseId>` (permanent) |
| `Store.Crate` | `Opened`, `LastAt`, `Recent` (last 20 results). There is no pity counter by design |
| `Entitlements` ledger | provenance keys `store:monster:<id>`, `store:cosmetic:<id>`, `store:mastery:<monster>:<candle>`, `crate:<requestId>`, `purchase:<PurchaseId>` |

Migration: `ProfileMigrations[4]` fills a missing `Store` and keeps a partial one. Nobody loses the original four, their Coins or any other field (`LaunchStoreProfile.spec`).

### Catalog

`src/shared/Catalog/LaunchCatalog.luau` is the unified catalog: ten monster entries plus every cosmetic item. Each item has `id`, `kind` (so its slot), `monsterId` (nil for profile cosmetics), `acquisition` (one or several of COINS / ROBUX / MASTERY / CRATE / EVENT / GAMEPASS / BUNDLE), `coins`, `robux` (`productId` always 0), `candle` for MASTERY items, `crateEligible`, `displayName`, `art` and `previewRef`. The seed is the PLAN as data, all art `PLANNED` with no asset ids: per monster the 11-item ten-candle Mastery ladder (stamp, emote, title, inkwork, result pose, social idle, badge, ability VFX, ready animation, MASTERED skin and pose), two Coin cosmetics (also in the crate) and one premium Robux concept; plus a few profile cosmetics. Prices are not invented here: Coin points come from `Economy/LaunchCatalogPricing.COSMETIC_COINS` and are validated against `Economy/CosmeticPricing.BANDS`.

**Cosmetic scope** (locked 2026-10-16; full rules in [CRATE_AND_COSMETICS_RULES](../design/CRATE_AND_COSMETICS_RULES.md), "Cosmetic scope"). Every item also has `scope` (UNIVERSAL, MONSTER_SPECIFIC or THEME_SET), and optionally `themeId` and `compatibility` (the monsters a universal item's rig is proven for). The rules are centralised in `LaunchCatalog`: `validate`, `usableBy`, `canEquip(item, monsterId, ownership)` and the pure `scopeLabel(item)`. The Mastery ladder, Coin skins and personality emotes are MONSTER_SPECIFIC, profile items are UNIVERSAL, and MOONLIT FORMAL (Vampire and Witch skins, Skeleton pose, universal nameplate and frame) is a PLANNED THEME_SET example. `Meta/Crate` reads `usableBy` for its pool, `LaunchStore.equip`/`buyCosmetic`/`view` use `canEquip`/`usableBy`, and `store.catalog` rows carry `scope`, `scopeLabel`, `themeId` and `compatibility`. Specs: `CosmeticScope.spec`.

`LaunchCatalog.validate` also rejects a MONSTER_SPECIFIC item without a monster, a UNIVERSAL item with one, a THEME_SET piece without a theme, a skin, Inkwork or ability VFX that is universal, a universal animation without `compatibility` and a Mastery item that is not MONSTER_SPECIFIC. It rejects: a MASTERY item with any price, a crate flag or another acquisition; a sale of monsters 1-4; a monster price other than 600 or an open level other than 5; a Coin price outside its band or on a never-sold kind; a Robux `productId` other than 0; a crate item without a direct-purchase alternative or of a non-rollable kind; unknown monsters or kinds; duplicate ids.

Finished Mastery rungs (`FINISHED_RUNGS` in LaunchCatalog): candle 1 stamp, 3 title, 4 Inkwork, 7 seal, 8 Ability VFX. The Inkwork is a Paper & Ink recipe (`IdentityStyles.INKWORKS`, drawn by `UI/Ink/Identity.inkwork` over the portrait in the ProfileBook keeper page; `ProfileCard.identity.inkwork` carries only the one worn on the played monster, owned and finished). The Ability VFX is `Catalog/MasteryVfx` data (`vfx:<monster>`): `CosmeticLook.vfxFor` re-verifies ownership and the server publishes it as the body's `mvx` attribute; the client recolours the existing effect when it is created. Both are earned only (`tests/MasteryRungs.spec.luau`). The Locker lists them as the "Inkwork" and "Attack effect" rows.

## Pure cores

| Module | Job |
|---|---|
| `Meta/LaunchStore` | `buyMonster`, `buyCosmetic`, `claimMastery`, `claimLitMastery` / `masteryPending` (automatic claims), `equip`, `openCrate`, `view`. Pure, takes a profile and the catalog |
| `Meta/Crate` | `LINEUP`, `get`, `priceOf`, `pools`, `availability`, `roll(facts, catalog, rng, selection)`, `odds(facts, catalog, selection)`, `lineupView`, `restrictedFromPolicy` (a `selection` is `{ crateType, monsterId? }`) |
| `Meta/CoinPackReceipts` | productId to pack, `apply` a receipt once |
| `Meta/MonsterStore` | `canBuyMonster` (existing); the store reuses its reasons |
| `Meta/CoinSpend` | the existing ledger-first spend, reused for every Coin debit |

## Intents (Hub only, flag `launchStore`)

Registered in `Shared/Platform/Intents`, handled in `Server/Platform/Handlers/StoreHandlers`, rate limited in the `store` bucket (`query` for the read-only catalog), blocked in maintenance.

| Intent | Payload | Effect |
|---|---|---|
| `store.catalog` | none | read-only: the catalog with ownership, prices, `canBuy` and reasons, equipped, and the crate section `crates = { restricted, lineup }` (per crate: name, status, price, pool line, eligibility and reason, exact odds; the Monster Trunk lists each OWNED monster with its own pool, reason and odds; odds are withheld from restricted players) |
| `store.buyMonster` | `requestId`, `monsterId` | 600 Coins for monsters 5-10 at Level 5+ |
| `store.buyCosmetic` | `requestId`, `itemId` | Coin purchase of a COINS item for an owned monster |
| `store.equip` | `slot`, `itemId?`, `monsterId?` | owned items only; a Mastery reward must be earned and claimed |
| `store.claimMastery` | `monsterId`, `candle` | grants that rung once when the candle is lit |
| `store.openCrate` | `requestId`, `oddsSnapshot`, `crateType`, `monsterId?` | the crate's own price (300 / 350 / 200), one cosmetic from its own pool; refusals before any charge: unknown type, not for sale, no / unowned monster, pool under the minimum, stale or other-crate snapshot |

Payloads never carry a price, balance, level or ownership claim. Rejections use `ErrorCodes` (`fromReason("store", reason)`): `NOT_FOR_SALE`, `LEVEL_LOCKED` (from `LOCKED_UNTIL_GRADUATION`), `ALREADY_OWNED` (reason `OWNED`), `INSUFFICIENT_COINS`, `MONSTER_NOT_OWNED`, `MASTERY_NOT_EARNED`, `COSMETIC_NOT_OWNED`, `REWARD_ALREADY_CLAIMED`, `COSMETIC_INVALID`, `REQUEST_INVALID`, `RANDOM_ITEMS_RESTRICTED`, `CRATE_NOTHING_TO_ROLL`; `FEATURE_DISABLED` comes from the gateway while the flag is off. Analytics: `store_purchase` and `store_mastery_claimed`.

## Flags (ON for the launch build, 2026-10-18; each is a live kill switch)

| Flag | Gates |
|---|---|
| `storePreview` | the Curiosity Shop door (Shop V2, the player-facing shop) |
| `launchStore` | every `store.*` intent. Off: the gateway answers `FEATURE_DISABLED` and no handler code runs |
| `launchReceipts` | the `ProcessReceipt` product table for this universe's Coin packs and premium cosmetics. Off: nothing maps, a receipt is `NotProcessedYet` (kept by Roblox, never granted) |

The platform only runs in a universe `PlaceConfig` lists, so Studio's unpublished places and unknown universes stay inert whatever the defaults say. **Merging the launch defaults turns real Robux receipts on at once in the private dev universe and in production (both have real Coin-pack ids, production's created 2026-10-18); that is the owner's approval to give.**

## Launch monetization (2026-10-18)

- **Per-universe product ids.** `Economy/ProductIds` is the only file with a Developer Product id: one table per universe (`PRIVATE_DEV` 10770745836, `PRODUCTION` 10771775715 = the `PlaceConfig` environments `private-dev` and `production`, keyed on the same `game.GameId`; a spec checks the two tables agree) with the same keys (`coinPacks.POCKET..VAULT`, `cosmetics.vampire_skin_premium`). `CoinPacks.PACKS` resolves the ids for `game.GameId` (Studio's unpublished places and the headless specs resolve to private dev, as before). Any other universe sells nothing. New ids go into `ProductIds` and are mirrored in `assets/monetization/products.json` `environments`; 0 = not created: that pack or item is hidden (no tray slot, no ticket, no price), `ReceiptRouter` never maps it, and its receipts are `unknownProduct` -> `NotProcessedYet`, logged, never granted. The Hub view's `store.coins` is true only while `launchStore` is on AND at least one pack maps.
- **Honest labels, computed** (`UX/CoinShopView.labels`, shown as the slip's stamp with one plain sentence): BEST VALUE = the most Coins per Robux (VAULT, 8.01, checked against every pack by cross-multiplication); ROSTER VALUE = the single pack that is the cheapest route to every Coin monster (`#COIN_MONSTERS x MONSTER_COINS` = 6 x 600 = 3,600: HAUL 3,750 Coins for R$499; STASH 1,750 does not cover it; no mix of packs reaches 3,600 for less). MOST POPULAR is NOT shown: there is no purchase data, so `MOST_POPULAR_PACK` stays nil until real `purchase_granted` counts name one. No discounts, "% OFF", strike-through or was-prices (`ui-static-checks` rule 17). The ladder never loses Coins per Robux as the price grows (`tests/LaunchMonetization.spec.luau`).
- **Premium (Robux) cosmetics.** `ReceiptRouter.cosmeticProducts` adds a LaunchCatalog item to the receipt table only when it is ROBUX-acquired, not a crate or Mastery item, art `FINAL`, not behind a closed DEV gate, and has a real id for this universe; `PurchaseEntitlements` grants it (ledger `purchase:<id>`, saved before `PurchaseGranted`) and the router pushes `store.cosmeticGranted { items }`. `store.catalog` exposes `robuxProductId` (0 = not for sale). Only Curtain Call (`vampire_skin_premium`, R$149, the 99-199 premium skin band (LaunchCatalogPricing.PREMIUM_SKIN_ROBUX)) qualifies; its id is 0 in both universes, so it stays hidden.
- **Shop V2 shelves (launch completion).** The rail is FEATURED, MONSTERS, SKINS, EMOTES, ANIMATIONS / POSES, CRATES, COINS, BUNDLES (`UX/ShopSceneView`). A shelf with no real content (art `FINAL`, or the Coin packs/crate/monsters that are complete as shipped) is hidden, never "coming soon"; the rail is rebuilt when `store.catalog` arrives. BUNDLES has no definition, so it never shows. FEATURED is derived (`UX/ShopCosmeticsView`): unowned real items, buyable ones first, else the Coin-pack hero; no discounts or scarcity. Every cosmetic names its acquisition (COINS / PREMIUM / MASTERY); a Mastery reward has no ticket (EARNED THROUGH MASTERY). A premium item with product id 0 reads "Coming soon". `store.catalog` offers no product id for a premium item the player already owns. A Coin buy (monster or cosmetic) goes through one paper confirm card (a `Kit.openModal`), then the receipt beat, then EQUIP NOW (`loadout.save` for a monster, `store.equip` for a cosmetic). `Books.open("store", focusId)` reaches the shop as `hooks.focus` (a monster id or an item id) and opens on that item's category. The Coin-pack PNGs are registered, id 0 until uploaded, in `UX/ShopArt`. Founder / First Night is never sold (earned at Level 2 in the first 60 days).
- The old Coins table (`CoinShopPanel` via `CuriosityShop`) stays an internal tester: Studio only, Workspace attribute `DevStoreTable`. `DevStoreSwitch` still exists as a dev override (it can force the three flags on in private dev / Studio when a live config turned them off); it never keeps a store dark.

## Dev enablement (private dev and Studio only)

There is no live config document yet, so `Platform/DevStoreSwitch` turns `storePreview`, `launchStore` and `launchReceipts` on for development. `PlatformSystem.withStudioFlags` applies it to the live config BEFORE `ReceiptRouter.launchProducts` / `shouldBind` run, so `ProcessReceipt` is bound with the switched flags (and the switch is re-applied on every config reload).

| Where | How |
|---|---|
| Private dev universe (`PlaceConfig` environment `private-dev`, universe 10770745836) | `devStore = true` on that environment (committed). Remove the line to turn the store off. Or Workspace attribute `DevStoreEnable = true` in the place |
| Studio (open the private-dev Hub place, press Play) | the `devStore` field already applies; or set Workspace attribute `DevStoreEnable = true` before Play |
| Studio on a place with no configured universe | the platform is inert there (no `PlaceConfig` entry), so there is no shop or receipt handler to enable |
| Any other environment (`production`, any other name), any unconfigured live universe | impossible: `DevStoreSwitch.allowed` is false, `apply` returns the config untouched, the attribute and `devStore` are ignored |

The decision uses only the code-side environment name (`PlaceConfig`, selected by `game.GameId`), never a client value or the live config document. Specs: `tests/CoinShop.spec.luau`. The `[Platform] environment private-dev` line in the server log confirms which environment a server runs.

## The Coins tab (Curiosity Shop)

> **Presentation replaced (2026-10-16):** the five-row table below was rejected as a debug-style product table. Players now see the Curiosity Shop v2 (a lit 3D room, a tray of five Coin-pack objects, one paper slip, one stamped ticket): [SHOP_V2_RUNTIME](../ui/SHOP_V2_RUNTIME.md), designed in [SHOP_PRESENTATION_V2](../design/SHOP_PRESENTATION_V2.md). The table (`CoinShopPanel`) survives only as an internal tester behind the Studio-only Workspace attribute `DevStoreTable`. The data flow, receipts and rules in this section are unchanged and are shared by both (`Screens/Hub/ShopPurchase` is the v2 purchase flow; same prompt, same push, same balance fallback).

`UX/CoinShopView` (pure) and `Screens/Hub/CoinShopPanel` add a Coins tab to the Curiosity Shop (header tabs Looks and Coins). The Hub view carries `store.coins`, true only while BOTH `launchStore` and `launchReceipts` are on.

- Five paper rows from `Economy/CoinPacks`: name, Coins, Robux price, and a "Best value" stamp on the pack with the most Coins per Robux (VAULT). The authored `reward_coin_icon` is the coin.
- A press calls `MarketplaceService:PromptProductPurchase(player, productId)` with the id read from `CoinPacks` through the view model. No id is typed anywhere else (`ui-static-checks` rule 15 enforces it and limits purchase prompts to the two Coin purchase flows, `ShopPurchase` and the tester `CoinShopPanel`).
- **Coins are never awarded or shown on `PromptProductPurchaseFinished`.** A purchased result only moves the flow to "Waiting for the receipt". The flow is confirmed by the `store.coinsGranted` push, or by a published balance (`query.hub`, re-read every 4 s while waiting) above the balance seen when the prompt opened. A cancelled or failed prompt changes nothing and shows a calm message; the buttons rest while a purchase is in flight.
- Controller: `STORE-01` gains the two tabs, `STORE-02` is the Coins page (focus starts on the first pack). Phones: price buttons keep 44 pt, the list scrolls, `StoreView.layout(canvas, true)` reserves the tabs (checked on every `UiLayout.DEVICES` entry and UI size).

## Idempotency

Every spend is exactly once:

1. A client request id is recorded as `Store.Receipts["req:<id>"]` in the same synchronous profile mutation as the debit and the grant. A retry returns the original result with `replay = true` and no second charge. The same id used for a different purchase is `REQUEST_INVALID`.
2. A per-thing ledger key (`store:monster:<id>`, `store:cosmetic:<id>`, `crate:<requestId>`) means a fresh request id still cannot buy an owned item twice.
3. Everything is validated first, then ledger grant, debit and receipt happen with nothing yielding in between (`CoinSpend` order). The handler acknowledges only after `profiles.commit` succeeds; on a failed save it answers `SERVICE_UNAVAILABLE`, the change stays in memory and the same request id replays safely.
4. Robux receipts are idempotent by PurchaseId (`robux:<id>` plus ledger `purchase:<id>`), granted only after the save, `NotProcessedYet` for an unloaded or read-only profile, an unknown product or a failed save (`Platform/ReceiptRouter`, `Meta/CoinPackReceipts`).

## Crate and policy

- Eligible items: art `FINAL` only (`Crate.isEligible`: PLANNED stubs and AUTHORED, not-yet-uploaded art never roll, because a crate grants what it rolls; a spec pins this against the shipped catalog), `crateEligible`, `CRATE` acquisition, never MASTERY, filtered by cosmetic scope (`LaunchCatalog.usableBy`): UNIVERSAL items whose compatibility is met, MONSTER_SPECIFIC items only for owned monsters, THEME_SET pieces by their own fit.
- Duplicate protection: only items the player does not own can roll. When none remain the crate is refused with `CRATE_NOTHING_TO_ROLL` BEFORE any charge.
- Odds are exact and uniform over the current pool (no hidden tiers, no fake rarity): `Crate.odds` returns each item's probability (sums to 1) and basis points (sum exactly 10000). The roll uses the same pool, so the disclosure is the truth. The client sends the snapshot its odds slip showed (`store.openCrate { oddsSnapshot, crateType, monsterId? }`): a fingerprint of the crate type, the chosen monster, the manifest version, the price and every item with its basis points. If anything moved (an item bought or granted in between, a different crate or monster) or a client older than the lineup sends none, the server refuses `CRATE_ODDS_CHANGED` before any charge and the shop re-reads and re-shows the odds. The retired Wardrobe Trunk's old slips (`v1-<n>-<hash>`) fail this way too. The receipt remembers its crate (`crate:<type>`), so a request id replays per crate and can never open another. The random source is injected (`server.random`), so specs are deterministic.
- Policy: the `PolicyPort.paidRandomRestricted(userId)` port is backed by `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` under `pcall` (`RobloxServices.policy`). It FAILS CLOSED: no player, a failed call or a missing field all mean restricted. A restricted player gets `RANDOM_ITEMS_RESTRICTED` with `useDirectPurchase = true`, is never charged, sees no odds, and can buy every crate item directly.
- Because Coins can be bought with Robux, every opening is treated as a paid random item.
- **Finished-art rule (2026-10-16).** The Studio review of the CRATES tab listed 17 odds entries, 15 of them PLANNED with no art, at 300 Coins a roll. With the rule above a launch-four player has nothing finished to roll, so the crate cannot open (`CRATE_NOTHING_TO_ROLL`) and the shop tag stays "Coming soon". A real opening (600 to 300 Coins, Cape Flourish owned) was seen in Studio with a finished item in the pool.
- **Injectable catalog.** The store handlers read `server.env.launchCatalog` (default: the shipped `LaunchCatalog`), so the crate-mechanics specs roll from `Fakes.finishedLaunchCatalog()` instead of the shipped one.

## Robux receipts

The pack table is `Economy/CoinPacks` (the single source of truth for the Developer Product ids, PROTOTYPE, final review pending); only packs with `productId > 0` map. The router is the single `ProcessReceipt` entry (`PlatformSystem` is the only assignment in the codebase) and still routes Battle Pass and cosmetic products to `PurchaseEntitlements`. Pack Coins are ordinary Coins (no power, no Mastery).

After a receipt is SAVED (`profiles.commit`), the router pushes `store.coinsGranted { packId, coins, balance, replay }` on `PlatformPush` to the buyer. Nothing is pushed for a failed save, an unloaded profile or an unknown product. A re-delivered receipt (or the retry after a failed save) pushes again with `replay = true`; the client ignores a push when no purchase is in flight, so Coins are granted once and confirmed once.

### Receipt lifecycle (hardened 2026-10-16)

`MarketplaceService.ProcessReceipt` is `ReceiptRouter.handle`, which NEVER throws. Rules:

- `PurchaseGranted` is answered only after ALL of: the product is recognised; the player's profile is resolved and writable (not nil, not read-only, `update` accepted); the receipt is new, or already granted and RE-SAVED; the grant is applied; `profiles.commit` (durable, 3 attempts with backoff) returned true; and the ledger recorded it (`CoinPackReceipts.apply` writes the `purchase:` ledger key and the `robux:` receipt in the same update). Any other outcome, and ANY error, is `NotProcessedYet`.
- The analytics event and the `store.coinsGranted` push run AFTER the decision, each in `pcall`, and cannot change it. A push that arrives before the shop UI exists is ignored by the client; the grant is already saved.
- Binding is as early as possible. Where the dev store switch is on, or the launch defaults map at least one product for this universe, `PlatformSystem.start` installs the callback BEFORE the yielding live-config read (the product tables are re-read on every config reload, so the kill switch applies to receipts too); until the platform has finished starting it answers `NotProcessedYet` ("receipt arrived before the platform started"). Elsewhere it binds right after the flags are known, as before (nothing is bound while `launchReceipts` is off).
- A receipt for a player who IS here but whose profile is not loaded yet waits up to 8 s (0.5 s steps, `ReceiptRouter.PROFILE_WAIT_SECONDS`) for it, then answers `NotProcessedYet`. For a player who is gone, it answers at once.
- Roblox retries a `NotProcessedYet` receipt on the player's NEXT JOIN and on later receipt deliveries, not on a timer. A receipt that missed can therefore stay pending until the player rejoins. Studio test purchases are not persisted across Play sessions, so a missed Studio receipt is simply gone once Play stops.
- One structured log line per attempt, no secrets (granted: `print`; anything else: `warn`):
  `[Platform] receipt purchaseId=… productId=… playerId=… coins=… profileLoaded=… duplicate=… grantApplied=… saveOk=… decision=… reason=…`
  Reasons: `unknownProduct`, `badReceipt`, `profileNotLoaded`, `profileNotWritable`, `saveFailed`, `handlerError`, `platformStarting` (the early-bind window).

### Receipt incident 2026-10-16

Symptom (Studio cloud session, private-dev Hub, dev store on): a Studio test purchase of POCKET (product 3718880151) completed in the Roblox dialog, no Coins were granted, no `[Analytics] purchase_granted` line appeared, the receipt was never seen again. After stopping and restarting Play, POCKET (+300) and POUCH (+650) granted correctly. At the time the callback logged nothing for non-granted decisions.

What the code tells us. `AnalyticsService.emit` never throws and, in Studio and private dev, prints the event name. The old callback emitted `purchase_granted` BEFORE the push. So the missing line proves the callback never reached the post-save step: either it was not invoked, or it returned/errored earlier. A throw in the push or analytics (the "granted in memory but unsaved" worry) is ruled out for this incident; also impossible in the old order, because `commit` already succeeded before either ran.

Most likely causes, ranked (none can be confirmed: the original run had no decision logging):

1. **A non-granted `NotProcessedYet` decision with nothing logged (most likely).** The old callback returned `NotProcessedYet` silently for `profileNotLoaded` (profile `loading`/`unavailable`/`lost`/read-only, e.g. a lease that lapsed or a Studio DataStore hiccup), `saveFailed` (`commit` exhausted its 3 attempts, plausible with Studio DataStore throttling or API access limits) and `unknownProduct`. Roblox does not re-call on a timer, and Studio does not keep receipts across Play sessions, which matches "never observed again". Now each of these is a `warn` line with a reason.
2. **ProcessReceipt unbound or not yet usable when the receipt arrived.** It was bound only after `LiveConfigLoader.load` (a yielding read) and server construction. Within a normal session this window is seconds and long closed before a purchase, so this is weak evidence, but it was a real gap in the design. Now closed for the dev switch (early bind); documented for the rest.
3. **An error thrown inside the callback before the grant** (unguarded). No such path was found in `ReceiptRouter`, `CoinPackReceipts`, `ProfileService.port`, or `PurchaseEntitlements` by reading, and an error would have printed a red line in the output. Low; but now impossible to escape (`pcall`, `handlerError`).
4. **Studio-side delivery**: the Studio test-purchase dialog finishing without a receipt for this session (for example the dev-product owner/universe mismatch of a cloud session). Cannot be investigated from the repository; if it recurs the new log line will be ABSENT entirely, which is itself the diagnosis (the callback was never invoked).

Honest status: UNEXPLAINED beyond the above. The hardening makes the next occurrence self-diagnosing: a receipt either logs `decision=granted`, logs a `warn` with the reason, or logs nothing at all (never delivered by Roblox). The Studio QA script is in the task report and below.

### Studio verification (2026-10-16)

Seen in Studio (Hub cloud session, private-dev, dev store on, isolated persistence), three runs: run 1 and run 2 granted 16 of 16 test purchases with persistence after rejoin (15,700 after the first full ladder); a Studio test purchase through the Shop V2 BUY ticket granted 43 to 8,043; **run 3** (Pocket x3, Pouch x2, Stash, Haul, Vault) granted all eight with `saveOk` and every `decision=granted`, 8,043 to 23,743, persisted exactly after rejoin. A receipt that never arrives still logs nothing (Roblox side); that case is not reproduced.

**Superseded 2026-10-18 by the launch defaults (pending the owner's approval of the merge).** Setting `PlaceConfig` `devStore = true` for the private dev universe (which turns `launchStore` and `launchReceipts` on, so real Developer Product receipts bind) was attempted by an agent and refused by the permission system as a real-money change. `launchReceipts` and `devStore` therefore stay OFF until the owner explicitly approves; the shop is not player-facing in any published place.

### Studio purchase QA script

Play the private-dev Hub (dev store on), open the Curiosity Shop Coins tab. Start with balance B. Expect for each purchase one `[Platform] receipt … decision=granted` line, one `[Analytics] purchase_granted` line and the confirmation in the shop:

| # | Buy | Expected cumulative balance |
|---|---|---|
| 1-3 | Pocket ×3 | B+300, B+600, B+900 |
| 4-5 | Pouch ×2 | B+1550, B+2200 |
| 6 | Stash ×1 (1750) | B+3950 |
| 7 | Haul ×1 (3750) | B+7700 |
| 8 | Vault ×1 (8000) | B+15700 |

(Pack Coins: `Economy/CoinPacks`.) Then stop Play, start Play again, and check the balance equals the last cumulative total (persistence). Any non-granted line is a failure to report with its `reason`.

## Tests

The `CoinShop` spec covers the dev switch (never enabled outside private dev), the push after the save, pack ids from CoinPacks, the five tiles and the purchase flow. `LaunchStoreProfile`, `LaunchCatalog`, `LaunchStore`, `Crate`, `LaunchReceipts` and `LaunchStoreJourney` specs cover: all ten ownership states, Coin earn and spend, insufficient balance, exactly-once monster purchase, persistence across reload, receipt idempotency, cosmetic ownership, skin and animation equip, Mastery claims and non-purchasability, crate eligibility, owned-monster filtering, duplicate protection, odds, policy fallback and legacy migration.

## NOT built

- (Superseded: the Curiosity Shop v2 now has SKINS, EMOTES and CRATES tabs, odds slip and confirm, see [SHOP_V2_RUNTIME](../ui/SHOP_V2_RUNTIME.md); the crate reveal is [CRATE_REVEAL](../design/CRATE_REVEAL.md); skins and emotes render from `Store.Equipped` through the cosmetic runtime below.) Still not built: monster purchase screens in the shop, and Figma-approved shop art.
- Real art: only the Vampire's Velvet Moth, Curtain Call and Cape Flourish are finished (uploaded under RolaWorks); every other item is `PLANNED` with no asset id or preview.
- Production products: the Coin-pack Developer Products exist only in the private dev universe; no Gamepass, no Bundle or Event grant path (those acquisition types are only recorded in the catalog), no live Robux price approval.
- Wiring the two flags on, a live-config source for them, a `launchStore` rollout plan, and the owner decision reversing the older "no paid random rewards" wording in [[MONETIZATION_GROUNDWORK]].
- A Mastery-claim UX (claims are explicit intents; an auto-claim on level-up is a presentation decision).
- Per-monster cosmetic gating by the `featureFlag` of monsters not yet in `MonsterCatalog` (the six Coin monsters have no gameplay data yet; buying one only records ownership).

## Cosmetic runtime (skins and Hub emotes)

Owned and equipped cosmetics are applied by the server from the saved profile, never from a client claim (`Meta/CosmeticLook`, pure and spec-tested in `CosmeticLook.spec`).

- **Skins.** `CosmeticLook.skinFor(profile, monsterId)` returns the equipped catalog skin item (e.g. `vampire_skin_alt`) only if it is a skin, owned, and passes `LaunchCatalog.canEquip` for that monster (a MONSTER_SPECIFIC skin only on its own monster, a theme piece by its own fit). The server publishes it as the actor's `skn` attribute (`MatchService.lookFor`: match and Hub bodies at spawn and lock; `loadout.save` and `store.equip` for the live social body); otherwise the loadout's default skin. The saved loadout never holds a cosmetic id. The client maps `skn` to a template in `ReplicatedStorage.MonsterSkins` by one rule, `Catalog/SkinTemplates.templateName` (`vampire_skin_alt` -> `SS_Vampire_Skin_Alt_FBX`), and wears the default skin, silently, when that template is not authored yet (`PresentationRegistry.templateFor(monster, skin, templates)`).
- **Emotes.** Intent `emote.play { itemId }` (Hub only, flag `launchStore`, bucket `emote`): the item must be a real emote, owned, usable by the monster the player wears (their saved loadout), and equipped in one of that monster's `emote1-4` slots (`CosmeticLook.checkEmote`); the player must be social (`RoundGate.lockerBlock`: never enrolled in a round, so emotes are plaza-and-results only); at most one per `EMOTE_COOLDOWN` (1.5 s) on top of the gateway bucket. Success stamps the social body (`BodyPort.playEmote` -> `CharacterService.playEmote`: `emt` item id, `emn` counter); every client plays it (`Controllers/EmoteController`, clip table `Presentation/EmoteClips`). Nothing is saved, spent or granted. The Locker shows an emote row from the Hub view (`locker.emotes`, `actions["emote.play"]`; `Screens/Hub/EmotePanel`).
- **Cape Flourish** is the Vampire's real personality emote (`vampire_emote_coin`, art `FINAL`; clip uploaded under RolaWorks, 103637463038748, seen playing in the Hub in Studio; `EmoteController` polls the tagged social bodies at 10 Hz because under Server Authority the replicated `emn` attribute does not fire its changed signal): Blender action `tools/blender/vampire/build_emote_cape_flourish.py` (poses `flourish_*` in `vampire_poses.py`) -> `SS_Vampire_Emote_Clips.json` -> `tools/roblox/build-vampire-clips.mjs --clips ...` -> `assets/skins_draft/anims/SS_Vampire_Emote_CapeFlourish.rbxmx`. Its id is in `EmoteClips`.
