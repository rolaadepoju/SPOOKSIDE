# Private launch implementation ledger

Owner directive: "SPOOKSIDE — complete the private launch product" (2026-10-19). Lead: Opus. Base: `integration/full-production` @ `5d863b4`. Both universes stay PRIVATE. Nothing from this directive is deployed yet: the live private candidate is still `lc-2026-10-19.3` (`d750d68`).

Canonical decisions are in `docs/decisions/DECISION_LOG.md` (2026-10-19 rows), operations in `docs/launch/OPERATIONS_RUNBOOK.md`, status board in `docs/LAUNCH_DASHBOARD.md`.

## Outcome

**IMPLEMENTATION INCOMPLETE / BLOCKED ON SPECIFIC EXTERNAL ACTIONS.** The code systems the directive asks for are built and pass the headless gates. Several mandatory items still need owner-only steps or hardware:

- RolaWorks uploads;
- Creator Hub products;
- launch dates;
- desktop control of Studio for publishing and multi-client tests (declined in this session);
- physical devices and real accounts.

## Acceptance matrix

Status is the implementation state; Result is verification (PASS = seen working where stated).

| Requirement | Status | Result | Evidence / blocker |
|---|---|---|---|
| Capture rules (steal, Candle, fumble, rearm, Last Stand, overtime, draw, anti-farm) | IMPLEMENTED | PASS headless | 46 specs (`tests/CaptureObjective.spec.luau`) |
| Capture on the live runtime | IMPLEMENTED | PASS Studio solo (steal, capture, win at 3, results, next round); NOT VERIFIED multi-client | `docs/testing/evidence/capture/`; 2+ client run blocked (desktop control declined) |
| Capture HUD, team identity, results | IMPLEMENTED | PASS Studio (HUD, results banner) solo; phone/controller NOT VERIFIED | screenshots in evidence folder |
| Last Train (Keep + Capture) | IMPLEMENTED (dev status, TEMP greybox) | PASS Studio solo; pathfinding stand to stand 17.9 s | kit NOT uploaded; Vampire/Gargoyle roof check, camera, 16 players NOT VERIFIED |
| Crooked Suburb mode declarations | FIXED | PASS headless | Keep-only now |
| Hub rotation and map switching | IMPLEMENTED | NOT VERIFIED | needs Last Train live + Capture enabled |
| Party grouping in Capture | IMPLEMENTED | NOT VERIFIED | |
| Cosmetic readiness rule | IMPLEMENTED | PASS headless | closed a real Coin-sale gap for PLANNED items |
| Identity collection (titles, nameplates, banners, badges, Mastery 1/3/7, Ranked, First Night) | IMPLEMENTED | PASS headless; NOT VERIFIED Studio | |
| Shop six categories + COSMETICS sub-rail, crate snapshot, P2 fixes | IMPLEMENTED | PASS headless; NOT VERIFIED Studio | |
| Bundles | IMPLEMENTED | PASS headless | no products (owner) |
| Midnight Mail pass (30 tiers), Pass Book, pass-bound receipts, rollover/archive | IMPLEMENTED | PASS headless | 16 premium rows need art; no product, no dates (owner) |
| Pass pacing | TUNED | PASS simulation (regular completes ~day 36/56; casual tier 13) | `docs/balance/BALANCE_REPORT.md` |
| Coin finish skins ×9 | AUTHORED | NOT VERIFIED in game | upload manifest; owner upload |
| Premium skins ×9 | AUTHORED | NOT VERIFIED in game | Werewolf weakest from the front; owner art review + upload |
| Starter Select/Ready/Top Keepers/Mastery + 9 emotes | AUTHORED | NOT VERIFIED in game | upload manifest |
| Group +10% Coins / Premium +10% XP | IMPLEMENTED | PASS headless; NOT VERIFIED live | Premium uses Player.MembershipType (HasRobloxSubscription is Roblox-security) |
| Group nameplate / Premium accent claims | IMPLEMENTED | NOT VERIFIED | flags on |
| Join Friend (presence registry) | IMPLEMENTED | PASS headless; published-client teleport NOT VERIFIED | |
| Social book (friends, party, players here, boards) | IMPLEMENTED | NOT VERIFIED | needs 2+ clients |
| Ranked board privacy | FIXED | PASS headless | rank names only |
| Analytics delivery + client UX reports | IMPLEMENTED | NOT VERIFIED (Creator Hub) | Studio never delivers |
| Ability-use quests require engagement | FIXED | PASS headless | |
| First Night / pass dates unset by default | FIXED | PASS headless | owner sets live config |
| LOW/MEDIUM/HIGH dressing | IMPLEMENTED | NOT VERIFIED | Last Train dressing appears after kit import |
| CI on integration branches | FIXED | NOT VERIFIED (private repo, no gh here) | |
| Worktree cleanup | DONE | PASS: 48 removed, ~56 GB freed, 39 files preserved | `docs/maintenance/` |
| DEV / production deploy of this work | NOT DONE | — | Studio Publish As needs desktop control or the owner |
| Physical phone, gamepad, 4 accounts, 16-player stress | NOT DONE | NOT VERIFIED | hardware/accounts |

Headless gates at the final commit: 1,760 specs pass; stylua, selene, the pure and client type checks and the UI static checks are clean.

## Owner-only actions (in order)

1. **Desktop control or publishing.** Allow desktop control of Roblox Studio, or publish the built places yourself (`node tools/roblox/build-dev-places.mjs`, then Studio Publish As; DEV first).
2. **RolaWorks uploads.**
   - `assets/skin_manifests/coin_finishes_upload.json` (18 images).
   - `premium_skins_upload.json` (9 FBX + textures).
   - `presentation_clips_upload.json` (25 clips).
   - Last Train kit (`docs/maps/LAST_TRAIN.md`).
3. **Creator Hub products** in both universes: pass premium (`pass_midnight_mail_v1`, 399 R$) and bundles (`bundle_candlelight_patron_v1`, `bundle_vampire_spotlight_v1`). Paste the ids into `Economy/ProductIds.luau`.
4. **Dates in live config:** `firstNight.launchAt` and the `battlePass` window.
5. **Human checks:**
   - a 2+ client Capture run (fumbles, friendly fire, Candle, Last Stand/overtime/draw);
   - party and profile with two accounts;
   - a physical phone and a gamepad;
   - four accounts for live Ranked.
6. **Art review** of the premium Werewolf (front read).

## Continuation prompt

> Continue the SPOOKSIDE private launch from `docs/launch/IMPLEMENTATION_LEDGER.md` on `integration/full-production`. Read the matrix and owner actions first. When uploads land: build the templates and register the clips, mark the rows FINAL, and verify each in Studio. When products and dates land: wire `ProductIds`, then verify pass and bundle purchases with Studio test purchases. With desktop control: run the 2+ client Capture test on `last-train.project.json` with `DevMode = capture_the_pumpkin`. If it passes, set ModeCatalog Capture `live`, `mode_capture_the_pumpkin` true and `last_train` live; then deploy DEV, verify, and deploy production privately. Never make either experience public.
