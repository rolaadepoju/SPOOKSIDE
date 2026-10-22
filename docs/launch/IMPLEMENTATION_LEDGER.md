# Private launch implementation ledger

## Current handoff — 2026-10-22 blocker fixes

Prepared `.5` = `d260b035`, **not deployed**. Owner handles Studio publishing and Player smoke;
last recorded live candidate remains `.4` = `894b982b`. Both blocker fixes pass 12 focused cases
and the full 2,112-spec suite; all standard gates and both five-place builds pass.
VR is **OFF for launch in DEV and production** (Creator Hub rechecked); both experiences Private.
No launch timestamp, purchases, money or unrelated settings changed. See
[exact handoff](PRIVATE_CANDIDATE_2026-10-22_5.md). This section supersedes old operational rows below.

Owner directive: "SPOOKSIDE — complete the private launch product" (2026-10-19). Lead: Opus. Base: `integration/full-production` @ `5d863b4`. Both universes stay PRIVATE. Deployed PRIVATELY to all five DEV and all five production places as **`lc-2026-10-19.4` = `a82a0e57`** (supersedes `lc-2026-10-19.3` = `d750d68`).

Canonical decisions are in `docs/decisions/DECISION_LOG.md` (2026-10-19 rows), operations in `docs/launch/OPERATIONS_RUNBOOK.md`, status board in `docs/LAUNCH_DASHBOARD.md`.

## Outcome

**IMPLEMENTATION INCOMPLETE / BLOCKED ON SPECIFIC EXTERNAL ACTIONS.** The code systems the directive asks for are built, pass the headless gates and are deployed privately. Capture passed a 4-client Studio run. Several mandatory items still need owner-only steps or hardware:

- RolaWorks uploads (art kits, skins, clips): Capture stays off for players until the Last Train kit lands;
- Creator Hub products;
- launch dates;
- a live Roblox Player smoke and rejoin (Player control was declined this session);
- physical devices and real accounts.

## Session 2026-10-21: connected private launch candidate (lc-2026-10-21.1)

Deployed PRIVATELY to all five DEV and all five production places as **`lc-2026-10-21.1` = `1dac7c10`** (record: `docs/testing/evidence/deploy/DEPLOY_2026-10-21.md`). Commits after it on the branch are not deployed yet.

| Item | State | Evidence / next |
|---|---|---|
| Custom mode/map selection | VERIFIED IMPLEMENTED (DEV Player, one account) | Keep: Crooked Suburb, Last Train; Capture: Last Train only; per-mode lengths (Capture Standard = 8:00 regulation); Lit Fuse off in Capture; real start minimum (Capture 4). Forged combinations refused (`tests/CustomSession.spec`) |
| Custom persistent session | VERIFIED IMPLEMENTED (DEV Player, one account) | Results PLAY AGAIN / CHANGE MODE / CHANGE MAP / BACK TO SPOOKSIDE; three consecutive rounds on one code with map and mode changes; results timeout back to the lobby; idle closeout (spec). Two-account join and host migration live: NOT VERIFIED |
| Custom zero progression | VERIFIED (spec + DEV Player before/after) | Level and Coins unchanged after three rounds |
| Profile placements / rank / season history | VERIFIED IMPLEMENTED (spec + DEV Player Unranked) | Placed-rank and promotion/demotion seen by spec only |
| Night-Gold locked goals | IMPLEMENTED BUT UNVERIFIED (spec) | `MASTERED — Unlock at Candle 10`, no price/ticket/equip; server refusals proven |
| Emote Wheel+ six slots in the Shop | IMPLEMENTED BUT UNVERIFIED (spec) | first empty slot including 5/6; equipped state reads all six |
| Mastery reward proof | SPEC PASS (110 rewards) | `docs/launch/MASTERY_REWARD_PROOF.md`; runtime playback per surface NOT VERIFIED |
| Battle Pass proof | SPEC PASS (real 30 tiers) | `docs/launch/PASS_REWARD_PROOF.md`; Pass Book with a running window NOT VERIFIED |
| Wardrobe+ copy | FIXED | no longer promises a monster switch; the Creator Hub pass descriptions (DEV 2038037064, production 2042696332) updated to the same copy on 2026-10-21, price 99 unchanged; all four pass descriptions now match `GamePassCatalog` |
| Monster Trunk (launch content) | DEV PLAYER VERIFIED; production view verified | 30 Monster Collection clips authored (background Blender), uploaded under RolaWorks, wired (`Catalog/CollectionArt`, rule 25); five pieces per monster; three real opens on DEV with exact odds and the depleted state; lc-2026-10-21.4 |
| Midnight Mail DEV QA window | DEV PLAYER VERIFIED | `/spk test-pass*` (private-dev only); free/premium/claimed/complete states and premium back-claims seen in the real Player |
| Shop close seal / MASTERY seal fit | FIXED; production Player verified (close) | found in the first production Player check of .3 |
| Store preview analytics | FIXED (after the candidate) | pumpkin skins and ability VFX report allowlisted kinds |
| Monster Trunk | PRODUCT DECISION NEEDED | with two finished Coin cosmetics per monster it stays honestly closed (and lists direct-buy items). Adding one item would allow exactly one open per monster at worse value than buying directly (skin 300-500, emote 200 vs 350 for a random pick); a worthwhile pool needs ~5+ items per monster (new animation packs), which is new content scope |
| Badges 6-8 | BLOCKED (owner sign-in) | the free GMT window is open, but Creator Hub needs a Roblox sign-in in the built-in browser and a file picker for the art (`art/launch/badges/*_512.png`) |
| Production Player smoke of the candidate | NOT RUN | the Roblox Player updated to a new path; control of it was declined this session |

