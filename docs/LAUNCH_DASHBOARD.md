# SPOOKSIDE launch dashboard

The canonical launch status, kept by the lead. **DONE** needs evidence (spec, Studio or live run). **NEEDS TEST** = built and spec-covered, not yet seen running where it matters. **BLOCKED** = waits on the owner.

Last updated: 2026-10-18 (final launch run, wave 1 merged).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| PLAYER FLOW | NEEDS TEST (Studio/live) | Ghost PLAY fixed at the root (4f558b5): an inactive-input contract (`UX/InputOwnership`, `Ink/InputGate`) makes everything under a modal, hidden or mid-close inert (Interactable/Selectable off, Active scrims, every press through `Controls.onActivated`, static rule 20). Specs: hidden PLAY, closed Shop/Locker/Select, modal blocking, focus. Not yet clicked through in a live Hub (needs a DEV deploy). |
| TEN MONSTERS | DONE (Studio) | All ten live and selectable. 2026-10-18 Studio probe (`dev/production-test/server/AbilityHitProbe`, real simulation vs dummies): Pounce, Hex Gust, Rattle, Static Slam, Stone Drop hit and displace; Tangle Wrap slows to 10.4 (base 16); Crow Scatter ×0.75 in its zone; Sludge Slide puddles ×0.8, no push (by spec); Phase/Bat Burst move only. Open (P2): no sounds for the four new abilities; Werewolf/Witch/Ghost/Skeleton have no Select/Ready/pose clips (idle only). |
| LOCKER | NEEDS TEST (live) | `Hub/LockerBook` (66b798d): all ten on one roster (5+5 / touch strip), 3D hero, EQUIP, wardrobe slots from `store.catalog`, VIEW IN SHOP. Hub-only, so unseen until a DEV deploy. |
| MONSTER SELECT | DONE (Studio) | V2 hero picker. Studio Play 2026-10-18 (evidence `docs/testing/evidence/launch/SelectV2_*.jpg`): 5+5 roster, hover = preview (Mummy: Tangle Wrap, 600 Coins, "Unlock in the Shop at the Hub"), click = select (no auto-ready), READY stamps hero/card/button. Fixed live: a relayout crash that hid the roster (e16553e). |
| SHOP | NEEDS TEST (live) | First-class SHOP tab (Hub nav LOCKER · SHOP · MASTERY · PROFILE, PLAY = ticket + mode card). Shelves FEATURED · MONSTERS · SKINS · EMOTES · CRATES · COINS shown; ANIMATIONS/POSES and BUNDLES hidden (no real content). Confirm card is a blocking modal; PURCHASE → reveal → OWNED → EQUIP NOW. Earlier live: Patchwork 600-Coin BUY. |
| COSMETICS | NEEDS TEST | Real: Velvet Moth (Coins), Curtain Call (premium, R$149), Cape Flourish (emote). Everything else PLANNED and hidden. No paid supporter bundle: one premium item is not enough honest content. |
| ACCOUNT LEVEL | DONE (specs) | Anti-farm pinned (AFK and Custom earn nothing), curve in config, milestones Coins + text titles. Pace: Level 5 at about match 17 for a mid finisher (owner may retune). |
| MASTERY | NEEDS TEST (live) | New MASTERY tab/book (all ten, candle progress). Earlier Studio loop verified for the Vampire. |
| FIRST NIGHT | DONE (specs) | `Meta/FirstNight`: Level 2 before `launchAt` + 60 days (launchAt 2026-10-24 00:00 UTC, OWNER sets the real moment). Entitlement `founder:first_night`, never sold. |
| DAILIES / WEEKLIES | DONE (specs) | 3 + 3, UTC resets, persisted, Custom gives none, no paid-monster quests. Gap (P2): no "use abilities" quest type (no ability counter in match results). |
| RANKED | BLOCKED (rated proof) | Canonical ladder Bronze III … Diamond I, Master 1450, Nightmare 1550, Spookside Legend 1700; schema v7 renames stored rank names. Live solo flow proven earlier. Rated 4+ play: DEV `DevMatchType = "Ranked"` local override ready for Studio multi-client, but starting a 4-client Studio test needs desktop control of Studio (declined this run). |
| CUSTOM | BLOCKED (2nd account) | Live one-account flow proven. JOIN by code from a second account not tested (one account). |
| MONETIZATION | BLOCKED (owner) | Coin packs live in both private universes. Curtain Call Developer Products created (R$149, Managed Pricing off): DEV 3719781743, production 3719782134. Wiring them into `Economy/ProductIds` was refused by the permission system as a real-money change: needs the owner's explicit go-ahead. |
| RECEIPTS | DONE (specs + earlier Studio) | Exact-once, save before grant, retry, rejoin persistence; premium path specced (ShopLaunch.spec). |
| PRODUCTION | NEEDS DEPLOY | Universe 10771775715 PRIVATE, five named places. Game icon uploaded 2026-10-18 (in moderation). Thumbnails: Creator Hub upload did not take (retry). Ranked thumbnail held. |
| MOBILE | NEEDS TEST | Layout specs on every device; earlier phone emulation of the old Hub. New screens not emulated yet (needs Studio device emulator). |
| CONTROLLER | NEEDS TEST (hardware) | Focus maps updated (HUB-01, HUB-MODE, roster wrap). No physical gamepad. |
| OWNERSHIP | DONE (last audit) | 472/472 RolaWorks. No new runtime asset ids this run (art keys are TEMP id 0). |
| PRIVATE DEPLOY | BLOCKED (owner) | Last deploy: production at 8dd9013, Hub at 99977eb. Wave 1 is not deployed: publishing needs Studio's Publish As (desktop control of Studio declined this run). |
| P0 | 0 known | |
| P1 | 0 known open in code | Fixed this run: ghost PLAY, Shop reachability, roster paging, Monster Select roster crash. Unverified live until a deploy. |
| P2 | see journal | Ability sounds (4), starter-monster Select/Ready clips, Mummy name lettering art, "use abilities" quest, client UI not type-checked (worker running). |
| P3 | see journal | Pumpkin stem vs HUD plate; knockdown stand-up snap. |

