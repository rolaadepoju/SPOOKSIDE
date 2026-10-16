# Vampire skins: Velvet Moth (Coins) and Curtain Call (Robux)

The first two real Vampire cosmetics. Status words: AUTHORED in Blender and verified there (background Blender only);
**nothing is uploaded, no asset id exists, nothing was imported into Studio** (IMPLEMENTED, NOT YET VERIFIED in Roblox).
Catalog: `vampire_skin_alt` = Velvet Moth, `vampire_skin_premium` = Curtain Call, both `art = "AUTHORED"`
(`src/shared/Catalog/LaunchCatalog.luau`). The Curtain Call `productId` stays `0` (live paid products are not authorized).

## Rules both skins keep

- Identical mesh, UVs, rig, weights, sockets and silhouette as the approved default (`SS_Vampire_Default.blend`, opened
  read only; the skins are NEW blends). No power: hull, carry gap (0.83), sockets and timing are unchanged.
- No red, magenta, cyan, yellow or saturated orange mass (art bible section 5); eyes stay the default amber (eyelights are
  their own cosmetic category, so the Eyes texture is the default's, byte for byte).
- Object names inside the blends stay `SS_Vampire_Default_Body|Eyes|Rig` ON PURPOSE: `MonsterCatalog.vampire.presentation.skinBody`
  and the animation rig find the body and bones by those names. Only the file, material and texture names carry the variant.
- Method: the default's vertex-colour paint is translated region by region to the new palette (Oklab, soft assignment per
  part, gamut-mapped), then the SAME hi-res paint, AO and roughness bake as the default re-runs on the existing UVs, plus a
  per-skin 3D detail pass. Not a hue shift: the painted strands, edge light, cavity and AO structure are re-baked.

## Velvet Moth (Coin skin, 300-500 Coin band, crate eligible)

| Region | Default | Velvet Moth |
|---|---|---|
| Coat | plum `#4A2F5E` | warm umber-grey `#5E4C52` |
| Capelet outside | plum | dusty moth-wing taupe `#9A8580` |
| Capelet lining (the flare) | teal `#2E7782` | ash-lilac `#A99BC2` |
| Collar | plum / teal | bone-white `#E2D7C2` / inner `#9488A8` |
| Skin | moon-lilac `#CDBFE0` | ash-lilac `#C8BFD8` (still the brightest large value) |
| Trim and buttons | candle amber `#F2C14E` | rust-copper `#B2704A` (muted, small) |
| Detail | | moth-wing eyespots (copper ring, ink centre, bone dot) on the capelet back; wing-dust dapple on the collar |

Why: the default reads too magenta under the Crooked Suburb night grade (lavender ambient, tint 240/234/255 pushes saturated
plum toward magenta). Velvet Moth has no purple mass: a warm umber coat goes neutral under that light, the bone collar and
copper trim keep the figure readable, and the moth markings give the back view (the one players see most while chasing) a
distinct read. Copper is the closest thing to the pumpkin's orange: it is muted (not emissive), only trim-sized, and was checked
against the carried pumpkin glow rule only on paper (UNPROVEN in Studio).

## Curtain Call (Premium skin, 399 Robux concept, never in the crate)

| Region | Curtain Call |
|---|---|
| Coat | night-teal black wool `#243842` with bone pinstripes fading toward the hem |
| Capelet outside | midnight indigo `#2F3566` with a scatter of bone stars and a champagne gilt hem rim |
| Capelet lining | dusty old-gold satin `#9C8A60` (dull, never the Collapse yellow) |
| Skin | moonstone `#CBD1E4` |
| Trim | champagne gilt `#D2B87E`, glossier (roughness 0.24) |
| Hair | blue-black with silver strands |

**Accessory: `SS_Vampire_CurtainCall_Accessory`**, one skinned mesh, 424 triangles (body 7,413, total 7,837, validator limit
8,000): a gilt monocle round the open (left) eye, outside the dark eye ring so the carved-light eye stays fully visible; a
square-section chain along the jaw; a bat-wing bow on the neck roll. Weighted to `Head` and `UpperTorso` only (at most 2
influences). Nothing is near the crown: HatAttachment (z 6.06) and the carry crown stay free, and the validator carry gap
is unchanged (0.83). Own 256 colour and 128 roughness map (third material; limit 3).
A half-mask or top hat was rejected: a mask covers the eyes (the face read), and a hat sits on the HatAttachment crown
socket. A hair-curl-height accessory would also fight the carried pumpkin.

## Previews (Blender stand-ins, NOT Studio captures)

| File | What |
|---|---|
| `velvet_moth_turnaround.png`, `curtain_call_turnaround.png` | front, 3/4, side, back (Workbench studio light, the house review look) |
| `curtain_call_head.png` | the monocle and bow close up |
| `night_compare.png` | default / Velvet Moth / Curtain Call, front, 3/4 and back, under a Blender approximation of the Crooked Suburb night (lavender ambient, cool moon key, grade Saturation +0.06, Contrast +0.08, Tint 240/234/255). The default reads violet-magenta; Velvet Moth reads warm taupe; Curtain Call reads blue-teal with gold. A real Studio check under the live lighting is still owed. |

## Rebuild (every step in a separate background Blender)

