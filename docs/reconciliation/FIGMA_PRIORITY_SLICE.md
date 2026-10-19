# Figma priority for the next playable slice

> Superseded (2026-10-19): this page is a historical snapshot. the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md. The Hub tabs are PLAY, LOCKER, SHOP, MASTERY, PROFILE with no physical Ranked portal. the Ranked ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend; III is the entry division. The Wick, Haunted and Crowned ladder, RP and Night Fare no longer exist. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches).

Which Figma pages and frames the [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) needs, ranked P0 / P1 / LATER. The full 30-page plan stays in [FIGMA_FILE_PLAN](../ux/FIGMA_FILE_PLAN.md); this page only says what to draw first. Screen behaviour is in the UX docs it links. Back to [CANONICAL_STATE](CANONICAL_STATE.md).

## 1. Where Figma actually is (verified 2026-10-14)

- The production file `SPOOKSIDE-UI` (`rKQFL22WY1iGJOyYzX5gtP`) has **one empty page** ("Page 1", no frames). Read through the Figma MCP on 2026-10-14.
- The "complete 00–29 Figma plan" is a **document** ([FIGMA_FILE_PLAN](../ux/FIGMA_FILE_PLAN.md)), not drawn frames. Nothing is approved.
- The client has **no production GUI** today: `src/client/Controllers/` holds only `GameplayController`, `PresentationController` and `MapPresentationController`. The intro title cards are TEMPORARY (`Presentation/Cinematic/TitleCard`). No HUD, loadout, results, Hub, rewards or settings screen exists in code.
- LOCKED gate: no production GUI is built in Studio before its Figma screen is approved ([FIGMA_UX_MAP](../ux/FIGMA_UX_MAP.md)). Pure view models, state machines and data contracts may be built before approval ([IMPLEMENTATION_HANDOFF](../ux/IMPLEMENTATION_HANDOFF.md) §1, "C-pre").

So Figma is on the critical path of the slice. It is the reason the slice cannot be "a week of code".

## 2. Rules for this priority list

1. **Draw only what the slice ships.** A screen for a system that is flagged off in the slice (Shop, Battle Pass, Customs, Premium, group, Leaderboards, Ranked queue) is LATER, even if the runtime exists.
2. **Every P0 frame in D, P and C** (desktop 1920×1080, phone landscape 844×390, console 1920×1080 with title-safe). Ps (640×360) check frames for the match HUD, scoreboard, loadout and Hub HUD. Tablet check frames are P1.
3. **Default variable mode only.** The `Ranked` variable mode is LATER (Ranked is not public in the slice).
4. **Four monsters only.** Draw the monster rail at 4 live + teaser slots. The 8 / 12 / 20+ rail layouts are LATER (the component must not *prevent* them; drawing them is not needed now).
5. **Starter attacks only.** No alternative attack exists in the catalog (`AttackCatalog`: all four are `starter`). Draw `Equipped`, `Owned` and a "More attacks coming" teaser state. The full 8-state attack card is P1.
6. **No placeholder that silently becomes final.** Any frame shipped on a TEMP style (for example the current title cards) is labelled TEMP in Figma and in code until approved.

## 3. P0: needed before the slice can be played end to end

