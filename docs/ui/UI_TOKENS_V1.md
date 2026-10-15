# UI tokens V1

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md).


**WIP, NOT APPROVED.** Implementation-ready token set for [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md). The same values live in [`tools/ui-prototypes/src/mpi.css`](../../tools/ui-prototypes/src/mpi.css) and are meant to become the Figma variable collections in [FIGMA_HANDOFF_V1](FIGMA_HANDOFF_V1.md) §3 and, later, `src/client/UI/Theme.luau`. Preview: [TOKENS](previews/TOKENS.jpg), [TYPE](previews/TYPE.jpg), [SHAPES](previews/SHAPES.jpg).

## 1. Colour

### 1.1 Primitives

| Group | Token | Hex | Notes |
|---|---|---|---|
| Night | `night/deep-moon` | `#0E1018` | scrims, results backdrop |
| | `night/moon-base` | `#151827` | HUD plaques, screen base |
| | `night/surface` | `#1E2336` | dark rows, raised night |
| | `night/raised` | `#2A3048` | hover on night |
| | `night/line` | `#3A4260` | edges and dividers on night |
| Paper | `paper/surface` | `#EFE3CA` | panels, cards |
| | `paper/raised` | `#F8F0DE` | top sheet, secondary buttons |
| | `paper/shade` | `#D9C9A8` | tracks, disabled, pressed |
| | `paper/line` | `#BCA986` | dividers on paper |
| Ink | `ink/primary` | `#1B1626` | text on paper, borders, every plate |
| | `ink/secondary` | `#4A4258` | secondary text on paper |
| | `ink/muted` | `#5E5669` | captions, disabled text |
| Bone / moon | `bone/100` | `#F3E9D6` | text on night |
| | `moon/text` | `#B9C0D8` | secondary on night |
| | `moon/muted` | `#8A91AB` | tertiary on night |
| Light | `candle/400` | `#F6C55E` | primary action, focus, selected |
| | `candle/bright` | `#FFE29A` | carved light, Mastery flame |
| | `candle/deep` | `#C98E2A` | pressed candle |
| | `teal/400` | `#5BB8B0` | moon accent, New |
| | `teal/ink` | `#1F6E69` | teal text on paper |
| | `teal/deep` | `#13283A` | Ranked surface |
| | `blue/400` | `#8FB4F0` | XP |
| | `blue/ink` | `#2F5FA8` | XP text on paper |
| Atmosphere | `plum/haze` | `#3B2552` | sky and vignette only |
| | `plum/deep` | `#24162F` | sky only |
| Objective | `pumpkin/500` | `#F27A1F` | the objective, carrier, score-while-carrying |
| State | `rose/400` · `rose/ink` | `#F26B82` · `#B02A44` | danger on night · on paper |
| | `moss/400` · `moss/ink` | `#7DCB7A` · `#276A31` | success |
| | `amber/400` · `amber/ink` | `#F0A040` · `#84500C` | warning |
| | `locked/500` | `#5C5568` | locked (always with the padlock) |
| Economy | `coin/copper` · `coin/patina` · `coin/dark` | `#D08A45` · `#7CC9AE` · `#6B3A17` | the Coin |
| Ranked | `silver/300` | `#C9CFE0` | Ranked accent |

### 1.2 Semantic roles (Figma modes `Default` and `Ranked`)

| Role | Default | Ranked | Role | Default | Ranked |
|---|---|---|---|---|---|
| `surface/scrim` | deep-moon | deep-moon | `action/primary` | candle/400 | candle/400 |
| `surface/night` | moon-base | teal/deep | `action/primary-pressed` | candle/deep | candle/deep |
| `surface/night-raised` | night/surface | night/surface | `action/secondary` | paper/raised | paper/raised |
| `surface/paper` | paper/surface | paper/surface | `focus/ring` | candle/400 | candle/400 |
| `surface/paper-raised` | paper/raised | paper/raised | `state/selected` | candle/400 | candle/400 |
| `surface/plate` | ink/primary | ink/primary | `state/new` | teal/400 | teal/400 |
| `text/on-paper` | ink/primary | ink/primary | `state/locked` | locked/500 | locked/500 |
| `text/on-paper-secondary` | ink/secondary | ink/secondary | `state/disabled` | paper/shade | paper/shade |
| `text/on-night` | bone/100 | bone/100 | `accent/xp` | blue/400 | blue/400 |
| `text/on-night-secondary` | moon/text | silver/300 | `accent/mastery` | candle/bright | candle/bright |
| `line/ink` | ink/primary | ink/primary | `accent/coin` (+ `-face`) | copper (+ patina) | same |
| `line/bone` | bone/100 | silver/300 | `accent/ranked` | silver/300 | silver/300 |
| `accent/atmosphere` | plum/haze | teal/deep | `match/objective` | pumpkin/500 | pumpkin/500 |

Success, danger and warning each have a bright (on night) and an `-ink` (on paper) role.

### 1.3 Measured contrast (WCAG 2.x)

| Pair | Ratio | Pair | Ratio |
|---|---|---|---|
| ink on paper | 13.9 | bone on moon-base | 14.6 |
| ink-secondary on paper | 7.5 | moon-text on moon-base | 9.7 |
| ink-muted on paper | 5.5 | moon-muted on moon-base | 5.6 |
| rose-ink on paper | 5.1 | candle on moon-base | 11.0 |
| teal-ink on paper | 4.7 | rose on moon-base | 6.0 |
| blue-ink on paper | 5.0 | pumpkin on moon-base | 6.4 |
| moss-ink on paper | 5.2 | silver on Ranked teal-deep | 9.7 |
| amber-ink on paper | 5.3 | moon-muted on Ranked teal-deep | 4.8 |
| locked on paper | 5.6 | ink on candle (button label) | 11.0 |

