# Studio review: runtime UI (2026-10-14)

Real Roblox Studio captures of the runtime UI on `integration/full-production`, live-synced with
`rojo serve default.project.json` into Studio as the Hub place (`79897567833540`, environment
`private-dev`, in-memory profile store). Nothing here is a mockup or a Figma render.

- **Stills:** a `PrintWindow` grab of the Studio game viewport (the Studio window's own pixels).
- **Phone and tablet:** Studio's Device Simulator (iPhone 17 Pro landscape, iPad 10th generation).
- **Two players:** Studio's Server + 2 Clients test, one window per client.
- **Video:** OBS window capture of Studio, cut and cropped to the viewport (H.264, no audio).
- `11b` and `11c` are the one exception to "a real match": the real `Postmatch.top3` module mounted
  in a solo Studio client and fed a synthetic results board, to check 2- and 3-player podium
  layouts after the fix.
- The `DEV · Hub place …` label and the `SPK: …` notice are developer diagnostics shown only to
  developers. They are not product UI.

Reference for comparison: [`../../previews/final-pass/`](../../previews/final-pass/) (not modified).

## Screenshot index

| File | Screen / state | Device | What to inspect | TEMP limitation | Open issue |
|---|---|---|---|---|---|
| `00_Hub_vs_FinalPassReference.png` | Hub, social, beside `HUB-SELECTED-final-desktop.jpg` | Desktop 1444×848 viewport | Corner top-left, Settings seal, ticket + four index tabs bottom-right, same hierarchy as the reference | The reference's hero Hub Gate portal, world tags and plaza dressing are Blender work | Hub Gate hero asset (FINAL_BLENDER_ASSET_REQUIRED) |
| `01_Hub_Social_Desktop.png` | Hub, not in a round | Desktop | Ticket PLAY / "Starting soon · 0 here", SOON stub, sign-style corner plaque with nails, tilted tabs | Shapes are runtime frames (9-slice exports pending) | — |
| `02_Hub_Enrolled_Desktop.png` | Hub, enrolled and picking (select tucked away) | Desktop | READY ticket, "Pick your monster · 0:15", restrained LEAVE chip, PICK stub | as above | — |
| `03_Hub_Live_CurrentGame_Desktop.png` | Player 2's Hub while Player 1's round is Live | Desktop (2-player test) | JOIN NOW · "Live · 3:48 left · 1/16", LIVE stub; Player 2 untouched by Player 1's match | as above | — |
| `04_Hub_ProfileCorner_Closeup.png` | Corner plaque | Desktop | Name, level ring, XP bar, Coins, nails, hand-cut edge | Portrait frame and coin glyph are TEMP | — |
| `05_Hub_GateTicket_Closeup.png` | Gate Ticket, social | Desktop | Bites, perforation, stub stamp, kicker, status dot | Ticket face is a runtime frame | — |
| `05b_Hub_GateTicket_Enrolled_Closeup.png` | Gate Ticket, enrolled | Desktop | LEAVE is a quiet secondary chip; PLAY no longer unenrolls on a second press | as above | — |
| `06_Hub_Tabs_Closeup.png` | Index tabs | Desktop | Tilts, tuck under the ticket edge, Ranked lock + Lv 10 | Tab glyphs are TEMP icons | — |
| `07_MonsterSelect_Werewolf.png` | Monster select, Werewolf | Desktop | Hero portrait lit from the front, candle pool falls off (no pill), attack card, rail, PICKED stamp, READY | Live rest pose, not a beauty render | — |
| `08_MonsterSelect_Ghost.png` | Monster select, Ghost | Desktop | Same, Ghost hero | as above | — |
| `08b_JoinInProgress_Witch_2Player.png` | Join in progress (JIP-01) | Desktop (2-player test) | "Pick, then jump in", JUMP IN button, Witch picked | as above | The server logs the join-time default ("registered as werewolf") before the pick lands; the gameplay actor is the Witch (Hex Gust fired). Log wording only |
| `09_KeepHUD_Normal.png` | Keep HUD, nobody holding | Desktop | YOU 0 · 3:41 · LEADER —, no "/45", "Grab the pumpkin!" | Plaques are runtime frames | — |
| `09b_KeepHUD_2Player_P1.png` | Keep HUD, Player 1 in a 2-player round | Desktop | Same HUD per client; spawn lane | — | The spawn corner of the gameplay region is very dark (world lighting, not UI) |
| `10_KeepHUD_LitFuse3.png` | Keep HUD, holding, fuse stage 3 | Desktop | "You have it ▮▮▮ POP!", YOU 17 · YOU LEAD You 17, E = THROW | Pumpkin is a glowing sphere | Hero pumpkin (FINAL_BLENDER_ASSET_REQUIRED) |
| `11_Top3.png` | Top 3, solo winner | Desktop | Title, winner on the candle-capped plinth, two candles, soft three-ring halo, ribbon, footer progress | Plinth, halo and candles are TEMP | Podium stage (FINAL_BLENDER_ASSET_REQUIRED); result poses (FINAL_ANIMATION_REQUIRED) |
| `11a_Top3_2Player_Tie_BEFORE_FIX.png` | Top 3, real 2-player tie (9 = 9) **before the fix** | Desktop (2-player test) | The defect: tied players on "2" and "1" stands, winner ribbon over 2nd's | — | Fixed (see 11b) |
| `11b_Top3_2Player_Tie_AFTER_FIX_PreviewBoard.png` | Top 3, 2-player tie after the fix | Desktop (real module, synthetic board) | Both on "=1" stands with candles and halo, centred as a pair, ribbons apart | as 11 | Not re-run as a live 2-player match after the fix |
| `11c_Top3_3Player_AFTER_FIX_PreviewBoard.png` | Top 3, three players after the fix | Desktop (real module, synthetic board) | 2nd · 1st · 3rd from real footprints; no ribbon overlap | as 11 | Rendered with an 18 px gap; the shipped gap is 30 px |
| `12_Scoreboard.png` | Scoreboard, solo | Desktop | YOU row is a soft candle slip; Held, Steals, Score from the board | — | — |
| `12b_Scoreboard_2Player_Tie.png` | Scoreboard, 2-player tie | Desktop (2-player test) | Both "=1", "You tied for 1st of 2", final scores | — | — |
| `13_Rewards.png` | Rewards + choice | Desktop | "Nice haunting!", four distinct prize artifacts centred on the sheet, BACK TO TOWN / PLAY NEXT, 45 s countdown | Artifacts are TEMP runtime frames | Exported prints (FINAL_ART_REQUIRED) |
| `14_Rewards_Closeup.png` | Reward artifacts | Desktop | XP receipt slip (tape, tear dots, misprint ink), copper Coin token on a string tag, Mastery doorway with the live portrait and candle tag, Pass rosette with tails and banner | as above | XP lantern glyph reads as a blue block (FINAL_ART_REQUIRED) |
| `15_Settings.png` | Settings | Desktop | Sound and comfort rows, FEEDBACK / DONE, full-screen scrim (top bar covered) | Steppers are runtime frames | — |
| `16_Feedback.png` | Feedback | Desktop | Categories, 750-character field, privacy line, SEND disabled until valid | as above | — |
| `17_ThroughTheGate.png` | Through the Gate card | Desktop | KEEP THE PUMPKIN stamp (padded), map name, objective "Hold the pumpkin to earn points. When time runs out, the highest score wins.", lantern loader | Curl wipe is an ink scrim fade | Curl sprite sheet (FINAL_ART_REQUIRED) |
| `18_Hub_Phone.png` | Hub | iPhone 17 Pro landscape | Ticket lifted clear of Roblox Jump, thumbstick bottom-left, Dynamic Island clear | as 01 | Phone type below the 13 pt token minimum (see below) |
| `19_MonsterSelect_Phone.png` | Monster select | iPhone 17 Pro | READY in the right thumb zone, rail fits, touch controls hidden under the menu | as 07 | as 18 |
| `20_KeepHUD_Phone.png` | Keep HUD, touch | iPhone 17 Pro | Right-thumb cluster: GRAB 72 pt, DASH, POUNCE, clear of Roblox Jump | as 09 | as 18 |
| `21_Rewards_Phone.png` | Rewards + choice | iPhone 17 Pro | Prize row above the footer (it ran under the buttons before the fix) | as 13 | as 18 |
| `21b_Scoreboard_Phone.png` | Scoreboard | iPhone 17 Pro | Fits; column headers are very small | — | as 18 |
| `22_Hub_Tablet.png` | Hub | iPad 10th generation | Ticket above the 120 pt Jump, thumbstick bottom-left | as 01 | — |
| `23_KeepHUD_Tablet.png` | Keep HUD, touch | iPad 10th generation | Cluster around Jump; no overlap (checked from the live rects) | as 09 | — |
| `24_Hub_LockerBook.png` | Locker book | Desktop | Four doorway cards with live portraits, close seal | Doorway cards are runtime frames | Final Locker wardrobe in the world (FINAL_BLENDER_ASSET_REQUIRED) |
| `25_Hub_RewardsBook.png` | Rewards book, rewards off in this test | Desktop | Honest empty state ("Rewards aren't on in this test yet.") | — | Sparse by necessity; it fills when live config turns daily rewards on |
| `26_Hub_ProfileBook.png` | Profile book | Desktop | Level, XP, Coins, Matches, Wins, Top 3, Pumpkin held, Mastery per monster | — | — |
| `27_Hub_RankedBook.png` | Ranked book, locked | Desktop | The server's checklist; tick boxes are soft, inked and slightly crooked (they were hard white squares) | Tick box is TEMP | — |

No controller screenshots: no physical controller was attached (REAL CONTROLLER TEST: NO).

## Video clips (`video/`)

All six are cut from one OBS recording of a single solo round on the final client build (Ghost,
grab, burst, `/spk short`). The Through the Gate clip predates the 14 px stamp padding: compare
`17_ThroughTheGate.png`, which was taken after it.

| Clip | Length | Shows |
|---|---|---|
| `MonsterSelect_Ready.mp4` | 10 s | Ghost picked, READY pressed: ink-darken frame, READY! stamp (INK_SNAP), 1/1 ready |
| `ThroughTheGate.mp4` | 18.5 s | Lock → Through the Gate card → intro title cards → 3-2-1-GO (new rounded cards) → HUD |
| `Keep_LitFuse.mp4` | 14.5 s | Grab → LIT → HOT ("Too hot? Throw it!") → POP! → burst → "It's loose!" |
| `Top3_FullSequence.mp4` | 14 s | TIME! → scrim deepens → plinth rises → reveal → auto-continue to Scoreboard |
| `Top3_WinnerReveal.mp4` | 4.5 s | WOOD_HEAVY rise, ribbon INK_SNAP, CANDLE_FLARE ×2, halo fade, one Curl sweep, GHOST_GLIDE |
| `Rewards_Reveal.mp4` | 11 s | Four prizes land one by one (PAPER_SETTLE), amounts count up, the choice appears at Closed |

## Top 3 choreography (as built)

| Beat | Time | What happens | Motion profile |
|---|---|---|---|
| 1 | 0 s | The results scrim deepens by 0.1; "Top Keepers" is already up | fade |
| 2 | 0.35 s | 3rd's stand rises 60 px with weight and knocks once; ribbon stamps in | WOOD_HEAVY, INK_SNAP |
| 3 | 1.05 s | 2nd: the same, risen 80 px | WOOD_HEAVY, INK_SNAP |
| 4 | 1.85 s | 1st rises 120 px; candles flare one by one (0.14 s apart); three-ring halo fades in; one Curl sweeps (1.1 s); ribbon lands | WOOD_HEAVY, CANDLE_FLARE, INK_SNAP |
| — | +0.3 s | A Ghost drifts into its place instead of riding the stand | GHOST_GLIDE |

Beats run by **shared rank**, so tied first places land together in beat 4. Reduced Motion shows the
final state at once, and Reduced Flash removes the candle flare. Skippable; it auto-continues after
6 s with visible progress.

Motion profiles (`Ink/Motion.PROFILES`):

- INK_SNAP: stamps and ticks.
- PAPER_SETTLE: slips drop 46 px, flap 3° past the lean, then settle (0.22 + 0.26 s).
- WOOD_HEAVY: stands rise 0.34 s (Quart), knock 0.12 s.
- CANDLE_FLARE: 0.4 → 1.5 → 1 scale.
- GHOST_GLIDE: 0.7 s Sine InOut drift.
- LIGHT_BOUNCE: score squash 1.06 → 1.

## Fixed in this pass (found in these captures)

| Issue | Fix |
|---|---|
| Results, Monster Select, Settings and Feedback scrims stopped under the Roblox top bar (a bright band of the world above) | `Kit.backdrop`: one full-bleed scrim that overdraws past the safe area |
| Dev SPK notice spanned 60% of the width and covered the results footer | It now fits its text (dev only) |
| Winner halo read as a flat tan disc | Three stacked rings, densest at the centre |
| Monster Select candle pool was a flat yellow pill | One stadium with a transparency falloff to nothing at both ends |
| Countdown 3-2-1-GO, map title and objective cards were hard-cornered boxes | Rounded ink slabs on an offset plate, alternating hand-set tilt (`Presentation/Cinematic/TitleCard`) |
| Reward row hugged the sheet's left edge | Centred |
| Scoreboard YOU row was a hard bar | Soft 10 px corners |
| **2-player tie on Top 3 showed "2" and "1" stands; winner ribbon overlapped 2nd's; a 2-player podium sat off-centre** | `PostmatchView.top3` gives each slot its shared `rank` and `plinth` ("=1"); height, number, candles, halo and beats follow rank. Columns are laid out from real footprints and centred; the stage grows for a shared first. Specs cover it |
| **Phone: the Gate Ticket covered the Roblox Jump button** | `UiLayout.reserved` places Jump in the safe area the TouchGui shares with our screens (measured in Studio: 654, 233 under a 58 pt top bar). The ticket now lifts clear. Spec pins the measured device |
| **Phone: reward prizes ran under the footer buttons** | The sheet height comes from its content, and the prize row scales to fit on short screens |
| Through the Gate stamp text ran edge to edge | 14 px padding |
| Ranked checklist tick boxes were hard white squares | Soft corners, ink edge, a slight alternating tilt |

## Element classification

- **FIX NOW, open (P1):** phone typography. At the 0.6 phone fit, small roles render at 6.5–9.6 pt
  (ticket kicker 6.5, tabs and status 8.9). UI_TOKENS_V1 sets a 13 pt minimum, so this needs a
  phone type ramp and a layout check of every fixed text box. Not changed blindly in this pass.
- **TEMP BUT ACCEPTABLE (private test):** every Ink shape (ticket, plaques, tabs, slips, stamps,
  ribbons, doorway cards), the Top 3 plinths, candles and halo, the reward artifacts, the
  TitleCard, the candle pool, the display face (TEMP_FONT, Merriweather Heavy).
- **FINAL ART REQUIRED:**
  - 9-slice exports for every Ink shape.
  - Icons (Curl, Coin, XP lantern, tab glyphs).
  - The four reward prints (receipt, Coin token, Mastery door, Pass rosette).
  - Winner halo, Curl wipe sprite, cooldown ring.
  - The SPOOKSIDE Display typeface.
- **FINAL BLENDER ASSET REQUIRED:**
  - The Top 3 podium stage (crooked monster-award stage, lit).
  - The hero pumpkin.
  - The Hub Gate portal.
  - Hub world tags and props (Locker wardrobe, notice board, Ranked gate).
- **FINAL ANIMATION REQUIRED:**
  - Monster result poses: Werewolf clawed stance, Witch flourish, Ghost stretch, Skeleton
    rattle-and-reform. The portraits show the rest pose today.
  - Top 3 camera moves.
  - Monster select hero idle variants.
- **Not UI (world):** the gameplay region's spawn corner is very dark; it needs a lighting pass.
