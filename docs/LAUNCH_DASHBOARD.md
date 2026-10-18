# SPOOKSIDE launch dashboard

The canonical launch status. Updated by the lead as lanes land. Statuses are **DONE**, **NEEDS TEST**, **BLOCKED** or **NOT IMPLEMENTED**. "DONE" needs evidence (spec, Studio or live run), named in the row.

Last updated: 2026-10-18 (launch run, first pass).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| TEN MONSTERS | NEEDS TEST (live) | Lane A merged (local): all ten are `live` in the default build, 12 skin templates mounted, 600 Coins each after Level 5. Studio Play (2026-10-18, launch-candidate build), real input through ReadyUp and the Ability action: Tangle Wrap 0.25 s windup / 8 s cooldown; Static Slam 0.47 s windup at ×0.3 walk, rings 7/3, 9 s; Crow Scatter 0.31 s windup, zone 14 studs out after 0.35 s, 2.5 s, 9 s; Stone Drop 0.25 s windup, rise ≈11.9, dive at +0.67 s, lands at 0.9 s, 8 s from landing. Hits on other players are not tested (one client). No sounds for the four new abilities. |
| RANKED | DONE except rated play (live, private DEV) | Live 2026-10-18, one account (DEV-only devRankedMinPlayers 1 + /spk test-ranked-ready): QUEUE → In queue → solo lobby → teleport → Monster Select → Keep → results "UNRANKED ±0, Not rated: fewer than 4 players" → Hub, placements 0/5. Fixed live: MemoryStore SetAsync false-on-create read as failure (SERVICE_UNAVAILABLE). Rated play (4+ players, rating change, placements, promotion) is covered by specs only. Open: black humanoid after BACK TO SPOOKSIDE (investigating). |
| CUSTOM | DONE (live, private DEV) | 2026-10-18 live, one account: Hub CUSTOM → CREATE → teleport to a reserved Match server → lobby (code, host, settings) → START → Monster Select → Keep (Standard 4:00) → results "No haul" → auto-return to the Hub; Coins unchanged (anti-farm). Fixed live: the lobby left the cursor locked (now a modal), the docked chat took the CREATE click (books hide chat), and the results slip waited forever (Customs resolve at once). JOIN with a second account is not tested (one account). |
| ACCOUNT LEVEL | NEEDS TEST (live) | Lane D merged (local): curve unchanged, cap 999, milestones at L2–5, 7, 10, 15, 20, 25, 30, 40 and 50 (Coins and text titles). Sim: Level 5 after 11 matches (about 64 min). Studio: Level/XP bar and next reward render. |
| MASTERY | NEEDS TEST | Wired into settlement, HUD and Shrine; Studio-verified for the Vampire loop (2026-10-16). Claims need `launchStore` (lane E, held). |
| DAILIES | NEEDS TEST (live) | 3 per UTC day, flag ON (local). Studio: rows and progress render; the daily login CLAIM credited 50 Coins. |
| WEEKLIES | NEEDS TEST (live) | 3 per week, Monday 00:00 UTC (the countdown read 5 h 11 min on Sunday evening). |
| FIRST KEEP / FIRST TOP FINISH OF THE DAY | NEEDS TEST (live) | 15 Coins + 50 XP and 10 Coins + 30 XP, once per UTC day, paid in settlement (exactly once). Schema v5. |
| SHOP | NEEDS TEST (live) | Lane E merged (owner-approved). Live DEV: the shop opens, FEATURED shows a pack. Fixed live: the player list swallowed the close seal (hidden while open). The MONSTERS shelf is new (7fdf3b7): before it, NO client sent `store.buyMonster`, so monsters 5–10 could not be bought anywhere (P1, fixed, not yet live-verified). |
| MONETIZATION | NEEDS TEST (live) | Receipts ON in both private universes (live log: "ProcessReceipt live (5 Coin packs)"). Production products: 5 ids, fixed price. Labels computed: BEST VALUE Vault, ROSTER VALUE Haul. No real-Robux purchase made; Studio test purchases remain the receipt test (16/16 earlier). |
| PRODUCTION UNIVERSE | DONE | "SPOOKSIDE", universe **10771775715**, RolaWorks, **PRIVATE**. Five places are named and in PlaceConfig (78171da). |
| YARD | NEEDS TEST | Studio-verified 2026-10-15. Production smoke not yet run. |
| HUB | NEEDS TEST | Live in private dev (Router → Hub). Production not yet reached (a fresh production account first passes First Knock and the Yard). |
| MATCH | NEEDS TEST | The production Match place is deployed and Crooked Suburb is live in the catalog. A reserved-server flow has not run in production yet. |
| PERSISTENCE | NEEDS TEST | Real-service persistence verified in private dev (scope "dev"). Production uses the default scope; its first profile was created on 2026-10-18. |
| MOBILE | NEEDS TEST (device) | Studio iPhone 17 Pro emulation (DEV Hub, 2026-10-18): Hub corner, Settings/Custom seals, tabs, PLAY ticket and Jump fit; the Custom book fits (body scrolls to CREATE); PLAY → Monster Select → READY; the match HUD shows score/timer and the touch Pounce/Dash/Grab buttons, and Pounce fires from touch. On-screen keyboard code entry and a real phone are not tested. |
| CONTROLLER | NEEDS TEST (hardware) | Focus maps exist (HUB-01, panels, Custom lobby START/LEAVE focus); the console emulation shows the prompt bar. Full navigation needs a physical gamepad (none here). |
| OWNERSHIP | DONE | `collect-asset-ids` + Studio GetProductInfo: 472/472 asset ids in the production build and manifests are RolaWorks (446344096). Re-run after lanes A–E merged (9437fe6): no new ids. |
| PRIVATE DEPLOY | DONE | Production: all five places at fb80479 (2026-10-18, schema v6). DEV: all five at f131466, then Hub + Match at 7fdf3b7. Production smoke: Router → First Knock on a fresh profile with knock, dash, grab and toss working. |
| P0 | 0 known | |
| P1 | see list | Fixed this run: monsters unbuyable (shelf); Ranked queue SERVICE_UNAVAILABLE (MemoryStore SetAsync false = created, not failure); Custom lobby cursor lock; shop close blocked by the player list; Custom results stuck. Open: none known; Ranked rated play (4+ players) untested. |
| P2 | see journal | The knockdown get-up seam, the Mummy texture read, Patchwork's CarryRun arm and the Slime fold edge. |
| P3 | see journal | The pumpkin stem touching the HUD plate. |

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

