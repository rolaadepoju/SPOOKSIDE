# Private launch implementation ledger

Owner directive: "SPOOKSIDE — complete the private launch product" (2026-10-19). Lead: Opus. Base: `integration/full-production` @ `5d863b4`. Both universes stay PRIVATE.

This ledger is the live record of the directive's design locks, lanes and status. Canonical decisions go to `docs/decisions/DECISION_LOG.md`; this page tracks the work. Statuses use the directive's words. "PASS" needs runtime evidence. Headless specs alone are not PASS.

## Design locks

1. Capture is the second public mode. Hoard stays post-launch.
2. Last Train is the additional environment.
3. A real 30-tier free/premium pass, Midnight Mail. Premium is never sold before every premium row is finished.
4. Every monster gets a real Coin skin, a premium skin and a saleable personality item. Nothing is sold before its art is finished.
5. The physical Curiosity Shop stays.
6. Titles, nameplates, profile flair, bundles, group/Premium benefits and analytics are launch systems.
7. Old dates never authorize release. No public launch without the owner. No placeholder date may expire anything: First Night `launchAt` and the pass window are unset (0) until the owner sets them in live config.

**Readiness rule.** `Catalog/CosmeticReadiness` is the one test for "finished": FINAL art plus a reference that resolves (a style recipe, a skin template). Coin sales, crates, Robux receipts, shop shelves, bundles and pass rows all use it. `LaunchCatalog` refuses a FINAL row that does not resolve.

## Work landed this session (commits on integration/full-production)

| Commit | What | Status |
|---|---|---|
| 79a4575 | Group +10% Coins and Premium +10% Account XP round bonuses (MembershipBonus, inside the base grant, relayed); crate odds snapshot (equal-size swaps refused before charge); analytics delivery to Roblox AnalyticsService (bounded queue, counters, Studio never delivers); CI on `integration/**` | IMPLEMENTED BUT UNVERIFIED live |
| 91fe9d1 | Pure Capture state machine (Candle, Jostle/Fumble, rearm, Last Stand, overtime, draw, anti-farm credit) with 46 specs | VERIFIED headless |
| 9764cd1 | CosmeticReadiness; identity collection (8 titles, 4 badges, 5 banners, 4 nameplates); finished Mastery candle 1/3/7 for all ten monsters; Ranked and First Night titles (IdentityGrants); ProfileCard canonical identity; First Night window unset | IMPLEMENTED BUT UNVERIFIED in Studio |
| 27ddf2a | Capture on the live simulation: objective set, friendly fire off, CaptureRules adapter, CaptureStage (map contract `CaptureHome` + `teamA/teamB` spawns), MatchService dispatch, CaptureResult (team outcome, honest draws) | IMPLEMENTED BUT UNVERIFIED (no Capture map yet; no Studio run) |
| 461e542 | Identity renderers, Locker identity shelf, profile card, overhead nameplates (social bodies only), results titles, hide setting | IMPLEMENTED BUT UNVERIFIED in Studio |
| ee2a374, af1049a | Midnight Mail manifest (30 tiers, 2,400 XP each); PASS acquisition; 29 finished identity rows, 16 fitted rows PLANNED; rollover history, season-end archive, pass-bound premium grants and delayed receipts | VERIFIED headless; premium NOT for sale (16 rows unfinished, no product) |
| b10db1c | Nine Coin finish skins authored in background Blender (mesh/UV/weights hash-identical); upload manifest + template builder | AUTHORED; NOT uploaded; catalog rows stay PLANNED |
| a32ea78 | Shop: six top categories, COSMETICS sub-rail, identity shelves, crate disclosure, bundles sign, tag-rail and Coins-count fixes | IMPLEMENTED BUT UNVERIFIED in Studio |
| 5af3af0 | Bundles (Candlelight Patron, Vampire Spotlight), versioned manifests, partial-ownership rule; pass and bundle products bound to their own manifests; live-config pass window | IMPLEMENTED; no products exist yet |
| 42ec848 | Population-aware Hub rotation with real map switching between rounds | IMPLEMENTED BUT UNVERIFIED (Last Train builder pending) |
| 0048cea | Ability-use quests count only meaningful fires | VERIFIED headless |

Gates at 0048cea: 1,650 headless specs pass, stylua, selene, type checks (pure + client ratchet) and static UI checks are clean. Server files have no type-check gate (a one-off luau-lsp pass over touched server files found no new real errors).

## Lanes in flight

| Lane | Owner | Deliverable |
|---|---|---|
| Last Train map (layouts for Keep + Capture, Blender kit, greybox fallback, metrics, Crooked Suburb mode-declaration audit) | Sonnet worker | running |
| Capture client presentation and HUD (two pumpkins, team identity, Candle, banners, results) | Sonnet worker | running |
| Battle Pass book UI, bundle BUY through ShopPurchase | Sonnet worker | running |

## Next (dependency order)

1. Integrate the three lanes. Then run a Studio pass: production-test place with `DevMode = capture_the_pumpkin` on Last Train (multi-client), Shop/Locker/Profile identity, pass book, Keep regression.
2. Uploads (owner-gated per memory): 18 Coin-finish PNGs (`assets/skin_manifests/coin_finishes_upload.json`), then `node tools/skins/build-finish-templates.mjs <map.json>`, mount the templates, mark the rows FINAL. Last Train kit meshes.
3. Products (owner, Creator Hub): pass premium (`pass_midnight_mail_v1`, 399 R$), bundles (`bundle_candlelight_patron_v1`, `bundle_vampire_spotlight_v1`), per universe into `Economy/ProductIds` `passes`/`bundles`.
4. Join Friend (secure) and party completion. Premium skins ×9, personality actions ×9, four starters' Select/Ready/Top Keepers/Mastery clips, pass fitted art (16 rows): Blender production lanes.
5. Enable Capture (`ModeCatalog` status live, `mode_capture_the_pumpkin`) only after a multi-client Studio pass on Last Train.
6. DEV then PRIVATE production deploy of the compatible five-place set; verify published contents.

## Owner-only gates (known)

- RolaWorks uploads (images, meshes, audio) have needed Studio's importer or Asset Manager driven by computer use; the permission classifier has refused automated uploads before.
- Writing Robux product ids was once refused as a real-money change. Bundles and the pass need product ids per universe.
- The public-launch moment (First Night window, pass window) is the owner's.
- Physical phone, gamepad, four real accounts.
