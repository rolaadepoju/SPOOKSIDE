# Patchwork premium skin: Stormcoat (~149 Robux tier)

Authored with the premium pipeline (`tools/blender/skins/premium/`, spec `specs/patchwork.py`). Blender stand-in renders only; nothing uploaded, no asset ids.

## What it is
- Same body mesh, UVs, rig, weights and sockets as the default (mesh hash `ab2a83bc12885ad8`, verts 3151, polys 3421, IDENTICAL).
- Repaint (Color 1024, Roughness 512): storm-slate oilcloth body, rubberised (roughness lowered about 0.34), matte tweed-grey patches with flecks, cold bone burlap head, desaturated grey-teal trousers. Lightning-stitches: dark seam lines with pale bone-grey zigzag thread (chest, spine, both arms, both legs, belly), thread kept matte against the rubber.
- Accessory `SS_Patchwork_Premium_Accessory` (polish pass 2): a thick slate storm collar that is low at the front and rises and flares at the back and beside the head (height x2.25, radius x1.3 at the back, 20 sides), capped with muted brass piping; a thick oilcloth strap running diagonally across the chest (shoulder to belt) with a large brass octagonal buckle at its middle and two brass rivets. The X_Curl hair bone, HatAttachment and eyes are untouched.

## Palette (old Coin finish -> premium)
| Role | Sunday Stitch | Stormcoat |
|---|---|---|
| Body cloth | #4F2C35 wine -> #34425E navy | #364450..#1B232B storm slate |
| Browns / ochre patches | #6B5B48..#8A7A62 tweed | #40413C..#74756A matte grey-olive |
| Burlap head | #E3D4B8 cream | #D3D0C4..#6D6C67 cold bone |
| Trousers | #5F7A68 sage | #4C555D..#20262B grey-teal |
| Thread / buckle | cream topstitch | #BFC1BA bone thread, brass buckle |

## Accessory numbers
- Triangles 520 (headroom was 1814), body+eyes 6186, total 6706 (limit 8000). Materials 3. Accessory atlas 256 / 128, bands slate / brass / oilcloth.
- Bones: UpperTorso + Head, max 2 influences, normalised.
- Clearance: CROWN OK (minDistToSocket 1.54, socket at z 5.85, accessory maxZ 5.11). EYES nearest 0.33. CARRY accessory gap 3.24 at rest, worst 2.41 over all poses (rule >= 0.5). Body-only gap is -0.12 in the pre-existing `own:carry` pose (body mesh unchanged, not the accessory).
- Validator: default PASS, premium PASS (bounds x -3.20..3.06, front -1.73 same as default, back 1.77 is not limited, 3 materials). An earlier build failed BOUNDS_REACH (buckle past the hull); the buckle now sits on the chest, not on the front of the collar.

## Files
- `art/blender/monsters/patchwork/skins/SS_Patchwork_Skin_Premium.blend`
- `art/textures/patchwork/skins/premium/SS_Patchwork_Skin_Premium_{Color,Roughness}.png`, `SS_Patchwork_Premium_Accessory_{Color,Roughness}.png`
- `art/export/patchwork/skins/premium/SS_Patchwork_Skin_Premium.fbx`
- `docs/art/patchwork/skins/premium_{34,front,back,closeup,night,vs_default}.png`, `premium_validation.txt`, `premium_report.json`

## Open items
- Stand-in renders; Studio check owed. Workbench shows no roughness, so the rubber sheen is unseen here.
- Nothing uploaded; no asset ids. Roblox PBR has no metalness: brass reads as satin.
- The default's warm belly glow texels leave a faint cream haze on the belly.
- The collar is lowest at the front (it reads as a fat flare under the chin) and tallest at the back; it still reads from the front only as a neck ring.
- Zigzag thread is procedural and straight-ruled (reads as rickrack at close range).
