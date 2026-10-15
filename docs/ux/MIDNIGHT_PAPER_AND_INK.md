# Midnight Paper & Ink: design system specification

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](../ui/SPOOKSIDE_DISPLAY_TYPEFACE.md).


The production spec for SPOOKSIDE's UI identity, written to be rebuilt as the Figma foundations and component library ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md) pages 01–02). Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Tags: [UX_SPEC_INDEX](UX_SPEC_INDEX.md) §3.1.

**Figma is the source of truth** for every final visual ([FIGMA_UX_MAP](FIGMA_UX_MAP.md)). This page fixes the *system*: roles, scales, states and rules. Exact values marked **RECOMMENDATION** are starting points the Figma pass may move; values marked **SPEC** are rules the Figma pass keeps.

## 1. Identity (LOCKED direction, [art-bible.md](../art/art-bible.md) §8)

Use: crooked cut-card shapes, ink-plum surfaces with bone-cream text and borders, carved or stamped title treatments, tarot-like monster cards, physical button press and squash, stamped score changes, moon and candle motifs.

Avoid: glossy simulator UI, giant rainbow gradients, generic rounded pills, badge spam. Also never: excessive neon, bloom-style glow on text, full-screen white flashes, strobing above 3 Hz ([art-bible.md](../art/art-bible.md) §6, §10).

### 1.1 What that means in practice (SPEC)

| Principle | Rule |
|---|---|
| **Paper, not glass** | Surfaces are matte layered paper and card stock. No glassmorphism, no glossy highlights, no inner bevel gloss. A faint paper grain (3–5% opacity) is allowed on large surfaces only. |
| **Ink, not neon** | Borders and type are ink-weight lines in bone-cream. Glow is reserved for *carved light*: candle-yellow light coming *out of* a carved cut (focus, claimable, the eyes motif). One glowing element per view at most. |
| **Crooked, not broken** | Cards in rails sit at ±0.5–1.5° and straighten to 0° when focused or selected. Text baselines are never rotated more than 2°, and body text never. Reading is always level. |
| **Stamped, not floated** | Changes land like a stamp: a short overshoot, one ink-darken frame, settle. Numbers count up, then stamp. |
| **Flat colour, painted accents** | No gradients wider than one hue step. Painted texture lives in illustrations and card art, not in UI chrome. |
| **70/30 cute/creepy** | Friendly shapes and copy; spooky comes from palette, the carved eyes motif, the Curl and moonlight, never from horror imagery. |
| **Readable first** | Every rule above yields to legibility on a phone and at TV distance (§3, §14). |

## 2. Colour

### 2.1 Palette tokens (RECOMMENDATION values; roles are SPEC)

| Token | Hex | Role |
|---|---|---|
| `ink-950` | `#140B1F` | Deepest background, scrims, results backdrop |
| `ink-900` | `#1D1129` | App background behind cards |
| `plum-800` | `#2B1A3B` | Default card surface |
| `plum-700` | `#3B2552` | Raised surface, hovered card, selected tab |
| `plum-600` | `#523474` | Borders on dark surfaces, dividers, track backgrounds |
| `teal-800` | `#10303A` | Moonlit secondary surface (Ranked, Mastery panels) |
| `teal-600` | `#1F5A63` | Secondary fills, inactive progress tracks |
| `teal-400` | `#4FA3A5` | Secondary accent text and icons |
| `moon-200` | `#CFC6E8` | Secondary text, moonlight highlights |
| `bone-100` | `#F3E9D6` | Primary text, ink borders, paper tiles |
| `bone-300` | `#D8C9AE` | Muted text |
| `bone-500` | `#A8977D` | Disabled text, placeholder text |
| `candle-400` | `#F6C55E` | Primary action fill, focus ring, claimable glow, carved light |
| `amber-500` | `#E39A3B` | Warm accent, warnings, currency highlights |
| `pumpkin-500` | `#F27A1F` | **The objective.** See §2.3 |
| `rose-400` | `#EE7387` | Errors and destructive actions (always with an icon) |
| `moss-400` | `#93CF8C` | Success and "complete" (always with a check) |
| `silver-300` | `#C9CED8` | Ranked accent (moon-silver) |

### 2.2 Measured contrast (WCAG ratio, computed for these hex values)

