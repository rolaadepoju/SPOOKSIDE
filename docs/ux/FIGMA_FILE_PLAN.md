# Figma file plan

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md).


The page and frame architecture for the production Figma file. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). **Figma is the source of truth for every production screen** (LOCKED, [FIGMA_UX_MAP](FIGMA_UX_MAP.md)): this plan says *what to draw*; the docs it links say *what each state must do*. Existing file: SPOOKSIDE-UI ([FIGMA_UX_MAP](FIGMA_UX_MAP.md) has the link; blank as of 2026-10-11, not inspected in this lane).

## 1. Conventions

### 1.1 Frames and platforms (SPEC)

| Code | Platform | Frame size | Required for |
|---|---|---|---|
| `D` | Desktop | 1920×1080 | Every state (LOCKED: Desktop, Mobile, Console/TV) |
| `P` | Phone, landscape | 844×390 (safe-area overlay for a notched phone) | Every state |
| `C` | Console/TV | 1920×1080 with the 5% title-safe overlay | Every state |
| `T` | Tablet, landscape | 1180×820 | Check frames for dense screens (loadout, Locker, Pass, scoreboard, settings) |
| `Ps` | Small phone | 640×360 | Check frames for the match HUD, scoreboard, loadout, Hub HUD |
| `Dl` | Small laptop | 1366×768 | Check frames for the Hub HUD and loadout |

### 1.2 Naming (SPEC)

- Pages: `NN Name` exactly as §2.
- Frames: `{ID} {State} · {Platform}`, e.g. `DR-01 Claimable · P`. IDs come from the UX docs ([UX_SPEC_INDEX](UX_SPEC_INDEX.md) §3.2), so code, docs, analytics and Figma share one vocabulary.
- Storyboards (sequences): `{ID} Storyboard · {Platform}` with numbered beats inside.
- Components: `Category/Variant/Size` ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §7); variants for state and platform, never separate components per state.
- Variables: primitives → semantic with modes `Default`/`Ranked`; type sizes with modes `Desktop`/`Phone`/`Tablet`/`TV`.

### 1.3 Every screen page includes

A **state map** frame (all states of the page and the transitions between them), a **focus map** frame for `C` (initial focus, order, back target), the **copy keys** used (from [COPY_DECK](COPY_DECK.md)), and an **annotations** frame linking to the spec section.

## 2. Pages and frames

### 00 Cover
Cover art frame · File index (pages with status: Not started / In progress / In review / Approved) · Status legend · Changelog · Links to [UX_SPEC_INDEX](UX_SPEC_INDEX.md).

### 01 Foundations ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §2–6, §9–14)
Colour primitives · Semantic tokens (Default, Ranked) · Contrast table · Reserved colours (objective and gameplay signals) · Type scale per platform · Font candidates readability board (Q-22) · Spacing · Layout grids (D, P, T, C) · Shape: cut corners, crooked tilt, ink border, ink shadow, the Curl · Elevation levels · Iconography grid and the fixed icon set · Motion tokens and transition storyboards · Reduced Motion / Reduced Flash variants · Safe-area templates (P notch, T, D with Roblox top bar, C title-safe) · Focus ring anatomy · Input glyph sets (keyboard, Xbox, PlayStation, touch).

### 02 Components ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §7–8, §10)
`Btn/*` (Primary, Secondary, Tertiary, Danger, Icon, HUDPlay) × sizes × states · `Tab/Paper` · `Progress/Ink`, `/Segmented`, `/Candles`, `/Ring` · `Tile/Reward` (6 states) · `Card/Monster` (6 states, 3 sizes) · `Card/Attack` (8 states) · `Card/Challenge` (5 states, 4 seals) · `Chip/Currency` (+delta) · `Nav/HubRail`, `Nav/PocketBook`, `Nav/TabBar`, `Nav/Back` · `Modal/Card` · `Banner/Inline` · `Toast/Stamp` · `Note/Ink` (prompt and tooltip variants) · `Row/Score` (normal, own, left, compact) · Difficulty seals, notification dot, New ribbon · `Toggle/Lantern`, `Stepper`, `Slider/Ink`, `Select/Cards` · `Glyph/Input` · `Skeleton/*` and the loading mark · Rarity frames (4) · Rank crest placeholders (8 tiers + notches).

### 03 Hub HUD ([HUB_UX](HUB_UX.md) §2–6, §13)
`HUB-01` HUD (D, P, C, Dl, Ps) · Menu open: HubRail (D), PocketBook (P), TabBar (C) · More ways to play panel · Next Up card × 7 priorities · `HUB-10` … `HUB-17` arrival states · Notification dots and toast queue · Physical proximity prompt style · Hub spatial hierarchy diagram (from [HUB_UX](HUB_UX.md) §2.2) for the blockout.

