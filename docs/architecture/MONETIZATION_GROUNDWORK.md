# Monetization groundwork

**Status: DESIGN GROUNDWORK ONLY (2026-10-15).** Nothing here is live:
- no developer products or game passes are configured;
- there is no Battle Pass sale;
- no prices are set;
- nothing has been uploaded.

Creating any live product, setting any price or publishing a store needs the owner's explicit
approval. Back to [00_HOME](../00_HOME.md). Related:
- [ECONOMY](ECONOMY.md) §1 (no pay-to-win, LOCKED), §11 (Coin sinks), §18 (open decisions)
- [PLAYER_DATA_AND_PROGRESSION](PLAYER_DATA_AND_PROGRESSION.md) (ledger)
- [SHOP_VISUAL_FRAMEWORK_V1](../ui/SHOP_VISUAL_FRAMEWORK_V1.md)
- [STORE_PROTOTYPE](STORE_PROTOTYPE.md) (the read-only Curiosity Shop shell behind `storePreview`, OFF)

## 1. Principles

1. **Cosmetic first.** Money buys how you look and celebrate, never how you play.
2. **No pay-to-win, in any mode.** No stat, cooldown, speed, hitbox, RP, matchmaking, XP or Mastery
   rate, and no access advantage comes from Robux or Premium. This restates ECONOMY §1, which is
   LOCKED.
3. **Everything that matters for play is earnable.** Every gameplay-relevant item can be earned in
   normal play at a fair pace, and none of it has a Robux shortcut.
4. **Kids audience (9–15).** Use clear prices in Robux. No loot boxes or paid random rewards. No
   fake urgency (countdown pressure, "only 2 left"). No confusing double currencies. No
   purchase prompt during a match or the tutorial.
5. **Server-authoritative grants.** Only `MarketplaceService.ProcessReceipt` on the server grants
   a purchase. A client Buy button only opens Roblox's own prompt.

## 2. DO-NOT-SELL list (never a product)

| Never sell | Why |
|---|---|
| **The four starter monsters** (Werewolf, Witch, Ghost, Skeleton), or early access to any of them | The roster is the game; unlocks come from levels (ECONOMY §9.5) |
| Any **power**: stats, speed, cooldowns, carry strength, knockback, hitbox, health, Lit Fuse timing | Pay-to-win |
| **Attacks**, or attack trials | Mastery-gated sidegrades (ECONOMY §7); `RewardClaim` already refuses attacks from purchases |
| **Level skips**, XP, Mastery XP or candles, Coin or XP boosts, roster unlock skips | They buy past progression and the onboarding pacing |
| Any **Ranked advantage**: RP, rank protection, queue priority, Ranked entry before its requirements | Competitive integrity |
| **The tutorial or its skip**, Beginner graduation, the Yard | Onboarding is for everyone; it must never feel paywalled |
| **Coins** (until ECONOMY §18 decides otherwise) | An open question. Until it is decided: no Coin products |
| Paid **random** rewards (loot boxes, gacha, mystery crates) | Kids audience, platform policy risk, trust |
| **Battle Pass / premium track** | Out of scope for this groundwork. The code has a `battlePassPremium` product kind, but it stays unconfigured |
| Anything that only matters inside one match (revives, extra time, a second pumpkin) | Power in disguise |

## 3. Cosmetic categories that may be sold later

These follow `Catalog/CosmeticCatalog` categories and `SkinCatalog`, and come with candidate rules.

| Category | Notes |
|---|---|
| Monster skins (recolors, themed skins) | Same silhouette, rig, hitbox and readability as the default. Team and readability colours win over skin colours in team modes |
| Pumpkin skins | The objective must stay instantly readable. The Lit Fuse stage is never hidden or recoloured |
| Emotes, victory poses, podium effects | Never in the player's way during play. Plaza and results only |
| Attack VFX | Must keep the attack's gameplay read (shape, timing, telegraph). They are reviewed against the readability rules before sale |
| Titles, banners, profile badges | Text and frames only |
| Bundles | Fixed contents, shown in full before purchase. No random contents |

Every sold cosmetic should also have **earnable siblings**: the earnable cosmetics in ECONOMY §11.1
stay the main source.

## 4. Entitlement schema (proposal)

Today, purchases write through `RewardClaim` into the existing profile:
- `Inventory.Cosmetics`;
- `Entitlements`, the reward ledger, keyed `purchase:<PurchaseId>`.

The proposal keeps that and adds one readable record per owned paid item, so support and
refunds can answer "why does this player own X".

