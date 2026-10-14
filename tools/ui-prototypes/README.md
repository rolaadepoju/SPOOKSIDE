# UI prototypes: Midnight Paper & Ink V1 mockups

Static, non-runtime mockups for [docs/ui/MIDNIGHT_PAPER_AND_INK_V1.md](../../docs/ui/MIDNIGHT_PAPER_AND_INK_V1.md). **WIP, NOT APPROVED.** Nothing here is wired into the game or Rojo.

```
python3 tools/ui-prototypes/make_assets.py   # optional: regenerate portraits (needs git lfs pull of the renders)
node tools/ui-prototypes/build.mjs [filter] [--out DIR]
```

- `src/mpi.css`: tokens and component styles (mirror of [UI_TOKENS_V1](../../docs/ui/UI_TOKENS_V1.md)).
- `src/icons.svg`: the 56-icon family.
- `src/kit.mjs`, `src/parts.mjs`: component helpers; `src/screens/*.mjs`: one module per Figma page, each exporting `frames`.
- `assets/*.webp`: cut-outs of WIP Blender review renders (stand-ins until approved portraits exist).
- `build/board.html` (gitignored): every frame in one self-contained page, ready for one `html_to_figma` call with `cssSelector: ".frame"` ([FIGMA_HANDOFF_V1](../../docs/ui/FIGMA_HANDOFF_V1.md) §2).

Needs Playwright (preinstalled globally in the cloud container) and access to Google Fonts (Merriweather, Figtree as the Builder Sans stand-in, Patrick Hand); fonts are linked, never vendored. Rendered previews live in [docs/ui/previews](../../docs/ui/previews/).