### 04 Current Game ([HUB_UX](HUB_UX.md) §7)
Gate board + PLAY status line for `CG-01` … `CG-09` · `CG-10` Joining · `LD-02` travel card · `CG-12` Arriving · `CG-13` transition handoff · `JIP-01` quick loadout · `JIP-02` spawn protection look · `JIP-03` overlay · Party cases (leader travel toast, member refusal, heads-up F-20) · Join failure toasts ([HUB_UX](HUB_UX.md) §7.5).

### 05 Monster + Attack Select ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2)
`LS-01` … `LS-06` (match variant) · Ranked variant · Quick variant · Locker variant · First-pick variant · Rail at **4, 8, 12, 20+** monsters (D, P, C) · All-monsters grid with role filters · Attack card states × 8 · Skin row · Coming Soon card · Hero stage lighting reference.

### 06 Beginner / FTUE ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §3–6)
`LD-01` · `FTUE-01` reveal storyboard · `FTUE-02` first pick · Prompt note anatomy · Fallback ladder L0–L4 (per platform: phone button highlight, gamepad glyph, keyboard glyph) · Lesson frames for movement, jump, dash, grab, throw, attack (×4 monsters), possession, Lit Fuse (heat visual references, no numbers), snatch drill · Lesson lanterns · `FTUE-20` gate · `TIP-01` … `TIP-10` placement · `BEG-01` … `BEG-05` · Intro beats 1–7 ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §6.4) · The Yard layout diagram (for the Blender blockout).

### 07 Graduation ([FTUE_AND_BEGINNER](FTUE_AND_BEGINNER.md) §7)
`PM-30g` Level 5 beat · `GRAD-00` · `LD-GRAD` · `GRAD-01` … `GRAD-06` storyboard (full) · Short (interrupted) variant storyboard · Skip end state · Party line · Reduced Motion variant.

### 08 Locker ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §3–4)
Category tabs (9) · Grid with item states · Preview per category (skin, attack, attack effect, pumpkin skin, emote, victory pose/podium effect, title/banner/badge) · Empty category (hidden rule documented) · `LK-20` … `LK-23` unlock flow · Trial ribbon (FUTURE).

### 09 Daily Rewards ([REWARDS_UX](REWARDS_UX.md) §2)
`DR-01` … `DR-07` · Claim sequence storyboard (pending → stamp → receipt) · Round rollover · Major milestone.

### 10 Playtime Rewards ([REWARDS_UX](REWARDS_UX.md) §3)
`PT-01` … `PT-06` · Moon phases at 0/1/2/3/4 milestones · Tooltip · Post-match credit line.

### 11 Challenges ([REWARDS_UX](REWARDS_UX.md) §4)
Daily tab and Weekly tab · `CH-01` … `CH-07` · Monster-specific and mode-specific cards · Custom footer · Pass XP fly-to.

### 12 Mastery ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §5)
`MA-01` index (4 and 20+ monsters) · `MA-02` shrine at Mastery 1, 4, 7, 10 (maxed) · Eligibility seal states (reached, "???") · `MA-03` post-match level up · `MA-04` zero state · Side-by-side "not a Battle Pass" comparison board.

### 13 Battle Pass ([REWARDS_UX](REWARDS_UX.md) §5)
`BP-01` … `BP-07` · Track at tier 1, mid-season, completed · Premium track non-owner vs owner · Catch-up hook slots: bonus-week ribbon, catch-up indicator, Season missions tab.

### 14 Premium ([REWARDS_UX](REWARDS_UX.md) §6)
`PRM-01` … `PRM-04`.

### 15 Group Reward ([REWARDS_UX](REWARDS_UX.md) §7)
`GRP-01` … `GRP-04` (`GRP-05` is "hidden": annotate only).

### 16 Ranked ([RANKED_UX](RANKED_UX.md))
Ranked theme board · `RK-01` … `RK-16` · Queue chip on the HUD · `RK-20` … `RK-27` results beats · Crests: 8 tiers, division notches, placement state.

### 17 Customs ([HUB_UX](HUB_UX.md) §8)
`CU-01` … `CU-05` · Code entry with on-screen/system keyboards (P, C) · Create steps with steppers/toggles · No-progress banner placements.

### 18 Party ([HUB_UX](HUB_UX.md) §9)
`PA-01` … `PA-05` · Invite toast in-menu vs free-roam on C.

### 19 Profile / Stats ([HUB_UX](HUB_UX.md) §10)
`PF-01` … `PF-04` · Career / Casual / Ranked / Monsters / History tabs · Zero states · Tables vs cards (P).

### 20 Leaderboards ([HUB_UX](HUB_UX.md) §10)
`LB-01` (Casual, Ranked) · Filters · Own row pinned · Empty and unavailable states · Hall of Haunts statue labels.