## Session 2026-10-20 (owner authorization: uploads, products, publishing)

Deployed PRIVATELY to all five DEV and all five production places as **`lc-2026-10-20.1` = `fa105135`**, then production again as **`lc-2026-10-20.2` = `52328fe3`** (the overlay fix; DEV Hub carries it too), then all ten places as **`lc-2026-10-20.3` = `d48b1012`** (Game Passes, badges, shop polish). Every publish confirmation said Private.

| Item | State | Evidence / next |
|---|---|---|
| Friendly fire on the real dash path | PASS headless | `tests/CaptureRuntime.spec` (the harness `typeof` now knows Vector3; greybox CARRY_OFFSET synced) |
| Products | DONE | Midnight Mail pass 399, Candlelight Patron 149, Vampire Spotlight 199 in DEV (3720171358 / 3720171442 / 3720171507) and production (3720171610 / 3720171659 / 3720171753), Managed Pricing off; `Economy/ProductIds`. Pass stays unsellable until its 16 premium rows are finished |
| Crate latch / lid audio | DONE | SPK_UI_Crate_Latch 105754145301175, SPK_UI_Crate_LidOpen 99101733905597 (RolaWorks), cues `Crate_Latch` / `Crate_LidOpen` |
| Last Train art | DONE (first art pass) | crooked depots (battens, shingles, shutters, canopy, pillars), 46 RolaWorks meshes + atlas (Image ids 107463520040918 / 132788512644552 / 93941735613641), `assets/environment/last_train/kit`, 0 TEMP pieces, 60 fps in Studio; polish: depot cream battens bloom under nearby lanterns |
| Capture + Last Train live | DONE | ModeCatalog live, flag on, Last Train live (Casual rotation Keep/CS, Keep/LT, Capture/LT; Capture needs 4 players); Ranked keeps Capture off (`ranked_capture_the_pumpkin` = false); map sign 90203340745074 |
| Capture Ending text on the real UI | PASS (Bone) | Studio 2-client run: `SpooksideMatch.Root.Ending.Stamp = BONE WINS!`; Moon/Draw by spec |
| Shop physical identity displays + bundle hero | DONE (first pass) | props and text render; the overlay misalignment on large screens (ancestor UIScale counted twice) is fixed (52328fe3) and verified in the live Roblox Player on the DEV Hub. Polish: place-card text partly under the rope; long names wrap on small tags. |
| Live Roblox Player (production) | PASS | join, profile, Hub, move, Shop, leave, rejoin with the same Ghost and 210 Coins (2026-10-20); Studio is not a substitute |
| Game Passes | DONE (created, wired, deployed) | Night Patron 249, Wardrobe+ 99, Emote Wheel+ 99, Showcase+ 149 in both universes, original icons (`art/launch/gamepass`), Managed Pricing off, none bought; ids in `Economy/ProductIds` + `products.json`. Purchase prompt NOT VERIFIED live (no purchases allowed) |
| Badges | 5 of 8 LIVE per universe | Welcome, First Keep, Top of the Night, Yard Graduate, Night Regular (free quota only); Stolen Glow, First Mastered, Whole Crooked Crew wait for the next free GMT window (ids 0, awards kept as earned). Real BadgeService award NOT VERIFIED |
| Shop polish | DONE | bundle place cards stand at the stage foot, clear of the velvet rope (spec); identity faces measured to one line (no TextScaled wrap). Not yet seen on screen |
| Premium Werewolf | REWORKED, NOT UPLOADED | "Moonlit Inspector" (seated top hat, charcoal coat, plum waistcoat, brass magnifier); 7,926 tris, body hash unchanged; uploads with the other premium skins |
| Private deploy | DONE | `lc-2026-10-20.3` = `d48b1012`, all ten places Private (`docs/testing/evidence/deploy/DEPLOY_2026-10-20.md`) |
| Crate family | UPLOADED, PLAYED IN STUDIO, NOT DEPLOYED | Curio Trunk, Monster Trunk, Paper & Ink Parcel, Seasonal Parcel: Blender models, 20 RolaWorks meshes in `CrateKit`, each crate's own latch and lid measured in Studio Play (`docs/design/CRATE_FAMILY.md`); peel band floor fix. The Shop still sells one crate (wardrobe trunk), so nothing is player-visible until the CRATES tab passes `crateType` |
| Still open | — | 3 remaining badges (next free window); crate family (3-4 crate models in Blender); per-item crate reveals; expanded shop scenery, Game Pass shelf and inventory; original-four presentation clips + premium skin / clip uploads; Battle Pass premium art (16 rows); phone/gamepad hardware; four-account Ranked |

