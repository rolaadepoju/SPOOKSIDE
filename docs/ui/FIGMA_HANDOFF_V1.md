# Figma handoff V1

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md).


**Status: WIP, NOT APPROVED.** How the Midnight Paper & Ink V1 system gets into the `SPOOKSIDE-UI` Figma file. Back to [00_HOME](../00_HOME.md).

## 1. Access found on 2026-10-14

| Check | Result |
|---|---|
| File | [SPOOKSIDE-UI](https://www.figma.com/design/rKQFL22WY1iGJOyYzX5gtP/SPOOKSIDE-UI) |
| Account | Starter plan, **View** seat |
| READ | Yes. The file had one empty page (`Page 1`), no variables, no styles. |
| WRITE | Permission yes: one page was created (`00 — WIP COVER / STATUS`, empty). |
| MCP quota | **Exhausted.** Starter plan / View seat allows 20 Figma MCP tool calls per month. This session's fourth Figma call (the variables/styles build) was refused with the plan's tool-call limit, so the rest of the month's allowance had been spent before this session. No tokens, styles, components or frames could be written. |

**Changes made in Figma:** one empty page, `00 — WIP COVER / STATUS`. Nothing was deleted or overwritten. `Page 1` is untouched.

**The single action needed from you:** either wait for the monthly MCP quota to reset, or move the file to a plan/seat with a higher MCP limit (a Dev or Full seat on Professional allows 200 calls a day). Then the import below takes one to three calls.

## 2. Fastest import (when quota exists)

The mockup board is built for Figma import:

1. `node tools/ui-prototypes/build.mjs` writes `tools/ui-prototypes/build/board.html` (self-contained: CSS, icons and images inlined).
2. One `html_to_figma` call with `cssSelector: ".frame"` captures up to 20 frames as separate Figma frames; two calls cover all 41. Target the WIP pages in §3.
3. Hand-cut edges (SVG turbulence filter) and some masks may flatten on import. That's acceptable for review frames; the production components are rebuilt with variables (§3, §4).

Import gives **review frames**, not a design system. The system build (variables, styles, components with variants) is §3–§4 and needs `use_figma`: about 8–12 calls.

## 3. Page structure (create exactly these; mark each WIP · NOT APPROVED)

| Page | Contents | Mockup frames |
|---|---|---|
| 00 WIP COVER / STATUS | status, review checklist, links | n/a |
| 01 TOKENS | colour primitives + semantic roles (modes Default, Ranked) | TOKENS |
| 02 TYPOGRAPHY | 15 text styles bound to `Type Size` (modes Desktop, Phone, TV) | TYPE |
| 03 FOUNDATIONS | shapes, plates, icons, motion cards | SHAPES, ICONS |
| 04 COMPONENTS | §4 component sets | COMP-A, COMP-B |
| 05 HUB | Hub HUD, nav | HUB-01 |
| 06 FTUE / BEGINNER | loading, first pick, Beginner HUD, graduation | LD-01, LD-01b, FTUE-02, BEG-01, GRAD-01 |
| 07 CASUAL / CURRENT GAME | Current Game states, monster select, ready, roster scaling | CG-STATES, LS-01, LS-03, LS-SCALE |
| 08 KEEP HUD | HUD states, ending | HUD-K, HUD-K-carry, HUD-K-final, PM-01 |
| 09 POSTMATCH / RESULTS | Top 3, scoreboard, rewards | PM-10, PM-20, PM-30 |
| 10 LOCKER | | LK-01 |
| 11 MASTERY | | MS-01 |
| 12 REWARDS / CHALLENGES | | RW-01 |
| 13 SHOP FRAMEWORK | product card states only | (COMP-B shop row) |
| 14 MARKETPLACE ART | templates | MKT-01 |
| 15 PROFILE | | PF-01 |
| 16 RANKED | locked/eligibility, ladder concept | RK-00 |
| 17 CUSTOM | deferred (no frames in V1) | n/a |
| 18 SETTINGS | | ST-01 |
| 19 MOBILE | phone frames | M-HUB, M-HUD, M-LS, M-PM30, M-ST |
| 20 CONTROLLER | TV safe area, focus map | CTRL-01 |
| 21 ERRORS / NOTIFICATIONS | | ERR-01, ERR-02, NOTIF |
| 22 EXPLORATIONS | PLAY directions, dev overlay | EXP-PLAY, DEV-01 |

## 4. Variables, styles and components to build

- **Variable collections:** `MPI / Primitives` (36 colours, hidden from pickers), `MPI / Semantic` (38 roles, modes Default + Ranked, scoped), `MPI / Space & Shape` (spacing, cuts, borders, plates, touch sizes, safe areas), `MPI / Type Size` (15 sizes, modes Desktop · Phone · TV). Exact values: [UI_TOKENS_V1](UI_TOKENS_V1.md).
- **Text styles:** `MPI/Display`, `Hero`, `Title`, `Section`, `Body`, `Compact Body`, `Caption`, `Button`, `HUD Number`, `HUD Label`, `Score`, `Timer`, `Currency`, `Rank Label`, `Note`, each with `fontSize` bound to its `Type Size` variable. Figma has no Builder Sans: use Figtree as the stand-in and say so in the style description.
- **Effect styles:** `MPI/Plate S`, `Plate M`, `Plate L`, `Plate Night`, `Glow Candle`, `Glow Moon`.
- **Component sets** (variants = state × size where listed): Button (Kind × State × Size), IconButton, HubPlayButton (State), NavRibbon (State × Platform), Panel, Modal, HUDPlaque, MonsterCard (State), AttackBadge (State), CurrentGameSlip (State), Toast (Priority), Banner (Tone), ScoreRow (Kind), RewardCard (Kind × State), ChallengeCard (State), MasteryCandle (State), Slider, Toggle (On/Off × Focus), Stepper, TouchActionButton (Action × State), Stamp (Kind), ProductCard (State), Glyph (Input × Button), icons (56, one component each, `Icon/<name>`).
- **Shapes:** build each silhouette in [UI_COMPONENT_LIBRARY_V1](UI_COMPONENT_LIBRARY_V1.md) §1 as a vector component with the plate as a separate layer, so the export matrix can pull face and plate as two 9-slice PNGs.

Layer naming: `Category/Component/Variant`; no detached copies on screen frames, every screen built from instances.

## 5. Review checklist for page 00

- [ ] Logo-hidden test passes on HUB-01, HUD-K, PM-10, LK-01
- [ ] PLAY direction chosen (recommended A, Gate Ticket)
- [ ] Coin identity accepted (copper + patina) or switched to brass
- [ ] Merriweather Black weight confirmed in Roblox
- [ ] Phone Dash-left layout scheduled for playtest
- [ ] Every frame still says WIP · NOT APPROVED
