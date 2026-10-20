# Game Pass icon art

**Status: CANDIDATES, not approved.** Nothing here is uploaded, published or wired into the game. No text and no prices are drawn (Roblox shows the pass name and price itself). Passes: `src/shared/Catalog/GamePassCatalog.luau`.

| File | Pass | Object |
|---|---|---|
| `night_patron_512.png` | Night Patron | iron-and-brass membership key, crescent-moon bow with a star, teal ribbon and plum wax seal |
| `wardrobe_plus_512.png` | Wardrobe+ | ring of three ornate wardrobe keys (clover, round, diamond bows) and a paper coat-check ticket |
| `emote_wheel_plus_512.png` | Emote Wheel+ | crooked wind-up music box, lid open, brass drum and comb, crank, one rising note |
| `showcase_plus_512.png` | Showcase+ | crooked display cabinet, glass door ajar, pumpkin / potion / candle on three shelves |
| `review_sheet.png` | all | the four at 512, then at 150 / 64 / 40 px inside circles on a dark and a light strip (left to right in the order above) |

## Art direction

Physical shop metaphors, Crooked & Candlelit (art bible §1, §4, §5): one chunky, slightly leaning object per pass, centred, about 75 % of a dark midnight-plum rounded plate, with a soft candle pool behind it, a soft drop shadow and an ink outline (Midnight Paper & Ink ink `#1B1626`). No Robux symbols, menus, rays or glowing simulator art. The outline and object are kept inside the inscribed circle so a circular crop loses only plate corners. The 3D props are 2D marketing renders built from simple procedural geometry in a small local plum / teal / brass / cream / candle palette; they are not game assets.

## Rebuild

```
# 1. 3D renders (background Blender only; transparent 1024, Cycles CPU)
"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" -b --factory-startup --python art/launch/source/gamepass/render_gamepass.py -- [night_patron wardrobe_plus emote_wheel_plus showcase_plus] [--preview]
# 2. plates + review sheet (pure Node, no extra packages)
node art/launch/source/gamepass/gamepass.mjs
```

Renders land in `art/launch/source/gamepass/renders/<key>.png`. `--preview` writes small `*_preview.png` files that the compositor ignores.

## Weak spots

- Props are procedural and mid-detail; the wood grain is a simple wave texture. They are candidates, not hero sculpts (art bible §17 asks for a Blender-authored model before calling a hero asset production-ready).
- The cabinet is tall and narrow, so it fills less of the circle than the others at 150 px.
- Judged only on the review sheet, not on the live Roblox pass page.
