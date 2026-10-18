# Gargoyle "The Rooftop Grump" (Grumble Perch): production log (2026-10-17)

Status: mesh + painted textures done (no rig, no animation in this sprint). Source `art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh.blend`.

## Numbers
- Triangles: 5,336 (body 5,000 + eyes 336). Height 6.37 studs, width 6.29, front reach y -1.72.
- Head (moss cap to chin) 40% of height. Hero Pumpkin carry gap 2.25 studs at rest (rule >= 0.5), pumpkin at `rv.CARRY` with radius 1.25.
- Two materials: `M_Gargoyle_Default_Body` (Color 1024 + Roughness 512), `M_Gargoyle_Default_Eyes` (256, emissive amber). Objects `SS_Gargoyle_Default_Body`, `SS_Gargoyle_Default_Eyes`.

## Design
Squat pear torso with a big low belly, huge spade hands with stubby fingers on the ground (knuckle stance), short thick legs, big round feet, a heavy domed head sunk between the shoulders (brow shelf, jowls wider than the brow, crooked downturned mouth, flat top with a teal moss cap, two tiny stubby horns), a short thick tail curl. Wings are folded bat-wing cloaks: a thick slab per side, a knuckle peak hooking up and out (right wing higher and more open), three chunky finger folds. Painted stylized plum-grey stone, pale chipped paint, amber cracks, ink mouth.

## Pipeline (all background Blender, `tools/blender/gargoyle/`)
1. `blockout_gargoyle.py`: primitives per GROUP and PART (blockout blend in `art/blender/monsters/gargoyle/explore/`).
2. `build_gargoyle.py`: unions them (voxel remesh 0.045 + smooth) into the hi mesh, decimates to 5,000 tris, one hard vertex group `SS_grp_<head|torso|arm+|arm-|leg+|leg-|wing+|wing-|tail>` per vertex (separable wing roots, shoulders, hips).
3. `bake_gargoyle.py`: smart-project UVs, hi-to-low painted bake (cavity, edge chips, strata, hue drift, moss, cracks, mouth from 3D masks), separate AO multiplied in, roughness by part.
4. `review_gargoyle.py -- blockout|final` (64 px lineup, shelf, shaded, carry, contact sheet, head compare) and `hero_gargoyle.py` (EEVEE hero_34). Renders in `docs/art/gargoyle/review/{blockout,final}/`.

## Self-check
FAMILY MATCH yes (painted, plum/teal/amber, same head-to-body language) / UNIQUE SILHOUETTE yes (wide block with a gable of two wing peaks) / 64 PX READ yes / CONFUSABLE WITH WEREWOLF OR PATCHWORK no (stone block with wing peaks, no fur, ears or sack head; Patchwork renders not compared pixel by pixel) / PUMPKIN CLEARANCE yes.

## Known weaknesses
- Topology is a decimation of a remesh, not hand-authored loops: elbows, knees and the neck-less head deform acceptably only with light weights; the rig step may want a retopo.
- Carry check pose is a bone-free rotation (arms swing up, scale 1.2): the hands reach beside the pumpkin, not under it (arm length and the fixed carry socket; head and wings block a under-grip). The pumpkin is about 1.3 studs above the wing peaks at rest.
- Stone paint is soft: edge chips and strata are subtle at 64 px and the stone reads a little matte next to the Vampire. Eyes are plain amber plates.
- Width 6.29 is 0.02 under the 6.31 contract limit (the hands set it).
- UVs are many small smart-project islands (about 100); a tidier unwrap would help the later texture work.

## Checkpoint B polish (2026-10-17)
- Stone paint rewritten: matte roughness map (stone 0.82, wing 0.86, moss 0.92, chips 0.7) and body specular 0.2; plum-grey / blue-grey stone with warm ochre top planes, cool blue-grey undersides, hard-edged carved value blocks, low frequency speckles, painted crevices.
- Edge chips now come from a baked per-vertex convexity (crisp warm pale chips), plus 12 painted chip notches (brow, cheeks, knuckles, wing edges), 4 cracks (belly, wing back, cheek, head side) each with a dark rim, amber core and soft warm halo.
- Carved forms: boxy bevelled brow shelf, knuckle blocks on the hands, three wing lobes with chunky finger ridges (scalloped trailing edge), coarser primitives with only 2 smoothing passes and smooth-by-angle shading so the large planes read chiselled. Triangle count unchanged (5,336).
- Moss cap is a four-lump clump with a lighter teal top edge; eyes use the Vampire ember values with a flat-cut (squinted) upper lid.
- Known weakness: edge chips and speckles are a little heavy on arms and wings in the EEVEE hero; hero eyes read pale under AgX.

