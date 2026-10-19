# Patchwork: Sunday Stitch (Coin finish, `patchwork_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: Sunday stitch finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Patchwork_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `ab2a83bc12885ad8` = finish `ab2a83bc12885ad8` (3151 verts, 3421 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Patchwork_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Sunday Stitch |
|---|---|
| `#EAC99B` | `#E3D4B8` |
| `#FFDBA3` | `#EFE2C6` |
| `#AF9270` | `#B3A586` |
| `#7E6850` | `#8B7F68` |
| `#341C26` | `#1C2234` |
| `#281620` | `#141927` |
| `#40232B` | `#242C44` |
| `#1A0D18` | `#0D111B` |
| `#4F2C35` | `#34425E` |
| `#4A2932` | `#2F3D58` |
| `#583136` | `#3E4E6C` |
| `#3F2215` | `#6B5B48` |
| `#4F2C1B` | `#7A6A55` |
| `#664025` | `#8A7A62` |
| `#331A0F` | `#4B3F33` |
| `#2A150C` | `#3A3128` |
| `#3E4D49` | `#5F7A68` |
| `#253334` | `#3C5246` |
| `#122528` | `#22332C` |
| `#3A5950` | `#6A8A72` |

## Motif

Church-navy Sunday best with neat cream topstitch rows, sage gingham on the trousers, tweed flecks on the browns and a cream head cloth.

## Why it reads

Reads as a deliberately dressed scarecrow-doll rather than a recolour; the stitched rows make the body the motif, and navy/cream is far from the objective orange.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- The topstitch rows are a world-height pattern (a row every 0.42 studs) because the default has no patch ids in the texture.

## Files

- `art/blender/monsters/patchwork/skins/SS_Patchwork_Skin_Alt.blend`
- `art/textures/patchwork/skins/alt/SS_Patchwork_Skin_Alt_Color.png`, `SS_Patchwork_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Patchwork`, then `bash tools/blender/skins/validate_finish.sh Patchwork`.
