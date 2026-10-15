# Custom font feasibility

Checked 2026-10-15. Back to [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md) ·
[00_HOME](../00_HOME.md).

## Answer

**NO.** An experience cannot upload an arbitrary custom typeface (a .ttf or .otf) and use it in a
runtime TextLabel, TextButton or TextBox.

- Roblox's asset documentation says creators "cannot import fonts" and points them to the
  Creator Store's 80+ fonts instead
  ([Assets, create.roblox.com](https://create.roblox.com/docs/projects/assets)).
- That page lists the importable asset types: images, meshes, audio, 3D models and video. Fonts
  are not among them.
- The [`Font` data type](https://create.roblox.com/docs/reference/engine/datatypes/Font) has four
  constructors. `Font.new(family, weight, style)`, `Font.fromEnum`, `Font.fromName` and
  `Font.fromId` all select a font family Roblox already hosts: the built-in
  `rbxasset://fonts/families/*.json` families, or a Creator Store font id. None of them takes a
  font file.
- Community threads agree, up to July 2026. No Roblox staff source announces font uploads:
  - [Uploading custom fonts or workarounds (July 2026)](https://devforum.roblox.com/t/uploading-custom-fonts-or-workarounds/4731886)
  - [Feature to upload custom fonts!](https://devforum.roblox.com/t/feature-to-upload-custom-fonts/2810029)
  - [How to upload custom fonts to Roblox?](https://devforum.roblox.com/t/how-to-upload-custom-fonts-to-roblox/2135063)
- Some third-party "2026 guides" claim uploads work. They cite no Roblox source, and they
  contradict the Creator Hub, so they are not relied on here. Loading a local font file in Studio,
  where it works at all, never reaches a published game.

What **is** supported:
- The built-in families, such as Builder Sans, Merriweather and Patrick Hand, which SPOOKSIDE uses
  today through `Shared/UX/Typography`.
- The Creator Store's font catalogue, which Roblox curates. `Font.fromId` takes those ids.
- `RichText` styling.
- Images. Text drawn into an image renders in any lettering we like.

**Re-check before commissioning the typeface.** Roblox could add font uploads later. If the
asset docs ever list Fonts as importable, the original plan still holds: one edit to
`Typography.DISPLAY.family` (see the display-typeface doc).

This changes one claim in [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md) and in the
comment in `src/shared/UX/Typography.luau`. Both say that SPOOKSIDE Display swaps in by setting
`DISPLAY.family` to an uploaded font id. That is not possible today. The Typography comment
belongs to the UI Theme owner, so it is reported rather than edited here.

## Recommended pipeline (fallback): display lettering as images

Expressive display moments are a short, fixed list of words. They are drawn as images. Everything
dense (body copy, HUD numbers, settings, buttons with changing text, chat) stays on the companion
face, Builder Sans, as the typeface doc already requires.

| Step | What | Where |
|---|---|---|
| 1. Letterforms | SPOOKSIDE's own capital skeletons (A–Z, `!`, `'`), drawn with a fat round brush. The look is chunky, crooked, slightly bubbly and hand-cut: each letter has its own tilt, lift and size, curves are faceted like scissor-cut paper, and the edge wobbles like a hand drew it. Faces have an ink outline and a dropped ink shadow. No drips, no blackletter, no thin strokes | `tools/ui-art/lettering.mjs` (pure Node, reuses `tools/ui-art/raster.mjs`; no packages, no web or AI art) |
| 2. Words | Logo `SPOOKSIDE`; `PLAY`, `READY`, `PLAY NEXT`; results `TOP KEEPERS`, `THE BELL!`, `THROUGH THE GATE`; monster names `WEREWOLF`, `WITCH`, `GHOST`, `SKELETON`; stamps `MASTERED`, `UNLOCKED`, `LOCKED`, `NEW` | `WORDS` in the generator |
| 3. Output | One PNG per word for the runtime, at 2x art with a white face so `ImageColor3` tints it paper, candle or bone. One SVG per word as the editable vector source. A review sheet. The manifest | `assets/ui/lettering/*.png` (Git LFS via `assets/ui/**/*.png`), `*.svg`, `preview/lettering_sheet.png`, `lettering.json` |
| 4. Registry | `Shared/UX/Lettering`: name → text and id. `image(name)` returns nil while the id is 0, so callers keep their TEMP_FONT text. `forMonster(id)` | `src/shared/UX/Lettering.luau`, spec `tests/Lettering.spec.luau` |
| 5. Upload | **Done 2026-10-15.** All 15 PNGs uploaded as Images under RolaWorks (Studio Asset Manager), each id in both `lettering.json` and `Lettering.luau`; verified in Studio (asset name, Image type, creator group 446344096, PreloadAsync Success 15/15). The generator keeps uploaded ids when it regenerates | Studio Asset Manager |
| 6. Wire | Each screen asks `Lettering.image(name)`. It shows an `ImageLabel` (`ScaleType.Fit`, `ImageColor3` = theme material) when one exists, else today's TextLabel. Set the label's `Text` or accessible name to `entry.text` | **Started 2026-10-15:** `Ink/Type.lettering(name, options)` does this for a fixed word (TOP KEEPERS on the Top 3 stage); Monster Select shows the four monster names, held to each word's aspect (`w`/`h` in `Lettering.luau`, checked against `lettering.json` by `--check`). Checked in Studio on desktop and iPhone 7. The PLAY/READY faces, result cards and stamps are still text |

Rules:
- **Determinism.** `node tools/ui-art/lettering.mjs --check` regenerates everything in memory and
  fails if any PNG, SVG or the manifest differs from disk. It also fails if the registry names
  drift from the manifest. Add it to CI next to the UI art check when lettering is first wired.
- **Localization.** An image word is English only. Any word that will be translated stays text,
  or gets one image per locale. Monster names and the logo are brand words and stay English.
- **Dynamic text.** Player names, numbers, timers and counts are never lettering images. They stay
  text. A sprite-sheet font (one image per glyph, laid out in code) is possible, but it is not
  recommended. It costs layout code, kerning and accessibility, and it saves nothing for a fixed
  word list.
- **Size budget.** The 15 PNGs total about 0.7 MB at 2x. Every image fits within 1024 px per side
  (the widest, `WEREWOLF`, is 1016 px), because Roblox downscales larger uploads. The wordmark,
  `TOP KEEPERS` and `THROUGH THE GATE` use smaller cap heights for that reason. A larger logo would
  need its own two-part layout.
- **Typeface later.** If SPOOKSIDE Display is ever commissioned as a real font, its glyphs can
  replace the skeletons here, so the images and a future font share one design.

## Verification

- `node tools/ui-art/lettering.mjs --check`: up to date (15 words).
- `tests/Lettering.spec.luau`: pending images answer nil; names are unique; every launch monster
  has its name lettering.
- The review sheet `assets/ui/lettering/preview/lettering_sheet.png` was inspected by eye: every
  word reads at a glance.
- Not checked: in-engine rendering, which needs an uploaded id, and phone-size legibility.
