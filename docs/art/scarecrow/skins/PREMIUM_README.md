# Scarecrow: Harvest Host (premium, ~149 Robux tier)

Status: AUTHORED in background Blender, **not uploaded, no asset ids, not imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Method: Curtain Call / Lamplit Detective premium pipeline (`tools/blender/skins/premium/`, spec `specs/scarecrow.py`).

## What it is

Same body mesh, UVs, rig, weights, sockets and eyes as `SS_Scarecrow_Default.blend` (hash proof below), a new Color 1024 / Roughness 512
repaint, and ONE skinned accessory `SS_Scarecrow_Premium_Accessory`: a thick satin sash worn from the left shoulder (opposite the crow) to the
right hip, a layered pressed-leaf rosette (8 sage outer leaves, 6 darker inner leaves, brass button) on the sash at the chest, and a hip knot
with two swallow-tail ends. The sash is a 12-segment thick ribbon that follows the coat surface (ray cast, front-most envelope, gentle S fold).

## Palette (default texture colour -> premium; the Coin finish "Blue Harvest" was indigo denim + oat mends)

| Default | Harvest Host | Role |
|---|---|---|
| purple cloth `#312344 ... #834F8E` (10 anchors) | `#1C2A20 ... #58704F` | deep forest-olive wool frock, herringbone twill, matte |
| hat (same purple, z > 5.05) | `#3A1E21` mix | wine-umber hat (ties to the sash) |
| teal trousers / patch `#34474B`, `#1D3136` | `#4D392C`, `#241B15` | umber leather trousers and patches |
| straw / burlap `#9B7D53`, `#7D5E37`, `#CEAA74` | `#A58E66`, `#7E6746`, `#CDB88F` | burlap kept readable, visible coarse weave, no orange mass |
| sash (accessory atlas) | `#4A2326 -> #8A4E3E` satin, rough 0.30 | wine-brown / russet-umber, NOT saturated |
| leaves | sage `#6A7D57 -> #B2C192`, moss `#3F5136 -> #74875B` | muted sage greens |
| brass button | `#5C4528 -> #BC9F63`, rough 0.34 | small gilt accent |

Contrast: matte wool/burlap (rough 0.9+) against satin sash (0.30) and brass (0.34). No red/magenta/cyan/yellow/saturated-orange mass.

## Numbers

- Triangles: body 6,242 + eyes 168 + accessory **592** = **7,002** of 8,000 (accessory is over the ~500 target, within the 1,590 headroom).
- Accessory bones: **UpperTorso, LowerTorso** (2 influences, weight 1 -> 0 blend over z 2.75 -> 3.20), all weights sum to 1.
- Materials: 3 (body, eyes, accessory). Accessory atlas 256 colour / 128 roughness, 5 bands (sash, sage leaf, moss leaf, brass, lining).
- Body mesh hash default `fd623e287292cdc0` = premium `fd623e287292cdc0` (3423 verts, 3521 polys): IDENTICAL.
- Validator (`validate_skin.py`): default PASS, premium PASS, no FAIL/WARN.
- CROWN: HatAttachment (-0.10, 0.05, 6.75), accessory max z 4.49, nearest distance to the socket 2.36: OK.
- EYES: nearest accessory-to-eye-mesh distance 1.09.
- CARRY (pumpkin clearance): accessory gap at rest 3.06, worst over rest + 7 stress poses + the monster's own poses 3.01; the accessory is never the nearest geometry. Rest body gap 0.89 (identical to the default).

Full numbers: `premium_validation.txt`, `premium_report.json`.

## Files

- `art/blender/monsters/scarecrow/skins/SS_Scarecrow_Skin_Premium.blend`
- `art/textures/scarecrow/skins/premium/SS_Scarecrow_Skin_Premium_Color.png`, `..._Roughness.png`, `SS_Scarecrow_Premium_Accessory_Color.png`, `..._Roughness.png`
- `art/export/scarecrow/skins/premium/SS_Scarecrow_Skin_Premium.fbx`
- `docs/art/scarecrow/skins/premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`, `premium_vs_default.png`, `premium_validation.txt`, `premium_report.json`

## Open items (honest)

- Blender stand-in renders only (Workbench neutral light, Cycles lavender night + grade approximation). Not Studio captures; a Studio check under the live lighting is owed.
- Nothing uploaded, no asset ids; the owner imports the FBX and uploads the PNGs.
- Roblox PBR has no metalness, so the brass button reads as satin; roughness maps drive the satin-versus-matte contrast.
- The stress and own poses were checked for the carry clearance only. The sash is rigid between UpperTorso and LowerTorso; a Studio animation pass should confirm it does not clip when the coat flexes at the waist.
- The accessory is not yet registered in the catalog or the skin runtime (`src/` untouched by design).
