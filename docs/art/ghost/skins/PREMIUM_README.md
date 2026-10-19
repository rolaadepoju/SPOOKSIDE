# Ghost: Bottled Moonlight (Premium, 149 Robux design target, `ghost_skin_premium`)

Status: AUTHORED in background Blender and verified there only. **Nothing is uploaded, no asset id exists, nothing was imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox). The catalog row stays PLANNED.

## What it is

- Accessory: Large moon-bottle lantern charm (core about 1.0 stud across): periwinkle-white core sphere held between a cork-topped pewter cap and foot by four glass ribs, hung below the chin on a cord loop that runs out to both sides. The glow is colour and roughness only (core gradient `#8FA8D8` to `#F6FAFF`, roughness 0.12); no emissive and no transparency.
- Repaint: Pearl head and sheet falling into a deep night-blue tail (gradient), glossy diagonal glass highlight bands on the tail (roughness drops), large bubble rings with bright rims on the tail and low sheet (kept off the face), a matte frayed dark hem. The head stays the brightest value.

## Budget

The default is 7,716 triangles (body 6,432 + face 1,284), so the accessory has 284 triangles; this one uses 224 (v2 after the lead review).

## Rules it keeps (the Curtain Call method)

- Body mesh, UVs, rig, weights and sockets identical to `SS_Ghost_Default.blend` (opened read only; this skin is a NEW blend). Body mesh hash default `d78164489902c0a7` = premium `d78164489902c0a7` (`premium_validation.txt`).
- Texture sizes: body Color 1024, Roughness 512 (same as the default); accessory Color 256, Roughness 128.
- No red, magenta, cyan, yellow or saturated orange mass; trims are small and muted. Object names inside the blend stay `SS_Ghost_Default_*` for the body (the runtime finds body and bones by them); the accessory is `SS_Ghost_Premium_Accessory`.
- Eyes/face/glow mesh and texture are the default's, untouched.

## Palette (default colour of the texture to premium colour)

| Default | Premium |
|---|---|
| lit sheet `#E2DFF1` | pearl `#EAEEF4` |
| violet shade `#8F81A7` / `#82729D` | night blue `#4A6C98` / `#3A5A84` (plus a gradient to `#16284A` toward the tail) |
| deep `#5B526C` | `#22385A` |

## Numbers (from `premium_validation.txt`)

| | |
|---|---|
| Accessory triangles | 224 |
| Total triangles (body + eyes/face/glow + accessory) | 7940 of 8,000 |
| Materials | 3 of 3 |
| Accessory bones | Head, UpperTorso (max influences 2) |
| Validator carry gap (rest) | 1.52 (unchanged from the default; rule 0.5) |
| Accessory worst gap to the carried pumpkin over rest, 7 stress poses and the monster's own pose set | 3.58 |
| Validator result, default / premium | FAIL (pre-existing, same codes) / FAIL (see premium_validation.txt) |

Clearance proof: the accessory is nowhere near the HatAttachment crown socket or the carry crown (CROWN and CARRY lines in `premium_validation.txt`), keeps the distance to the eyes/face mesh listed there, and the carry gap is the default's.

## Files

- `art/blender/monsters/ghost/skins/SS_Ghost_Skin_Premium.blend`
- `art/textures/ghost/skins/premium/` (body and accessory Color and Roughness)
- `art/export/ghost/skins/premium/SS_Ghost_Skin_Premium.fbx`
- `premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`, `premium_vs_default.png` (Blender stand-ins, NOT Studio captures; the night look is an approximation of the Crooked Suburb grade)
- `premium_report.json`, `premium_validation.txt`
Rebuild (each step in a separate background Blender): `build_premium.py -- Ghost`, `render_premium.py -- Ghost`, `export_premium.py -- Ghost`, `validate_premium.sh Ghost` (all in `tools/blender/skins/premium/`; spec in `specs/ghost.py`).

## Open items

- Studio import, SkinValidator, play-mode night read, carry-crown and pumpkin-glow checks: not done.
- Roblox PBR here is colour plus roughness only: brass and glass read through roughness, not metalness or transparency.
- The cord loop runs up inside the head overhang and is hidden; the bottle reads as floating just under the head. Real glass transparency is not used (Roblox PBR here is colour plus roughness only).
