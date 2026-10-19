# Scarecrow: Blue Harvest (Coin finish, `scarecrow_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: blue-harvest cloth finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Scarecrow_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `fd623e287292cdc0` = finish `fd623e287292cdc0` (3423 verts, 3521 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Scarecrow_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Blue Harvest |
|---|---|
| `#312344` | `#1B2840` |
| `#3A2A52` | `#213049` |
| `#251A35` | `#121A2A` |
| `#43325B` | `#2B3C58` |
| `#432C56` | `#2D3E5A` |
| `#522F5D` | `#2F4163` |
| `#5F3769` | `#374B6D` |
| `#70437D` | `#41597F` |
| `#834F8E` | `#516C94` |
| `#453763` | `#2F4262` |
| `#9B7D53` | `#A18F6B` |
| `#7D5E37` | `#7B6A4A` |
| `#CEAA74` | `#CBB994` |
| `#34474B` | `#425447` |
| `#1D3136` | `#26362E` |
| `#000000` | `#000000` |

## Motif

Faded indigo denim with a diagonal twill weave and sun-bleached shoulders, oat-straw cloth mends with dark thread, straw left muted.

## Why it reads

Purple (magenta-leaning under the grade) becomes blue denim; the straw mends and muted straw tufts supply the harvest warmth in small amounts, well clear of pumpkin orange.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- Small saturated orange/yellow details of the default are folded into the muted straw anchors.

## Files

- `art/blender/monsters/scarecrow/skins/SS_Scarecrow_Skin_Alt.blend`
- `art/textures/scarecrow/skins/alt/SS_Scarecrow_Skin_Alt_Color.png`, `SS_Scarecrow_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Scarecrow`, then `bash tools/blender/skins/validate_finish.sh Scarecrow`.