## Session 2026-10-20 (d): deployed candidate lc-2026-10-20.5

Candidate **`lc-2026-10-20.5` = `fe3bbd1d`**: all ten places published from the built files, every confirmation Private; both universes `privacyType = Private`, `isActive = false` afterwards. Real Roblox Player smoke on the production start place: Hub and Rewards load, the Level 5 card reads "Next: Level 7: +50 Coins". Evidence and checks: `docs/testing/evidence/deploy/DEPLOY_2026-10-20.md`.

| Item | State | Evidence / next |
|---|---|---|
| Mastery ladder | candles 1-9 FINISHED for all ten monsters | inkwork + ability VFX (code recipes), 40 clips uploaded and wired (`Catalog/MasteryArt`, static rule 24); clips load in the published DEV Hub; candle 10 (MASTERED skin + pose) has no art |
| Pumpkin skins | Inkwell + Patchwork LIVE (400 Coins), Tallow IN_PROGRESS (rework worker) | viewer's-own rule (DECISION_LOG); templates from `tools/roblox/build-pumpkin-skin-templates.mjs` (CI --check); first build used Decal ids and rendered blank, fixed to Image ids before production |
| Hub first-visit pointer | DEPLOYED | profile v8 (additive); not seen yet (this account graduated before v8) |
| Hub WATCH / public spectating | DEPLOYED | needs a 2-client run |
| Daily featured pick | FIXED | cycles over buyable candidates (no repeat on consecutive days) |
| Owner actions | — | rename the bundle product "Candlelight Patron Bundle" → "Candlelight Collection" in Creator Hub (the form ignored scripted input); badges 6-8 after 2026-10-21 00:00 GMT (free only) |

