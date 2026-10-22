# SPOOKSIDE operations runbook

How to keep the private launch build running and growing. Every step names the file or tool that owns it. Nothing here makes either experience public, spends Robux or touches production player data.

## Add a cosmetic

1. Author the art: background Blender only (`blender -b --factory-startup`), never the interactive Blender. Use the method of its kind:
   - finish skin: `tools/blender/skins/`;
   - premium skin: `tools/blender/skins/premium/`;
   - clips: `tools/blender/presentation/`;
   - identity items need no art: add a recipe to `src/shared/Catalog/IdentityStyles.luau`.
2. Upload under RolaWorks (owner step; Studio 3D Importer or Asset Manager). Record the ids in the asset's manifest under `assets/skin_manifests/`.
3. Build the runtime reference:
   - finish skins: `node tools/skins/build-finish-templates.mjs <map.json>`;
   - premium skins: follow `assets/skin_manifests/premium_skins_upload.json`;
   - clips: register the uploaded id in `Presentation/Monsters/<M>.luau` or `Presentation/EmoteClips.luau`.
4. Catalog row in `src/shared/Catalog/LaunchCatalog.luau`: keep the id stable and set `art = "FINAL"` with its `previewRef`. `CosmeticReadiness` refuses a FINAL row whose reference does not resolve.
5. Run the gates: `node tools/tests/run-luau-tests.mjs`, `stylua --check src tests tools/balance`, `selene src tests tools/balance`, `node tools/tests/typecheck.mjs`, `node tools/tests/typecheck-client.mjs` and `node tools/tests/ui-static-checks.mjs`. Then check the item in Studio before selling it.

## Create a bundle

1. Add a manifest to `src/shared/Catalog/BundleCatalog.luau` with a new `id` or a new `version`. Never edit a sold version: retire it (`retired = true`) and add the next one.
2. Every piece must be finished and never earned-only. `BundleCatalog.validate` and `tests/BundleCatalog.spec.luau` enforce this.
3. Create the Developer Product in Creator Hub in each universe (fixed price, Managed Pricing off). Paste the ids into `Economy/ProductIds.luau` under `bundles[productKey]`. This is an owner step: writing product ids has been refused before as a real-money change.
4. A saving appears only when every piece is sold alone for Robux. Partly owned bundles cannot be bought.

## Rotate Featured

Featured is computed daily from real buyable content (`src/shared/UX/ShopFeatured.luau`). To change it, change that rule or the catalog. Never add timers, fake discounts or scarcity.

## Start or end a pass

1. Content: a manifest in `src/shared/Seasons/PassCatalog.luau`, which holds the id, version, `seasonKey` and `productKey`. Never reuse a Ranked season id.
2. Product: the premium Developer Product per universe, under `ProductIds.passes[productKey]` (owner step).
3. Dates: live config `battlePass.passId`, `startsAt`, `endsAt` and `closeSalesSeconds` (UTC seconds). With 0, no pass runs and nothing expires.
4. Premium sells only while sales are open, every premium row is finished and a product exists.
5. In prepared candidate `.5` (`d260b035`, NOT YET DEPLOYED), `PlatformRuntime.normalizePass` wires archive/rollover into ticks, arrivals and requests and commits grants. Before this fix the helpers existed but normal expiry never called them: the old automatic-archive assurance was false. At expiry, earned Free and owned Premium tiers grant once, final state moves to History and active fields clear without a next season. Delayed premium receipts archive their own pass's earned rewards, including when it was still the profile's current season. Failed commits retry; paid receipts are acknowledged only after save. The feature flag stops new sales without cancelling paid obligations. See [expiry proof](PASS_REWARD_PROOF.md) and [manual deployment handoff](PRIVATE_CANDIDATE_2026-10-22_5.md).

## Update products per universe

`src/shared/Economy/ProductIds.luau` is the only place product ids are written: Coin packs, premium cosmetics, passes and bundles, per universe. Copy ids from Creator Hub after the product exists; never guess one. Mirror them in `assets/monetization/products.json`.

## Retire or moderate an asset

- Set the catalog row's art status back below FINAL. It leaves every shop shelf, crate pool, bundle and pass grant at once.
- Owned copies stay owned, and the client falls back safely when a template is missing.
- For a moderated image or mesh, upload a replacement and update the template, keeping the item id.

## Read analytics

Read `docs/testing/ANALYTICS_DELIVERY.md`, which covers the event map, limits, counters and the weekly review checklist. Events go to Roblox analytics from published places only; Studio never delivers. Check them in the Creator Hub event viewer. Do not draw conclusions from a small private sample.

## Deploy compatible places

1. Run the gates.
2. `node tools/roblox/build-dev-places.mjs` (DEV) or `--env production`.
3. In Studio, open each built `.rbxlx` and use File → Publish As → RolaWorks → the experience → overwrite the place. Publish all five places together when the schema changes.
4. Reopen the published places and verify their contents, then run a private client smoke test and a rejoin.
5. Never publish from a Rojo-synced Team Create session: it ships stale drafts.
6. Do not use Open Cloud place publishing for these places. It does not update SurfaceAppearance, which every monster skin uses.
7. Production gets no DEV gates (`SS_*Test` attributes live only in `production-test.project.json`).

## Failed receipts and player support

- `Platform/ReceiptRouter.luau` is the single receipt owner. A receipt is acknowledged only after the grant is saved. Unknown products and unloaded profiles answer NotProcessedYet, so Roblox retries.
- Grants are exactly once per PurchaseId (`purchase:<id>` ledger key).
- Pass receipts grant their own pass, and bundle receipts grant their own version's pieces.
- For a player report, read their profile's `Entitlements` for `purchase:<PurchaseId>` and the item ids in `Inventory.Cosmetics`. Never reset production DataStores.

## Reproduce assets

| Assets | Command |
|---|---|
| Coin finishes | `bash tools/blender/skins/run_all.sh <Monster>` then `validate_finish.sh` |
| Premium skins | `tools/blender/skins/premium/` (`validate_premium.sh`) |
| Clips | `tools/blender/presentation/` and `node tools/roblox/build-monster-clips.mjs` |
| Last Train kit | `tools/blender/environment/last_train/build_kit.py` |
| Music | `tools/music` |

FBX exports under `art/export/` are gitignored; rebuild them from the committed blends.

## Restore preserved work

The 2026-10-19 cleanup removed 48 merged, clean worktrees. Their unique ignored files are in `../SPOOKSIDE_preserved_worktrees/<worktree>/<original path>`. Their branches still exist, and every commit is in `integration/full-production`. To bring one back, run `git worktree add <path> <branch>`. The 20 worktrees with local changes were left in place (`docs/maintenance/WORKTREE_AUDIT.md`).
