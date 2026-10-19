# SPOOKSIDE launch dashboard

The canonical launch status, kept by the lead. **DONE** needs evidence (spec, Studio or live run). **NEEDS TEST** = built and spec-covered, not yet seen running where it matters. **BLOCKED** = waits on the owner.

Last updated: 2026-10-19 (launch-directive integration deployed PRIVATELY as **lc-2026-10-19.4 = a82a0e57**: Capture (verified multi-client, still off for players), Last Train (dev), identity, bundles, Midnight Mail pass, membership bonuses, Join Friend, analytics delivery). The work ledger is [[IMPLEMENTATION_LEDGER]] (docs/launch/IMPLEMENTATION_LEDGER.md).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| MOBILE MOVEMENT (P1) | DONE (Studio phone emulation, DEV + production builds) | Root cause: every Kit modal set `GuiService.TouchControlsEnabled = false`; a body respawned while it was off (Match late-dress respawn under the Custom lobby, Hub/Yard lock respawn under Monster Select) came back with a thumbstick that shows but never moves it. Desktop unaffected (keyboard). Fix 6c7b33d: menus hide only the TouchGui layer, the controller stays enabled. Reproduced (MoveDirection 0) and verified fixed: production-test respawn under Select; published DEV Hub Casual round 1 and round 2 (lock respawn, drag moves); published production Yard (lock respawn, drag moves). Evidence `docs/testing/evidence/launch/DEV_Hub_Phone_Casual_MovesAfterLockRespawn.jpg`. Not run on a physical phone. |
| PHONE STARTER PICK (P1) | DONE (production Yard, phone emulation) | The Yard's "Choose your monster" sheet sat below a 381 px phone screen (entrance tween restored a stale rest pose), so a phone player could never confirm a starter or the Level 2/3 picks. Fix dc5b37a: `Kit.layout` settles running entrances before each re-layout (all screens). Verified on the published production Yard: sheet centred, START WITH … on screen, starter unlocked. |
| FIRST KNOCK (phone) | DONE (Studio, DEV First Knock, phone emulation, lc-2026-10-19.2) | Driven end to end on the published DEV place: knock, dash gate, grab, quick and heavy throws, Lit Fuse burst, Monster Hall → "START WITH GHOST?" fully on screen (evidence `docs/testing/evidence/launch/DEV_FirstKnock_Phone_StarterConfirm.jpg`) → Ghost worn, thumbstick moves → attack lesson → final bell → reward (+Coins, YOUR FIRST MONSTER, ON TO TOWN) → town gate (the transfer itself cannot run in Studio: "try again" there is expected). |
| PHONE SCREEN SWEEP | DONE (DEV Hub, iPhone 17 Pro emulation) | Every visible control is on screen or inside a scrolling frame: Hub, Locker (roster swipe + body scroll), Shop Featured/Monsters/Coins, Mastery, Profile, Settings (Music slider present), Rewards, Custom panel, mode card, Monster Select, Yard ticket ("Starts solo in 0:17"). P2: the shop's monster tag rail can open scrolled so the selected tag is off the left edge (swipeable). |
| PLAYER FLOW | DONE (Studio, DEV Hub) | Inactive-input contract and nav layer (earlier). Tonight on the phone: PLAY → mode card → Casual → Select → READY → Keep → results → social Hub, no auto-queue, twice. |
| SOLO ROUNDS | DONE (specs + Studio) | 20 s solo start, practice round pays nothing (Yard onboarding XP only). Production Yard ticket copy verified. |
| TEN MONSTERS | DONE (Studio, current build) | Own ability sounds for Vampire (Bat Burst), Mummy, Patchwork, Scarecrow, Gargoyle (dive + landing) and Slime, uploaded under RolaWorks (94f794d). 2026-10-19 ability probe on the 85ee28e build: all ten fire; Pounce/Hex Gust/Rattle/Static Slam/Stone Drop hit and displace; Tangle Wrap ×0.65, Sludge ×0.8, Crow Scatter ×0.75; Phase Glide and Bat Burst move only. Ten default skin templates + two Vampire skins mounted. P2 (needs Blender animation, left for later): Werewolf/Witch/Ghost/Skeleton have no Select/Ready/Top Keepers/Mastery clips, so they hold idle on those screens. |
| LOCKER | DONE (Studio) | All ten on one roster, phone swipe strip, hero, EQUIP / VIEW IN SHOP. |
| MONSTER SELECT | DONE (Studio) | V2 hero picker, phone layout verified tonight. |
| SHOP | DONE (Studio, DEV Hub; phone purchase 2026-10-19) | Phone (iPhone emulation, DEV Hub, lc-2026-10-19.2): MONSTERS → Vampire 600 → BUY → "Buy the Vampire?" confirm (shelf blocked) → unlock reveal → OWNED → EQUIP NOW → VIEW IN LOCKER; body becomes the Vampire, Coins 1,200 → 600. FEATURED rotates daily over real buyable content (6bd1dc1; DEV: "FEATURED TODAY" Gargoyle at Level 5, the Stash pack for a Level 1 profile). FEATURED · MONSTERS · COINS for a non-owner (SKINS · EMOTES · CRATES once Vampire cosmetics apply). Live Patchwork BUY proven earlier. Crates: PolicyService paid-random check fails closed, odds disclosed. |
| MUSIC | DONE (published DEV + production Hub) | Original package (motif "The Curl", `docs/audio/MUSIC_DESIGN.md`, `docs/audio/MUSIC_PACKAGE.md`): 16 masters plus 7 ability sounds uploaded under RolaWorks on 2026-10-19 (Studio Asset Manager), ids verified with GetProductInfo (Audio, group 446344096) and applied with `tools/audio/apply-uploads.mjs` (`assets/audio/audio_uploads_2026-10-19.json`, 94f794d). Preload fix d750d68: `AudioPlayer.preload` warms Sound instances (bare id strings were fetched as images: "Asset type does not match requested type"). Verified on the published production Hub: Music_Hub 137967771840350 loaded (96 s) and playing, no music warnings. One client owner `Presentation/Audio/MusicDirector` (`docs/audio/AUDIO_RUNTIME.md`). |
| ACCOUNT LEVEL / FIRST NIGHT / DAILIES / WEEKLIES | DONE (specs) | New use-your-ability quests (daily 15, weekly 60; server-counted ability fires, 72bf409). Balance flag: Level 10 at 39 matches (band 40–60). Persistence audit adds commit-before-ack for reward claims (797d570). First Night `launchAt` is unset (0) until the owner sets it in live config. |
| MASTERY | DONE (Studio UI) / NEEDS TEST (live) | Ten tracks, 100 candles; Mastery book verified on the phone. |
| RANKED | DONE (Studio 4 clients) / LIVE CHECK (owner) | Unlock stays Level 10 + tutorial + 10 Casual matches (launch decision 2026-10-19, DECISION_LOG); Level 10 at ~39 matches accepted. 18 rank badges uploaded and wired (`UX/RankedView.BADGES`, 292954f; Unranked keeps the ink badge). |
| CUSTOM | DONE (create + JOIN by code, two real accounts) / LIVE CHECK (phone, post-fix) | Create and join by code between immaNickuh and rich30005 passed live (that run found the mobile bug). Still to see on a real phone after 6c7b33d: a full Custom round, movement after Select → READY, and zero progression after the round. |
| PERSISTENCE / RECEIPTS | DONE (specs) | Overnight audit (8 new specs, 1492 total): migrations v1→v7 lossless, legacy owners, pending starter choice, newer-schema read-only, receipts exact-once, crate retry charges once, settlement after shutdown relays once. Live-only: real DataStore throttling, ProcessReceipt re-delivery timing. |
| CONFIG / DEV-PROD | DONE (audit) | Production place/product ids only from PlaceConfig/ProductIds keyed by GameId; every DEV gate closed in production; no temporary admin command left. |
| PRODUCTION | DONE | Universe 10771775715 PRIVATE. **Launch candidate `lc-2026-10-19.4` = a82a0e57** (supersedes lc-2026-10-19.3 = d750d68), published from built files (`build-dev-places.mjs`, checks ok) to all five production places and all five DEV places (2026-10-19); every publish confirmation said Private. Verified by reopening the published production start place and Hub and the DEV Router and Hub (new code present, Capture planned, Last Train dev, no DevTestMap, no `SS_*`/DevMode attributes), and Studio Play on the published DEV and production Hubs (role Hub, all routes ready, Casual hosted, no script errors). Evidence `docs/testing/evidence/deploy/`. Live Roblox Player smoke and rejoin NOT run (Player control declined). |
| PLACE NAMES | DONE (with one constraint) | First Knock, The Yard, Hub, Ranked & Custom match exactly. The start place stays "SPOOKSIDE": Creator Hub states that start places share the experience's name, so "SPOOKSIDE — Router" would rename the game. |
| CONTROLLER | NEEDS TEST (hardware) | Focus maps verified earlier; the Studio MCP sends gamepad codes as keyboard, so no emulated pad test. |
| OWNERSHIP | DONE (2026-10-19) | Every new runtime id is RolaWorks-owned: 23 audio (`assets/audio/audio_uploads_2026-10-19.json`) and 44 images (`art/launch/uploads_2026-10-19.json`: 18 rank badges, 6 progression icons, 5 retention cards, 5 Coin-pack icons, cards and renders), all checked with GetProductInfo (44/44 Image, 23/23 Audio, creator 446344096). |
| CAPTURE THE PUMPKIN | BUILT; Studio multi-client PASS (4 real clients) / OFF for players | Rules engine (46 specs), live runtime, CaptureStage, team results, HUD. Multi-client run on Last Train (`docs/testing/evidence/capture/STUDIO_MULTICLIENT_2026-10-19.md`): steal, fumble, interception credit, Candle, idle return, capture/rearm, tie → overtime → draw, Last Stand → equaliser → overtime win, team placement, join in progress (bug found and fixed, a82a0e57), friendly-fire outcome, next round. Stays ModeCatalog `planned`: its only map, Last Train, is TEMP greybox until its kit is uploaded (DECISION_LOG 2026-10-19). Not run: phone, gamepad, >4 clients, Hub parties. |
| LAST TRAIN | BUILT (dev status, TEMP greybox) / Studio solo PASS | Keep + Capture layouts on one yard; engine pathfinding: stand to stand 17.9 s, spawn to centre 12.0 s. Blender kit (46 pieces) authored, NOT uploaded. Crooked Suburb now Keep-only. |
| HUB ROTATION | BUILT / NOT VERIFIED | Population-aware pairs (Keep CS, Keep LT, Capture LT); map switching between rounds; ready-checks skip unready pairs (Last Train dev status and Capture planned keep the live rotation on Keep/Crooked Suburb today). |
| IDENTITY COSMETICS | BUILT / NOT VERIFIED in Studio | 8 titles, 4 badges, 5 banners, 4 nameplates (Paper & Ink recipes, finished); Mastery candle 1/3/7 rewards for all ten; Ranked and First Night titles; Locker shelf, profile card, overhead plates, results titles. |
| SHOP (launch structure) | BUILT / NOT VERIFIED in Studio | Six top categories + COSMETICS sub-rail, identity shelves, crate disclosure, bundles shelf, tag-rail and Coins-count fixes; finished-only readiness on every sale path; crate odds snapshot. |
| BUNDLES | BUILT / NOT FOR SALE | Candlelight Patron (finished, bundle-only identity), Vampire Spotlight; versioned manifests, partial-ownership rule; no product ids yet (owner). |
| BATTLE PASS (Midnight Mail) | BUILT / NOT FOR SALE / NOT RUNNING | 30 tiers x 2,400 XP; 29 finished identity rows, 16 fitted rows PLANNED (art); Pass Book; receipts bound to the pass; no window (owner dates) and no product (owner). |
| COIN FINISH SKINS (9) | AUTHORED / NOT UPLOADED | Background Blender, mesh hash identical; manifest assets/skin_manifests/coin_finishes_upload.json. Rows PLANNED until templates exist. |
| PREMIUM SKINS (9) | AUTHORED (polish pass running) / NOT UPLOADED | Curtain Call method; manifest assets/skin_manifests/premium_skins_upload.json. |
| STARTER CLIPS + EMOTES | AUTHORED / NOT UPLOADED | 16 starter presentation clips + 9 personality emotes; manifest assets/skin_manifests/presentation_clips_upload.json. |
| MEMBERSHIP | BUILT / NOT VERIFIED live | Group +10% Coins, Premium +10% Account XP (inside the base grant, relayed). Group nameplate / Premium accent claims ready, flags off until the Rewards tiles land. |
| JOIN FRIEND / SOCIAL | BUILT / NOT VERIFIED live | Presence registry, secure join (routing re-checked at both ends); Social book (friends, party, players here, leaderboards) and party invites deployed in lc-2026-10-19.4. Published-client teleport and two-account party NOT verified. |
| ANALYTICS | BUILT / NOT VERIFIED (Creator Hub) | Delivery to Roblox AnalyticsService (custom, economy, onboarding funnel) with bounded queue and counters; client UX reports (store visits/previews, pass views) allowlisted. Studio never delivers. |
| P0 | 0 known | |
| P1 | 0 known open | Fixed tonight: mobile movement after a respawn under a menu; phone starter pick unreachable. |
| P2 | see journal | Thumbnails (owner, Creator Hub); four starters lack Select/Ready/Top Keepers/Mastery clips (Blender animation); shop tag rail scroll; Coins count refresh. |
| P3 | see journal | Pumpkin stem vs HUD plate; knockdown stand-up snap; ShopKit `Source` attribute stripped by the engine; four "???" teaser rows left in MonsterCatalog (filtered everywhere); stale "Night Fare" comment in Eligibility. |

