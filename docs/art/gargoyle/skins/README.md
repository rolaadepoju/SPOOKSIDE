# Gargoyle: Mossed Slate (Coin finish, `gargoyle_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: mossed slate finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Gargoyle_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `db0528d71e18fd19` = finish `db0528d71e18fd19` (2913 verts, 2912 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Gargoyle_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Mossed Slate |
|---|---|
| `#504F63` | `#3F4F55` |
| `#5A5769` | `#475A60` |
| `#625E6D` | `#506469` |
| `#444458` | `#34444A` |
| `#6D6C81` | `#5C7076` |
| `#79788A` | `#6A7E82` |
| `#616279` | `#4F656B` |
| `#323241` | `#222E33` |
| `#8A828B` | `#788884` |
| `#79717A` | `#6B7B78` |
| `#6B6674` | `#5A6B6D` |
| `#A19492` | `#8C9A92` |
| `#CCBBA7` | `#CFC8B4` |
| `#B8AA9C` | `#B0AA98` |
| `#5E9575` | `#587A45` |
| `#336857` | `#34502F` |

## Motif

Green-grey slate with moss settled on upward faces and in crevices, a few pale lichen rosettes and rain streaks; moss is rougher than stone.

## Why it reads

Moves the stone from lavender to a cooler green-grey that separates from the night ambient, and the moss gives top-down (camera-high) views a distinct read. Horns and claws stay bone.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- The orange crack glow and the eyes texture are the default's.

## Files

- `art/blender/monsters/gargoyle/skins/SS_Gargoyle_Skin_Alt.blend`
- `art/textures/gargoyle/skins/alt/SS_Gargoyle_Skin_Alt_Color.png`, `SS_Gargoyle_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Gargoyle`, then `bash tools/blender/skins/validate_finish.sh Gargoyle`.
