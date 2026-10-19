# Founder / launch offer: not built (2026-10-18)

> Superseded (2026-10-19): the paid Founder concept is dead. First Night is a FREE early-player reward (reach Level 2 within 60 days of launch, never sold; `src/shared/Meta/FirstNight.luau`). The Vampire is now a launch monster, so point 3 below no longer applies.

Decision (Lane E, launch run): **no Founder bundle, no launch-exclusive offer, no scarcity copy at launch.**

1. The audit read `Catalog/LaunchCatalog` for finished (art `FINAL`, uploaded under RolaWorks) cosmetics. Only three exist, all for the Vampire: Velvet Moth (Coin skin, crate-eligible), Cape Flourish (Coin emote, crate-eligible) and Curtain Call (premium Robux skin).
2. None is exclusive: Velvet Moth and Cape Flourish are sold for Coins and in the crate; Curtain Call is the Vampire's regular premium skin. Re-labelling any of them "Founder" would be fake exclusivity.
3. The Vampire's availability is Lane A's roster decision; while its DEV gate is closed, none of the three can even be shown to players.
4. Every other item that a Founder pack would need (a Founder title, badge, banner, nameplate, profile frame or a Founder skin) is `PLANNED`: data only, no art, no asset id.
5. A bundle also needs its own Developer Product or Game Pass per universe (`Economy/ProductIds`), which only the lead creates.
6. What is missing, concretely: at least one finished, Founder-only cosmetic (art FINAL, uploaded under RolaWorks), its catalog row with a `BUNDLE`/`ROBUX` acquisition, an owner-approved price, and a product id in each universe.
7. Time-limited availability must be a real end date enforced on the server (never a client timer or "only N left" copy), decided by the owner.
8. Until then the shop sells Coin packs, Coin cosmetics, the crate and (once its product exists) Curtain Call, with honest computed labels only.
9. `assets/monetization/products.json` records "Founder's Pack" as a Game Pass candidate with no content; it stays uncreated.
10. Revisit when item 6 exists; the receipt path (`ReceiptRouter.cosmeticProducts`, `PurchaseEntitlements`) already grants multi-item cosmetic products.
