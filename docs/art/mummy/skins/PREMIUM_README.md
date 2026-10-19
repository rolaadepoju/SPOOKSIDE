# Mummy premium skin: Midnight Bellhop (~149 Robux tier)

Authored with the premium pipeline (`tools/blender/skins/premium/`, spec `specs/mummy.py`). Blender stand-in renders only; nothing uploaded, no asset ids.

## What it is
- Same body mesh, UVs, rig, weights and sockets as the default (mesh hash `b51aff23751fa797`, verts 3132, polys 3352, IDENTICAL before and after).
- Repaint (Color 1024, Roughness 512): ink-navy linen with the default's wrap structure kept, pale frayed cream wrap edges, cool bone headcloth and eye wrap, matte linen against satin gilt braid (double cuff stripes, shoulder braid panel, gilt hood band with ticks), brass crest badge replaces the teal chest gem.
- Accessory `SS_Mummy_Premium_Accessory`: pillbox stand collar (navy satin, brass bottom rib and top piping), a column of five domed brass buttons down the chest, gilt aiguillette cord with a tassel on the viewer-left chest. All on the neck and chest; the headcloth flaps, the eyes and the crown socket are untouched.

## Palette (old Coin finish -> premium)
| Role | Tea-Stained Linen | Midnight Bellhop |
|---|---|---|
| Body linen lit..shadow | #DCB471..#6A5135 gold-tan | #44519A..#1A2048 indigo |
| Wrap highlights | #FEEAAF | #D9D3C0 cream |
| Headcloth / eye wrap | #DDC290, #C8AE7F | #B7B3A6, #A5A3A0 bone grey-cream |
| Trim | none | #A98F52 gilt (small) |
| Chest gem | #2E8480 teal | #8E7640 brass badge |

## Accessory numbers
- Triangles 504 (headroom was 1584), body+eyes 6416, total 6920 (limit 8000). Materials 3 (body, eyes, `M_Mummy_Premium_Accessory`). Accessory atlas 256 colour / 128 roughness, bands navy / brass / gilt.
- Bones: UpperTorso + Head, max 2 influences, weights normalised (Head blend only on the collar top).
- Clearance (validation file): CROWN OK, minDistToSocket 2.48. EYES nearest distance 0.26 (collar top to the eye mesh; the face and eyes are not covered). CARRY: accessory gap 3.35 at rest, worst 2.99 over rest, 7 stress poses and 6 own poses (rule >= 0.5); body gap worst 1.18.
- Validator: default PASS, premium PASS (no new FAIL).

## Files
- `art/blender/monsters/mummy/skins/SS_Mummy_Skin_Premium.blend`
- `art/textures/mummy/skins/premium/SS_Mummy_Skin_Premium_{Color,Roughness}.png`, `SS_Mummy_Premium_Accessory_{Color,Roughness}.png`
- `art/export/mummy/skins/premium/SS_Mummy_Skin_Premium.fbx`
- `docs/art/mummy/skins/premium_{34,front,back,closeup,night,vs_default}.png`, `premium_validation.txt`, `premium_report.json`

## Open items
- Blender Workbench/Cycles stand-ins, not Studio captures; Studio check owed.
- Nothing uploaded, no asset ids; owner must import.
- Roblox PBR has no metalness: brass and gilt read as satin, not metal.
- Epaulettes are painted only (a modelled one would need an arm bone, a third influence).
- The default's teal chest gem texels leave a faint blue edge on the badge.
- Collar is a 14-sided ring; reads round at gameplay distance but is faceted in close-ups.
