# Slime: Blackberry (Coin finish, `slime_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: blackberry finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Slime_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `ce3c3a30a11621fa` = finish `ce3c3a30a11621fa` (3228 verts, 3220 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Slime_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Blackberry |
|---|---|
| `#0C303F` | `#120F26` |
| `#0C3E47` | `#171236` |
| `#0E4951` | `#1D1745` |
| `#11535A` | `#221B4D` |
| `#125C62` | `#271F55` |
| `#166567` | `#2D245C` |
| `#1C6E6E` | `#332A66` |
| `#327E7A` | `#3D3374` |
| `#34928D` | `#483D82` |
| `#43A39F` | `#4C4086` |
| `#32B1AA` | `#574B92` |
| `#36BCB2` | `#5E529A` |
| `#37CFBA` | `#6A5FA6` |
| `#44C4B6` | `#6458A0` |
| `#6CE1CA` | `#8379BA` |
| `#D6EFE5` | `#D4CCE8` |
| `#141729` | `#0B0B18` |

## Motif

The body is packed with plump glossy drupelets: a dome per cell, dark seams, a bright glint each. Face features (mouth, cheeks, belly mark) keep the default's painted look.

## Why it reads

Deep blue-violet (never magenta; chroma kept low, blue-leaning) against the default aqua, with a fruit texture that is unmistakable at close range and a glossy sparkle in motion.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- Drupelet size is world-space (about a quarter stud), so it ignores UV stretch.

## Files

- `art/blender/monsters/slime/skins/SS_Slime_Skin_Alt.blend`
- `art/textures/slime/skins/alt/SS_Slime_Skin_Alt_Color.png`, `SS_Slime_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Slime`, then `bash tools/blender/skins/validate_finish.sh Slime`.
