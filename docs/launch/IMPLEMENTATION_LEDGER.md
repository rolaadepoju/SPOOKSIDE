# Private launch implementation ledger

Owner directive: "SPOOKSIDE — complete the private launch product" (2026-10-19). Lead: Opus. Base: `integration/full-production` @ `5d863b4`. Both universes stay PRIVATE.

This ledger is the live record of the directive's design locks, lanes and status. Canonical decisions go to `docs/decisions/DECISION_LOG.md`; this page tracks the work.

## Delta audit (2026-10-19, baseline 5d863b4)

| Area | Classification | Evidence |
|---|---|---|
| Cosmetic content | PARTIALLY IMPLEMENTED | `LaunchCatalog` seeds 10 × (11 Mastery + emote + Coin skin + premium skin) + 5 profile items + 6 level titles + 5 Moonlit pieces. Only Vampire's Velvet Moth, Curtain Call and Cape Flourish are finished (`art` FINAL). Every other row is `PLANNED`. |
| Ownership/equip | IMPLEMENTED (two contracts) | `Store.Equipped`/`Store.ProfileEquipped` (LaunchStore) plus legacy `Loadout.Cosmetics`/`CosmeticInventory`. |
| Bundles | MISSING | `BUNDLE` acquisition exists, with no schema and no products. |
| Crate | IMPLEMENTED, pool tiny | Finished-art-only pool (Cape Flourish, Velvet Moth); stale-odds guard compares pool size only. |
| Capture | PARTIALLY IMPLEMENTED | Pure sketch `Modes/CaptureObjective` (steal/drop/return/capture/timeUp). No Candle, Jostle, rearm or Last Stand. Runtime objective is a singleton (`Context.objective`). `ModeCatalog` status `planned`. |
| Last Train | MISSING | No map content. |
| Battle Pass | PARTIALLY IMPLEMENTED | `Seasons/BattlePass`, `PassBuilder`, `PassConfig` are rules only. No content, product or UI. |
| Group/Premium bonuses | MISSING | `MembershipService` gives fresh facts for claims only. Settlement has no +10%. |
| Analytics | BROKEN for delivery | `AnalyticsService` validates and buffers 500 records. Nothing is delivered. |
| CI | BROKEN trigger | `ci.yml` runs on pushes to `main` and on PRs. Integration branches are never checked on push. |
| Join Friend / party UI | PARTIALLY IMPLEMENTED | `PartyRegistry`/`PartyHandlers` exist. No friend join. |
| Four starters' presentation clips | MISSING | Idle fallback for Select/Ready/Top Keepers/Mastery. |

## Design locks (from the directive)

1. Capture is the second public mode. Hoard stays post-launch.
2. Last Train is the additional environment.
3. A real 30-tier free/premium pass (Midnight Mail) ships. It is not sold before every premium row resolves to finished items.
4. Every monster gets a real Coin skin, a premium skin and a saleable personality item. Nothing is sold before its art is finished.
5. The physical Curiosity Shop stays.
6. Titles, nameplates, profile flair, bundles, group/Premium benefits and analytics are launch systems.
7. Old dates never authorize release. No public launch without the owner.

**Readiness rule (new, central).** A cosmetic is FINISHED only when its kind has a real runtime renderer and its art reference resolves. Text titles need no mesh, but still need the renderer and the equip path. Only finished items may be sold, bundled, rolled or put in a pass row. See `Catalog/CosmeticReadiness` once it lands.

## Lanes

| Lane | Owner | Files | Status |
|---|---|---|---|
| Integration spine: readiness, identity items, bundles, crate snapshot, membership bonuses | Lead | `src/shared/Catalog`, `src/shared/Meta`, `src/shared/Profile`, `src/server/Platform` | in progress |
| Capture pure state machine (CAPTURE_DESIGN §4–7) | Sonnet worker | `src/shared/Modes/Capture*`, `tests/Capture*` | in progress |
| Analytics delivery and CI trigger | Sonnet worker | `src/server/Analytics`, `src/shared/Analytics`, `.github/workflows`, `tests/Analytics*` | in progress |
| Capture runtime (multi-objective) | Lead | `src/shared/Gameplay`, `src/server/Match` | after the pure API |
| Coin finishes and premium skins | Art worker (background Blender) | `art/`, `assets/skins/` | queued |
| Last Train | Environment worker | `src/shared/Maps/LastTrain`, `art/blender/environment/last_train` | queued |

## Owner-only gates (known)

- Uploading new meshes/images under RolaWorks has needed Studio's importer or Asset Manager, driven by computer use. The permission classifier has refused automated uploads before (memory: asset uploads).
- Writing new Robux product ids into `ProductIds` was refused before as a real-money change (journal 2026-10-19). Bundles and the pass need product ids per universe.
- Physical phone, gamepad, four real accounts.