## Session 2026-10-20 (c): deployed candidate lc-2026-10-20.4, gap-ledger batch

Candidate **`lc-2026-10-20.4` = `a241e11a`**: all five DEV and all five production places published from the built files, every confirmation Private; `develop.roblox.com/v1/universes` both `privacyType = Private`, `isActive = false`. Real Roblox Player smoke on the production start place: Hub, Rewards and Shop load (`docs/testing/evidence/deploy/PROD_Player_*_lc-2026-10-20.4.jpg`). After the tag: `18e507ac` (level card milestone fix, not deployed).

| Item | State | Evidence / next |
|---|---|---|
| Gap ledger (vault reconciliation) | DONE | `docs/launch/GAP_LEDGER_2026-10-20.md` (TOP 12 drives the batch below) |
| Premium ×9 + Coin finish ×9 skins | SEEN in the published DEV Hub | all 18 templates render textured (`docs/testing/evidence/DEV_Hub_PremiumAndFinishSkins_Lineup_2026-10-20.jpg`) |
| Midnight Mail pass skins ×7 | UPLOADED + WIRED + SEEN | `DEV_Hub_MidnightMail_PassSkins_2026-10-20.jpg`; pass still not running (no window set) |
| Clips: 9 emotes, 16 starter role clips, 9 pass clips | LOAD + PLAY in the published DEV Hub | all 34 ids load with lengths 1.3-4.9 s; emotes seen animating the skins (`DEV_Hub_PersonalityEmotes_Playing_2026-10-20.jpg`) |
| Shop: crates counter, Curio odds, Game Pass shelf | SEEN in the published DEV Hub | `DEV_Hub_Shop_*.jpg`; production Shop opens in the real Player with the new skins in the featured row |
| Monster Trunk with no monster owned | FIXED | honest "Own a monster first" line (was "Pick one" over an empty picker) |
| Rewards book crash before launch is dated | FIXED + SEEN | `os.date` of an open-ended First Night window threw and the book drew empty; fixed, seen on DEV and production |
| Level card "Next: Level 2" at Level 5 | FIXED (after the tag) | `18e507ac` |
| Daily reward claim | PASS Studio (published DEV Hub, memory profile) | Coins 0 → 50, Rewards dot cleared, NEXT moved to the daily challenge |
| Next-goal strip, Rewards dot, Postmatch NEXT + candle fill | MERGED, Hub strip SEEN | postmatch not seen yet |
| Ticket "Next: <Mode> · <Map>" | MERGED + SEEN | |
| In-world notice boards (Top Keepers / This week) | MERGED + SEEN | reuse the authored `CS_NoticeBoard`; empty board reads "No names yet. Be the first." |
| Invite friends, notification opt-in, Join group, Get Premium | MERGED + SEEN (controls) | prompts themselves not opened; favorite prompt: no engine API, skipped |
| Capture hints (mode card, Select, rules card) | MERGED | not seen on screen; Skeleton hint corrected |
| Public-match spectating (Match servers) | MERGED | needs a multi-client Studio run; spectator root anchored |
| Mastery candle 4 Inkwork ×10, candle 8 Ability VFX ×10 | MERGED, inkwork SEEN | Paper & Ink recipes (`docs/testing/evidence/Studio_MasteryInkwork_Frames_2026-10-20.jpg`); VFX are recolours of the authored effects, not seen in a match yet |
| Mastery clips ×40 (candles 2/5/6/9) | UPLOADED (RolaWorks) | ids in `assets/skin_manifests/mastery_clips_upload.json` (masked names matched by order and length = dialog ids); wiring in progress |
| Hub WATCH of the live Hub round | MERGED | ticket Watch chip, `casual.watch` intent, ReplicationFocus on the arena; needs a 2-client Studio check |
| Practice-round copy | FIXED | "Practice rounds don't award progress." (was "Custom games…") |
| Capture Ending stamp | SEEN "DRAW!" | `docs/testing/evidence/capture/Studio_Capture_Ending_Draw_2026-10-20.jpg`; "Moon wins!" spec only |
| Last Train trim | SEEN at night | warm tan, no glare (`StudioLastTrain_Trim_Night_2026-10-20.jpg`) |
| Disk cleanup | DONE | 33 merged worker worktrees removed after checking for unique files (only Studio .fbm byproducts): 708 → 660 GB used |
| Still open | — | badges 6-8 (free window after 2026-10-21 00:00 GMT); Mastery candle 10 (MASTERED skin + pose); pumpkin skins (worker); postmatch NEXT line and spectating need 2 clients; phone/gamepad hardware; four-account Ranked |