Computed with the WCAG 2.x relative-luminance formula for these exact hex values. Rules: body text ≥ 4.5:1, large text and meaningful graphics ≥ 3:1; `teal-ink` on paper (4.7) is the tightest text pair, so neither may darken/lighten. Candle on paper is 1.3:1, so a candle element on paper always carries its ink border and plate, and candle is never used as text on paper. Re-run the table whenever a token changes.

## 2. Space and shape

**Spacing (4-base):** 2 · 4 · 8 · 12 · 16 · 24 · 32 · 48 · 64 · 96.

| Use | Desktop | Phone | TV |
|---|---|---|---|
| Panel padding | 32 (major) / 20 (compact) | 14 / 10 | 40 / 24 |
| Card gap in a rail | 24 | 10 | 28 |
| Button padding (h) | 30 (L) / 22 (M) / 16 (S) | 22 / 16 / 12 | 36 / 26 / 18 |
| HUD safe margin | 32 from edges; below the Roblox top bar | 16 + device safe area | 96 × 54 (5% title-safe) |
| Modal width | 640–760 | full minus 2×16 | 760–900 |
| Max content width | 1240 (sheets), 1640 (books) | full minus 2×16 | 1600 inside title-safe |

Phone compact behaviour: below 500 pt short side, books become full-height sheets, rails shrink to 74×104 cards, the Hub nav moves to the top edge, and every touch target stays ≥ 44 pt (primary ≥ 56, hero ≥ 88).

| Shape token | Value | Use |
|---|---|---|
| `cut/s` · `cut/m` · `cut/l` | 6 · 10 · 16 (phone 4 · 7 · 10, TV 6 · 12 · 18) | chamfer size |
| `border/ink` · `border/strong` | 2 · 3 (TV 4) | ink edges |
| `plate/s` · `plate/m` · `plate/l` | (3,4) · (4,6) · (6,10) | ink plate offset, 0 blur |
| `radius/chip` | 4 | only progress bars and toggles |
| `touch/min` · `touch/primary` · `touch/hero` | 44 · 56 · 88 | phone targets |

## 3. Type scale (px at the 1920×1080 reference; phone in pt at 844×390)

| Role | Desktop | Phone | TV | Family · weight · case |
|---|---|---|---|---|
| Display | 88 | 44 | 104 | Merriweather Black · caps · ≤ 3 words |
| Hero | 64 | 34 | 76 | Merriweather Black · caps |
| Title | 40 | 24 | 48 | Merriweather Black · sentence |
| Section | 18 | 13 | 24 | Builder Sans ExtraBold · caps · +10% |
| Body | 20 | 15 | 28 | Builder Sans Medium · 1.35 |
| Compact Body | 17 | 14 | 24 | Builder Sans Medium |
| Caption | 15 | 13 | 22 | Builder Sans SemiBold (Medium in Roblox if SemiBold is missing) |
| Button | 22 | 16 | 28 | Builder Sans ExtraBold · caps · +6% |
| HUD Number | 40 | 24 | 48 | Builder Sans ExtraBold · tabular |
| HUD Label | 14 | 13 | 20 | Builder Sans ExtraBold · caps · +10% |
| Score | 28 | 18 | 34 | Builder Sans ExtraBold · tabular |
| Timer | 48 | 28 | 56 | Builder Sans ExtraBold · tabular |
| Currency | 20 | 15 | 26 | Builder Sans ExtraBold · tabular |
| Rank Label | 24 | 16 | 30 | Merriweather Black · caps |
| Note | 22 | 16 | 28 | Patrick Hand |

Minimums: 13 pt on phone, 14 px desktop after UI scale 0.8, 20 px on TV. Body lines ≤ 45 characters on phone, ≤ 70 on desktop. `TextScaled` never for body.

## 4. Effects

| Token | Value | Use |
|---|---|---|
| `Plate S/M/L` | drop shadow, ink 100%, offset (3,4)/(4,6)/(6,10), blur 0 | raised elements |
| `Plate Night` | deep-moon 85%, (0,4), blur 0 | night plaques |
| `Glow Candle` | candle 55–75%, blur 18, spread 2 | focus mat, current Mastery candle, 1st place |
| `Glow Moon` | moon blue 30%, blur 28 | Ranked crest only |

In Roblox, plates are a sibling `ImageLabel` (9-slice of the same shape, ink-tinted) offset under the face; glows are a pre-blurred 9-slice image, never `UIStroke` glow tricks.

## 5. Mapping to the runtime `Theme.luau`

| Theme today | V1 |
|---|---|
| `ink950`, `ink900` | `night/deep-moon`, `night/moon-base` (bluer, less plum) |
| `plum800`, `plum700` as surfaces | `paper/surface`, `paper/raised` for menus; `night/*` for HUD |
| `plum600` | `night/line` |
| `candle400`, `amber500`, `pumpkin500`, `rose400`, `moss400`, `teal*` | same roles; rose and teal tuned (§1.1) |
| `font.display` Grenze Gotisch | Merriweather Black |
| `size.*` | §3 (adds HUD/score/timer/currency roles) |