| # | Page (plan id) | Frames | Spec |
|---|---|---|---|
| P0-1 | **01 Foundations** (subset) | Colour primitives and the `Default` semantic mode; reserved colours (objective orange, attack signal colours); type scale for D, P, C; spacing; layout grids D/P/C; safe-area templates (phone notch, Roblox top bar, TV title-safe); focus ring; input glyph sets (keyboard, Xbox, PlayStation, touch); motion tokens (standard, emphasis, stamp) with Reduced Motion and Reduced Flash variants | [MIDNIGHT_PAPER_AND_INK](../ux/MIDNIGHT_PAPER_AND_INK.md) §2–6, §9, §12, §14 |
| P0-2 | **01 Font decision** | Display font chosen. See §6: the readability test as written needs players aged 9–15, which the testing policy defers, so the slice decides on an internal legibility check and re-tests in the closed test | Q-22 |
| P0-3 | **02 Components** (subset) | `Btn/Primary`, `/Secondary`, `/Icon`, `/HUDPlay`; `Card/Monster` (live, focused, selected, teaser); `Card/Attack` (equipped, owned, teaser); `Chip/Currency` with delta; `Progress/Ink`, `/Segmented`, `/Candles`, `/Ring`; `Tile/Reward` (claimable, pending, success, claimed, failed); `Card/Challenge`; `Note/Ink` (prompt + tooltip); `Toast/Stamp`; `Banner/Inline`; `Modal/Card`; `Row/Score` (normal, own, left, compact); `Nav/HubRail`, `Nav/PocketBook`, `Nav/TabBar`, `Nav/Back`; `Toggle/Lantern`, `Slider/Ink`, `Stepper`; `Glyph/Input`; `Skeleton/*` and the loading mark (blinking carved eyes) | [MIDNIGHT_PAPER_AND_INK](../ux/MIDNIGHT_PAPER_AND_INK.md) §7–8 |
| P0-4 | **21 Match HUD: Keep** | Score bar (own, leader; up to 16 players; no target or denominator: Keep is timer-based since 2026-10-14); carrying state; loose-pumpkin marker; out-of-bounds reset; last 30 s; countdown 3-2-1/GO; `TIME!` stamp (Keep always ends on the timer); **touch layout at Small/Default/Large** (P, Ps); gamepad and keyboard glyph hints; `JIP-03` overlay slot; `TIP-*` slot; Reduced Flash variant. Heat stays on the pumpkin only (LOCKED: no numeric heat) | [FIGMA_FILE_PLAN](../ux/FIGMA_FILE_PLAN.md) page 21 |
| P0-5 | **05 Monster + Attack Select** (subset) | `LS-01` match variant with the server timer, Ready and ready count; `LS-05` locked; **quick** variant (`JIP-01`); **first-pick** variant (`FTUE-02`); **Locker** variant (no timer); rail at 4 live + teasers; hero-stage lighting reference | [LOCKER_AND_MASTERY_UX](../ux/LOCKER_AND_MASTERY_UX.md) §2 |
| P0-6 | **24 Post-match** (subset) | Ending stamp; outro placement chip; `PM-10` Top 3 with 3, 2 and 1 players; `PM-20` scoreboard at 16 rows on D, P, **Ps** and C (TV two-column above 12); own row; left rows; `PM-30` full reveal storyboard and the compact card; `PM-31` level up; `PM-30g` graduation beat; `PM-32` challenge lines; `PM-35` withheld; `PM-37` aborted; `PM-40` decisions for **Casual** and **Beginner**, the party-member state and the waiting-for-options state | [POST_MATCH_UX](../ux/POST_MATCH_UX.md) |
| P0-7 | **06 Beginner / FTUE** | `LD-01`; `FTUE-01` reveal storyboard; `FTUE-02` first pick; prompt-note anatomy; fallback ladder L0–L4 per input (phone button ring, gamepad glyph, keyboard glyph); lesson lanterns; one lesson frame per Yard stage, **attack lesson × 4 monsters** with the demonstrate contract ([BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md) §5); Lit Fuse heat references (no numbers); snatch drill; `FTUE-20` gate; `TIP-01`…`TIP-10` placement; `BEG-01`…`BEG-05`; intro beats 1–7; the Yard layout diagram for the Blender blockout | [FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md) §3–6 |
| P0-8 | **07 Graduation** | `GRAD-00`; `LD-GRAD`; `GRAD-01`…`GRAD-05` full storyboard; short (interrupted) storyboard; skip end state; party line; Reduced Motion variant. `GRAD-03` only if a graduation reward is approved (Q-07) | [FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md) §7 |
| P0-9 | **03 Hub HUD** (minimum shell) | `HUB-01` on D, P, C, Ps, Dl; menu open (HubRail D, PocketBook P, TabBar C) with **only the slice's entries** ([HUB_MINIMUM_SLICE](HUB_MINIMUM_SLICE.md) §6); "More ways to play" panel with Ranked locked and Customs absent; Next Up for priorities 1, 2, 4, 5, 7; arrivals `HUB-10`, `-11`, `-14`, `-15`, `-16`; notification dot; toast queue; proximity prompt style | [HUB_UX](../ux/HUB_UX.md) §2–6 |
| P0-10 | **04 Current Game** | Gate board + PLAY status line for `CG-01`…`CG-09`; `CG-10` joining; `LD-02` travel card; `CG-12` arriving; `CG-13` hand-off; `JIP-01`…`JIP-03`; join-failure toasts. **Since 2026-10-14** public Casual never travels: drop `LD-02`/`CG-12` for Casual and draw the Current Game card, ticket and "Through the Gate…" transition card instead ([HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md) §14) | [HUB_UX](../ux/HUB_UX.md) §7 |
| P0-11 | **28 Errors and loading** (subset) | `ERR-01`, `-02`, `-03`, `-08`, `-09`, `-12`, `-17`, `-19`, `-21`, `-22`, `-23`, `-29`; `LD-01`…`LD-04`; `LD-GRAD`; HUD skeletons for Hub and First Haunt; kick-message copy reference | [ERROR_STATES_UX](../ux/ERROR_STATES_UX.md) |
| P0-12 | **25 Settings** (essentials) | Camera, Accessibility, Audio, Controls (display only) tabs; UI Scale and button-size live preview; Reset tab. Audio shows **Master, Music, SFX, UI, Ambience** (the last two need runtime keys, [CANONICAL_STATE](CANONICAL_STATE.md) §13). Graphics tab LATER (no quality tiers exist) | [HUB_UX](../ux/HUB_UX.md) §11 |
| P0-13 | **Rewards panel (09/10/11 combined minimum)** | One Rewards screen with Daily (`DR-01`, `DR-03`), Playtime (`PT-01`, `PT-02`, `PT-03`, `PT-04`) and Challenges (`CH-01`…`CH-03`); the claim pattern; no "streak" wording | [REWARDS_UX](../ux/REWARDS_UX.md) §1–4 |
| P0-14 | **26 Mobile** and **27 Console** reviews of every P0 page | Thumb-zone and safe-area overlays; focus maps (initial focus, order, back target) for the Hub menu, loadout, results and settings | [RESPONSIVE_INPUT_MATRIX](../ux/RESPONSIVE_INPUT_MATRIX.md) |

