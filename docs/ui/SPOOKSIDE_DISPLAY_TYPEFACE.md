# SPOOKSIDE Display typeface (direction) and TEMP_FONT

**Decision (2026-10-14):** SPOOKSIDE will have its own custom display typeface, **SPOOKSIDE
Display**. Every current display-font use is **TEMP_FONT** until it exists. Merriweather Heavy
(built-in) is a readable stand-in, **not** SPOOKSIDE branding. This overrides any earlier doc that
names Merriweather as the display face ([FINAL_PASS_V1_1](FINAL_PASS_V1_1.md),
[UI_TOKENS_V1](UI_TOKENS_V1.md), [MIDNIGHT_PAPER_AND_INK_V1](MIDNIGHT_PAPER_AND_INK_V1.md)). Back to
[00_HOME](../00_HOME.md).

> **2026-10-15 feasibility:** Roblox does not let an experience upload a custom font file. Display
> lettering therefore ships as pre-drawn images (`tools/ui-art/lettering.mjs`,
> `Shared/UX/Lettering`) until that changes. See [CUSTOM_FONT_FEASIBILITY](CUSTOM_FONT_FEASIBILITY.md).
> The "uploaded font family" swap described below is not possible today.

## Runtime today

| Face | Where it is defined | Status | Used for |
|---|---|---|---|
| Display | `src/shared/UX/Typography.luau` → `DISPLAY` | **TEMP_FONT** (Merriweather Heavy) | PLAY, READY, monster names, TOP KEEPERS, result moments, stamps, title cards |
| Companion | `Typography.COMPANION` | Builder Sans (built-in) | body copy, HUD numbers and labels, settings, buttons, tabs, kickers |
| Note | `Typography.NOTE` | Patrick Hand (built-in) | one-line margin notes ("Here's your haul.") |

- **One definition.** `UI/Theme` and the cinematic title cards build their fonts from
  `Shared/UX/Typography`. CI (`tools/tests/ui-static-checks.mjs` rules 7–8) rejects a font family
  path or `Enum.Font` anywhere else in the client, and any dense type role (body, HUD, settings,
  buttons, labels) that uses the display face.
- **Swapping in SPOOKSIDE Display** is one edit: set `Typography.DISPLAY.family` (and `weight`) to
  the uploaded font family, then change `status` from `TEMP_FONT`. No screen changes. Uploading a
  font is an asset upload and needs the owner's approval.

## Direction for the custom face

- Chunky, crooked, slightly bubbly, handmade / hand-cut, soft irregular corners.
- Storybook, playful-spooky, a strong silhouette; a subtle Curl-motif influence where tasteful.
- Readable for ages 9–15; distinctive enough to recognise the game from its type alone.
- Matches the UI shape language (soft, crooked, hand-cut; never sharp programmer rectangles).

**Avoid:** generic Halloween fonts, dripping horror letters, blackletter, thin haunted-house
lettering, extreme distortion, Tim Burton imitation, illegible body text, and using the expressive
face for settings, HUD or other dense sentences.

**Use it for:** SPOOKSIDE, THROUGH THE GATE, TOP KEEPERS, monster names, major screen titles,
READY, PLAY, result moments, world signage, stamps and expressive labels. Small body copy and dense
HUD information stay on the companion face.

## Deliverables when the face is commissioned

- Weights: one display weight is enough for V1 (a second, lighter weight is optional).
- Character set: A–Z, a–z, 0–9, `! ? ' " : · … – — , . ( ) / + % & #`, accented Latin for future
  localization.
- Tested at the runtime sizes in `Theme.type` (24–88 px) on a phone and a TV, over the Crooked
  Suburb night palette.
