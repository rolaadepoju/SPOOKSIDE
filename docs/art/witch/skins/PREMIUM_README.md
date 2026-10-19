# Witch: Candlewick Archivist (Premium, 149 Robux design target, `witch_skin_premium`)

Status: AUTHORED in background Blender and verified there only. **Nothing is uploaded, no asset id exists, nothing was imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox). The catalog row stays PLANNED.

## What it is

- Accessory: Dripping-wax candle brooch (brass cup, six-sided wax candle, small flame cone, wax drip) on the right chest beside the face glow, and a bound ledger (leather cover, cream page block, two brass corner plates) on the left hip, normal-aligned to the robe.
- Repaint: Moss-slate robe ruled like a ledger page (faint horizontal rules, one muted brass margin rule, kept clear of the face glow), matte felt hat dripped with glossy cream wax from the tip, brass trim glossier than the cloth.

## Budget

The default is 7,797 triangles (body 7,401 + glow 396), so the accessory has 203 triangles; this one uses 104.

## Rules it keeps (the Curtain Call method)

- Body mesh, UVs, rig, weights and sockets identical to `SS_Witch_Default.blend` (opened read only; this skin is a NEW blend). Body mesh hash default `78828d686b54501c` = premium `78828d686b54501c` (`premium_validation.txt`).
- Texture sizes: body Color 1024, Roughness 512 (same as the default); accessory Color 256, Roughness 128.
- No red, magenta, cyan, yellow or saturated orange mass; trims are small and muted. Object names inside the blend stay `SS_Witch_Default_*` for the body (the runtime finds body and bones by them); the accessory is `SS_Witch_Premium_Accessory`.
- Eyes/face/glow mesh and texture are the default's, untouched.

## Palette (default colour of the texture to premium colour)

| Default | Premium |
|---|---|
| teal robe `#425A5D` family | deep moss slate `#2D3B35` / `#232F2A` / `#19221E` |
| plum trim `#5C2C4E` family (magenta under the night grade) | candle brass `#7A5A32` / `#5C4326` (small) |
| cream `#D2C9B5` | parchment `#DCD1B6` (still the brightest value) |
| new: hat tip | cream candle wax `#E4DAC0`, glossy (roughness about 0.1), tongues of different lengths |

## Numbers (from `premium_validation.txt`)

| | |
|---|---|
| Accessory triangles | 104 |
| Total triangles (body + eyes/face/glow + accessory) | 7901 of 8,000 |
| Materials | 3 of 3 |
| Accessory bones | LowerTorso, UpperTorso (max influences 2) |
| Validator carry gap (rest) | 1.74 (unchanged from the default; rule 0.5) |
| Accessory worst gap to the carried pumpkin over rest, 7 stress poses and the monster's own pose set | 4.29 |
| Validator result, default / premium | PASS / PASS |

Clearance proof: the accessory is nowhere near the HatAttachment crown socket or the carry crown (CROWN and CARRY lines in `premium_validation.txt`), keeps the distance to the eyes/face mesh listed there, and the carry gap is the default's.

## Files

- `art/blender/monsters/witch/skins/SS_Witch_Skin_Premium.blend`
- `art/textures/witch/skins/premium/` (body and accessory Color and Roughness)
- `art/export/witch/skins/premium/SS_Witch_Skin_Premium.fbx`
- `premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`, `premium_vs_default.png` (Blender stand-ins, NOT Studio captures; the night look is an approximation of the Crooked Suburb grade)
- `premium_report.json`, `premium_validation.txt`
Rebuild (each step in a separate background Blender): `build_premium.py -- Witch`, `render_premium.py -- Witch`, `export_premium.py -- Witch`, `validate_premium.sh Witch` (all in `tools/blender/skins/premium/`; spec in `specs/witch.py`).

## Open items

- Studio import, SkinValidator, play-mode night read, carry-crown and pumpkin-glow checks: not done.
- Roblox PBR here is colour plus roughness only: brass and glass read through roughness, not metalness or transparency.
- The brooch sits 0.27 studs from the Glow face mesh; check in Studio that it never reads as part of the face.
- The ledger is fixed to the hip with no strap; a strap would cost about 60 triangles of the 99 left.
