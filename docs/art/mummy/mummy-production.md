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

## RIG (launch monster rig pass)

- **Readiness gate: PASS (no geometry change).** 26 face islands, all closed and manifold (0 non-manifold edges), no interior faces; arms have 9 rings (2+ across the elbow), legs 6 (knee), the belly 20 latitude loops, the head is a separate ellipsoid overlapping the belly (neck), the headcloth is one shell. Overlapping closed islands are intended (belly/limbs/head); the weights handle the seams. Inspect with `tools/blender/mummy/inspect_mesh.py`.
- **RIG FILE:** `art/blender/monsters/mummy/default/SS_Mummy_Default.blend` (built by `tools/blender/mummy/rig_mummy.py`; poses `mummy_poses.py`; clearance `clip_mummy.py`; renders `stress_mummy.py`).
- **TRIANGLES:** 6,416 (unchanged).
- **BONES:** 20 = the 16 contract bones + 4 extra.
- **EXTRA X_ BONES:** `X_Headcloth_L` / `X_Headcloth_R` (Head; the two lappets lag and swing so they clear the shoulders), `X_Tail` (LowerTorso; ribbon) and `X_Tail2` (spiral). Loose bandage ends ride rigidly (belly flap on the torso, hand strip on LeftHand, shin strip on the right leg).
- **SKIN VALIDATION:** `validate_skin.py` PASS (`docs/art/mummy/review/rig/validate_skin.json`), 7 sockets, max 4 influences, weights by island and mesh-joint polyline smoothed over adjacency.
- **CARRY CLEARANCE:** real skinned carry pose (Hero Pumpkin v2 at the carry point): gap 1.18 to the carry point minus 1.25 (rule >= 0.5), nearest skin vertex to a pumpkin vertex 1.15. The arms cannot reach the pumpkin (it floats 1.2 above the headcloth by design); hands are raised and forward in support. `carry_sheet.png`.
- **STRESS TEST:** `stress_sheet.png` (10 poses, front + 3/4) and `stress_log.txt`. Headcloth vs arms/hands/belly penetration: neutral, head turn, body twist, knee bend, throw-prep and the Tangle Wrap throw are clean with no lappet swing; arms wide and elbow bend need X_Headcloth rx -30 (then 0 penetration); arms forward -15 (1 vertex, 0.01); carry needs rx -45 / ry 60 (4 vertices, 0.10 deep).
- **KNOWN DEFORMATION ISSUE:** the legs are only about 1.1 studs long and mostly inside the belly, so the knee bend reads as a squash more than a bend, and the lead foot in the Tangle Wrap lunge dips slightly below the ground plane (lower the root in the clip). The lappets clip the arms in arms-wide, elbow-bend and carry unless the clips swing X_Headcloth (carry still leaves 4 vertices 0.1 deep). Shoulders on a belly-surface joint pinch a little at extreme raises.

## Texture side pass (Color map only)

`tools/blender/mummy/rebake_color_mummy.py` re-bakes `art/textures/mummy/default/SS_Mummy_Default_Color.png` on the existing UVs (geometry, UVs, roughness and eyes untouched; `SS_Mummy_Mesh.blend` and `SS_Mummy_Default.blend` share the image file). Plum groove stripes became broken warm-umber stretches, a smooth hue shift between neighbouring bands, a stronger lit lip and a soft warm cast shadow under each overlap, cream top planes against cooler grey-ochre undersides, and the frayed prongs of the loose ends painted as cream threads. Before/after: `docs/art/mummy/review/rig/texture_before_after.png` (`texture_compare.py`; top row before, bottom row after).

### RIG review fixes

- **Carry:** arms raised higher and straighter (no stretch, pure rotations); X_Headcloth_L/R swung out (ry 110). Headcloth vertices inside the arms: 0 (arms-wide and elbow bend: X_Headcloth rx -45, 0 inside). Minimum lappet-to-arm separation: carry 0.31, arms wide 0.30, elbow bend 0.25, arms forward 0.28 studs. Carry gap still 1.18; the hands stay about 4 studs below the pumpkin (reach limit).
- **Lunge:** Tangle Wrap root lifted, lowest vertex z 0.041 (throw-prep 0.024, knee bend 0.016); no foot goes below z=0. `stress_log.txt` records min z and separation per pose. validate_skin PASS.

