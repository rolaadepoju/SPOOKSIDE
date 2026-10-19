# SPOOKSIDE launch dashboard

The canonical launch status, kept by the lead. **DONE** needs evidence (spec, Studio or live run). **NEEDS TEST** = built and spec-covered, not yet seen running where it matters. **BLOCKED** = waits on the owner.

Last updated: 2026-10-18 (final launch run: wave 1 merged, DEV deployed and Studio-verified).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| PLAYER FLOW | DONE (Studio, DEV Hub) | Inactive-input contract (4f558b5) + nav layer (139b03f). Studio Play on the published DEV Hub: clicks on hidden PLAY under the shop do nothing (Press inert, CasualState stays social); a click mid-close lands only after the shop is gone (timed probe); tabs switch books; PLAY beside a book closes it and opens the mode card; CASUAL → Monster Select → READY → Keep → results (No haul for AFK) → social Hub, no auto-queue. |
| SOLO ROUNDS | DONE (specs + Studio, DEV Yard) | Owner rule: a lone Casual player starts after 20 s; a round rewards only with 2 ACTIVE finishers (late/idle alts never count); practice grants nothing except Yard onboarding XP (below Level 5, Account XP only, capped at graduation; milestone Coins wait for a rewarded round). SoloRounds.spec (11). Studio on the published DEV Yard: fresh Level 1, solo round → "Practice round · Yard practice: XP toward graduation only", +200 Account XP, 0 Coins, no Mastery, no stats (evidence `docs/testing/evidence/launch/Yard_Solo_PracticeRound_OnboardingXP.jpg`). The 20 s wait itself is spec-only (DEV declares a 1-player test minimum). |
| TEN MONSTERS | DONE (Studio) | All ten live and selectable. 2026-10-18 Studio probe (`dev/production-test/server/AbilityHitProbe`, real simulation vs dummies): Pounce, Hex Gust, Rattle, Static Slam, Stone Drop hit and displace; Tangle Wrap slows to 10.4 (base 16); Crow Scatter ×0.75 in its zone; Sludge Slide puddles ×0.8, no push (by spec); Phase/Bat Burst move only. Open (P2): no sounds for the four new abilities; Werewolf/Witch/Ghost/Skeleton have no Select/Ready/pose clips (idle only). |
| LOCKER | DONE (Studio, DEV Hub) | All ten 5 + 5 at the top of a taller book (1549539), hero below, EQUIP/EQUIPPED, locked = 600 Coins + VIEW IN SHOP (opens the shop on that monster; hover no longer moves focus). Phone: one swipe strip reaching Gargoyle. |
| MONSTER SELECT | DONE (Studio) | V2 hero picker. Studio Play 2026-10-18 (evidence `docs/testing/evidence/launch/SelectV2_*.jpg`): 5+5 roster, hover = preview (Mummy: Tangle Wrap, 600 Coins, "Unlock in the Shop at the Hub"), click = select (no auto-ready), READY stamps hero/card/button. Fixed live: a relayout crash that hid the roster (e16553e). |
| SHOP | DONE (Studio, DEV Hub) | SHOP tab opens the 3D shop. FEATURED · MONSTERS · COINS for a non-owner; SKINS · EMOTES · CRATES appear once the Vampire is owned. Vampire BUY → confirm (blocks the shelf under it) → unlock reveal → OWNED → EQUIP NOW (Hub body becomes the Vampire) → VIEW IN LOCKER; Coins 2,000 → 1,400. Fixed live: the confirm card could not be pressed (nested modal made inert, 1549539). |
| COSMETICS | NEEDS TEST | Real: Velvet Moth (Coins), Curtain Call (premium, R$149), Cape Flourish (emote). Everything else PLANNED and hidden. No paid supporter bundle: one premium item is not enough honest content. |
| ACCOUNT LEVEL | DONE (specs) | Anti-farm pinned (AFK and Custom earn nothing), curve in config, milestones Coins + text titles. Pace: Level 5 at about match 17 for a mid finisher (owner may retune). |
| MASTERY | NEEDS TEST (live) | New MASTERY tab/book (all ten, candle progress). Earlier Studio loop verified for the Vampire. |
| FIRST NIGHT | DONE (specs) | `Meta/FirstNight`: Level 2 before `launchAt` + 60 days (launchAt 2026-10-24 00:00 UTC, OWNER sets the real moment). Entitlement `founder:first_night`, never sold. |
| DAILIES / WEEKLIES | DONE (specs) | 3 + 3, UTC resets, persisted, Custom gives none, no paid-monster quests. Gap (P2): no "use abilities" quest type (no ability counter in match results). |
| RANKED | DONE (Studio 4 clients) / NEEDS TEST (live 4 accounts) | Canonical ladder Bronze III … Diamond I, Master 1450, Nightmare 1550, Spookside Legend 1700 (schema v7 renames stored ranks). 2026-10-18 Studio Server & Clients, 4 players, DEV `DevMatchType = "Ranked"` (season S1): one active carrier (score 18.1) placed 1st → **+32**, Placement 1/5, UNRANKED shown until 5; the 4th (passive) **−32**; `ranked_rating_change` ×4, settled exactly once each. Live solo flow (queue → reserved Match → results → Hub) proven earlier. Not run: 4 real accounts through the live queue. |
| CUSTOM | BLOCKED (2nd account) | Live one-account flow proven. Second account rich30005 (241837650) raised to Level 5 in production 2026-10-18, so it can reach the Hub; immaNickuh raised to Level 5 too and verified live in the production Hub (Custom panel opens). JOIN by code between the two not tested yet. |
| MONETIZATION | DONE (config) / BLOCKED (test purchase) | Coin packs in both universes. Curtain Call R$149 (owner-approved): DEV 3719781743, production 3719782134, wired (c8b753c). Studio DEV Hub: SKINS shows Velvet Moth (COINS, 300) and Curtain Call (PREMIUM, 149 Robux, live BUY) with skin previews. Pressing through Roblox's test-purchase prompt was refused by the permission system (real-money category); receipt grant is spec-covered (ShopLaunch.spec). |
| RECEIPTS | DONE (specs + earlier Studio) | Exact-once, save before grant, retry, rejoin persistence; premium path specced (ShopLaunch.spec). |
| PRODUCTION | DONE (smoke) | Universe 10771775715 PRIVATE, five named places, republished 2026-10-18 with the solo-round build (d7de6f9). Live smoke: start place → The Yard (persisted Level 1 / 150 Coins), PLAY alone → "YOU'RE IN · Starting in 0:17" → solo start after the wait → Monster Select V2 → READY → Keep (3:56) → results (a passive solo round: "No haul this time", BACK TO THE YARD / PLAY NEXT, no auto-queue) → Yard, Coins unchanged. The active-player onboarding XP path is verified in Studio on DEV (same code). Game icon live; thumbnails not uploaded. |
| MOBILE | DONE (emulation) / NEEDS TEST (device) | iPhone 17 Pro emulation on the DEV Hub: Hub nav, Locker strip swipe, Shop shelves and ticket, mode card, Monster Select strip + READY. Fixed: phone Monster Select lost its roster and ability card (682023a). Not on a real phone. |
| CONTROLLER | NEEDS TEST (hardware) | Focus maps updated (HUB-01, HUB-MODE, roster wrap). No physical gamepad. |
| OWNERSHIP | DONE (last audit) | 472/472 RolaWorks. No new runtime asset ids this run (art keys are TEMP id 0). |
| PRIVATE DEPLOY | DONE | DEV and production: all five places on the solo-round build (d7de6f9), both universes PRIVATE. The shorter solo ticket copy (next commit) ships with the next deploy. |
| P0 | 0 known | |
| P1 | 0 known open | Fixed and verified in Studio this run: ghost PLAY, Shop reach, roster paging, Select roster crash, unpressable shop confirm, Locker roster below the fold, dead tabs beside books, phone Select roster. Open proofs (not known bugs): rated Ranked 4+, Custom second account. |
| P2 | see journal | Ability sounds (4); starter monsters lack Select/Ready/pose clips; new five lack name lettering art; the shop Coins count only refreshes on reopen; no "use abilities" quest; art uploads pending (badges, retention, Coin-pack icons); thumbnails not uploaded. |
| P3 | see journal | Pumpkin stem vs HUD plate; knockdown stand-up snap; "First Haunt" Yard copy in several screens. |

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
