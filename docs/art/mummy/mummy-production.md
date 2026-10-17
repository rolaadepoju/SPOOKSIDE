# Mummy production log (stage 2, direction C "The Unwound")

Status: mesh + UVs + painted bake done. No rig, no animation, no export, no upload, still gated and disabled (see mummy-design.md).

| Item | Value |
|---|---|
| Final source | `art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend` (`SS_Mummy_Default_Body`, `SS_Mummy_Default_Eyes`, materials `M_Mummy_Default_Body` / `_Eyes`) |
| Textures | `art/textures/mummy/default/SS_Mummy_Default_Color.png` (1024), `_Roughness.png` (512), `_Eyes.png` (256) |
| Triangles | 6,416 (body 6,160 + eyes 256), target 4,500-6,500 |
| Height / width | 6.41 / 6.08 studs; front reach y -1.75 (limit -1.76); faces -Y, ground z 0 |
| Head | 41.0 percent of height (chin 3.78 to headcloth top 6.39) |
| Hero Pumpkin carry (r 1.25 at rv.CARRY) | gap 1.19 to the carry point, 1.20 to the pumpkin surface (rule >= 0.5) |
| Scripts | `tools/blender/mummy/`: `build_mummy.py` (parametric geometry, `-- blockout` or `-- final`), `bake_mummy.py`, `review_mummy.py`, `hero_mummy.py` |
| Renders | blockout: `docs/art/mummy/review/blockout2/`; final: `docs/art/mummy/review/final/` (contact_sheet, shelf_textured(+_studio), lineup_64px(+_x4), lineup_big, front/34/side/back, carry_front/side/34, head_compare, hero_34) |

Run: `blender -b --factory-startup --python tools/blender/mummy/build_mummy.py -- final`, then `bake_mummy.py`, then
`blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend --python tools/blender/mummy/review_mummy.py -- final docs/art/mummy/review/final`.

## What was done (lead corrections, polish pass B)

1. Headcloth: ONE continuous draped shell (no rim or seam): a slightly domed, dented pad overhanging the brow with a rolled front edge, flowing into two thick (0.26 wall) soft lappets with a crease and rolled hem; the +X one is longer and falls in front of the shoulder, the -X one is shorter and tucked back. Lighter, different linen than the body.
2. Wraps: bandage bands as shallow raised steps in the geometry (slow ramp, lip, deep groove under the lip) with a lit lip and shadow below, spiralling at varied angles on belly, limbs and mittens; plum only in the grooves. Loose ends: a short curling belly end, the curling hand strip (Curl), a short shin strip; each with a frayed tip.
3. Value: large-form gradient (cream on top planes and headcloth, deeper ochre-brown on the legs and feet), plum grooves, teal scarab, ember eye. Face unchanged.
4. Tail: a thin ribbon that twists about its path (spiral from the side, twisting ribbon from the back).

## Method

`build_mummy.build(res)` is one parametric description: the low mesh (res 1) and the dense bake source (res 3) are the same surface, the dense one with finer steps and crisp painted face in the `Col` vertex paint. `bake_mummy.py` paints it with an emission shader (value gradient, cavity and warm edge from pointiness, warm top plane, cool undersides, low-frequency drift) and bakes selected-to-active; AO is baked separately on the low mesh and multiplied in; roughness by part.

## Known weaknesses

- The headcloth is a believable draped shell but still a bit hood-like; the +X lappet is a large simple fall (no cloth sim, 1,280 tris for the whole cloth).
- Wrap steps are shallow at low-poly resolution; the crisp lips come from the bake.
- Loose ends and fray prongs are small and thin at phone size.
- Smart-project UVs are fragmented, face texel density is modest.
- Arm and lappet overlap at the shoulder; lappets weight to the head, so arm raises (carry pose) need a clipping check at the rig step.
- Body reads brown-ochre in the Workbench night light; the studio shelf is paler.
- Not checked: Studio, rig, animation, Roblox import.