**Owner actions (one each):**
0. **Deploys and uploads need Studio:** desktop control of Roblox Studio was declined in this session, so publishing (Studio Publish As from built files) and RolaWorks uploads (Coin finishes, premium skins, clips, Last Train kit) wait for you or for that permission. Open Cloud publishing cannot update SurfaceAppearance, so it is not used for these places.
1. **Thumbnails:** Creator Hub → SPOOKSIDE → Places → SPOOKSIDE → Thumbnails: upload the six in `art/launch/thumbnails/` (main gameplay first, Ranked last). Audio and all other launch art are uploaded and wired.
2. Human checks: a real phone (movement after Select → READY, a Custom round with zero progression), a real gamepad, four accounts for live Ranked. A real-Robux purchase is not required and not authorized.

## Production experience

| Role | Place name | Place id |
|---|---|---|
| Router (start) | SPOOKSIDE | 101237011794976 |
| Tutorial | SPOOKSIDE — First Knock (server size 1) | 104134382392644 |
| Beginner | SPOOKSIDE — The Yard | 128043530827058 |
| Hub | SPOOKSIDE — Hub | 138850929679441 |
| Match | SPOOKSIDE — Ranked & Custom | 88170098465064 |

- The start place shares the experience name, so it stays "SPOOKSIDE" (Creator Hub: "Experiences and Start Places share name and description"). Renaming it would rename the game.
- Created from Studio (Publish As, Creator RolaWorks). Publishing granted RolaWorks asset-use permission to the new experience, and Studio then reopened the start place as a collaborative session.
- **Coin Developer Products (production, fixed price, Managed Pricing off, no icon yet):** Pocket of Coins 3719636832 (R$49, 300), Pouch of Coins 3719637086 (R$99, 650), Stash of Coins 3719637302 (R$249, 1,750), Haul of Coins 3719637499 (R$499, 3,750), Vault of Coins 3719637643 (R$999, 8,000). No Robux spent.
- Deploy: `node tools/roblox/build-dev-places.mjs --env production`, then Studio → File → Publish As → RolaWorks → SPOOKSIDE → overwrite each place. All five carry the same build. Publish them together when the schema changes.


## Git

- LATEST COMMIT: see `git log -1` on `integration/full-production`.
- PUSHED: yes (no force push).
- WORKTREE: clean except the untracked `user references (must look)/` (kept on purpose).
