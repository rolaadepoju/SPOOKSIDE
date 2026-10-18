# SPOOKSIDE launch dashboard

The canonical launch status. Updated by the lead as lanes land. Statuses are **DONE**, **NEEDS TEST**, **BLOCKED** or **NOT IMPLEMENTED**. "DONE" needs evidence (spec, Studio or live run), named in the row.

Last updated: 2026-10-18 (launch run, first pass).

## Board

| Area | Status | Evidence / what is left |
|---|---|---|
| TEN MONSTERS | NOT IMPLEMENTED (in progress, lane A) | Ghost, Werewolf, Witch, Skeleton live. Vampire and the five new monsters are uploaded under RolaWorks and wired only behind dev-test gates. Static Slam, Crow Scatter, Stone Drop and Sludge Slide had animation previews only; the kits were design-locked 2026-10-18 and are being implemented server-side. |
| RANKED | NOT IMPLEMENTED (in progress, lane B) | Backend existed (MemoryStore queue, reserved Match, RP model) but no client queue UI, an empty season list and the wrong ladder. Being rebuilt to the owner's spec: Bronze I to Diamond III, Haunted, Crowned; 5 placements; pairwise Elo. |
| CUSTOM | NOT IMPLEMENTED (in progress, lane C) | Backend existed (codes, registry, reserved server, anti-farm in ProgressionPolicy). It had no client UI and no host start. |
| ACCOUNT LEVEL | NEEDS TEST (lane D extending) | The level curve exists (Progression, AccountProgression, cap 200). No level milestone rewards yet. |
| MASTERY | NEEDS TEST | Wired into settlement, HUD and Shrine; Studio-verified for the Vampire loop (2026-10-16). Claims need `launchStore`. |
| DAILIES | NOT IMPLEMENTED (lane D) | ChallengeService is built but the flag is off and there is no UI. |
| WEEKLIES | NOT IMPLEMENTED (lane D) | Same as dailies. |
| FIRST KEEP / FIRST TOP FINISH OF THE DAY | NOT IMPLEMENTED (lane D) | Nothing existed. |
| SHOP | NEEDS TEST (lane E) | Shop V2 (Coins, Monsters, Skins, Emotes, Crates) is Studio-verified in private dev, behind flags that are off. |
| MONETIZATION | NEEDS TEST (lane E) | The 5 production Coin products exist (below). Receipt hardening is specced and Studio-verified (16/16 grants, rejoin persisted) in private dev. Product ids per environment are being wired. |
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