| Text colour | on `ink-950` | on `ink-900` | on `plum-800` | on `plum-700` | on `teal-800` |
|---|---|---|---|---|---|
| `bone-100` | 15.9 | 15.0 | 13.3 | 11.1 | 11.6 |
| `bone-300` | 11.7 | 11.1 | 9.8 | 8.2 | 8.6 |
| `bone-500` | 6.7 | 6.3 | 5.6 | 4.7 | 4.9 |
| `moon-200` | 11.8 | 11.1 | 9.8 | 8.2 | 8.6 |
| `candle-400` | 11.9 | 11.2 | 9.9 | 8.3 | 8.7 |
| `amber-500` | 8.2 | 7.7 | 6.8 | 5.7 | 5.9 |
| `teal-400` | 6.5 | 6.1 | 5.4 | 4.5 | 4.7 |
| `rose-400` | 6.8 | 6.4 | 5.7 | 4.7 | 4.9 |
| `moss-400` | 10.5 | 9.9 | 8.8 | 7.3 | 7.7 |
| `silver-300` | 12.1 | 11.4 | 10.1 | 8.5 | 8.8 |

`ink-950` text on a `candle-400` button: 11.9. **SPEC:** body text ≥ 4.5:1, large text and meaningful graphics ≥ 3:1, and any token change in Figma re-runs this table. `teal-400` on `plum-700` (4.5) is the floor: do not darken either.

### 2.3 Reserved colours (LOCKED, [art-bible.md](../art/art-bible.md) §5)

