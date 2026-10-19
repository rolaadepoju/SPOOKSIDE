# Battle Pass book and Bundle BUY (runtime UI)

Back to [00_HOME](../00_HOME.md). Pass rules: `src/shared/Seasons/PassCatalog.luau` (Midnight Mail manifest). Status: built and headless-tested; **not verified in Studio** (phone, controller, Reduced Motion and the real Robux prompt still need a hand check).

## Pass book (`Screens/Hub/PassBook` over `UX/PassBookView`)

Door: a quiet "Open pass" slip at the top of the Rewards book (`RetentionPanel.passDoor`), shown only while the Hub payload carries `battlePass` (a running pass; no window or flag off = no door, no book). Books id `pass`; close seal / B return to the Hub.

Data: Hub `battlePass` (HubState.passBook: `BattlePass.progress` + `id`, `name`, `startsAt/endsAt` only when live config gives both, `claimedFree/claimedPremium` tier lists, and `tiers[]` with per-track cells `{ item?, coins?, pending? }`) and the `pass` row of `store.catalog` (`premiumOwned`, `productId`, `premiumRobux`). `item` is sent only when a claim grants it (finished art); `pending` = a manifest row that grants nothing yet (its name is never sent).

States per cell: `claimed`, `claimable`, `locked` (tier not reached), `premiumLocked` (premium not owned), `pending` ("Art coming", no claim). Premium plate: `owned`, `buy` (only `pass.productId > 0` and a price), `waiting` (prompt closed, server has not confirmed; the catalog is re-read every `ShopPurchase.POLL_SECONDS`), `notOnSale`, `loading`.

Claims: one `reward.battlePass { tier, track }` per claim. Claim All sends at most `CLAIM_BATCH` (10) in tier order, 0.25 s apart, stops at the first failure and toasts what landed.

Policy text: looks only, no promise of permanent exclusivity, dates only if provided, never a countdown.

## Bundle BUY (ShopV2 BUNDLES shelf)

`ShopBundleView` buys only when the server offer says `canBuy` and `productId > 0` (the server zeroes `productId` otherwise). A partly owned bundle (`reason = PARTLY_OWNED`) is not sold: it names the owned pieces, says "Buy the remaining pieces separately." and shows SHOP THE REMAINING PIECES, which opens the first missing piece's shelf when one exists. Confirmation is the catalog re-read showing every piece owned (no push exists for bundles or the pass).