```
blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend --python tools/blender/vampire/skins/build_skin.py -- VelvetMoth
blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend --python tools/blender/vampire/skins/build_skin.py -- CurtainCall
blender -b --factory-startup art/blender/vampire/skins/Vampire_CurtainCall.blend --python tools/blender/vampire/skins/build_accessory.py
blender -b --factory-startup art/blender/vampire/skins/Vampire_<Variant>.blend --python tools/blender/vampire/skins/export_skin_variant.py
blender -b --factory-startup art/blender/vampire/skins/Vampire_<Variant>.blend --python tools/blender/validate_skin.py      # RESULT PASS
blender -b --factory-startup art/blender/vampire/skins/Vampire_<Variant>.blend --python tools/blender/vampire/skins/render_skin.py -- <out> <prefix> studio|night
```

`build_skin.py` never saves the default blend. `tools/blender/vampire/bake_vampire.py` got only parameter hooks (hair strand and
sheen colours, an optional detail callback) and a `__main__` guard; its default output is unchanged.
Validator: both blends `RESULT PASS` (Velvet Moth 7,413 tris, 2 materials; Curtain Call 7,837 tris, 3 materials). FBX round trip in
background Blender: 22 bones, 7 sockets, the meshes and textures resolve.

## Upload checklist (the lead, under RolaWorks; do not upload from this branch)

Files are in `art/blender/vampire/skins/export/`. Per skin, follow `docs/art/vampire/vampire-production.md` (M5 import steps):

1. Studio, Import 3D, `SS_Vampire_VelvetMoth.fbx` (PNGs beside it). Custom rig, Front/Top, Stud x1, **Upload unchecked** until you confirm.
   Expect 22 bones, 7 sockets, Body 7,285 tris, Eyes 128.
2. Upload, Creator RolaWorks:

| Skin | Asset | Roblox type | Source file | Where the id goes |
|---|---|---|---|---|
| Velvet Moth | Body mesh | Mesh (assetTypeId 4) | in `SS_Vampire_VelvetMoth.fbx` | template `SS_Vampire_Skin_Alt_FBX` Body `MeshId` |
| | Eyes mesh | Mesh | in the FBX | Eyes `MeshId` |
| | Body ColorMap | Image (1) | `SS_Vampire_VelvetMoth_Color.png` | Body `SurfaceAppearance.ColorMap` |
| | Body RoughnessMap | Image | `SS_Vampire_VelvetMoth_Roughness.png` | Body `SurfaceAppearance.RoughnessMap` |
| | Eyes ColorMap | Image | `SS_Vampire_VelvetMoth_Eyes.png` (identical to the default's; the default's existing id may be reused) | Eyes `SurfaceAppearance.ColorMap` |
| Curtain Call | Body, Eyes, Accessory meshes | Mesh x3 | `SS_Vampire_CurtainCall.fbx` | each MeshPart `MeshId` |
| | Body Color / Roughness | Image x2 | `SS_Vampire_CurtainCall_Color.png`, `_Roughness.png` | Body `SurfaceAppearance` |
| | Eyes ColorMap | Image | `SS_Vampire_CurtainCall_Eyes.png` (same as default) | Eyes `SurfaceAppearance` |
| | Accessory Color / Roughness | Image x2 | `SS_Vampire_CurtainCall_Accessory_Color.png`, `_Roughness.png` | Accessory `SurfaceAppearance` |

3. Record every id in a new `assets/skins_draft/vampire_<variant>_assets.json` (same schema as `vampire_assets.json`), never in source before upload.
4. Premium product: `vampire_skin_premium.robux.productId` stays 0 until a live Developer Product is approved (TODO in the catalog).

## How to assemble the skin templates (the runtime worker owns equip and wiring)

Each template is a Model under `ReplicatedStorage.MonsterSkins`, structured exactly like `assets/skins_draft/SS_Vampire_Default.rbxmx`:
`SS_Vampire_Skin_Alt_FBX` / `SS_Vampire_Skin_Premium_FBX` (the keys in the catalog `previewRef`, from the one naming rule in `src/shared/Catalog/SkinTemplates.luau`), children `SS_Vampire_Default_Body`
and `SS_Vampire_Default_Eyes` (keep these names: `skinBody`), each a skinned MeshPart with a `SurfaceAppearance` and a `Motor6D`,
the `InitialPoses` folder, the attachments, and the rig. Easiest: import the variant FBX, run `Presentation/SkinRig`'s prepare step
(strip forbidden classes such as `AnimSaves`), save as `assets/skins/SS_Vampire_<Variant>_FBX.rbxmx` and mount it only in the
projects that already mount the Vampire (the Vampire stays DEV-only behind the `vampireTest` gate). The animation clips of
`SS_Vampire_Default` play unchanged (same rig). Curtain Call adds one more MeshPart, `SS_Vampire_CurtainCall_Accessory`, with its
own Motor6D to Head/UpperTorso as the importer makes it; the runtime may hide it for a "no accessory" setting.

## Open items

- Studio import, SkinValidator, play-mode night read, carry-crown and pumpkin-glow checks: not done.
- Previews are Blender renders, not Studio captures; the night grade is an approximation.
- The accessory's gold has no metalness map (Roblox PBR here is colour plus roughness only), so the gilt reads as satin, not metal.
- The accessory texture is a flat two-band gradient with no baked AO (it is tiny); a hand-painted pass could add wear.
- Hair strands keep the default's radial stripe look (same bake); a hand-paint pass would soften it for both skins.