## 4. P1: needed for the closed test to feel complete, not to play the loop

| # | Page | Frames |
|---|---|---|
| P1-1 | **12 Mastery** (minimum) | `MA-01` index at 4 monsters; `MA-02` shrine at Mastery 1, 4, 7, 10; "Arrives in update" state; `MA-03` post-match level up |
| P1-2 | **19 Profile** (minimum) | `PF-01` card; Career and Casual tabs; History; zero states. Ranked tab shows locked/unranked only |
| P1-3 | **16 Ranked** (locked and resting only) | `RK-01` locked checklist; `RK-15` resting; the Night Fare Stop plaque. No queue, match-found or results beats yet |
| P1-4 | **18 Party** | `PA-01`…`PA-04` and the leader-travel toast (parties exist in runtime and testers will play in groups) |
| P1-5 | **05 Attack card** full 8 states | Needed the moment the first alternative attack is designed |
| P1-6 | **29 Prototype flows** | P-01 first session, P-02 Beginner to Level 5, P-03 interrupted graduation, P-04 Current Game fresh, P-05 join-in-progress, P-14 Casual post-match |
| P1-7 | Tablet check frames | Loadout, scoreboard, settings |

## 5. LATER (do not draw for this slice)

08 Locker cosmetics categories and previews · 13 Battle Pass · 14 Premium · 15 Group reward · 17 Customs · 20 Leaderboards and the Hall of Haunts labels · 22 Capture HUD · 23 Hoard HUD · Ranked theme mode, queue, match found, travel, Ranked results and crests · Shop · Graphics tab · monster rail at 8/12/20+ · the `HUB-12` season card.

## 6. Decisions and risks that sit on the Figma path