### 21 Match HUD: Keep the Pumpkin
Score bar (up to 16 players: own score, leader; no target or denominator: Keep is timer-based since 2026-10-14) · Carrying state · Heat shown on the pumpkin only (references, LOCKED: no numeric heat) · Loose-pumpkin marker · Out-of-bounds reset · Last 30 s · Countdown 3-2-1/GO · `TIME!` stamp (Keep always ends on the timer) · Touch layout at Small/Default/Large button sizes (P, Ps, T) · Gamepad and keyboard glyph hints · `JIP-03` overlay and `TIP-*` placement · Ranked variant · Reduced Flash variants.

### 22 Match HUD: Capture (FUTURE)
Placeholder frames: team score bar (shape + colour team indicators, LOCKED readability rule), flag/home states, carrier marker. Not designed until the mode is greenlit.

### 23 Match HUD: Hoard (FUTURE)
Placeholder frames: four team hoards, carried count, bank prompt. Not designed until the format is resolved.

### 24 Post-Match / Top 3 / Rewards ([POST_MATCH_UX](POST_MATCH_UX.md))
Ending stamp · Outro placement chip · `PM-10` with 3/2/1 players · `PM-20` scoreboard 16 rows (D, P, Ps, C with the TV two-column layout), own row, left rows · `PM-30` full reveal storyboard and compact card · `PM-31` … `PM-37` · `PM-40` decisions for Casual, Ranked, Custom, Beginner, party member · Waiting-for-options state.

### 25 Settings ([HUB_UX](HUB_UX.md) §11)
Six tabs (D, P, C) · Live preview for UI Scale and button size · Reset to defaults.

### 26 Mobile
Thumb-zone and safe-area overlays for every primary screen · Touch HUD layouts (Hub, match) · PocketBook menu · Keyboard-up states (code entry) · Check frames at Ps and 932×430 · Orientation note (landscape only).

### 27 Console / TV
Title-safe templates · Focus maps for: Hub menu, loadout, Locker, Pass, Ranked panel, results, settings · Glyph sets (Xbox, PlayStation) · Couch-distance readability checks (a photo-distance mock at 2.5 m) · Back-behaviour map ([RESPONSIVE_INPUT_MATRIX](RESPONSIVE_INPUT_MATRIX.md) §4).

### 28 Error / Offline / Loading ([ERROR_STATES_UX](ERROR_STATES_UX.md))
`ERR-01` … `ERR-31` in their presentation types · `LD-01` … `LD-04` · Skeleton screens for Hub, Locker, Pass, Profile · Kick-message copy reference (Roblox-rendered, copy only).

### 29 Prototype flows
Clickable flows, each in P and C at least (D where it differs):

| Flow | Path |
|---|---|
| P-01 First session | `LD-01` → `FTUE-01` → `FTUE-02` → lessons → `FTUE-20` → `LS-01` → match → `PM-*` → `BEG-04` |
| P-02 Beginner to Level 5 | `BEG-01` → match → `PM-30g` → `GRAD-00` → `LD-GRAD` → `GRAD-01` … `GRAD-05` |
| P-03 Interrupted graduation | Hub arrival (pending) → short variant |
| P-04 Current Game, fresh | `HUB-10` → PLAY → `CG-10` → `LD-02` → `LS-01` → `LS-05` → intro |
| P-05 Join-in-progress | PLAY on `CG-03` → travel → `JIP-01` → `JIP-03` |
| P-06 Daily claim | `DR-01` → pending → success → `DR-03`; failure and already-claimed branches |
| P-07 Playtime | results credit → `PT-02` claim → `PT-04` done for today |
| P-08 Challenge to Pass tier | `PM-32` claim → Pass XP → `BP-03` |
| P-09 Attack unlock | `LS`/Locker locked card → `LK-20` → `LK-22` → equip |
| P-10 Ranked full loop | `RK-01` → `RK-02` → `RK-03` → `RK-04` → `RK-05` → `RK-04` → `RK-06` → `RK-07` → `RK-08` → `RK-10` → results `RK-20` … `RK-27` |
| P-11 Ranked failures | `RK-09` abort, `RK-16` excused, `RK-12` reconnect, `RK-13` expired |
| P-12 Customs | `CU-01` → `CU-03` → `CU-04`; `CU-02` with errors |
| P-13 Party | `PA-02` → `PA-03` → leader PLAY → party travel |
| P-14 Casual post-match | `PM-40` Play again / Back to Hub / auto-return |
| P-15 Error sampler | One instance of each presentation type |

## 3. Order of work

Matches [FIGMA_UX_MAP](FIGMA_UX_MAP.md) §3 (design system → match HUD → loadout → results → Hub/Current Game → the rest by launch-slice priority) and the task order in [IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §2: 01 → 02 → 21 → 05 → 24 → 03/04 → 06/07 → 28 → 09–15 → 08/12 → 16 → 17–20, 25 → 26/27 reviews → 29.