## RIG (2026-10-17)
- **READINESS GATE: FIXED.** The accepted mesh was triangle soup (collapse decimation): no loops across any joint. `retopo_gargoyle.py` runs the hi voxel union through Quadriflow (2,912 quads), shrinkwraps it back to the hi surface, restores the SS_grp_* groups and writes `SS_Gargoyle_Mesh_Rigready.blend`; `bake_rigready.py` re-bakes the same painted look onto new UVs (`art/textures/gargoyle/rigready/`, the accepted Mesh blend and textures are untouched). Before/after: `docs/art/gargoyle/review/rig/topology_before.png`, `topology_after.png`, `look_before.png`, `look_after.png`. Softened by the retopo: wing finger folds (thin slot walls, a few flat strips) and hand knuckle/finger bumps.
- RIG FILE: `art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend` (`rig_gargoyle.py`, poses in `gargoyle_poses.py`).
- TRIANGLES: 6,160 (body 5,824 + eyes 336).
- BONES: 20 = 16 contract bones + 4 extra. 7 required sockets.
- EXTRA X_ BONES: X_Wing_L/R (wing root to knuckle elbow, rigid slab + finger folds), X_WingFold_L/R (knuckle peak). Depth 1 under UpperTorso (poses carry the wing rotation to the helper). Wings hinge low (cloak opening from its lower edge): tighter fold and half open both read as cloak, not flight.
- SKIN VALIDATION: `validate_skin.py` RESULT PASS (`review/rig/validate_skin.json`).
- CARRY CLEARANCE: real Hero Pumpkin at the carry point (radius 1.25, never moved). Carry pose fitted by `fit_carry.py`: shoulders lifted 1.1 stud and the elbow/wrist telescoped (pose translation, no scale; Roblox poses are CFrames) so both big hands cup the pumpkin lower sides: hand to surface L 0.09 / R 0.09 (throw prep L 0.09 / R 0.08); rest gap 2.16 (rule >= 0.5). Arms clear the head and face, wings stay folded behind. Throw prep keeps the same hold with a torso twist (the carry socket cannot move, so the pumpkin is not cocked back). The arm chain stretches about 1.8 studs in total in the carry, visible as stretched skin at the elbows.
- STRESS TEST: `stress_sheet.png`, `stress_sheet_side.png`, `carry_sheet.png`, `wings_sheet.png`, `zoom_sheet.png`. SHOULDER DEFORMATION CLEAN yes, HANDS DEFORM CLEANLY yes, WING ROOTS CLEAN yes, WING FOLD MOVEMENT CLEAN yes, CROUCH CLEAN yes (Stone Drop: deep squat, fists on the ground, wings half open).
- KNOWN DEFORMATION ISSUE: the legs are very short (thigh 0.85 stud, no real shin), so knee bends read as the whole leg folding; the carry-pose arms and wings intersect the head and cheeks (stone cloak, no neck); the wing finger folds are thin strips after the retopo.

