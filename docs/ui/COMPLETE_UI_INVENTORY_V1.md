# Complete UI inventory V1

**WIP, NOT APPROVED.** Every known screen, panel, HUD element, overlay, modal, card, toast, notification, confirmation, error, reward state, empty state and marketplace asset, with its launch category. There is **no public Early Access**: anything a public player can reach at launch is PRE-LAUNCH REQUIRED or ACTIVE P0.

Categories: **P0** active P0 (this pass) · **PRE** pre-launch required · **NEAR** post-launch / near term · **FUT** future · **CON** concept only. "Designed" = has a V1 mockup frame.

## Screens and HUD

| Item | Cat | Designed |
|---|---|---|
| Loading / profile ready | P0 | LD-01, LD-01b |
| First monster choice | P0 | FTUE-02 |
| Tutorial lesson prompt (ink note) | P0 | BEG-01 |
| Beginner HUD (+ Road to Spookside chip) | P0 | BEG-01 |
| Beginner post-match (next round starts itself) | P0 | no (uses results components) |
| Help / controls card | PRE | no |
| Level 5 graduation | P0 | GRAD-01 |
| Hub HUD + nav | P0 | HUB-01, M-HUB, CTRL-01 |
| Current Game slip + PLAY ticket (8 states) | P0 | CG-STATES |
| Monster select (loadout) + Ready | P0 | LS-01, LS-03, M-LS |
| Join-in-progress quick loadout (`JIP-01`) | P0 | no (LS-01 variant) |
| Match transition / intro / 3-2-1 / GO | P0 | no (stamps specified) |
| Keep HUD (normal, carrying, last 30 s, leader) | P0 | HUD-K ×3, M-HUD |
| Gameplay tips (`tip.*`) | P0 | toast style only |
| Ending stamp | P0 | PM-01 |
| Top 3 | P0 | PM-10 |
| Scoreboard (+ details) | P0 | PM-20 |
| Rewards results | P0 | PM-30, M-PM30 |
| Locker (Monsters, Skins) | PRE | LK-01 |
| Locker (Attacks, Titles, Stamps, Banners) | PRE | no (same book, other ribbons) |
| Monster Mastery page | PRE | MS-01 |
| Rewards / Challenges | PRE | RW-01 |
| Profile | PRE | PF-01 |
| Settings | P0 | ST-01, M-ST |
| Ranked locked / eligibility | P0 | RK-00 |
| Ranked queue, found, travel, results, promotion/demotion | NEAR (only if Ranked launches publicly) | spec only |
| Custom create/join/lobby | NEAR | runtime built on Ink primitives (no Figma frame yet): Hub/CustomPanel, Match/CustomLobbyScreen, see docs/modes/CUSTOM_MATCHES.md |
| Shop landing / shelf / catalog / detail / bundle | FUT | product card only |
| Battle Pass / seasonal track | CON | no (not designed by choice) |
| Party chip / party panel | NEAR | no |
| Map/mode select beyond Keep | FUT | no |

## Overlays, modals, confirmations

| Item | Cat | Designed |
|---|---|---|
| Connection lost (the one in-match modal) | P0 | ERR-01 |
| Save/profile failed (full screen) | P0 | ERR-02 |
| Read-only save banner | P0 | COMP-A, NOTIF |
| Saving / save paused / save failed banners | P0 | COMP-A, NOTIF |
| Match unavailable / admission closed | P0 | NOTIF |
| Teleport failure (Beginner/Ranked/Custom only) | PRE | copy only |
| Server unavailable / content unavailable / coming soon | PRE | NOTIF, overlays |
| Leave match? · Reset settings? · Leave Ranked queue? | PRE | NOTIF |
| Purchase confirmation / pending / success / failure | FUT | states in shop doc |
| Custom code invalid / full / closed | NEAR | copy in UX/CustomView |
| Ranked unavailable | NEAR | NOTIF |

## Components, cards, badges, notifications

All component sets in [UI_COMPONENT_LIBRARY_V1](UI_COMPONENT_LIBRARY_V1.md) are **P0** except: ProductCard, PriceTag, PurchaseButton, ShopShelf (FUT); QueueCard, RankBadge, RankProgress (NEAR); CustomLobbyCard (FUT); founder/tester badge (CON). Toast LOW/MEDIUM/HIGH, banners in four tones and stamps are P0.

## Reward and empty states

| Item | Cat |
|---|---|
| XP, Coins, Level up, Mastery progress, Mastery level up, challenge progress/complete | P0 |
| Cosmetic, Title, Stamp, Banner unlocked; attack eligibility unlocked | PRE (when the content exists) |
| Empty Locker category · no challenges · no rewards · nothing claimable | PRE |
| M10 celebration | NEAR (nobody reaches it in the first weeks) |

## Marketplace assets

| Item | Cat |
|---|---|
| Experience thumbnail + icon | PRE (needed for any public listing) |
| Game Pass / Developer Product icon templates | FUT (only for products actually approved) |
| Featured / bundle tiles | FUT |
| Premium / group entitlement badges | NEAR (group reward is a candidate) |

## Developer / private test

DEV overlay, build label, bug-report shortcut ([DEV-01](previews/DEV-01.jpg)): private only, stripped from public places.