- **During active gameplay, glowing saturated pumpkin orange is reserved for the objective.** Match HUD uses `pumpkin-500` only for the pumpkin, the carrier marker and score-while-carrying. Menus may use it for pumpkin-themed items (Pumpkin Skins tab), never for generic buttons.
- **Gameplay signal colours** (Pounce red, Hex Gust magenta, Skeleton yellow, Ghost cyan, Lit Fuse orange → red) are never used for HUD chrome during a match. Attack cards in menus may carry their signal colour as a small accent stripe, so players learn it.
- Colour is never the only carrier of meaning (LOCKED, [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §4): every state also changes shape, icon or text.

### 2.4 Semantic tokens (SPEC names; Figma variables)

| Semantic | Default | Ranked theme |
|---|---|---|
| `surface/base` | `ink-900` | `ink-950` |
| `surface/card` | `plum-800` | `teal-800` |
| `surface/raised` | `plum-700` | `#173F4A` (teal-800 one step up) |
| `text/primary` | `bone-100` | `bone-100` |
| `text/secondary` | `moon-200` | `silver-300` |
| `text/muted` | `bone-300` | `bone-300` |
| `text/disabled` | `bone-500` | `bone-500` |
| `accent/primary` | `candle-400` | `candle-400` (used sparingly) |
| `accent/secondary` | `teal-400` | `silver-300` |
| `border/ink` | `bone-100` at 70% | `silver-300` at 70% |
| `focus/ring` | `candle-400` | `candle-400` |
| `state/success` | `moss-400` | `moss-400` |
| `state/warning` | `amber-500` | `amber-500` |
| `state/error` | `rose-400` | `rose-400` |
| `match/objective` | `pumpkin-500` | `pumpkin-500` |

The Ranked theme is a variable mode, not a second component set (§16).

## 3. Typography

### 3.1 Shippable fonts (LOCKED rule; family choice RECOMMENDATION)

- **Only fonts that can legally ship in a Roblox experience.** Today that means Roblox's built-in font families (the `Enum.Font` / `Font.new` families). No desktop font, web font or purchased font is assumed shippable. Whether Roblox accepts uploaded custom fonts must be **verified in Studio** before any plan depends on it.
- **Hand lettering ships as owned artwork** (images exported from Figma) only for strings that are never localized: the SPOOKSIDE logo and brand marks. Every player-readable string uses a font so it can be localized.
- At most **two families plus one accent** on any screen.

Recommended families (verify availability and weights in Studio before locking):

| Role | Recommendation | Why | Fallback |
|---|---|---|---|
| Display (stamps, titles of ≤ 4 words) | **Grenze Gotisch** (bold/black) | Storybook-gothic, carved feel, reads at large sizes | **Merriweather** (black/bold): sturdy storybook serif. Run both through the phone readability test (§15) with the age group before locking. |
| UI and body | **Builder Sans** | Roblox's own UI family: many weights, very legible at small sizes, familiar to Roblox players without looking like a simulator | **Nunito** |
| Numbers (scores, timers, currency) | **Builder Sans** bold | Clear digits at TV distance; use fixed-width containers so counts don't jitter | Roboto Mono for tabular columns only |
| Accent (handwritten notes, tooltips' "ink note", max one line) | **Patrick Hand** | The "ink note in the margin" voice | Kalam |

**Avoid as primary families:** Luckiest Guy, Fredoka One, Gotham Black and similar heavy rounded faces (the generic simulator look), Creepster (horror cliché, poor legibility).

### 3.2 Type scale (RECOMMENDATION sizes; minimums are SPEC)

Sizes in Roblox UI units at the reference frame of each platform class (§14.1). Line height 1.15 for display, 1.3 for body.

| Token | Use | Desktop (1920×1080 ref) | Phone (844×390 pt) | Tablet (1180×820 pt) | Console/TV (1920×1080, 10-foot) |
|---|---|---|---|---|---|
| `type/display-xl` | Stamps: MATCH FOUND, LEVEL UP, WELCOME TO SPOOKSIDE | 72 | 40 | 52 | 84 |
| `type/display-l` | Screen titles | 48 | 28 | 36 | 56 |
| `type/heading-m` | Card titles, monster names | 32 | 20 | 24 | 36 |
| `type/heading-s` | Section labels, tab labels | 24 | 16 | 18 | 28 |
| `type/body-l` | Primary readable text, button labels L | 22 | 16 | 18 | 28 |
| `type/body-m` | Default body | 18 | 15 | 16 | 26 |
| `type/caption` | Secondary info, timers' units | 16 | 13 | 14 | 22 |
| `type/numeric-l` | Score, countdowns, currency in HUD | 40 | 24 | 30 | 48 |
| `type/numeric-m` | Reward amounts, progress counts | 28 | 18 | 22 | 32 |

**Minimums (SPEC):** rendered text never below 12 px on desktop (after UI scale), 13 pt on phones, 22 px on TV. Display styles are limited to 4 words; body lines to ~45 characters on phones and ~70 on desktop. All-caps only for display and button labels of ≤ 3 words. `TextScaled` is not used for body text (inconsistent sizes across screens); sizes come from tokens and `UIScale`.

### 3.3 Localization (SPEC)

- Every container allows **+35% text length** (German, Portuguese and Spanish run long) and wraps to two lines before truncating. Buttons grow horizontally, then wrap; they never shrink type below the minimum.
- Numbers use the player's locale separators. Time is shown in units ("2h 15m", "0:42"), never raw seconds.
- Copy keys and length budgets: [COPY_DECK](COPY_DECK.md).
- Built-in families do not cover every script. **Verify** Roblox's glyph fallback for the launch languages before locking families.

## 4. Spacing and layout

**SPEC:** 4-unit base grid.

| Token | Value | Typical use |
|---|---|---|
| `space/1` | 4 | Icon-to-label gap |
| `space/2` | 8 | Inside chips, between tightly related items |
| `space/3` | 12 | Inside buttons, list row padding |
| `space/4` | 16 | Card padding (phone), gaps in rails |
| `space/5` | 24 | Card padding (desktop), section gaps |
| `space/6` | 32 | Panel padding, screen gutters (desktop) |
| `space/7` | 48 | Between major regions |
| `space/8` | 64 | Hero spacing, TV gutters |

Layout grids (RECOMMENDATION): desktop 12 columns, 32 gutter, 96 margin; phone 8 columns, 16 gutter, margins = safe inset + 16; console/TV 12 columns, 32 gutter, margins = 5% title-safe (§14.3).

## 5. Shape language

| Element | Rule (SPEC) |
|---|---|
| **Cut corner** | Cards and panels have one cut (chamfered) corner, top-right by default, 8 u on phone / 12 u desktop / 14 u TV. Primary buttons have two diagonal cuts (top-left, bottom-right). This replaces rounded pills. |
| **Radius** | Where a curve is needed (chips, toggles, progress bar caps), radius 4–6. Never fully round pills except the circular icon buttons. |
| **Crooked tilt** | Cards in a rail: alternating −1.2°, +0.8°, −0.6°… (deterministic by index, so it never shuffles). Focused or selected card: 0°. Modals and text panels: 0°. Reduced motion does not remove the static tilt; it removes the tilt *animation*. |
| **Ink border** | 2 u bone-cream line at 70% on cards; 3 u on primary buttons; borders are slightly uneven (hand-inked 9-slice art), never a perfect vector stroke on hero elements. |
| **Ink shadow** | A hard offset shadow (0, 4 u) in `ink-950` at 80% under raised elements. No blurred drop shadows. |
| **The Curl** | Accent only: one Curl per component max (button end-cap, tab notch, progress cap, rarity frame). Never inside text. |
| **Carved eyes** | Reserved motif: the "???" monster slot, the loading mark, the Ranked crest and the focus glow's shape. Not decoration. |

**Implementation note (SPEC):** cut corners, hand-inked borders and paper grain are 9-slice images (`ImageLabel`/`ImageButton` with `ScaleType.Slice` and `SliceCenter`), exported from Figma, so they scale without distortion. Rotated `GuiObject`s do not clip descendants reliably in Roblox (verify in Studio): never rely on `ClipsDescendants` inside a tilted card; tilt the card's art layer, not a clipping container.

## 6. Surfaces and elevation

| Level | Surface | Shadow | Use |
|---|---|---|---|
| 0 | `surface/base` + vignette | none | Screen background, Hub menu backdrop (with 60% `ink-950` scrim over the 3D world) |
| 1 | `surface/card` | ink shadow | Cards, panels, list containers |
| 2 | `surface/raised` | ink shadow + 2 u lift | Focused/hovered card, selected tab, dropdowns |
| 3 | Bone paper tile (`bone-100` fill, `ink-950` text) | ink shadow | Reward tiles being revealed, receipts, the "note" style tooltip |
| 4 | Modal card over 70% `ink-950` scrim | ink shadow | One modal at a time (§7.10) |

Scrims never fully black: the world stays faintly visible behind menus so the Hub keeps its social feel.

## 7. Components

Component names are the Figma component names (`Category/Variant/Size`). Every component ships Desktop, Phone and TV size variants and every state in §8.

### 7.1 Buttons

| Component | Look | Use | Sizes (height: desktop / phone / TV) |
|---|---|---|---|
| `Btn/Primary` | `candle-400` fill, `ink-950` label (all caps ≤ 3 words), two cut corners, 3 u ink border, ink shadow | The one main action of a view: PLAY, READY, CLAIM, CONTINUE | L 64 / 56 / 72 · M 48 / 48 / 56 |
| `Btn/Secondary` | `plum-700` fill, `bone-100` label and border | Second action: Back to Hub, Change monster | L 64 / 56 / 72 · M 48 / 48 / 56 |
| `Btn/Tertiary` | Text + underline Curl, no fill | Low-emphasis: Details, Skip | M 48 / 48 / 56 (hit area, not glyph size) |
| `Btn/Danger` | `plum-800` fill, `rose-400` border and icon | Leave party, Cancel queue | M |
| `Btn/Icon` | Circular 48 / 48 / 56, ink border | Close, settings cog, info | n/a |
| `Btn/HUDPlay` | Oversized primary with carved-light inner glow, Curl end-cap | The Hub PLAY button only | 80 / 72 / 88 |

Rules (SPEC): one `Btn/Primary` per view; the primary sits at the reading end (bottom-right desktop/console, right thumb zone on phone); every button shows its input glyph on console and when a keyboard shortcut exists (§9.3); press = squash 0.94 → overshoot 1.03 → 1.0 over `motion/press`; the label never changes size during the press.

### 7.2 Tabs

`Tab/Paper`: paper tabs with a notch (Curl) on the selected tab; selected tab raised one level and joined to the panel below. Console shows LB/RB glyphs at the ends of the tab row; phone tabs scroll horizontally if more than 5 and keep the selected tab in view. Tab labels are text (icons optional), ≤ 2 words.

### 7.3 Progress bars

| Component | Look | Use |
|---|---|---|
| `Progress/Ink` | Bone-inked tube, `teal-600` track, `candle-400` fill, Curl end-cap at the fill head | Account XP, generic progress |
| `Progress/Segmented` | Same tube divided into milestone segments with tick notches and milestone icons above | Playtime moons, challenge targets with steps, Battle Pass tier |
| `Progress/Candles` | A row of N candles; lit = reached | Monster Mastery ([LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §5) |
| `Progress/Ring` | Thin ring around a portrait or level number | Level in the HUD profile chip, Mastery on monster cards |

Rules (SPEC): progress always shows numbers as text too ("320 / 450 XP", "3 / 5"); fills animate forward only (never backwards on screen; a reset shows a new bar); overflow (level up) fills, stamps the new level, then shows the new bar from the remainder.

### 7.4 Reward tiles

`Tile/Reward`: square bone-paper tile (level 3), category icon top, amount or item name stamped bottom.

| State | Look |
|---|---|
| Locked (not reached) | `plum-800` tile, contents visible but desaturated 50%, requirement caption ("Tier 12") |
| Reachable next | Normal tile with a dotted ink outline |
| Claimable | Bone tile, candle carved glow around the cut, gentle pulse ≤ 1 Hz, CLAIM button or the whole tile is the button |
| Claimed | Ink seal stamp "Taken" over the tile, tile 70% opacity |
| Premium-locked | Wax seal icon (shape, not colour) + "Premium" caption; contents visible (no mystery boxes) |
| Unavailable | Dashed border + "Not available right now" |

Rewards are always shown openly: what you get is visible before you get it. No mystery boxes, no randomized rewards.

### 7.5 Monster cards (tarot)

`Card/Monster`: 3:5 tarot card. Painted portrait (default skin or selected skin) fills the upper 70%; name (`heading-m`), title ("The Hunchback Hunter", `caption`) and soft role tag below; Mastery ring with level at the bottom-left corner; equipped attack icon bottom-right.

| State | Look |
|---|---|
| Live, idle | Tilted per rail, ink border |
| Focused | 0° tilt, lift, candle focus ring, portrait plays the select pose loop (3D preview elsewhere; the card stays 2D art) |
| Selected (current pick) | Candle "carved" corner notch + check stamp; stays 0° |
| Coming soon (`comingSoon`) | Dark card, silhouette with glowing carved eyes, "???" and "Coming Soon". Focusable, not selectable (LOCKED, [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md)) |
| Disabled (flagged off) | Card visible, 50% desaturated, "Resting" ribbon, reason on focus: "Not available right now" |
| Locked (future: earnable monster) | Portrait visible, lock seal, requirement caption. Not used at launch (all monsters free, [PRODUCT_BLUEPRINT](../PRODUCT_BLUEPRINT.md) §11) |

### 7.6 Attack cards

`Card/Attack`: landscape card, attack icon in its gameplay signal colour stripe, name, one-line description from `AttackCatalog.description`, two qualitative tags (e.g. "Close range", "Keeps the pumpkin" / "Drops the pumpkin"). **No numeric stats, no power bars, no rarity frames on attacks** (attacks are sidegrades, LOCKED). States: equipped, owned, locked with requirement, trial (FUTURE), coming soon, unavailable. Full behaviour: [LOCKER_AND_MASTERY_UX](LOCKER_AND_MASTERY_UX.md) §2.4.

### 7.7 Challenge cards

`Card/Challenge`: wide card. Left: difficulty seal (§7.12). Middle: objective in one line ("Hold the pumpkin for 60 seconds"), monster face icon if monster-specific, mode icon if mode-specific. Under it `Progress/Ink` with "35 / 60". Right: reward chips (Coins, Pass XP). States: in progress, complete-claimable (carved glow), claimed (seal), expired-unclaimed (see [REWARDS_UX](REWARDS_UX.md) §4), unavailable.

### 7.8 Currency chips

`Chip/Currency`: icon + amount, `numeric-m`, `plum-800` fill, ink border. On change: the delta stamps beside it ("+50" in `candle-400`), the amount counts to the new value over `motion/count`, then the chip does one squash. Negative deltas (spending) stamp in `bone-300` with "−", never red (spending is not a failure). Large numbers abbreviate only above 99,999 ("120K").

### 7.9 Navigation

| Component | Desktop | Phone | Console/TV |
|---|---|---|---|
| `Nav/HubRail` | Left vertical card stack of the Hub menu entries, each a small tilted card with icon + label + badge | Hidden behind one `Menu` button; opens `Nav/PocketBook` | Hidden; opens as `Nav/TabBar` |
| `Nav/PocketBook` | n/a | Full-screen menu of large tiles (2 rows × 4), ≥ 72 pt tall | n/a |
| `Nav/TabBar` | Top tab row inside any multi-section screen | Same, scrollable | Same with LB/RB glyphs; the Hub menu itself is a TabBar of sections |
| `Nav/Back` | Top-left back chevron + Esc | Top-left back button (inside safe area) | B / Circle; glyph shown bottom-left |

Hub information architecture: [HUB_UX](HUB_UX.md) §4.

### 7.10 Modal structure

`Modal/Card` (SPEC): one modal at a time, never stacked. Anatomy: stamped title (≤ 4 words), body ≤ 2 lines, optional illustration, ≤ 2 actions (primary right / console A; secondary left / console B). Close by B, Esc, the secondary action, or tapping the scrim (unless the modal is a required decision). Modals never appear during Live gameplay except connection loss ([ERROR_STATES_UX](ERROR_STATES_UX.md)). Arrival modals are banned except graduation and the once-per-season Battle Pass intro ([HUB_UX](HUB_UX.md) §6).

Non-modal patterns, preferred: `Banner/Inline` (top of a panel, for errors and info), `Toast/Stamp` (bottom-centre on desktop, top-centre on phone, 3 s, one at a time, queued max 3), `Note/Ink` (tooltip: bone paper note with Patrick Hand accent title, Builder Sans body).

### 7.11 Lists and the scoreboard

`Row/Score`: placement number (stamped for 1–3), avatar portrait, display name, monster icon, score, possession time. Own row: candle border + pinned when scrolled. 16 rows must fit a phone in landscape without horizontal scroll (LOCKED, [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md)): on phones the row is 20 pt tall in compact mode with name truncation at 14 characters and possession hidden behind a toggle ([POST_MATCH_UX](POST_MATCH_UX.md) §3).

### 7.12 Difficulty seals, badges and dots

- **Difficulty seals (SPEC):** easy = one flame, normal = two flames, hard = three flames, weekly = moon. Shape and count carry the meaning; colour tints (moss, amber, rose, moon) are secondary.
- **Notification dot:** one 10 u candle dot on a nav entry when something is claimable there. Counts appear only inside the opened screen, never as "99+" badge spam. A dot clears when its screen is opened, even if the player claims nothing.
- **New ribbon:** "New" ribbon on a card the first time it appears; clears on focus.

### 7.13 Settings controls

`Toggle/Lantern` (lantern lit/unlit + On/Off text), `Stepper` (− value +, for console-friendly numbers), `Slider/Ink` (stick and arrow keys move it in 5% steps; drag on touch), `Select/Cards` (small option cards: Small/Default/Large). No free-text numeric fields anywhere (console has no reliable keyboard).

### 7.14 Input glyphs

`Glyph/Input`: shows the action's binding for the active input type from `Input/InputBindings`: keyboard keycap, gamepad button (Xbox and PlayStation glyph sets), or a touch button icon. Glyphs swap live when the last input type changes. Never show "Press E" as text; show the glyph.

### 7.15 Loading and skeletons

`Skeleton/*`: the final layout in `plum-700` blocks with a slow ink shimmer (≤ 0.5 Hz). Never a blank screen, never a spinner alone for more than 1 s. The loading mark is a pair of carved eyes blinking slowly (1 blink / 2 s).

## 8. Interaction states (SPEC)

| State | Visual | Notes |
|---|---|---|
| Default | As specified per component | |
| Hover (pointer) | Lift 2 u, `surface/raised`, tilt eases to 0° | Adds polish only; nothing is revealed only on hover |
| Focus (gamepad/keyboard) | Candle focus ring (§9) + lift + 0° tilt | Always visible when a gamepad or keyboard was the last input |
| Pressed | Squash 0.94, ink shadow shrinks to 1 u | 80 ms in, `motion/press` out |
| Selected | Carved corner notch + check stamp, stays 0° | Distinct from focus (both can show) |
| Disabled | 50% desaturation, `text/disabled`, and **a reason** (caption or on focus) | Never a silent grey button. Disabled buttons are still focusable so the reason can be read. |
| Loading (request in flight) | Button label replaced by the blinking-eyes mark, button locked | One request per tap (LOCKED, [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md)). Timeout after 10 s → error state |
| Success | Stamp + `moss-400` check, then the new state | |
| Error | `rose-400` icon + one-line reason in the component or a `Banner/Inline` | Error copy: [ERROR_STATES_UX](ERROR_STATES_UX.md) |

## 9. Controller focus

### 9.1 Focus visual (SPEC)

- 3 u (TV 4 u) `candle-400` outline following the component's cut-corner shape, offset 3 u, plus a soft carved-light glow inside the cut corner, plus lift and 0° tilt.
- Implemented with each selectable's `SelectionImageObject` (or one shared focus frame that follows `GuiService.SelectedObject`), never the default Roblox selection box.
- The focus ring is visible against every surface (candle on plum/ink ≥ 8.3:1, §2.2).

### 9.2 Focus rules (SPEC)

- Every screen declares an **initial focus** (the primary action, or the current selection in a picker) and a **back target**.
- Focus order follows reading order; explicit `NextSelection*` links wherever the automatic guess would jump across the screen.
- Focus never lands on non-interactive art, and never gets lost: closing a modal returns focus to the element that opened it.
- Rails wrap at the ends only when the list is short (≤ 8); long lists stop at the ends.
- LB/RB switch tabs; LT/RT page long lists; B goes up exactly one level; the Hub menu closes with B at the top level.
- Holding a direction repeats after 400 ms at 8 steps/s.

### 9.3 Glyph display (SPEC)

Console: every actionable button shows its gamepad glyph at the left of the label. Desktop: keyboard glyphs appear only where a shortcut exists (Esc, Enter, Tab, Q/E for tabs). Phone: no glyphs.

## 10. Rarity presentation (cosmetics only)

**SPEC:** rarity exists only for cosmetics. Attacks, monsters and gameplay items never carry rarity. Rarity is expressed by frame *material* first, colour second.

| Rarity | Frame | Curl count | Label | Accent |
|---|---|---|---|---|
| Common | Plain bone paper, ink border | 0 | "Common" | `bone-300` |
| Rare | Ink-stamped border with teal ink wash | 1 | "Rare" | `teal-400` |
| Epic | Moon-foil border (flat lavender foil pattern, no gradient sheen) | 2 | "Epic" | `moon-200` |
| Legendary | Candlelit gilt border with a carved-light cut that glows softly | 3 | "Legendary" | `candle-400` |

Whether SPOOKSIDE uses rarity at all, and how many tiers, is a content decision ([EARLY_ACCESS_UX_QUESTIONS](EARLY_ACCESS_UX_QUESTIONS.md) Q-11). The system supports "no rarity" (Common frame for everything) without component changes.

## 11. Iconography (SPEC)

- Hand-inked line icons, 2 u stroke at 24 u, slightly uneven line, rounded terminals; filled variant for selected/active.
- Grid 24 u (phone and desktop), 32 u (TV). Optical size icons are drawn per size, not scaled.
- First-level navigation always pairs icon + label. Icon-only buttons are limited to universal actions: close, back, settings, info, mute.
- Fixed icon set for currencies and progress: Coin (a crooked coin stamped with a crescent), Account XP (a lantern), Mastery (candles), Pass XP (a moon ticket), RP (the Ranked crest), Challenge (flame seal), Playtime (moon phase).
- Monster icons are faces with the carved eyes; mode icons are pumpkin silhouettes (Keep: one pumpkin; Capture: two flags; Hoard: a pile).

## 12. Motion

### 12.1 Principles (SPEC)

1. **Ink lands, it doesn't float.** Entrances are quick with a soft overshoot; exits are quicker than entrances.
2. **One focal motion at a time.** In any view, only one element performs an attention animation.
3. **Presentation never blocks input.** Every animation can be interrupted by the next input; a reveal that is skipped jumps to its end state.
4. **Server time wins.** Countdowns animate against server deadlines; a late client snaps forward, it never replays.
5. **No strobe, no white flash.** Nothing pulses faster than 1 Hz in UI; nothing anywhere exceeds 3 Hz ([art-bible.md](../art/art-bible.md) §6).

### 12.2 Tokens (RECOMMENDATION values)

| Token | Duration | Easing (`TweenService` `EasingStyle`/`Direction`) | Use |
|---|---|---|---|
| `motion/quick` | 120 ms | Quad Out | Hover, focus, tab underline |
| `motion/standard` | 200 ms | Quint Out | Panels in, cards lift |
| `motion/exit` | 140 ms | Quad In | Panels out |
| `motion/emphasis` | 320 ms | Back Out (small overshoot) | Card flips, reward tile reveal |
| `motion/stamp` | 180 ms + 60 ms settle | Back Out, then one 33 ms ink-darken frame | Level up, MATCH FOUND, claimed seals |
| `motion/press` | 80 ms in, 140 ms out | Quad In / Back Out | Button squash |
| `motion/count` | 600–1,200 ms (scaled to the delta, capped) | Quint Out | Number count-ups |
| `motion/pulse` | 1,000 ms loop | Sine InOut | Claimable glow (≤ 1 Hz) |

Never Elastic or Bounce on text.

### 12.3 Transitions (SPEC)

| Transition | Motion |
|---|---|
| Hub → menu | Scrim fades in (`standard`), menu cards deal in from the left one after another with 30 ms stagger |
| Tab → tab | Content cross-slides 24 u in the tab direction with a fade |
| Screen → deeper screen | New panel slides over from the right; back reverses it |
| Any → loading/travel | Ink wipe: an ink blot spreads from the pressed button to full screen (300 ms), the loading card appears on it |
| Results step → step | Paper card slides up, the previous one tucks under (stack metaphor) |
| Reward reveal | Tile flips (`emphasis`), amount counts (`count`), stamps (`stamp`) |

### 12.4 Reduced motion (LOCKED setting, [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7)

With Reduced Camera Motion on (and as the UI's "reduced motion" too): slides become 150 ms fades; flips become cross-fades; tilt animations stop (static tilt stays); scale effects cap at 1.02; count-ups set the final value with one stamp; camera reveals become cuts or held stills ([PRESENTATION_ARCHITECTURE](../architecture/PRESENTATION_ARCHITECTURE.md) §9b). With Reduced Flash on: no ink-darken frame, glows at 50%, no pulse (static glow).

## 13. UI sound (concept, RECOMMENDATION)

Short, warm, papery: card shuffle for focus (very quiet, rate-limited), wood-stamp thump for confirm, candle "fwoomp" for claim, soft bell for MATCH FOUND, coin clinks scaled by amount (max 6 clinks). UI sounds play on the Voice/UI audio category ([CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7). Every meaningful sound has a visual equivalent. No sound until approved assets exist (the map's audio slots are empty for the same reason).

## 14. Platform frames and safe areas

### 14.1 Platform classes (SPEC)

| Class | Detected by | Reference frame | Scale rule |
|---|---|---|---|
| Phone | Touch primary and short side < 500 pt | 844×390 (check 640×360 and 932×430) | 1.0 at reference; tokens are already phone sizes |
| Tablet | Touch primary and short side ≥ 500 pt | 1180×820 (check 1024×768) | Tablet column of §3.2 |
| Desktop | Keyboard/mouse last input, not ten-foot | 1920×1080 (check 1366×768, 2560×1440) | `UIScale` = clamp(viewport height / 1080, 0.8, 1.25) |
| Console/TV | `GuiService:IsTenFootInterface()` | 1920×1080 at 10-foot | TV column of §3.2 |

The user's UI Scale setting (0.8–1.4, `ControlSettings.UIScale`) multiplies on top; minimums in §3.2 are checked at UI Scale 0.8.

### 14.2 Mobile safe areas (SPEC)

- Lay out inside the device safe area (notch, rounded corners, home indicator) and outside Roblox's own top-bar buttons. Use the engine's inset support (`ScreenGui.ScreenInsets`, `GuiService.TopbarInset`; **verify** names and behaviour in Studio) rather than hardcoded offsets.
- **Landscape only** for gameplay, Hub and menus (orientation assumption, SPEC). Portrait is not designed.
- Thumb zones: right-bottom quadrant for primary actions, left-bottom for the movement stick. Top-centre is for status only (timers, scores), never for frequently pressed buttons.
- Touch targets ≥ 44 pt (LOCKED); SPEC: primary actions ≥ 56 pt; 8 pt minimum between adjacent targets.

### 14.3 TV safe area (SPEC)

- Title-safe margin 5% on every side (96 u horizontal, 54 u vertical at 1920×1080). All text and every interactive element inside it; background art and scrims bleed to the edge.
- No information in the corners that TVs commonly crop.
- Text at TV minimums (§3.2); no thin 1 u lines (minimum 2 u).

## 15. Accessibility checklist (per component and per screen)

- [ ] Contrast meets §2.2 at every state.
- [ ] Meaning carried by shape/icon/text, not colour alone.
- [ ] Focusable and operable by gamepad; initial focus and back target declared.
- [ ] Works at UI Scale 0.8 and 1.4 without overlap or clipping.
- [ ] Text at or above platform minimums; +35% localization length fits.
- [ ] Reduced Motion and Reduced Flash variants defined for every animation.
- [ ] No pulse > 1 Hz, nothing > 3 Hz.
- [ ] Meaningful sound has a visual equivalent.
- [ ] Display font readability test: 5 players aged 9–15 read every display string on a phone at arm's length (run with the full-build playtest, per the testing policy in [PROJECT_STATE.md](../../PROJECT_STATE.md)).

## 16. Figma structure for the system

- **Variables:** colour primitives (§2.1) → semantic tokens (§2.4) with two modes (`Default`, `Ranked`); spacing (§4); radius and cut sizes (§5); type sizes per platform as modes (`Desktop`, `Phone`, `Tablet`, `TV`).
- **Text styles:** one per `type/*` token per platform mode.
- **Components:** §7 names, variants for size, state (§8) and platform. Interaction states are variants, not separate components.
- **Motion:** documented on page 01 as token cards; prototype smart-animate in page 29 flows uses the same durations.

## 17. Anti-patterns (reject in review)

Generic simulator layouts (giant coloured buttons framing the screen edge), rainbow rarity everywhere, gradient-filled buttons, glossy highlights, neon outlines, badge counters on every icon, popups on arrival, tiny text on phones, mobile layouts that are the desktop layout scaled down, hover-only information, mystery-box reward tiles, red "you lost it" streak language, stat bars on attacks, pulsing more than one thing at once.
