# Slime "The Drippy Menace" (Gloop Gobbet): mesh stage log

Status: mesh + UVs + painted bake done (final polish pass: melting-pear body, teardrop drips, glossy goo paint) (no rig, no animation). Source: `art/blender/monsters/slime/default/SS_Slime_Mesh.blend`.
Textures: `art/textures/slime/default/SS_Slime_Default_{Color 1024, Roughness 512, Eyes 256}.png`.
Renders: `docs/art/slime/review/final/` (contact_sheet, hero_34, shelf, 64 px, carry, head_compare); blockout in `review/blockout/`.

## Numbers
- Height 6.91 studs, width 7.75 (x -3.85..3.89; over the 6.31 contract on purpose: the puddle skirt is about 1.3x the body width), front y -1.81, back +2.67. Upper mass about 50% of height.
- Triangles: body 5,696 (quadriflow, about 2,850 even quads) + eyes 576 = 6,272 (budget 4,500-6,500).
- Materials: `M_Slime_Default_Body` (Color + Roughness), `M_Slime_Default_Eyes` (emissive amber). Objects `SS_Slime_Default_Body`, `SS_Slime_Default_Eyes`.
- Face attribute `part` on the body: 0 puddle, 1 torso, 2 head (for the later rig/weights).
- Carry: socket unchanged (`rv.CARRY`); nearest vertex 3.11 from it, gap 1.86 (rule >= 0.5). Review-only thick tapered goo tendrils cup the pumpkin in `carry_*.png` (not part of the mesh); the shipped mesh has the arms fused to the body.

## Design
One continuous leaning teardrop, tallest on the viewer's left, right shoulder sagging into a wide puddle skirt (no waist crease); open soft-serve Curl; two thick nub arms (right raised with a drip, left low); four big drips; two puddle lobes. Carved face: big + small amber eyes, big crooked grin with an amber glint, one embedded plum button. Opaque painted goo: deep dark teal core where thick, saturated aqua where thin (thickness proxy baked from geometry), lighter rim band on side-facing edges, plum moonlit undersides, 2 crisp vinyl highlight streaks, a faint amber bounce under the eyes, the button under a soft haze. Roughness 0.2.

## Pipeline (tools/blender/slime/)
`slime_shape.py` (shape, face, masks) -> `blockout_slime_d.py` (flat blockout) -> `bake_slime.py` (voxel hi-res 88k tris, quadriflow low, UV smart project, painted emission bake selected-to-active, separate AO) -> `review_slime.py -- final|blockout`, `review_slime_extra.py` (head compare, EEVEE hero).

## Known weaknesses
- Body is still a bell/pear; the walls are only gently bulged. Puddle lobes read as separate pads.
- Width 7.75 exceeds the 6.31 contract (puddle); the gameplay footprint is the body, about 5.
- Amber bounce under the eyes and the button haze are subtle; the button is faint at hero distance.
- Arms are fused to the torso, so a later rig needs weight painting (or a split) to raise them.
- Roughness map is flat 0.2; mouth edge slightly stair-stepped.

## RIG (launch monster rig pass)

Scripts (`tools/blender/slime/`): `rigready_slime.py` (gate fix + contract bounds fit) -> `rig_slime.py` (X_ bones, region weights, sockets, saves the rig); `slime_rig_data.py` (mesh joints, arm chains), `slime_poses.py` (stress poses), `rig_review.py` (stress / carry sheets), `rig_compare.py` (rest before/after + 64 px silhouette), `weight_view.py` (weight debug render).

