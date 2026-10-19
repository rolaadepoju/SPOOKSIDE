# Ghost: Moonwash (Coin finish, `ghost_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: moonwash finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Ghost_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `d78164489902c0a7` = finish `d78164489902c0a7` (3232 verts, 3198 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Ghost_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Moonwash |
|---|---|
| `#E2DFF1` | `#D3E0F2` |
| `#D9D5EA` | `#C4D5EC` |
| `#C8C3D7` | `#A9C0E0` |
| `#A49FB5` | `#7F9FCB` |
| `#8F81A7` | `#6588B8` |
| `#82729D` | `#5679AA` |
| `#5B526C` | `#3B5680` |

## Motif

Pale blue-silver sheet with soft rippling moonlight bands (strongest on the tail), a faint crescent and star dust on the back, and a deeper moon-shadow hem.

## Why it reads

Cool blue-silver separates from the lavender default and from the night ambient, the bands add motion to the tail, and the back (most seen while chased) carries the crescent. No cyan: all blues are leaning periwinkle.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- The Face object keeps the default texture. The crescent is placed by world position on faces whose normal points +Y (the back).

## Files

- `art/blender/monsters/ghost/skins/SS_Ghost_Skin_Alt.blend`
- `art/textures/ghost/skins/alt/SS_Ghost_Skin_Alt_Color.png`, `SS_Ghost_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Ghost`, then `bash tools/blender/skins/validate_finish.sh Ghost`.
