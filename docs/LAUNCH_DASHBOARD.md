# SPOOKSIDE launch dashboard

The canonical launch status, kept by the lead. **DONE** needs evidence (spec, Studio or live run). **NEEDS TEST** = built and spec-covered, not yet seen running where it matters. **BLOCKED** = waits on the owner.

Last updated: 2026-10-19 (overnight launch-candidate run: mobile P1s fixed and deployed, music package rendered and wired, launch candidate lc-2026-10-19 frozen).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| MOBILE MOVEMENT (P1) | DONE (Studio phone emulation, DEV + production builds) | Root cause: every Kit modal set `GuiService.TouchControlsEnabled = false`; a body respawned while it was off (Match late-dress respawn under the Custom lobby, Hub/Yard lock respawn under Monster Select) came back with a thumbstick that shows but never moves it. Desktop unaffected (keyboard). Fix 6c7b33d: menus hide only the TouchGui layer, the controller stays enabled. Reproduced (MoveDirection 0) and verified fixed: production-test respawn under Select; published DEV Hub Casual round 1 and round 2 (lock respawn, drag moves); published production Yard (lock respawn, drag moves). Evidence `docs/testing/evidence/launch/DEV_Hub_Phone_Casual_MovesAfterLockRespawn.jpg`. Not run on a physical phone. |
| PHONE STARTER PICK (P1) | DONE (production Yard, phone emulation) | The Yard's "Choose your monster" sheet sat below a 381 px phone screen (entrance tween restored a stale rest pose), so a phone player could never confirm a starter or the Level 2/3 picks. Fix dc5b37a: `Kit.layout` settles running entrances before each re-layout (all screens). Verified on the published production Yard: sheet centred, START WITH … on screen, starter unlocked. |
| FIRST KNOCK (phone) | DONE (Studio, DEV First Knock, phone emulation, lc-2026-10-19.2) | Driven end to end on the published DEV place: knock, dash gate, grab, quick and heavy throws, Lit Fuse burst, Monster Hall → "START WITH GHOST?" fully on screen (evidence `docs/testing/evidence/launch/DEV_FirstKnock_Phone_StarterConfirm.jpg`) → Ghost worn, thumbstick moves → attack lesson → final bell → reward (+Coins, YOUR FIRST MONSTER, ON TO TOWN) → town gate (the transfer itself cannot run in Studio: "try again" there is expected). |
| PHONE SCREEN SWEEP | DONE (DEV Hub, iPhone 17 Pro emulation) | Every visible control is on screen or inside a scrolling frame: Hub, Locker (roster swipe + body scroll), Shop Featured/Monsters/Coins, Mastery, Profile, Settings (Music slider present), Rewards, Custom panel, mode card, Monster Select, Yard ticket ("Starts solo in 0:17"). P2: the shop's monster tag rail can open scrolled so the selected tag is off the left edge (swipeable). |
| PLAYER FLOW | DONE (Studio, DEV Hub) | Inactive-input contract and nav layer (earlier). Tonight on the phone: PLAY → mode card → Casual → Select → READY → Keep → results → social Hub, no auto-queue, twice. |
| SOLO ROUNDS | DONE (specs + Studio) | 20 s solo start, practice round pays nothing (Yard onboarding XP only). Production Yard ticket copy verified. |
| TEN MONSTERS | DONE (Studio, current build) | Own ability sounds now exist for Vampire, Mummy, Patchwork, Scarecrow, Gargoyle (dive + landing) and Slime (`assets/audio/sfx/abilities/`, silent until uploaded; the Vampire keeps the Werewolf rush until then). 2026-10-19 ability probe on the 85ee28e build: all ten fire; Pounce/Hex Gust/Rattle/Static Slam/Stone Drop hit and displace; Tangle Wrap ×0.65, Sludge ×0.8, Crow Scatter ×0.75; Phase Glide and Bat Burst move only. Ten default skin templates + two Vampire skins mounted. P2: Werewolf/Witch/Ghost/Skeleton have no Select/Ready/Top Keepers clips (idle fallback). |
| LOCKER | DONE (Studio) | All ten on one roster, phone swipe strip, hero, EQUIP / VIEW IN SHOP. |
| MONSTER SELECT | DONE (Studio) | V2 hero picker, phone layout verified tonight. |
| SHOP | DONE (Studio, DEV Hub; phone purchase 2026-10-19) | Phone (iPhone emulation, DEV Hub, lc-2026-10-19.2): MONSTERS → Vampire 600 → BUY → "Buy the Vampire?" confirm (shelf blocked) → unlock reveal → OWNED → EQUIP NOW → VIEW IN LOCKER; body becomes the Vampire, Coins 1,200 → 600. FEATURED rotates daily over real buyable content (6bd1dc1; DEV: "FEATURED TODAY" Gargoyle at Level 5, the Stash pack for a Level 1 profile). FEATURED · MONSTERS · COINS for a non-owner (SKINS · EMOTES · CRATES once Vampire cosmetics apply). Live Patchwork BUY proven earlier. Crates: PolicyService paid-random check fails closed, odds disclosed. |
| MUSIC | BUILT, UPLOAD BLOCKED | Original package (motif "The Curl", `docs/audio/MUSIC_DESIGN.md`, `docs/audio/MUSIC_PACKAGE.md`): 16 masters in `assets/audio/music/masters/` (Hub, Yard, Keep Normal/Hot, Shop, Monster Select, Ranked, Ready, Top Keepers, Finish, Practice, Level-up, Unlock, Mastery, Rank-up, Graduation), loudness on target, true peak ≤ -1 dBTP, seamless loops. One client owner `Presentation/Audio/MusicDirector` (state table in `docs/audio/AUDIO_RUNTIME.md`). Verified in Studio with the real masters (Studio-only `SS_LocalMusic` path): select bed → silence in the pre-live cinematic → Keep Hot → fade → practice sting; one loop at a time; respawn does not restart it. **Blocked:** the permission system refused the RolaWorks audio upload (classified as a real-world transaction). Everything stays silent (id 0) until uploaded. |
| ACCOUNT LEVEL / FIRST NIGHT / DAILIES / WEEKLIES | DONE (specs) | New use-your-ability quests (daily 15, weekly 60; server-counted ability fires, 72bf409). Balance flag: Level 10 at 39 matches (band 40–60). Persistence audit adds commit-before-ack for reward claims (797d570). First Night `launchAt` is a placeholder (2026-10-24) for the owner. |
| MASTERY | DONE (Studio UI) / NEEDS TEST (live) | Ten tracks, 100 candles; Mastery book verified on the phone. |
| RANKED | DONE (Studio 4 clients) / NEEDS TEST (4 real accounts) | Unlock stays Level 10 + tutorial + 10 Casual matches (launch decision 2026-10-19, DECISION_LOG). Rank-up sting wired (silent until uploaded). |
| CUSTOM | DONE (live one account) / NEEDS TEST (second account) | Both test accounts are Level 5. JOIN by code between two humans still untested. |
| PERSISTENCE / RECEIPTS | DONE (specs) | Overnight audit (8 new specs, 1492 total): migrations v1→v7 lossless, legacy owners, pending starter choice, newer-schema read-only, receipts exact-once, crate retry charges once, settlement after shutdown relays once. Live-only: real DataStore throttling, ProcessReceipt re-delivery timing. |
| CONFIG / DEV-PROD | DONE (audit) | Production place/product ids only from PlaceConfig/ProductIds keyed by GameId; every DEV gate closed in production; no temporary admin command left. |
| PRODUCTION | DONE | Universe 10771775715 PRIVATE. **Launch candidate `lc-2026-10-19.2` = 438af84** (supersedes lc-2026-10-19 = 4c1f481), published from built files to all five production places and all five DEV places (2026-10-19, ~02:45 CDT). Final phone smoke on the published production Hub: PLAY → solo ticket → Select → READY → Live, thumbstick moves. Scan of the published place: no temporary admin code. |
| PLACE NAMES | DONE (with one constraint) | First Knock, The Yard, Hub, Ranked & Custom match exactly. The start place stays "SPOOKSIDE": Creator Hub states that start places share the experience's name, so "SPOOKSIDE — Router" would rename the game. |
| CONTROLLER | NEEDS TEST (hardware) | Focus maps verified earlier; the Studio MCP sends gamepad codes as keyboard, so no emulated pad test. |
| OWNERSHIP | DONE (last audit) | No new runtime asset ids tonight (music not uploaded). |
| P0 | 0 known | |
| P1 | 0 known open | Fixed tonight: mobile movement after a respawn under a menu; phone starter pick unreachable. |
| P2 | see journal | Music/thumbnail/ability-sound uploads (owner); four starters lack Select/Ready/pose clips; shop tag rail scroll; Coins count refresh; no "use abilities" quest; art uploads (badges, retention, Coin-pack icons). |
| P3 | see journal | Pumpkin stem vs HUD plate; knockdown stand-up snap; ShopKit `Source` attribute stripped by the engine; four "???" teaser rows left in MonsterCatalog (filtered everywhere); stale "Night Fare" comment in Eligibility. |

**Owner actions (one each):**
1. **Upload the music and ability sounds under RolaWorks:** Studio (any production place) → Window → Asset Manager → Import (Audio filter) → select the 16 files in `assets/audio/music/masters/` and the 7 in `assets/audio/sfx/abilities/` → Import. Then put the 23 ids in a map `{ "ids": { "SS_Hub_Theme": … } }` and run `node tools/audio/apply-uploads.mjs <map.json>`, rebuild and publish (or ask Claude to).
2. **Art to upload (RolaWorks, then paste ids):** 18 rank badges `art/launch/ranked/v2/badges/128/` → `UX/RankedView.BADGES`; 6 progression icons `art/launch/progression/128/` → `UX/RetentionView.ART`; 5 retention cards → `RetentionView.CARDS`; 5 Coin-pack icons → `UX/ShopArt`; six thumbnails from `art/launch/` on the start place.
3. Human checks: a real phone, a real gamepad, a second account for Custom JOIN, four accounts for live Ranked, one Robux test purchase.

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