- **READINESS GATE: FIXED** (all in `SS_Slime_Mesh_Rigready.blend`; the accepted Mesh blend is untouched; UVs and textures unchanged, no re-bake). (1) The nub arms are fused to the body and only ~1.5 studs long, while the carry socket is 5+ studs above the shoulders; raising the hanging right nub tears fins out of the flank. The left (raised) nub region is flat-subdivided once (twice the loops, identical surface); the right arm is a **reserve arm**, a closed goo tube plus mitt tucked inside the torso (every vertex inside the body shell, 0.40 stud clearance, hidden at rest) that the pose pulls out through the flank. The hanging right nub stays a lump. (2) Contract bounds: the puddle skirt and its 5 lobes are scaled toward the body (X 0.78, Y 0.955, only below z 1.3), the hip lump and lip drip are pulled in 0.22 stud and the Curl tip 0.3. Width 7.75 -> 6.14 (limit 6.31), front reach -1.81 -> -1.71 (limit -1.76); lobes, asymmetry and the puddle read are kept (`review/rig/rest_before_after.png`, `rest_silhouette_64px_x4.png`, top/left = Mesh, bottom/right = Rigready).
- **ARM SOLUTION.** Left arm = real skinned chain (UpperArm / LowerArm / Hand) along the nub with a wide, rounded goo-shoulder falloff (1.0 stud at the root, tightening to 0.25 at the mitt) and an axial weight ramp, so the stretched skin stays tube/rib-like. Right arm = the reserve island weighted purely along its own chain (no skin is dragged out of the flank, so no fin). Arm extension is bone TRANSLATION along the arm (Roblox poses are full CFrames; no bone scale), pivots are the mesh joints (the contract bone heads are frozen at the R15 positions, as for the Vampire). The hand drip and the lip drip hang from UpperTorso (they used to ride the hand/head and stretched into thin shards).
- **RIG FILE:** `art/blender/monsters/slime/default/SS_Slime_Default.blend` (Body + Eyes, armature `SS_Slime_Default_Rig`, 7 sockets).
- **TRIANGLES:** body 6,448 + eyes 576 = 7,024 total (accepted mesh 6,272; was 7,318 in the first rig pass; validator budget 8,000). The extra 752 are the left-nub loops and the reserve tube.
- **BONES:** 22 = the 16 contract bones + 6 `X_` bones.
- **EXTRA X_ BONES:** `X_Curl` (Head), `X_Drip_Lip`, `X_Drip_Hand` (UpperTorso), `X_Drip_Hip` (LowerTorso), `X_Goo_Belly`, `X_Goo_Back` (UpperTorso; squash/stretch helpers that bulge/pinch the belly and back by translation). Every X_ bone and every leaf contract bone carries weighted geometry. Legs live in the puddle/lower mass (UpperLeg / LowerLeg / Foot split left/right, extra smoothing below z 1.3) and drive the slide. The head blend is spread over z 2.4-4.3 (UpperTorso -> Head).
- **SKIN VALIDATION:** `review/rig/validate_skin.json`: RESULT PASS (0 FAIL, 0 WARN): armature, contract bones/positions, weights (max 4 influences, normalized), sockets, normals, 2 materials, bounds, carry clearance.
- **CARRY CLEARANCE:** rest gap 1.86 (rule >= 0.5). Carry pose: real skinned arms, both mitts cup the Hero Pumpkin v2 at the universal carry socket, gap 0.00 (contact; `review/rig/carry_sheet.png`, front + 3/4 + 3/4-back-high + side).
- **STRESS TEST:** `review/rig/stress_sheet.png` (neutral, arms wide, arms forward, extreme elbow bend, extreme knee bend, head turn, body twist, pumpkin Carry, throw-prep, Sludge Slide, squash, stretch). ARMS CAN RAISE yes, NO VISIBLE BODY GAP yes, SQUASH WORKS yes, STRETCH WORKS yes, CARRY WORKS yes, SLUDGE-SLIDE SHAPE WORKS yes.
- **KNOWN DEFORMATION ISSUE:** the raised left arm drags a broad rounded goo rib along its back (no thin flat sheet, but it is a visible fold). The right arm only exists as the pulled-out reserve arm (the hanging right lump never raises): an idle right-arm gesture shows a tube emerging from the flank. Head turn is validated to 36 degrees (12 UpperTorso + 24 Head), not beyond (the real need is about 35).

## ANIMATION (launch monster animation brief, phase A, first pass plus correction)

Tools: `tools/blender/slime/slime_anim_poses.py` (key poses), `build_animations.py` (-> `SS_Slime_Default_Anim.blend`, a copy; the rig blend is untouched), `export_clips.py` (-> `export/SS_Slime_Clips.json`), `export_slime.py` (-> `export/SS_Slime_Default.fbx` + the three PNGs), `review_anim.py` (strips, carry gap, stretch audit, worst-frame close-ups). Review: `docs/art/slime/review/anim/` (`strip_<clip>.png`, `anim_contact_sheet.png`, `carry_sheet.png`, `worst_frames*.png`, `stretch_audit.md`, `anim_metrics.json`).

Clips (30 fps, in place, CYCLES loops; the head, curl and drips run on lagged tracks for follow-through): Idle 0-72; Run 0-16 (the squash IS the contact: Footstep f0, f8; stretch between, weight shifts side to side, leg bones slide the puddle lobes); Carry 0-72 (upper body only); CarryRun 0-16 (Footstep f0, f8); Select 0-120 and the others are authored for the front camera; Ready 0-40 (Gloop 12); TopKeepers 0-60 (DripSplat 30); Mastery 0-78 (Gloop 22, DripSplat 46).

**DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented.** `SS_Slime_SludgeSlide_Preview` 0-38, in place (no root travel): SlideStart f0, Slide f3, Recovery f18. Proposed timing only (0 s windup, 0.5 s slide = 15 frames, 0.3 s wobble = 9 frames); no kit-matrix number is written into `src/`. It proves squash, a directional forward stretch into a low puddle-leading smear and a wobbling recovery, and does not read as the Ghost's Phase Glide (low, heavy, ground-smeared).

Metrics (`review/anim/stretch_audit.md`): carry gap (non-hand, true-size Hero Pumpkin v2) min 0.73 Carry / 0.78 CarryRun (>= 0.5), hands touch the pumpkin, face visible. Raw max edge ratio flags > 1.5 on every moving clip (raised-arm skinning and the translation-driven belly/back goo); the visible verdict from close-ups of the worst frame is in the correction notes: the Carry/CarryRun raised left arm still drags a broad rounded goo rib behind it (known, no thin sheet from the gameplay camera); Ready/Mastery arms were shortened (lower reach, taller torso) and show no sheets; Run f3 and Slide f8 show only small shards at the leading puddle edge.

Export: `export/SS_Slime_Default.fbx` plus `SS_Slime_Default_{Color,Roughness,Eyes}.png` (relative textures). Run `export_slime.py` with an ABSOLUTE out_dir (a relative one wrote the FBX without texture references). `roundtrip_slime.py` (fresh background Blender, same check as Patchwork): 22 bones, 8 meshes' worth of `_Att` socket markers (7 sockets), Body + Eyes with UVs, both materials, all 3 textures resolved, no contract bone missing. `validate_skin.py` on the source blend: RESULT PASS.