## ANIMATION, first pass (2026-10-17) - THE ROOFTOP GRUMP
- Rig clips: `art/blender/monsters/gargoyle/default/SS_Gargoyle_Default_Anim.blend` (built by `tools/blender/gargoyle/build_animations.py`, poses in `gargoyle_anim_poses.py`), sampled JSON `export/SS_Gargoyle_Clips.json` (`export_clips.py`). 30 fps, in place, loops CYCLES.
- Clips (frames): Idle 0-72, Run 0-20 (Footstep 0, 10), Carry 0-72 (upper body only), CarryRun 0-20 (Footstep 0, 10), Select 0-120, Ready 0-36 (Flex 14, WingFlare 22), TopKeepers 0-60 (Nod 30), Mastery 0-72 (Rise 14, Slam 38), `SS_Gargoyle_StoneDrop_Preview` 0-66.
- **STONE DROP PREVIEW: DEV / ANIMATION PREVIEW - gameplay PROPOSED (kit matrix 3.5), not implemented.** In place (no root travel); crouch 0-8, lift 8-22, held apex 22-28, dive 28-36, held impact 36-42, recovery to 66. Markers (DropStart 2, Airborne 16, Dive 28, Impact 36, Recovery 44) are presentation cues only; no kit-matrix numbers go into `src/`. The wings half-open (never full flight wings).
- Carry: new pose `carry_fit1` from `fit_carry_anim.py` (shoulder lift plus forward reach, 28 degree hunch, NO elbow/wrist telescoping; the old `carry` needed about 1.8 studs). Remaining translation: shoulder shift about 1.2-1.3 studs (up and a little forward), 0 at elbow and wrist. Gap and face checks: `review/anim/carry_audit.md`.
- Review: `review/anim/` (strips, `carry_sheet.png`, `stretch_audit.md`, `anim_contact_sheet.png`; `tools/blender/gargoyle/anim_review.py`).
- DEFORMATION ISSUE (rig weights, not changed): vertices at the shoulders and neck are weighted to Head (about 0.6) next to arm/wing weights, so any head turn, hunch or shoulder lift shears them. Stretch max (edge ratio vs rest) is 2.3-8.2 per clip (Carry 8.2 at the shoulder/neck, wing roots 6-7 in Mastery/Ready/StoneDrop); the pre-existing stress poses already measured 3-6. Needs a weight pass before polish.

## RIG weight fix (2026-10-17)
- `tools/blender/gargoyle/fix_weights_gargoyle.py` (owner-authorised exception; mesh, bones, sockets, UVs untouched, idempotent via `weightfix_v1`). The rig-stage smoothing had leaked about 0.6 Head weight onto shoulder / collar and wing-root vertices. Now: Head falls to 0 below the jaw within a z 3.1-3.6 neck band and on low lateral and behind-skull wing-root vertices; a 1.6 stud UpperTorso <-> X_Wing ramp around each wing root; the shoulder / collar / wing-root region is smoothed (8 passes), max 4 influences.
- `validate_skin` RESULT PASS (`review/rig/validate_skin.json`); `review/rig/stress_sheet.png` re-rendered (previous in `before_weightfix/`). Poses: wing-open max edge ratio 6-10 -> 3-4 (Carry 8.2 -> 4.6).

## ANIMATION (2026-10-17, first pass + weight fix)
- Clips: Idle 0-72, Run 0-20, Carry 0-72 (upper body only), CarryRun 0-20, Select 0-120, Ready 0-36, TopKeepers 0-60, Mastery 0-72, **SS_Gargoyle_StoneDrop_Preview 0-66: DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented** (in place; markers DropStart 2, Airborne 16, Dive 28, Impact 36, Recovery 44 are presentation cues only). Source `SS_Gargoyle_Default_Anim.blend`, sampled `export/SS_Gargoyle_Clips.json`; Run/CarryRun wings folded tighter so the hands and steps read.
- Carry: `carry_fit1` (shoulder lift about 1.2 plus forward reach, no elbow/wrist telescoping), min non-hand gap 1.19 / 1.31, face hidden 0%.
- Stretch audit after the fix (max edge ratio): Carry 4.6, CarryRun 4.6, Idle 3.2, Mastery 5.0, Ready 3.8, Run 3.6, Select 3.0, StoneDrop 5.0, TopKeepers 1.7 (before: 8.2 / 4.0 / 3.5 / 6.6 / 6.1 / 3.6 / 4.2 / 7.3 / 2.3). Remaining worst edges are tiny edges at the wing's lower edge / tail (LowerTorso) in deep crouches and the armpit under the 1.2 stud shoulder lift. Close-ups (`review/anim/closeups_worst_frames.png` vs `before_weightfix/`): the smeared wing-root shear in Mastery, Ready and StoneDrop is gone; Carry shows no visible shear at the gameplay camera.
- Studio import inputs: `export/SS_Gargoyle_Default.fbx` (20 bones, 7 socket markers, 2 materials, 5,824 + 336 tris, max 4 influences, relative texture refs) plus the three PNGs; the FBX re-imports cleanly in a fresh Blender.
