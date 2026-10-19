# Werewolf: Lamplit Detective (Premium, 149 Robux design target, `werewolf_skin_premium`)

Status: AUTHORED in background Blender and verified there only. **Nothing is uploaded, no asset id exists, nothing was imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox). The catalog row stays PLANNED.

## What it is

- Accessory: Modelled tweed capelet (a 4-band shawl over the upper back, thickness-less shell, matte roughness 0.95, with leather hem piping and two brass buttons), a velvet stand collar at the nape, and the brass magnifier pendant (ring, glass disc, wedge handle) on the pale chest. Skinned to UpperTorso and Head (the collar blends to Head).
- Repaint: Charcoal fur with sparse silver guard-hair streaks (matte), a painted brass watch chain from the neck to the pendant on the pale chest.

## Budget

The default is 7,950 triangles against the validator's 8,000 (body 7,510 + eyes 440). LEAD DECISION: inside this PREMIUM blend and FBX only, the 440-triangle Eyes mesh (SS_Werewolf_Default_Eyes) is replaced by a decimated copy of itself (120 triangles, same UVs, same vertex group, same texture; the default blend and template are untouched; the body mesh hash is unchanged). The freed budget pays for a modelled capelet: accessory 298 triangles, total 7,928. Note: this is the one premium whose eyes mesh differs from the default; check the eye read in Studio.

## Rules it keeps (the Curtain Call method)

- Body mesh, UVs, rig, weights and sockets identical to `SS_Werewolf_Default.blend` (opened read only; this skin is a NEW blend). Body mesh hash default `0726b8cf5942e6c2` = premium `0726b8cf5942e6c2` (`premium_validation.txt`).
- Texture sizes: body Color 1024, Roughness 512 (same as the default); accessory Color 256, Roughness 128.
- No red, magenta, cyan, yellow or saturated orange mass; trims are small and muted. Object names inside the blend stay `SS_Werewolf_Default_*` for the body (the runtime finds body and bones by them); the accessory is `SS_Werewolf_Premium_Accessory`.
- Eyes/face/glow mesh and texture are the default's, untouched.

## Palette (default colour of the texture to premium colour)

| Default | Premium |
|---|---|
| mid fur `#624B3B` | warm charcoal `#4A4541` |
| pale chest `#CCB99C` | bone cream `#C9C0AE` (still the brightest large value) |
| rag belt / harness `#44434E` | saddle leather `#5A4631` |
| leather `#673E35` | dark leather `#4A3426` |
| new: capelet (modelled) | bottle-green windowpane tweed (atlas) with muted gold overcheck, velvet stand collar, leather hem piping `#2B1D14`, brass buttons |

## Numbers (from `premium_validation.txt`)

| | |
|---|---|
| Accessory triangles | 298 |
| Total triangles (body + eyes/face/glow + accessory) | 7928 of 8,000 |
| Materials | 3 of 3 |
| Accessory bones | Head, UpperTorso (max influences 2) |
| Validator carry gap (rest) | 2.41 (unchanged from the default; rule 0.5) |
| Accessory worst gap to the carried pumpkin over rest, 7 stress poses and the monster's own pose set | 2.17 |
| Validator result, default / premium | FAIL (pre-existing, same codes) / FAIL (see premium_validation.txt) |

Clearance proof: the accessory is nowhere near the HatAttachment crown socket or the carry crown (CROWN and CARRY lines in `premium_validation.txt`), keeps the distance to the eyes/face mesh listed there, and the carry gap is the default's.

## Files

- `art/blender/monsters/werewolf/skins/SS_Werewolf_Skin_Premium.blend`
- `art/textures/werewolf/skins/premium/` (body and accessory Color and Roughness)
- `art/export/werewolf/skins/premium/SS_Werewolf_Skin_Premium.fbx`
- `premium_34.png`, `premium_front.png`, `premium_back.png`, `premium_closeup.png`, `premium_night.png`, `premium_vs_default.png` (Blender stand-ins, NOT Studio captures; the night look is an approximation of the Crooked Suburb grade)
- `premium_report.json`, `premium_validation.txt`
Rebuild (each step in a separate background Blender): `build_premium.py -- Werewolf`, `render_premium.py -- Werewolf`, `export_premium.py -- Werewolf`, `validate_premium.sh Werewolf` (all in `tools/blender/skins/premium/`; spec in `specs/werewolf.py`).

## Open items

- Studio import, SkinValidator, play-mode night read, carry-crown and pumpkin-glow checks: not done.
- Roblox PBR here is colour plus roughness only: brass and glass read through roughness, not metalness or transparency.
- The capelet reads from the back and 3/4-back; from the front only the pendant and chain read (the pale chest is open). The shawl is a single-sided shell with no inner face and was fitted by ray casts with a median filter so back spikes do not poke it.
- Eyes mesh is decimated 440 to 120 triangles in this skin only (documented deviation).
