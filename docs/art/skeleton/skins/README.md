# Skeleton: Aged Ivory (Coin finish, `skeleton_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: aged ivory finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Skeleton_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `04909d464f91e521` = finish `04909d464f91e521` (3699 verts, 3926 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Skeleton_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Aged Ivory |
|---|---|
| `#E9D5AD` | `#D9C08E` |
| `#DDC9A5` | `#CBB07C` |
| `#C7B596` | `#B3996A` |
| `#B1A289` | `#98805A` |
| `#A1917C` | `#7C6748` |
| `#AD9B7B` | `#86704C` |
| `#200D1A` | `#17110F` |

## Motif

Long hairline cracks, brown tea-staining settled in cavities and joints, a broad patina, grave dirt on the feet and bone pores.

## Why it reads

Warm, weathered bone instead of clean cream; the stains deepen the joints so the silhouette gets more internal shape, and the soot sockets keep the face read. Warm greys avoid the Collapse yellow.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- Readability of the effect is subtle at distance; it earns its price in close-ups (lobby, crate reveal).

## Files

- `art/blender/monsters/skeleton/skins/SS_Skeleton_Skin_Alt.blend`
- `art/textures/skeleton/skins/alt/SS_Skeleton_Skin_Alt_Color.png`, `SS_Skeleton_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Skeleton`, then `bash tools/blender/skins/validate_finish.sh Skeleton`.