**Art to upload (RolaWorks, then paste ids):** 18 rank badges `art/launch/ranked/v2/badges/128/` → `UX/RankedView.BADGES`; 6 progression icons `art/launch/progression/128/` → `UX/RetentionView.ART`; 5 retention cards `art/launch/retention/cards/*_600.png` → `RetentionView.CARDS`; 5 Coin-pack icons `art/launch/monetization/coin_packs/icons/` → `UX/ShopArt`.

## Production experience

| Role | Place name | Place id |
|---|---|---|
| Router (start) | SPOOKSIDE | 101237011794976 |
| Tutorial | SPOOKSIDE — First Knock (server size 1) | 104134382392644 |
| Beginner | SPOOKSIDE — The Yard | 128043530827058 |
| Hub | SPOOKSIDE — Hub | 138850929679441 |
| Match | SPOOKSIDE — Ranked & Custom | 88170098465064 |

- The start place shares the experience name, so it stays "SPOOKSIDE". Renaming it would rename the game.
- Created from Studio (Publish As, Creator RolaWorks). Publishing granted RolaWorks asset-use permission to the new experience, and Studio then reopened the start place as a collaborative session.
- **Coin Developer Products (production, fixed price, Managed Pricing off, no icon yet):** Pocket of Coins 3719636832 (R$49, 300), Pouch of Coins 3719637086 (R$99, 650), Stash of Coins 3719637302 (R$249, 1,750), Haul of Coins 3719637499 (R$499, 3,750), Vault of Coins 3719637643 (R$999, 8,000). No Robux spent.
- Deploy: `node tools/roblox/build-dev-places.mjs --env production`, then Studio → File → Publish As → RolaWorks → SPOOKSIDE → overwrite each place. All five carry the same build. Publish them together when the schema changes.


## Git

- LATEST COMMIT: see `git log -1` on `integration/full-production`.
- PUSHED: yes (no force push).
- WORKTREE: clean except the untracked `user references (must look)/` (kept on purpose).
