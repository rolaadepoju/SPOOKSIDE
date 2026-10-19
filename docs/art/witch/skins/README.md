# Witch: Tea & Ink (Coin finish, `witch_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: tea-and-ink finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Witch_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `78828d686b54501c` = finish `78828d686b54501c` (3762 verts, 3655 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Witch_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Tea & Ink |
|---|---|
| `#5C2C4E` | `#8A6A4E` |
| `#46203B` | `#6A4E38` |
| `#5F2E51` | `#8F7152` |
| `#425A5D` | `#2D3850` |
| `#364B4E` | `#252E44` |
| `#273B3F` | `#1A2234` |
| `#4C6467` | `#3B4764` |
| `#233436` | `#151C2B` |
| `#1B292B` | `#0F141F` |
| `#3F5750` | `#39463F` |
| `#D2C9B5` | `#DACDB0` |
| `#A39C8C` | `#A6977A` |

## Motif

Steeped-tea felt hat over an ink-blue robe; broken tea-ring stains on the cloth, ink bleeding up from the hem in wicking streaks, a few ink specks. The default plum trim (magenta-leaning, close to the Hex Gust signal) is replaced: ink-blue band on the hat, tea trim on the robe.

## Why it reads

Two clear masses (warm hat, dark robe) read at distance and the parchment hands stay the brightest value; no magenta anywhere on the body. The Glow object (face) is the default's.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- The hat/robe split is a height gate (above the brim) inside the detail pass, not a UV region, because the default has no vertex paint.

## Files

- `art/blender/monsters/witch/skins/SS_Witch_Skin_Alt.blend`
- `art/textures/witch/skins/alt/SS_Witch_Skin_Alt_Color.png`, `SS_Witch_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Witch`, then `bash tools/blender/skins/validate_finish.sh Witch`.