| Item | Status | Recommendation |
|---|---|---|
| Display font (Q-22) | **Blocks approval of any screen.** The UX plan asks for a readability test with five players aged 9–15, but the testing policy defers external human testing until the EA build is substantially assembled ([PROJECT_STATE.md](../../PROJECT_STATE.md) "Testing policy") | Pick the font on internal evidence (phone-size renders at the minimum type sizes, TV-distance mock, character-confusion check on numbers and names). Mark the choice PROVISIONAL and run the kid readability test inside the closed test. Changing the display font later is one text-style change |
| Title cards and countdown | TEMP in code today | They are part of P0-4 and P0-6; the TEMP cards must not ship to the closed test unlabelled |
| Next Up priorities 3 and 6 | Need runtime fields and content that the slice does not have (Ranked open, affordable attack) | Draw the card component once; only priorities 1, 2, 4, 5, 7 get frames |
| Rewards screens vs feature flags | `dailyRewards`, `playtimeRewards`, `challenges` default **off** in `FeatureFlags` | P0-13 is drawn because the slice turns those three on (decision in [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §4); if the developer keeps them off, P0-13 drops to P1 |

## 7. Order of work

01 Foundations (P0-1, P0-2) → 02 Components (P0-3) → 21 Match HUD (P0-4) → 05 Select (P0-5) → 24 Post-match (P0-6) → 03/04 Hub and Current Game (P0-9, P0-10) → 06/07 FTUE and Graduation (P0-7, P0-8) → 28 Errors (P0-11) → 25 Settings (P0-12) → Rewards (P0-13) → 26/27 reviews (P0-14) → P1.

This keeps the matching order of [FIGMA_FILE_PLAN](../ux/FIGMA_FILE_PLAN.md) §3 (design system, match HUD, loadout, results, Hub) and puts FTUE after the screens the FTUE itself reuses (the HUD score element, the prompt note, the loadout first-pick variant).

## 8. Acceptance for "Figma P0 done"

- Every P0 frame exists in D, P and C, plus Ps for the four check screens.
- Every P0 page has its state map, focus map (C), copy keys from [COPY_DECK](../ux/COPY_DECK.md) and an annotations frame linking the spec section.
- Contrast table re-checked on the chosen font and sizes.
- Each page marked **Approved** on the 00 Cover index by the developer. Nothing counts as approved because it was drawn.

## 9. Runtime screens built ahead of Figma (2026-10-14, overnight slice)

The developer asked for the P0 runtime screens tonight, so that the Hub → Match → Hub slice can be played before Figma exists. They are built in code (`src/client/UI/`) on the Midnight Paper & Ink tokens (`UI/Theme`, `UI/Kit`).

**Every one of them is PROVISIONAL: not Figma-approved and not final.** This is a deliberate, recorded exception to the §1 gate, scoped to this slice. When a frame below is approved, its screen is rebuilt to the frame. Approval is never implied by the code existing.

| Code screen | P0 frame(s) it stands in for | Provisional today | Must change once approved |
|---|---|---|---|
| `HubScreen`: Level and Coins chips, PLAY / Current Game card and status line, Unlock Ranked checklist, daily-rewards note, error line held for 6 s | P0-9 `HUB-01`, P0-10 `CG-01…09`, `ERR-08` | Straight-cornered cards (Kit has no 9-slice yet), system UI font, no HubRail or PocketBook menu, no Next Up card | Cut-corner 9-slice cards, the chosen display font (Q-22), HubRail/PocketBook/TabBar, input glyphs |
| `HubScreen.graduation`: "You've graduated from the First Haunt…" and LET'S GO | P0-8 `GRAD-01…05` (short form) | One card, no storyboard, no Reduced Motion variant | Full graduation storyboard |
| `TravelCard` | `LD-02`, `CG-12` | Text card only; not shown for public Casual since 2026-10-14 (the Hub uses the "Through the Gate…" card) | Travel card art and motion |
| `MatchScreens`: "Waiting for players" | `LD-03` / waiting state | Text card | Skeleton and loading mark (blinking carved eyes) |
| `MatchScreens`: loadout select (four cards, Pick, READY with ready count, server timer; quick "Jump in" variant) | P0-5 `LS-01`, `LS-05`, `JIP-01` | Cards tilt but have no hero stage; starter attack only (no alternative attacks exist) | `Card/Monster`, `Card/Attack` components, rail with teasers, hero-stage lighting |
| `MatchScreens`: Keep HUD (clock card, score card, Top keepers board, "You've got the pumpkin! Keep it!") | P0-4 page 21 | No touch-layout sizing presets, no glyph hints, no TIME!/WINS! stamp art | Score bar to 16 players, touch layouts S/D/L, glyphs, Reduced Flash variant |
| `MatchScreens`: Top 3, Scoreboard, Rewards, Closed (Hub-hosted Casual: Play next / Back to Hub, same server; Match place: PLAY AGAIN / Back to Spookside; Beginner "Nice haunting! Next match in…") | P0-6 `PM-10`, `PM-20`, `PM-30` compact, `PM-35`, `PM-40` | Text rows; reward lines from `SliceViews.rewardLines` (honest saved / relayed / pending / failed / withheld states) | Podium art and poses, the reveal storyboard, TV two-column scoreboard above 12 rows |
| `BeginnerScreens`: first pick, tutorial prompt note ("First Haunt n / 9", left of centre), pick stamp | P0-7 `FTUE-02`, prompt-note anatomy | No lesson lanterns or fallback ladder; text prompt only | Prompt-note component, lesson frames per stage, ×4 attack lessons |
| `SettingsPanel` (Music, Sound effects, Ambience, Menu sounds, Reduced motion, Reduced camera motion, Camera shake, Reduced flash, Interface size; Done) | P0-12 essentials | One list, no tabs, steppers rather than sliders, no live preview, no Reset | Tabs (Camera, Accessibility, Audio, Controls), `Slider/Ink`, `Toggle/Lantern`, live UI-scale preview |
| "Loading your stuff…" | `LD-01` | Text only | Loading mark and skeletons |

**Common to all of them:**

- Primary buttons are upper case and at least 44 px tall.
- `Kit.focus` gives gamepad initial focus on each screen's primary button.
- Reduced Motion and `UIScale` come from the saved settings.

**Not done (P2-9):**

- full gamepad focus maps;
- the console title-safe pass;
- phone thumb-zone review (P0-14).

