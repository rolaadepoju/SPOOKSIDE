# Slime: Glassy Night Parcel (premium, ~149 Robux tier)

Status: AUTHORED in background Blender, **not uploaded, no asset ids, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Method: premium pipeline (`tools/blender/skins/premium/`, spec `specs/slime.py`).

## What it is

Same body mesh, UVs, rig, weights, sockets and eyes (`SS_Slime_Default_Eyes`, 576 tris) as `SS_Slime_Default.blend`, a new Color 1024 / Roughness 512
repaint that turns the jelly into glass, and ONE skinned accessory `SS_Slime_Premium_Accessory`: a twine-wrapped kraft parcel stuck to the
character-right (-X) flank. A chunky bundle (tilted, 0.30 deep) with a twine wrap, a cross string and a knot, and a luggage tag hanging below
it on a twine loop: card with clipped top corners, punched hole in a brass eyelet, wax-seal dot (muted oxblood), two ink address bars.

Why the flank and not the belly: the validator allows an accessory to reach only 0.3 W past the hull front (y = -1.76) and the front wall is
at y = -1.5 to -1.7, so a chunky piece on the belly FAILED `BOUNDS_REACH` (front -2.33, then -2.06). On the -X flank the same piece clears
the front limit. The piece is partly sunk into the jelly (a soft body) to stay inside the 1.6 W width limit (bounds -3.11 against -3.15).
It is seen best from the front-left 3/4, the left and the back-left; the standard +35 degree review angle hides it, so the review
renders `premium_34/back/vs_default/night` were made with `render_premium_mirror.py` (-50 and -135 degrees).

## Palette and surface (the Coin finish "Blackberry" was glossy purple drupelets)

| Default | Glassy Night Parcel | Role |
|---|---|---|
| teal body darks `#0C303F ... #166567` | `#06121D ... #143538` | midnight blue-green glass core |
| teal mids and lights `#1C6E6E ... #6CE1CA` | `#183D3C ... #6CA38E` | muted jade, never cyan, never magenta |
| belly / pale marks `#D6EFE5` | `#A8C8BB` | pale glow, not milky |
| body roughness | driven to the 0.05 floor | glass |
| parcel-paper scraps (new) | `#8F8670` with `#2A241B` border and address dashes, roughness +0.55 | matte opaque paper on glass; kept off the face and off the tag |
| accessory atlas | kraft `#7F6A45 -> #B59B6B`, twine `#8A7448 -> #BDA470`, card `#9A8F72 -> #D2C7A5`, seal `#4A2326 -> #7A3D3A`, brass `#5C4528 -> #BC9F63`, ink | matte paper 0.80 to 0.92, brass 0.34 |

## Numbers

- Triangles: body 6,448 + eyes 576 + accessory **458** = **7,482** of 8,000.
- Accessory bones: **UpperTorso, LowerTorso**, constant weight 0.84 / 0.16 (the body there is about 0.71 UpperTorso, 0.16 LowerTorso, 0.09 Head, 0.02 X_Drip_Lip), 2 influences, sums to 1. The X_Drip bones were not used (the lip drip wobble would drag the tag through the jelly).
- Materials: 3 (body, eyes, accessory). Accessory atlas 256 colour / 128 roughness, 7 bands.
- Body mesh hash default `ce3c3a30a11621fa` = premium `ce3c3a30a11621fa` (3228 verts, 3220 polys): IDENTICAL.
- Validator (`validate_skin.py`): default PASS, premium PASS (bounds -3.11 .. 3.16, front -1.71).
- CROWN: HatAttachment (-1.00, 0.10, 5.35), accessory max z 3.42, nearest distance 2.63: OK.
- EYES: nearest accessory-to-eye-mesh distance 1.47.
- CARRY: accessory gap at rest 4.57, worst over rest + 7 stress + own poses 3.62; the accessory is never the nearest geometry (body rest gap 1.86, identical to the default).
- Pose check (own scratch script on the evaluated meshes): the parcel stays on the flank through rest, stress and the monster's own poses; the back of the piece is embedded 0.19 to 0.30 studs in the jelly by design. In `stress_arms_forward`, `sludge_slide` and `squash` the character's own arm or the flattened body passes through part of the parcel (arm and body overlap, not the tag sinking into the torso). Not fixed: that is body geometry and out of scope.

Full numbers: `premium_validation.txt`, `premium_report.json`.

## Files

- `art/blender/monsters/slime/skins/SS_Slime_Skin_Premium.blend`
- `art/textures/slime/skins/premium/SS_Slime_Skin_Premium_Color.png`, `..._Roughness.png`, `SS_Slime_Premium_Accessory_Color.png`, `..._Roughness.png`
- `art/export/slime/skins/premium/SS_Slime_Skin_Premium.fbx`
- `docs/art/slime/skins/premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`, `premium_vs_default.png`, `premium_validation.txt`, `premium_report.json`
- `tools/blender/skins/premium/render_premium_mirror.py` (new helper; reads `render_premium.py` unchanged and patches the two camera angles)

## Open items (honest)

- Blender stand-in renders only (Workbench neutral light, Cycles lavender night + grade approximation). Not Studio captures. Roblox has no real refraction: the glass read comes from low roughness plus the dark core and must be judged in Studio under the live lighting.
- Nothing uploaded, no asset ids; the owner imports the FBX and uploads the PNGs.
- Roblox PBR has no metalness, so the brass eyelet reads as satin.
- Paper scraps are planar-projected on every side including hands and feet; a few look like stickers on the limbs. Tunable in `details()`.
- The accessory is not yet registered in the catalog or the skin runtime (`src/` untouched by design).
