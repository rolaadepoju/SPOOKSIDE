# Mummy production log (stage 2, direction C "The Unwound")

Status: mesh + UVs + painted bake done. No rig, no animation, no export, no upload, still gated and disabled (see mummy-design.md).

| Item | Value |
|---|---|
| Final source | `art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend` (`SS_Mummy_Default_Body`, `SS_Mummy_Default_Eyes`, materials `M_Mummy_Default_Body` / `_Eyes`) |
| Textures | `art/textures/mummy/default/SS_Mummy_Default_Color.png` (1024), `_Roughness.png` (512), `_Eyes.png` (256) |
| Triangles | 6,420 (body 6,164 + eyes 256), target 4,500-6,500 |
| Height / width | 6.45 / 6.10 studs; front reach y -1.68 (limit -1.76); faces -Y, ground z 0 |
| Head | 41.4 percent of height (chin 3.78 to headcloth top 6.43) |
| Hero Pumpkin carry (r 1.25 at rv.CARRY) | gap 1.13 to the carry point, 1.15 to the pumpkin surface (rule >= 0.5) |
| Scripts | `tools/blender/mummy/`: `build_mummy.py` (parametric geometry, `-- blockout` or `-- final`), `bake_mummy.py`, `review_mummy.py`, `hero_mummy.py` |
| Renders | blockout: `docs/art/mummy/review/blockout2/`; final: `docs/art/mummy/review/final/` (contact_sheet, shelf_textured(+_studio), lineup_64px(+_x4), lineup_big, front/34/side/back, carry_front/side/34, head_compare, hero_34) |

Run: `blender -b --factory-startup --python tools/blender/mummy/build_mummy.py -- final`, then `bake_mummy.py`, then
`blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend --python tools/blender/mummy/review_mummy.py -- final docs/art/mummy/review/final`.

## What was done (lead correction list)

1. Headcloth: soft flat-topped crown (dented, crooked, rolled hem, plum woven stripes) plus two draped lappet panels, the +X one longer.
2. Body: round toddler belly with a crooked three-start spiral wrap carved into the surface (shallow geometry on the low mesh, crisp grooves in the dense bake source), fading out above the legs and at the neck; one loose flap.
3. Mitten hands with a thumb; the +X hand trails a bandage strip that curls (Curl).
4. Face: big ember eye with a painted lid cap and ink pupil, covered eye as a bandage bulge with crooked wrap grooves, small worried mouth gap.
5. Tail: tapered ribbon (flat cross-section) winding into a spiral seen from the side (Wrap anchor).
6. Palette: ochre linen `#E8C080`, plum grooves `#4C2D4A`, teal scarab `#3E8E8A`, ember eye. Shoulder streamer dropped.

## Method

`build_mummy.build(res)` is one parametric description: the low mesh (res 1) and the dense bake source (res 3) are the same surface, the dense one with finer wrap grooves and crisp painted face/stripes in the `Col` vertex paint. `bake_mummy.py` paints it with an emission shader (value gradient, cavity and warm edge from pointiness, warm top plane, cool undersides, low-frequency drift) and bakes selected-to-active; AO is baked separately on the low mesh (large + tight) and multiplied in; roughness by part.

## Known weaknesses

- Lappets still read a little like floppy ears from the front; they are stiff flat panels, not true draped cloth (no cloth sim, 972 tris for the whole headcloth).
- The crown is still a slightly pot-like truncated cone; its stripes carry the nemes read.
- Mouth gap and the belly loose flap are small; the flap reads as a stick/tooth from the front.
- Smart-project UVs are fragmented (many small islands), face texel density is modest.
- Tail seen from the back reads as a vertical slab; the tail and hand strip are wide-thin sweeps that will need X_ bones.
- The arm and lappet silhouettes overlap at the shoulder; the lappets are weighted to the head, so arm raises (carry pose) must be checked for clipping at the rig step.
- hero_34: the paper/wood fan behind the head is mostly hidden by the monster; lighting is a quick EEVEE stage, not tuned.
- Not checked: Studio, rig, animation, Roblox import.