```text
Profile.Purchases (proposed, v4 migration; not implemented)
  [<PurchaseId>] = {
    productKey: string,      -- stable SPOOKSIDE product key, e.g. "skin.werewolf.ember"
    productId:  number,      -- the Roblox developer product id at purchase time
    grants:     { string },  -- the cosmetic ids granted (catalog ids, never renamed)
    at:         number,      -- UTC seconds of the grant
    price:      number?,     -- Robux shown at purchase (from the receipt's CurrencySpent)
    revoked:    boolean?,    -- set by support tooling only; never by a client
  }
```

- **Product catalog** (server config, never client): `productKey → { productId, kind = "cosmetics",
  cosmetics = { … } }`. It replaces today's `products: { [productId]: Product }` map. Keys stay
  stable when Roblox ids change between the dev and production universes.
- **Ownership** stays `Inventory.Cosmetics[id] = true`. The purchase record explains it.
- **Game passes**, if ever used for a cosmetic, are checked with
  `MarketplaceService:UserOwnsGamePassAsync` and mirrored into the same inventory with source
  `gamepass:<id>`. That mirror is idempotent.
- Schema changes go through `ProfileMigrations` with a spec, following the usual persistence rules
  ([PERSISTENCE](PERSISTENCE.md)). The owner of ProfileService/ProfileSchema implements it. This
  doc does not touch it.

## 5. Receipt safety contract

`src/server/Platform/PurchaseEntitlements.luau` already implements most of this. It is bound
in `Systems/PlatformSystem` only when products are configured.

1. **Idempotent by PurchaseId.** The ledger key is `purchase:<PurchaseId>`. Roblox may deliver a
   receipt more than once. A second delivery grants nothing and still answers `PurchaseGranted`
   after a successful save.
2. **Grant then durably save, then answer.** `PurchaseGranted` is returned only after
   `profiles.commit` succeeds. Any failure, such as profile not loaded, read-only, save failed,
   unknown product or unknown cosmetic, answers `NotProcessedYet`, so Roblox retries later.
3. **Profile must be owned by this server.** No grant into a profile this server does not hold.
   The receipt retries when the player is back. Cross-server grants could reuse `SettlementRelay`
   later, but that is not needed for a first store.
4. **Products come from server config only.** Clients never name a product's contents. Unknown
   product ids are refused.
5. **No power fields.** The `Product` type carries only `cosmetics` (or the unconfigured
   `battlePassPremium` kind). `RewardClaim` refuses attacks (`Economy.spec`). Receipt idempotency
   and save-before-ack are specced in `EconomyIdempotency.spec`, `PlatformMeta.spec` and
   `Persistence.spec`.
6. **Never yield forever.** The handler returns within Roblox's window. Long work belongs to the
   profile layer's own retry.
7. **Analytics:** `purchase_granted { userId, productKind }`. *Observation:* a redelivered receipt
   that was already granted emits `purchase_granted` again. Before a store opens, emit only on the
   first grant, or add `replay = true`. Not changed here, because the purchase flow belongs with
   the store work.
8. **Refund and revoke:** there is no automatic revoke. Support tooling may set `revoked` and remove
   the cosmetic, with an audit log. Never automatic from a client signal.

## 6. Product slots (placeholders, nothing configured)

| Slot | Kind | Contents | Status |
|---|---|---|---|
| `skin.<monster>.<theme>` ×4 | developer product | one monster skin each | design TBD |
| `pumpkin.<theme>` | developer product | one pumpkin skin | design TBD |
| `emote.<name>` | developer product | one emote | design TBD |
| `bundle.<season>` | developer product | fixed set shown in full | design TBD |
| Supporter title | developer product | a title only | optional |

No slot exists in config. `server.env.products` is empty, so `ProcessReceipt` is not bound and the
Hub shop reports `open = false`.

## 7. Pricing research (TODO, owner decision)

- [ ] Survey comparable Roblox titles for cosmetic price bands (skins, emotes, bundles) in the
  9–15 audience. Record the sources and dates.
- [ ] Decide the Robux bands per category against ECONOMY §11.1's Coin bands, so earned and bought
  cosmetics feel related, not interchangeable.
- [ ] Decide ECONOMY §18: whether Coins are ever purchasable. Until then, no Coin products.
- [ ] Regional and price-optimisation tools: check Roblox's current options before launch.
- [ ] Legal and policy: Roblox's monetization and advertising standards for younger users. No
  paid random items.
- [ ] Spec and UX for the storefront: prices always visible, no pre-selected purchase, confirmation
  through Roblox's own prompt only.

## 8. Before any live product

1. Owner approval for the product list and prices.
2. Cosmetics designed and approved (Figma/Blender sources) and catalogued (`CosmeticCatalog`).
3. Purchase records (§4) implemented with a migration and specs.
4. The duplicate-analytics observation (§5.7) fixed.
5. A Studio test with a test product in the private dev universe (`ProcessReceipt` retry, rejoin,
   save failure).
6. Then configure product ids in server config. Never in client code.
