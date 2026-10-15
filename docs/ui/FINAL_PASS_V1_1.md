# Midnight Paper & Ink V1.1: final visual pass

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md).


**WIP, NOT APPROVED.** Final cloud pass on top of [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md): the Hub decision, core match UI polish, a gameplay readability stress test and the implementation handoff. Renders: [previews/final-pass/](previews/final-pass/) (30 frames). Source: `tools/ui-prototypes/src/screens/3*.mjs` (`node tools/ui-prototypes/build.mjs --final`). Figma was not touched this pass (quota exhausted). Back to [00_HOME](../00_HOME.md).

## 1. Rule changes from V1

| Rule | V1.1 |
|---|---|
| **Material** | **Paper is for things, night is for places.** Night/ink: HUD, Hub chrome, every sheet and list (scoreboard, settings, books, rewards sheet). Paper: things you hold or earn (cards, tickets, tabs, reward tiles, challenge slips, notes). Candle: act here, this is you, active, the moment. |
| **Type** | Display serif (Merriweather Black) only for PLAY and the ticket's big word, monster names and titles, result moments (Top Keepers, Nice haunting!) and stamps. Screen titles (Scoreboard, Locker, Settings), attack names, HUD, nav and body are Builder Sans. |
| **Candle** | Glows only on: the focus mat, PLAY, the player's own row/plinth ribbon, the current Mastery candle and the 1st-place halo. No yellow borders elsewhere. |
| **Current Game** | Printed on the Gate Ticket itself (one object, not slip + button). |
| **Phone actions** | All actions on the right thumb (reverses V1's Dash-left). The left thumb never leaves the Roblox stick: a Dash button there stops movement exactly when you want to keep moving. |
| **HUD tips** | Contextual only: each tip shows on its first 3 triggers per player, 3 s, then never again. No permanent "Keep away from them!". |

## 2. Hub: three concepts

| | A · Evolved rail | B · World-first | C · Ticket with index tabs | **Hybrid (chosen)** |
|---|---|---|---|---|
| Frames | [social](previews/final-pass/HUB-A-social-desktop.jpg) · [live+panel](previews/final-pass/HUB-A-live-desktop.jpg) · [phone](previews/final-pass/HUB-A-phone.jpg) · [states](previews/final-pass/HUB-A-states.jpg) | [social](previews/final-pass/HUB-B-social-desktop.jpg) · [quick menu](previews/final-pass/HUB-B-live-desktop.jpg) · [phone](previews/final-pass/HUB-B-phone.jpg) · [states](previews/final-pass/HUB-B-states.jpg) | [social](previews/final-pass/HUB-C-social-desktop.jpg) · [panel](previews/final-pass/HUB-C-live-desktop.jpg) · [phone](previews/final-pass/HUB-C-phone.jpg) · [controller](previews/final-pass/HUB-C-controller.jpg) · [states](previews/final-pass/HUB-C-states.jpg) · [rejected stack](previews/final-pass/HUB-C-v0-stack-rejected.jpg) | [desktop](previews/final-pass/HUB-SELECTED-final-desktop.jpg) · [phone](previews/final-pass/HUB-SELECTED-final-phone.jpg) · [controller](previews/final-pass/HUB-SELECTED-controller.jpg) |
| SPOOKSIDE identity | 6 | 8 | 9 | 9 |
| Readability | 7 | 8 | 8 | 8 |
| World visibility | 8 | 10 | 9 | 9 |
| Discoverability | 9 | 5 | 8 | 9 |
| Controller usability | 7 | 6 | 9 | 9 |
| Phone usability | 7 | 8 | 8 | 8 |
| Scalability | 7 | 8 | 6 | 7 |
| Implementation ease (10 = easiest) | 8 | 4 | 7 | 6 |
| Screenshot / TikTok | 6 | 9 | 9 | 9 |
| Future expansion | 7 | 8 | 6 | 7 |
| **Total** | **72** | **74** | **79** | **81** |

C's first form, a fanned stack of tickets above PLAY, was rejected on render: five stacked items is a sidebar moved to the right edge. C was rebuilt as four index tabs riding on the ticket.

### The hybrid, exactly

| Piece | From | What |
|---|---|---|
| Gate Ticket v1.1 with Current Game printed on it, bottom-right | C | §3 |
| Four paper index tabs on the ticket's top edge: Locker · Rewards · Profile · Ranked | C | Rewards carries the candle dot; Ranked shows the lock + "Lv 10" flag until eligible |
| "Your corner", top-left: night profile plaque (portrait, name, level hex, XP tube, Coins) + **Settings seal** | A | Settings never hides behind a menu |
| World tags at physical destinations (Locker wardrobe, Rewards notice board, Ranked gate) when those Blender props exist; walking up shows the tag + key and opens the same panel as the tab | B | Optional flavour; nothing requires walking |
| Not taken | | A's five-tab strip, B's Menu seal and quick-menu list, C's fanned stack |
| Scaling | | Max four tabs on the ticket. A fifth destination (Shop, Custom) becomes a "More" tab that opens a night book list, or replaces the least-used tab after playtest data |

Controller: initial focus PLAY; Up → tab row (Locker); Left/Right across tabs; Down → PLAY; B at the Hub root does nothing; shortcuts Y = Locker, X = Rewards, ≡ = Settings.

## 3. Current Game, transition

[State sheet](previews/final-pass/CURRENT-GAME-state-sheet.jpg): one ticket, six states. Kicker (mode · map), big word (what pressing does), status line (dot + words), stub stamp.

| State | Big word | Status line | Stub |
|---|---|---|---|
| Intermission / loadout | PLAY | Starts in 0:14 · 8 ready | SOON |
| Live, JIP open | PLAY | Live · 2:10 left · 11/16 | LIVE |
| Live, JIP closed | NEXT GAME | This round is closing · next one soon | CLOSING |
| Next round queued | YOU'RE IN | Next game in 0:40 · we'll bring you | IN + check |
| Pressed (same-server) | STEP IN | Into the Gate… | GO |
| Unavailable | PLAY (disabled) | Games are resting. Back soon. | REST |

**Same-server transition** ([frame](previews/final-pass/SAME-SERVER-transition.jpg)): "Through the Gate". Never "finding a server", "connecting", "joining server" or "teleporting". Sequence: PLAY stamps STEP IN → an ink Curl closes over the Gate (350 ms) → card: kicker *Through the Gate*, stamp *KEEP THE PUMPKIN*, *Crooked Suburb*, one objective line, carved-eyes "Lighting the lanterns…" (≥ 1.2 s, ends on the server's Countdown deadline) → Curl opens on the map → 3 · 2 · 1. Return after results: *Back through the Gate · Next game in 0:25 · Your haul is saved.* Reduced Motion: cross-fades.

## 4. Core match UI

| Screen | Frame | What changed |
|---|---|---|
| Monster select | [desktop](previews/final-pass/MONSTER-SELECT-final-desktop.jpg) · [phone](previews/final-pass/MONSTER-SELECT-final-phone.jpg) | Hero 720 px tall on a candle stage; name 112 serif + epithet + compact Mastery; one paper attack chip (icon with signal stripe, name, one line, carrier tag); flavour paragraph cut; rail 128×186 with page dots only beyond 8; READY ticket 300×96 |
| Keep HUD | [desktop](previews/final-pass/KEEP-HUD-final-desktop.jpg) · [phone](previews/final-pass/KEEP-HUD-final-phone.jpg) · [stress](previews/final-pass/KEEP-HUD-readability-stress.jpg) | One strip (YOU · timer · LEADER) + objective plaque with discrete Lit Fuse pips (LIT/HOT/POP!); world carrier marker; compact action row with real bindings (E/Q/Shift · X/Y/B); phone right-thumb cluster |
| Top 3 | [frame](previews/final-pass/TOP-3-final.jpg) | Crooked plinths with carved numerals, 1st 1.6× taller on a candle halo with two candles, ink starburst, contact shadows, uneven heights, name ribbons; auto-continue 6 s with visible progress, skip anytime |
| Scoreboard | [frame](previews/final-pass/SCOREBOARD-final.jpg) | Night ledger, bone text, one candle self-row, top 3 numerals in candle serif, Held + Steals columns, Left rows at 50% |
| Rewards | [frame](previews/final-pass/REWARDS-final.jpg) | Night sheet holding taped paper tiles, Curl watermark, candle misprint on amounts, challenge slip with a candle tick |
| Micro-feedback | [sheet](previews/final-pass/MICRO-FEEDBACK-sheet.jpg) | 16 Ink Snap before/after states with timings |

**HUD stress test result:** passes on dark lane, candle-lit windows behind the timer, a busy fight (Hex Gust, Pounce slashes, nameplates, motion streaks) and Lit Fuse glow with a post-hit flash. Measured worst case (pure white behind a 90% plaque): bone 11.0:1, candle 8.3:1, pumpkin 4.8:1; moon-muted dropped to 4.2:1, so HUD secondary text uses Moon Text. Text-only (no plaques) fails; a full-width opaque bar works but hides 14% of the screen. Validated against composited mockup backgrounds, **not** in Studio.

**Coin check:** visible on night chips and paper tiles, clearly distinct from the blue XP lantern in every frame. Whether children read it as money in one second can't be judged from mockups: playtest question.

## 5. Implementation measurements (desktop 1920×1080; phone pt at 844×390)

| Component | Box | Padding | Min | Edge · shadow | Type | Icon | Phone | Focus | Touch |
|---|---|---|---|---|---|---|---|---|---|
| Hub corner | plaque ≈ 330×72 at (32, 76); Settings seal 52 Ø, gap 12 | 8/16/8/8 | 280×64 | night glass 90%, moon-line 35% 2 u, plate (3,4) | name 18 ExtraBold; level hex 28; Coins 17 | portrait 56 Ø, 3 u bone ring; coin 19 | 0.64×, (16, 42) | candle mat +9 | seal ≥ 44 |
| Gate Ticket | 540×170, right 44 bottom 48 | left 40 (incl. 18 bite), stub 140 | 360×120 | candle, ink 3 u, bites r18, cuts 14 TL/BR, plate (6,10), perforation 3 u dashed | kicker 14 caps; big word serif 64 (46 two-word); status 17 bold; stub 14 caps in 2.5 u box −6° | Curl 48; dot 12 | 0.58× = 313×99, words 40/23 | mat +9 (TV +12), lift 3 | whole ticket |
| Index tab | 117×62, overlaps ticket by 12 | 0/14 | 80×50 | paper, ink 3 u, cuts 8, plate (3,4); open = candle | 15 caps +6% | 22 | 72×50 row above the ticket | lift 10 + mat | 50 visible ≥ 44 |
| Monster card | rail 128×186 · hero 220×330 | window inset 8–10 | 60×86 | raised paper, ink 3 u, arch apex 47%, plate (4,6) | name serif 15/26 | n/a | 60×86 | straighten + lift + mat | card |
| Keep HUD strip | YOU ≥ 150×74 · timer ≈ 150×68 · LEADER ≥ 190×74 · gap 10; objective ≈ 330×40, 8 below; top 24 | 7/18 | plaque h 44 | 90% Moon Base, moon-line 35%, plate night (0,4); text shadow (0,2) 55% | labels 13 caps; YOU 40; ~~target 16 Moon Text~~ (no target since 2026-10-14: Keep is timer-based, the score shows alone); timer 50; leader 17 + 28 | pumpkin 24; pips 16×8 | 0.6× (timer ≈ 32 pt) | n/a | n/a |
| Action row | 3 plaques 44 h, gap 10, right 32 bottom 36 | 6/12 | n/a | night plaque; carrying = pumpkin edge | 15 caps | 24 + glyph 30; cooldown ring 36 | Grab 88 · Attack 64 · Dash 58 · Jump (Roblox) | n/a | ≥ 58 pt, ≥ 14 pt apart |
| Top 3 UI | ribbons 1st 430×62, 2nd/3rd ≈ 300×52 | 12/30/12/18 | 220×44 | ribbon 9-slice; self = candle | header 14 + serif 54; name 24/19; score 32/24 | n/a | ribbons 0.6× | Continue only | Continue ≥ 56 |
| Reward tile | 240×270, gap 24 | 18 | 118×138 | raised paper, cut TR 16, ink 3, plate (3,4); tape 58×22; Curl watermark 64 @ 6% | amount 34 + candle misprint (3,2); label 13 caps | art 84 | 0.5× | mat +9 | n/a |
| Focus state | silhouette + 9 outset | n/a | n/a | candle `#F6C55E`, baked 10 px glow @ 75%; lift −3, tilt 0 | glyph 30 on the focused control | n/a | none on touch | 9 desktop, 12 TV | n/a |

Safe margins: desktop 32 (top under the Roblox bar), phone 16 + device inset, TV 96×54.

## 6. Classification

| Element | Class |
|---|---|
| Gate Ticket face + plate | EXPORTED 9-SLICE (text RUNTIME, Curl ICON) |
| Index tabs, night plaques, paper/night panels, reward tiles, ribbons, buttons (ticket silhouette) | EXPORTED 9-SLICE |
| Monster doorway card | EXPORTED ART (fixed aspect, two sizes; not 9-slice) + portrait image |
| Focus mats | EXPORTED 9-SLICE per silhouette, glow baked |
| Stamps | EXPORTED 9-SLICE frame + RUNTIME TEXT, rotated as a group |
| Curl, carved eyes, icons, coin, XP lantern | ICON / SVG (sprite sheets for animated ones) |
| Keep HUD strip | EXPORTED 9-SLICE plaques + RUNTIME TEXT; cooldown ring = exported ring + runtime UIGradient |
| Top 3 plinths + monsters | 3D WORLD ELEMENT (Blender stage, live skins) with 9-slice UI ribbons |
| Transition card | RUNTIME scrim + EXPORTED Curl wipe sprite + RUNTIME TEXT + stamp |
| Text, numbers, progress fills, scrims, dividers | RUNTIME |

**EXPORTED ART REQUIRED** (never rebuild with Frame + UICorner + UIStroke): crooked paper edges, ticket bites and perforation, doorway arches, plinths, stamps, inked borders, candle halos, focus glow.

## 7. 9-slice table (export at 2×, `SliceScale = 0.5`; caps in source pixels)

| Asset | Source | L | R | T | B | Min render (1×) | Center | Borders |
|---|---|---|---|---|---|---|---|---|
| Gate Ticket face / plate | 1080×340 | 120 | 300 | 52 | 52 | 360×120 | stretches (text area only) | top/bottom edges stretch horizontally; caps fixed |
| Index tab | 234×124 | 28 | 28 | 28 | 20 | 80×50 | stretches | stretch along their axis |
| Night plaque | 128×128 | 28 | 28 | 28 | 28 | 44×44 | stretches | stretch |
| Paper / night panel, reward tile | 256×256 | 40 | 64 | 64 | 40 | 120×120 | stretches | stretch |
| Ribbon | 400×112 | 40 | 80 | 24 | 24 | 160×44 | stretches | stretch |
| Ticket button (primary/secondary) | 192×128 | 32 | 32 | 32 | 32 | 96×44 | stretches | stretch |
| Stamp frame | 160×80 | 24 | 24 | 24 | 24 | 60×32 | stretches | stretch |
| Progress tube | 256×32 | 16 | 16 | 14 | 14 | 48×12 | stretches | stretch |
| Focus mat (per silhouette) | face source + 36 each side | face caps + 36 | | | | face min + 18 | stretches | stretch |
| Doorway card · seals · plinths | not 9-slice | | | | | | uniform scale | |

Edges that stretch must be drawn with low-frequency wobble (one gentle bend per 128 source px) so stretching never smears visibly. Plates use the face's caps exactly.

## 8. Private playtest questions

- Do new players find Locker and Rewards on the ticket tabs within 30 s, unprompted?
- Do players read NEXT GAME / YOU'RE IN / STEP IN correctly, and expect no travel?
- Phone: mis-tap rate and Dash timing with the right-thumb cluster; any camera-drag conflict?
- Is the Lit Fuse stage noticed before the pop (world pumpkin + HUD pips)?
- Does the copper/patina Coin read as money, and is the 6 s Top 3 auto-continue right (skip rate)?

## 9. Implementation order for local

Runtime status: items 1–8 are implemented with TEMP art (see
[RUNTIME_UI_V1](runtime-validation/RUNTIME_UI_V1.md)); the exported 9-slice art, icons and the Top 3
stage are still required, and the Studio checklist there has not run yet.


1. `Theme.luau` token swap + material rule (night places, paper things, candle = act/you) + Merriweather display, Builder Sans everywhere else.
2. Shape kit: 9-slice face + plate loader in `Kit` (TEMP exports may be rendered from `tools/ui-prototypes` at 2× until the hand-inked Figma exports exist; label them TEMP).
3. Keep HUD strip, objective plaque with Lit Fuse pips, action row with live glyphs, first-3 tips.
4. Hub: remove the left column; profile corner + Settings seal; Gate Ticket v1.1 bound to the Casual refactor's Current Game state; index tabs.
5. Same-server transition card on the Casual join/start path (no server copy).
6. Monster select final layout.
7. Results: night scoreboard, reward tiles; Top 3 ribbons over the presentation stage.
8. Focus mats + glyph swapping; phone right-thumb cluster.
