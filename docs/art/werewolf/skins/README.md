# Werewolf: Rainwalker (Coin finish, `werewolf_skin_alt`)

Status: AUTHORED in background Blender, **not uploaded, no asset id, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Brief: rain-soaked night rambler finish. Coin band 300-500, crate eligible.

## Rules it keeps

- Same mesh, UVs, rig, weights, sockets, eyes and silhouette as `SS_Werewolf_Default.blend` (opened read only; the finish is a NEW blend).
  Mesh hash default `0726b8cf5942e6c2` = finish `0726b8cf5942e6c2` (3883 verts, 5642 polys); proof in `validation.txt`.
- Texture sizes = the default's: Color 1024x1024, Roughness 512x512. The Eyes/Face/Glow texture is untouched.
- No red, magenta, cyan, yellow or saturated orange mass; value hierarchy of the default kept (art bible section 5).
- Object names stay `SS_Werewolf_Default_*` on purpose (the runtime finds body and bones by them).

## Method (the Velvet Moth method, adapted)

The default has no vertex-colour paint to translate, so its baked Color texture is the paint: it is translated region by
region to the new palette in Oklab (soft assignment between anchor colours, gamut mapped), keeping the default's baked
AO, edge light and painted structure. A detail pass then paints the motif from the mesh's own world position and normal
baked onto the existing UVs (continuous across seams) and adds a roughness delta. Not a hue shift.

## Palette (default colour of the texture -> finish colour)

| Default | Rainwalker |
|---|---|
| `#624B3B` | `#3F4D5C` |
| `#78573F` | `#5E6E7E` |
| `#3E2F26` | `#252F3B` |
| `#211916` | `#11161D` |
| `#877C6C` | `#7D8B97` |
| `#CCB99C` | `#B4BEC2` |
| `#44434E` | `#575141` |
| `#716E79` | `#857F6A` |
| `#3E3C44` | `#2C2923` |
| `#673E35` | `#4E4136` |
| `#501D1D` | `#3E232B` |
| `#722C2C` | `#51303A` |

## Motif

Fur plastered into long wet clumps: dark gaps and a thin moon-catching line along each clump edge, sparse rain beads on upward faces, a soaked dark skirt on the legs; roughness drops where the fur is wet.

## Why it reads

The default reads brown-magenta under the Crooked Suburb grade. Rainwalker is cool slate with a warm oilskin belt, so the figure separates from the lavender street, the pale chest stays the brightest large value, and the wet streaks give the back view (the one chasers see) a pattern the default lacks. Gums stay a muted oxblood, small, so the Pounce red remains the only strong red.

## Deviations from the Velvet Moth method

- Texture-space translation instead of vertex-colour translation (the default blend has no `Col` paint for this monster, or the paint is already baked).
- The back harness strip and rag patches become muted khaki oilskin (not yellow mass).

## Files

- `art/blender/monsters/werewolf/skins/SS_Werewolf_Skin_Alt.blend`
- `art/textures/werewolf/skins/alt/SS_Werewolf_Skin_Alt_Color.png`, `SS_Werewolf_Skin_Alt_Roughness.png`
- `night_compare.png` (Cycles lavender ambient + moon key + the grade approximation; default left, finish right; 3/4 top, back bottom), `studio_compare.png` (Workbench neutral light). Blender stand-ins, NOT Studio captures; a Studio check under the live lighting is owed.
- `finish_report.json`, `validation.txt`.
Rebuild: `bash tools/blender/skins/run_all.sh Werewolf`, then `bash tools/blender/skins/validate_finish.sh Werewolf`.