## Decisions taken in this run

- **Ranked ladder:** the owner's launch command is canonical: Bronze I–III, Silver, Gold, Platinum, Diamond (I–III each, I lowest), then Haunted, then Crowned; Unranked before 5 placements. The cloud art README (5f49461) describes a different "v2" ladder (Master, Nightmare, Spookside Legend). **The art does not match the backend yet**; badge ids stay on a text fallback until the art matches.
- **Kit lock:** Static Slam, Crow Scatter, Stone Drop and Sludge Slide are locked at the LAUNCH_ROSTER_KIT_MATRIX §3.3–3.6 values. Tangle Wrap stays as implemented.
- **Crooked Suburb is live** in MapCatalog (the only launch map). Capture and Hoard stay off through their mode flags.

## Lanes

| Lane | Scope | State |
|---|---|---|
| A | Ten-monster runtime and four abilities | running |
| B | Ranked: ladder, placements, rating, queue, UI | running |
| C | Custom: codes, lobby, host start, UI | running |
| D | Account level, milestones, daily/weekly, first-of-day | running |
| E | Monetization: product ids per environment, store on, labels, crate policy | running |
| F | Production universe and deploy | lead (first deploy done) |
| G | QA: multiplayer, devices, persistence | lead, after merges |

## Git

- LATEST COMMIT: see `git log -1` on `integration/full-production`.
- PUSHED: yes (no force push).
- WORKTREE: clean except the untracked `user references (must look)/` (kept on purpose).
