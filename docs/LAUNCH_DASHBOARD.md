# SPOOKSIDE launch dashboard

The canonical launch status. Updated by the lead as lanes land. Statuses are **DONE**, **NEEDS TEST**, **BLOCKED** or **NOT IMPLEMENTED**. "DONE" needs evidence (spec, Studio or live run), named in the row.

Last updated: 2026-10-18 (launch run, first pass).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| TEN MONSTERS | NEEDS TEST (live) | Lane A merged (local): all ten are `live` in the default build, 12 skin templates mounted, 600 Coins each after Level 5. Studio Play (2026-10-18, launch-candidate build), real input through ReadyUp and the Ability action: Tangle Wrap 0.25 s windup / 8 s cooldown; Static Slam 0.47 s windup at ×0.3 walk, rings 7/3, 9 s; Crow Scatter 0.31 s windup, zone 14 studs out after 0.35 s, 2.5 s, 9 s; Stone Drop 0.25 s windup, rise ≈11.9, dive at +0.67 s, lands at 0.9 s, 8 s from landing. Hits on other players are not tested (one client). No sounds for the four new abilities. |
| RANKED | NEEDS TEST (live) | Lane B merged (local): ladder Bronze I…Diamond III, Haunted, Crowned (50-point divisions, 1000 = Gold I); 5 placements (K 64, then 32); pairwise Elo normalised by lobby size; abandon = last; under 4 players = unrated; season S1 "Haunted Harvest"; queue forms 16 at once, 8+ after 20 s, 4+ after 50 s. Studio: the Hub Ranked tab shows UNRANKED, 0/5 placements, the season, and the lock checklist. Queue → reserved Match → rating needs the live private universe. |
| CUSTOM | NEEDS TEST (live) | Lane C merged and pushed (a82826b): 6-character codes (no 0/O/1/I/L), CREATE/JOIN, a lobby on the reserved Match server, host START and settings, host migration, anti-farm through ProgressionPolicy. Studio: the panel opens and the player-limit stepper works. CREATE/JOIN/START need the live universe. |
| ACCOUNT LEVEL | NEEDS TEST (live) | Lane D merged (local): curve unchanged, cap 999, milestones at L2–5, 7, 10, 15, 20, 25, 30, 40 and 50 (Coins and text titles). Sim: Level 5 after 11 matches (about 64 min). Studio: Level/XP bar and next reward render. |
| MASTERY | NEEDS TEST | Wired into settlement, HUD and Shrine; Studio-verified for the Vampire loop (2026-10-16). Claims need `launchStore` (lane E, held). |
| DAILIES | NEEDS TEST (live) | 3 per UTC day, flag ON (local). Studio: rows and progress render; the daily login CLAIM credited 50 Coins. |
| WEEKLIES | NEEDS TEST (live) | 3 per week, Monday 00:00 UTC (the countdown read 5 h 11 min on Sunday evening). |
| FIRST KEEP / FIRST TOP FINISH OF THE DAY | NEEDS TEST (live) | 15 Coins + 50 XP and 10 Coins + 30 XP, once per UTC day, paid in settlement (exactly once). Schema v5. |
| SHOP | BLOCKED (owner approval) | Lane E is on branch `worktree-agent-ae1b3bbfda552fcde`, not merged. The permission system refused the merge as a real-money change (it turns Coin receipts on). |
| MONETIZATION | BLOCKED (owner approval) | Lane E: product ids per universe (`Economy/ProductIds`, production ids filled), BEST VALUE on Vault and ROSTER VALUE on Haul (computed), no MOST POPULAR (no data), no fake discounts (static check), crate odds-change guard, no Founder offer (no exclusive content, `docs/design/FOUNDER_OFFER_DECISION.md`). |
| PRODUCTION UNIVERSE | DONE | "SPOOKSIDE", universe **10771775715**, RolaWorks, **PRIVATE**. Five places are named and in PlaceConfig (78171da). |
| YARD | NEEDS TEST | Studio-verified 2026-10-15. Production smoke not yet run. |
| HUB | NEEDS TEST | Live in private dev (Router → Hub). Production not yet reached (a fresh production account first passes First Knock and the Yard). |
| MATCH | NEEDS TEST | The production Match place is deployed and Crooked Suburb is live in the catalog. A reserved-server flow has not run in production yet. |
| PERSISTENCE | NEEDS TEST | Real-service persistence verified in private dev (scope "dev"). Production uses the default scope; its first profile was created on 2026-10-18. |
| MOBILE | NEEDS TEST | Emulator passes on the Shop and HUD earlier. No full core-flow pass yet. |
| CONTROLLER | NEEDS TEST | The PS5 emulation showed the prompt bar. Full navigation not hand-verified. |
| OWNERSHIP | NEEDS TEST | 293/293 shipped ids were RolaWorks on 2026-10-16. The five new monsters' ids were checked 2026-10-17. Re-audit after lanes A and E. |
| PRIVATE DEPLOY | DONE (first deploy) | 2026-10-18: all five production places published from `build-dev-places --env production` at runtime 78171da. Live: a fresh account went Router → The First Knock (`docs/testing/evidence/production/Prod_Router_to_FirstKnock_FreshProfile.jpg`). |
| P0 | 0 known | |
| P1 | 4 open | (1) six monsters not obtainable; (2) no Ranked queue UI or ladder; (3) no Custom UI; (4) retention (dailies, weeklies, first-of-day) off. All are in progress. |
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
