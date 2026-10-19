# Mummy: Tea-Stained Linen (Coin finish, `mummy_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: tea-stained linen finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Mummy_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `b51aff23751fa797` = finish `b51aff23751fa797` (3132 verts, 3352 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Mummy_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Tea-Stained Linen |
|---|---|
| `#FEEBAF` | `#DCC59A` |
| `#F2D59F` | `#CDB283` |
| `#DEC18A` | `#BC9F6E` |
| `#DFB36C` | `#AF8E5C` |
| `#CFA35F` | `#9F7D4D` |
| `#C29D62` | `#95764A` |
| `#B99358` | `#8A6C40` |
| `#AD8953` | `#7B5E36` |
| `#997A4C` | `#684F2E` |
| `#88663F` | `#58432A` |
| `#624931` | `#3F2F1E` |
| `#F7C26F` | `#B99A68` |
| `#A39576` | `#8F8670` |
| `#2E8480` | `#3F5E5A` |
| `#226965` | `#2C4745` |
| `#211229` | `#1B1520` |

## Motif

Soft tea blotches with darker dried rims, faint wrap seam lines, soiled lower wraps.

## Why it reads

The default gold is very saturated yellow-orange; the finish is a warm tea-beige so it reads as old linen and stays away from the Collapse yellow and pumpkin orange. The stains break the large flat wraps.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- The small teal gem on the chest is muted by the translation (grey-teal) because it lives in the body texture.

## Files

- `art/blender/monsters/mummy/skins/SS_Mummy_Skin_Alt.blend`
- `art/textures/mummy/skins/alt/SS_Mummy_Skin_Alt_Color.png`, `SS_Mummy_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Mummy`, then `bash tools/blender/skins/validate_finish.sh Mummy`.