## Session 2026-10-20 (b): content completion batch (deployed in lc-2026-10-20.4)

Base `527dc9c2` → `1793ab5d` (pushed). Not yet deployed (production still `lc-2026-10-20.3`).

| Item | State | Evidence / next |
|---|---|---|
| Premium skins ×9 | UPLOADED + PRICED | 3D Importer under RolaWorks (rig, meshes, textures; 99 assets incl. TexturePacks, all creator RolaWorks); templates `assets/skins/SS_<M>_Skin_Premium_FBX.rbxmx`; Moonlit Inspector re-imported from the reworked FBX (seated hat checked in Studio). Developer Products R$149 DEV 3720221541/728/853/991, 3720222121/235/344/465/579; production 3720222709/786/885, 3720223020/121/240/381/487/586 (werewolf, witch, ghost, skeleton, mummy, patchwork, scarecrow, gargoyle, slime). None bought |
| Coin finish skins ×9 | UPLOADED | 18 Images (RolaWorks), `assets/skin_manifests/coin_finishes_ids_2026-10-20.json`, templates by `tools/skins/build-finish-templates.mjs` |
| Presentation clips ×25 | UPLOADED + WIRED | Select/READY/TopKeepers/Mastery for the four starters (presenter CLIPS) + nine personality emotes (EmoteClips, catalog FINAL); ids in `presentation_clips_upload.json`. NOT yet seen playing in Studio |
| Crate family models | UPLOADED (earlier) + LINEUP MERGED | Curio 300 / Monster 350 / Paper & Ink 200 / Seasonal COMING SOON; pools today: Curio 20 (22 with Vampire), Parcel 21, Monster Trunk disabled for every monster (2 eligible each, minimum 3). Reveal per-item presentation + stage cut merged; NOT seen in Studio |
| Game Pass shelf + scenery + bundles | MERGED + 24 MERCH MESHES UPLOADED | `ShopKit.Merch` (29 meshes RolaWorks); Candlelight bundle renamed Candlelight Collection (owner: rename the Creator Hub product display name); NOT seen in Studio |
| Coin identity collection | MERGED | 38 Coin-only identity items (catalog 234 → 275) |
| Last Train trim | FIXED | wood_cream atlas darkened, new colour/roughness Images 74745707597850 / 90174135384996; NOT re-seen in Studio |
| Last Train roofs | AUDITED | `tests/LastTrainRoofReach.spec`: no carrier-reachable NoRest surface |
| Battle Pass content | IN PROGRESS | worker authoring 7 pass skins + 9 clips (Blender); then upload + wire |
| Badges 6-8 | WAITING | next free GMT window (2026-10-21 00:00 GMT or later) |
| Still to do | — | Studio verification of shop/crates/clips; Capture 4-client run + Moon/Draw on screen; DEV + production private deploy; Roblox Player smoke on the new candidate |

## 2026-10-21 overnight close (run stopped by the owner)

| Area | State |
|---|---|
| Monster Trunk | ships: five finished pieces for every monster (Coin skin, personality emote, three Collection clips); DEV Player opens x3; production view |
| Mastery | rewards now claimed by the server (settlement, store catalog, monster purchase; `28cbb662`, `1fe63ead`); shrine and tooltips name rewards; candle moment says what unlocked (spec only); DEV Player: claims, equips, Locker READY / pose, Hub emote, Select READY |
| Shop | bundle cards fixed; showcase names; wardrobe plates fit; every shelf seen on production |
| Game Passes | all four benefits seen live on production (creator-owned passes, no purchase) |
| Badges / analytics | real awards and Creator Hub receipt observed |
| Not deployed to production | `39ad707e` Next goal tap, `2c8f2026` kit attribute (DEV Hub only) — superseded below |

