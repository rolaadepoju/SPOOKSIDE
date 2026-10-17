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

Scripts (`tools/blender/slime/`): `rigready_slime.py` (gate fix) -> `rig_slime.py` (X_ bones, region weights, sockets, saves the rig) ; `slime_rig_data.py` (mesh joints, arm chains), `slime_poses.py` (stress poses), `rig_review.py` (stress / carry sheets), `rig_compare.py` (rest before/after), `weight_view.py` (weight debug render).

- **READINESS GATE: FIXED.** The accepted mesh could not carry. (1) The two nub arms are fused to the body (the raised one sticks out of the flank, the hanging one lies along the flank and rests on the puddle) and are only ~1.5 studs long, while the carry socket is 5+ studs above the shoulders. (2) Raising the hanging nub tears long fins out of the flank wall (tried: tight and wide falloffs, all gave drapes). Fix, written to `SS_Slime_Mesh_Rigready.blend` (the accepted Mesh blend is untouched, UVs and textures unchanged, no re-bake needed): the left (raised) nub region is flat-subdivided once (twice the loops along/around it, new vertices on the old faces, so the surface and UVs are identical); the right arm becomes a **reserve arm**, a closed goo tube plus mitt (the left nub's taper, UVs on the flat goo teal) tucked inside the torso (every vertex inside the body shell, 0.40 stud clearance to the skin, hidden at rest) that the pose pulls out through the flank: a pulled-goo extension compressed inside the body at rest. The hanging right nub stays as a goo lump (rest look unchanged: `review/rig/rest_before_after.png`, top row Mesh, bottom row Rigready/Default).
- **ARM SOLUTION.** Left arm = real skinned chain (UpperArm / LowerArm / Hand) along the nub axis with a soft goo-shoulder falloff (0.6 stud) and an axial weight ramp, so a raised arm stays a stretched tube. Right arm = the reserve arm island, weighted purely along its own chain. Arm extension is bone TRANSLATION along the arm (Roblox poses are full CFrames; no bone scale is used), pivots are the mesh joints (the contract bone heads are frozen at the R15 positions, as for the Vampire).
- **RIG FILE:** `art/blender/monsters/slime/default/SS_Slime_Default.blend` (Body + Eyes, armature `SS_Slime_Default_Rig`, 7 sockets).
- **TRIANGLES:** body 6,742 (5,696 before: +876 for the left-nub loops and the reserve tube) + eyes 576 = 7,318 (validator budget 8,000, hypothesis).
- **BONES:** 22 = the 16 contract bones + 6 `X_` bones.
- **EXTRA X_ BONES:** `X_Curl` (Head), `X_Drip_Lip` (Head), `X_Drip_Hand` (LeftHand), `X_Drip_Hip` (LowerTorso), `X_Goo_Belly`, `X_Goo_Back` (UpperTorso; squash/stretch helpers that bulge/pinch the belly and back by translation). Every X_ bone and every leaf contract bone carries weighted geometry. Legs live in the puddle/lower mass (UpperLeg / LowerLeg / Foot weights split left/right over the puddle, extra smoothing below z 1.3) and drive the slide.
- **SKIN VALIDATION:** `review/rig/validate_skin.json`. All rig checks pass (armature, contract bone names/positions, weights max 4 influences and normalized, sockets, normals, materials 2, carry clearance 1.86 at rest). RESULT is FAIL only because of two BOUNDS checks that the ACCEPTED mesh already failed and that are deliberate in the art (puddle skirt width 7.75 vs 6.31, front reach 1.81 vs 1.76); not changed because the rig pass must not redesign the silhouette (needs an owner decision: tighten the puddle lobes, or waive the bounds rule for the Slime).
- **CARRY CLEARANCE:** rest gap 1.86 (rule >= 0.5). Carry pose: real skinned arms, both mitts cup the Hero Pumpkin v2 at the universal carry socket, gap 0.00 (contact, printed on `review/rig/carry_sheet.png`, front + 3/4 + 3/4-back-high + side).
- **STRESS TEST:** `review/rig/stress_sheet.png` (neutral, arms wide, arms forward, extreme elbow bend, extreme knee bend, head turn, body twist, pumpkin Carry, throw-prep, Sludge Slide, plus squash and stretch). Special validation: ARMS CAN RAISE yes, NO VISIBLE BODY GAP yes, SQUASH WORKS yes, STRETCH WORKS yes, CARRY WORKS yes, SLUDGE-SLIDE SHAPE WORKS yes.
- **KNOWN DEFORMATION ISSUE:** the raised left arm drags a thin goo web (a soft ridge) along its back edge where the nub is fused to the flank; it reads as pulled goo but is a visible fold. The right arm only exists as the pulled-out reserve arm (the hanging right lump never raises), so an idle right-arm gesture shows the tube emerging from the flank; a clean fix would be a rebuilt, free-standing right nub (art change). Head turn above ~40 degrees crumples the neck; keep it under 40.