## ANIMATION (launch clip set, first pass + correction)

Tools: `tools/blender/mummy/` (`mummy_anim_poses.py` poses, `build_animations.py` clips, `anim_audit.py` stretch / ground / carry audit, `review_anim.py` sheets, `closeup_anim.py` close-ups, `export_clips.py`, `export_mummy.py`). Output: `art/blender/monsters/mummy/default/SS_Mummy_Default_Anim.blend` (the skin .blend is never saved), review sheets in `docs/art/mummy/review/anim/` (per-clip strips, `carry_sheet.png`, `anim_contact_sheet.png`, `stretch_audit.md`). 30 fps, in place, `SS_Mummy_<Clip>` actions, loops wrapped with CYCLES.

| Clip | Frames | Markers |
|---|---|---|
| Idle (loop) | 0-72 | Twitch 48 |
| Run (loop) | 0-12 | Footstep 0, 6 |
| Carry (loop, upper body only) | 0-72 | none |
| CarryRun (loop) | 0-12 | Footstep 0, 6 |
| TangleWrap | 0-34 | WindupStart 0, Release 8, FlightEnd 16, Recovery 18 |
| Select (loop) | 0-120 | WaveStart 66 |
| Ready | 0-40 | Hop 10, Land 14, Proud 22 |
| TopKeepers (loop) | 0-60 | Wobble 0, 30 |
| Mastery | 0-84 | BeadAppear 12, Admire 30, Proud 60 |

Tangle Wrap timing comes from `AttackCatalog.tangle_wrap` (WINDUP 0.25 s = 7.5 frames, flight RANGE/SPEED = 0.27 s = 8 frames): f0 is the press, f0-7 the right arm cocks high beside the headcloth while the belly coils away and the weight settles on the back foot (the off arm aims), `Release` f8 is a one-frame overhand whip with the weight onto the front foot, f9-16 follow-through across the body with the lappets and tail lagging, f18-34 an embarrassed wobble back to idle. The clip supports the gameplay timing and never defines it.

Method notes. (1) Arm poses are whole-arm rigid rotations (D on the upper arm, children follow). Twisting the forearm against the upper arm shears the tiny elbow seam (stretch 2.2-4.9 at |twist| >= 70), so the shapes were solved against hand and elbow targets on the mesh. (2) Every full-body key is ground-snapped (lowest vertex at max(0, authored root dz)), so feet stay planted in crouches and lunges. (3) Carry raises both arms to the chest in front of the lappets with natural lappet angles (no X_Headcloth swing). Audit: carry gap min 1.09 (Carry) and 0.71 (CarryRun) against a pumpkin fixed at the canonical carry point (rule 0.5), hands about 3.4 studs from it, face hidden 0%, 0 arm/lappet vertices clipping. Remaining stretch over 1.5 is only shoulder-seam pinch at large arm raises (TangleWrap 1.99 at f4, Select 1.70, Ready 1.58, Run 1.57, Mastery 1.53; see `stretch_audit.md`); close-ups (`closeup_anim.py`) show no visible pinch. Known: the raised hand and lappet touch in the Tangle Wrap cock (39 key-frame vertices) and the Select wave (24), shallow overlaps hidden by the headcloth from the gameplay camera.

Export for Studio: `art/blender/monsters/mummy/default/export/` holds `SS_Mummy_Default.fbx` (rig, sockets as `_Att` markers, both materials, relative texture names) with `SS_Mummy_Default_Color.png` (the improved Color from the rig/texture pass), `_Roughness.png`, `_Eyes.png`, and `SS_Mummy_Clips.json` (sampled per-frame bone transforms in the format `tools/roblox/build-vampire-clips.mjs` reads). Round trip re-imported in background Blender: 20 bones, body 3132 vertices with 19 vertex groups, eyes 130 vertices, 2 materials, 3 textures, 5 socket markers plus 3 attachment markers. Nothing uploaded; no runtime wiring (phase B).