## 2026-10-21 final release-candidate pass

| Area | State |
|---|---|
| Release candidate | `lc-2026-10-21.13` = `b0060152`, all five DEV and all five production places, both universes Private |
| Next goal tap (`39ad707e`) | PASS on production: today's challenge strip opens Rewards |
| Server start error | `2c8f2026` rename did NOT fix it (`KitSource` still stripped on .12); `b0060152` drops the attribute; fresh production Hub log on .13 has no such line, 0 errors |
| Production Player smoke | PASS: Router → Hub, Profile, Shop, Rewards, Custom create, Mastery, leave/rejoin; Battle Pass door hidden because no production season runs (by design) |
| Money | none spent; no purchases |
| Owner-accepted, NOT VERIFIED | multi-account Ranked/Capture/Custom/parties/Join Friend/spectating/overhead title/Hub rotation, phone, controller, live Robux purchase, Group/Premium bonus |

## 2026-10-22 Season 1, Discord feedback, What's New

| Area | State |
|---|---|
| Candidate | `lc-2026-10-22.3` = `2f8861f1` on all ten places, both universes Private (.1 = `0108b07b`, .2 = `d05a8269` superseded the same night by Pass Book header fixes) |
| Midnight Mail (Season 1) | LIVE in production: window 2026-10-21T23:40:00Z → 2026-12-01T16:00:00Z (1 Dec 10:00 CST); premium R$399 product unchanged; 30 tiers; premium locked without entitlement (production, "Unlock premium · 399 Robux", not pressed); free claim (DEV); Pass XP rules unchanged (Custom and solo rounds grant none: specs) |
| Countdown | `PassBookView.countdown` from the server's `endsAt` and server time: Pass Book header, Rewards pass door, What's New; specs `SeasonOne.spec` |
| First Night | still `launchAt = 0` until the Public launch |
| Christmas | 25 Days of Christmas, 1-25 Dec, starts at the 1 Dec 10:00 CST handoff: recorded (DECISION_LOG), not built |
| Feedback | `SPOOKSIDEWEBHOOK` per universe; `Platform/FeedbackDiscord` embed; VERIFIED DEV `SPK-FB-NWDMGE`, production `SPK-FB-AMN9WY` |
| What's New | `Onboarding/WhatsNew` (versioned id `launch_s1_2026`, `Onboarding.AnnouncementsSeen`, `hub.whatsNewSeen`), `UX/WhatsNewView` (Hub/Yard), `Screens/Hub/WhatsNewBook`; Settings → What's New reopens it. Verified on the DEV and production Hub: auto-open once, dismissal persists across rejoin, reopen, "Open pass" deep link. Yard on screen, phone emulation and controller: NOT VERIFIED live (specs only) |

## 2026-10-22 final polish, Creator Hub audit, launch promo code

