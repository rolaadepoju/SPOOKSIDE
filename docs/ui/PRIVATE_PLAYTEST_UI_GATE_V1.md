# Private playtest UI gate V1

**WIP, NOT APPROVED.** What the UI needs for a **private closed playtest**: readable enough to test gameplay honestly, not finished. Private tests may run in waves; passing one wave does not move the game toward public release by itself ([PUBLIC_LAUNCH_UI_GATE_V1](PUBLIC_LAUNCH_UI_GATE_V1.md) is separate).

Allowed in private tests: WIP labels, tracked placeholder art, the DEV overlay ([DEV-01](previews/DEV-01.jpg)), limited polish.

| Item | Playtest blocker | Public launch blocker | Polish |
|---|---|---|---|
| Live own score + leader in the Keep HUD | **yes** (can't judge the mode without it) | yes | |
| Timer readable on a phone | **yes** | yes | |
| Objective state line (loose / carried by / you have it) | **yes** | yes | |
| Lit Fuse stage readable (world pumpkin + HUD stage) | **yes** (tests heat communication) | yes | |
| Touch buttons ≥ 44 pt, Dash-left vs right-arc layout switchable | **yes** (the playtest decides) | yes | |
| Controller: B is Back in menus and Dash in play; focus never lost | **yes** | yes | |
| Results show placement, score and granted rewards | **yes** | yes | |
| Errors say what happened in words (no silent bounce from PLAY) | **yes** | yes | |
| Settings apply (incl. Reduced Flash) | **yes** (photosensitive testers) | yes | |
| PLAY / Current Game shows the Hub game's real state | **yes** | yes | |
| Gate Ticket and paper/night materials | no (TEMP rectangles OK) | yes | |
| Doorway cards with approved portraits | no | yes | |
| Top 3 stage | no (a list is fine) | yes | |
| Mastery shelf, Locker, Profile, Challenges | no (if the systems aren't in the test) | yes, if shipped | |
| Motion (Ink Snap) | no | yes | |
| Hand-inked 9-slice edges | no | yes | yes |
| Marketplace art | no | only for launching products | |
| DEV overlay present and obviously non-production | **yes** (bug reports need build ids) | must be absent | |

Before each wave: run `FocusGraph` specs, check the phone frame at 640×360, confirm the DEV overlay is on, and list every placeholder in the wave's notes so testers don't report it.