| Area | State |
|---|---|
| Candidate | `lc-2026-10-22.4` = `894b982b` on all ten places, both universes Private (intermediate builds `43dc5d45` → `4513fbdd` → `2cf6a131` → `83e456b1` → `8cc0a53b` superseded the same night) |
| Promo code | `MIDNIGHTMAIL`: 300 Coins once per account, public launch (`firstNight.launchAt`) → 2026-12-01T16:00:00Z; server-only list `Platform/PromoCampaigns`; `reward.promo` strict bucket; Rewards → Codes panel (`Screens/CodesPanel`, `UX/PromoCodeView`); analytics `promo_*` with `kind` only. DEV redeem/repeat/invalid seen; production "Not active yet" VERIFIED; specs `PromoCodes.spec` ([PROMO_CODES](../platform/PROMO_CODES.md)) |
| Polish | Codes door coin icon and no empty row; crate odds clip inside the paper; `UI/ChatShade` hides the chat window and input bar under the shop, the books and the Settings, Feedback and Codes sheets (production clicks on the Monster Trunk tab and the left half of WHAT'S NEW were swallowed before) |
| Creator Hub | Audited production and DEV, nothing changed ([CREATOR_HUB_AUDIT_2026-10-22](CREATOR_HUB_AUDIT_2026-10-22.md)) |
| Public | Prepared, not pressed |

## Acceptance matrix

Status is the implementation state; Result is verification (PASS = seen working where stated).

| Requirement | Status | Result | Evidence / blocker |
|---|---|---|---|
| Capture rules (steal, Candle, fumble, rearm, Last Stand, overtime, draw, anti-farm) | IMPLEMENTED | PASS headless | 46 specs (`tests/CaptureObjective.spec.luau`) |
| Capture on the live runtime | IMPLEMENTED | PASS Studio 4 real clients: steal, fumble, interception credit, Candle, capture, tie → overtime → draw, Last Stand → equaliser → overtime win, team placement, join in progress, next round | `docs/testing/evidence/capture/STUDIO_MULTICLIENT_2026-10-19.md`; join-in-progress team/spawn bug found and fixed (a82a0e57); friendly fire PASS on outcome only (the facing gate stopped the teammate dashes first) |
| Capture offered to players | HELD | — | ModeCatalog `planned`: its only map (Last Train) is TEMP greybox until the kit upload (DECISION_LOG) |
| Capture HUD, team identity, results | IMPLEMENTED | PASS Studio (HUD, STOLEN card and toast on a 4-client run, results); Ending stamp now names the team (spec; not seen on screen); phone/controller NOT VERIFIED | screenshots in evidence folder |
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
| DEV / production deploy of this work | DONE (PRIVATE) | PASS: published copies reopened (new code, no DEV artifacts or gates, Capture planned), Studio Play on the published DEV and production Hubs clean; live Player smoke/rejoin NOT run | `lc-2026-10-19.4` = a82a0e57; `docs/testing/evidence/deploy/DEPLOY_2026-10-19.md` |
| Physical phone, gamepad, 4 accounts, 16-player stress | NOT DONE | NOT VERIFIED | hardware/accounts |

Headless gates at the deployed commit: 1,761 specs pass; stylua, selene, the pure and client type checks and the UI static checks are clean.

## Owner-only actions (in order)

1. **Live smoke.** Join the private production experience once in the Roblox Player, leave and rejoin (Player control was declined this session).
2. **RolaWorks uploads.**
   - `assets/skin_manifests/coin_finishes_upload.json` (18 images).
   - `premium_skins_upload.json` (9 FBX + textures).
   - `presentation_clips_upload.json` (25 clips).
   - Last Train kit (`docs/maps/LAST_TRAIN.md`).
3. **Creator Hub products** in both universes: pass premium (`pass_midnight_mail_v1`, 399 R$) and bundles (`bundle_candlelight_patron_v1`, `bundle_vampire_spotlight_v1`). Paste the ids into `Economy/ProductIds.luau`.
4. **Dates in live config:** `firstNight.launchAt` and the `battlePass` window.
5. **Human checks:**
   - Capture with real people once the Last Train kit is in (the 4-client Studio run passed);
   - party and profile with two accounts;
   - a physical phone and a gamepad;
   - four accounts for live Ranked.
6. **Art review** of the premium Werewolf (front read).

## Continuation prompt

> Continue the SPOOKSIDE private launch from `docs/launch/IMPLEMENTATION_LEDGER.md` on `integration/full-production`. Read the matrix and owner actions first. When uploads land: build the templates and register the clips, mark the rows FINAL, and verify each in Studio. When products and dates land: wire `ProductIds`, then verify pass and bundle purchases with Studio test purchases. When the Last Train kit is uploaded and imported: verify the map in Studio, then set `last_train` live and ModeCatalog Capture `live` (the 4-client run already passed, `docs/testing/evidence/capture/STUDIO_MULTICLIENT_2026-10-19.md`). Then deploy DEV, verify, and deploy production privately from built files. Never make either experience public.
