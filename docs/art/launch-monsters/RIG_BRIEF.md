# Launch monster rig pass brief (Mummy, Patchwork, Scarecrow, Gargoyle, Slime)

Phase scope: rig-readiness gate, then rigged, skinned, validated and stress-tested. No animation production
(test poses only), no Studio, no uploads, no Computer Use, nothing published. Do not redesign or rebuild the monsters.

## Rules (same as SPRINT_BRIEF.md)

- Background Blender only: `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup ...`.
- Own only your monster's files: `tools/blender/<m>/`, `art/blender/monsters/<m>/`, `art/textures/<m>/`,
  `docs/art/<m>/`. Read anything else; edit nothing else.
- Git: never pull/rebase/reset/stash/checkout/amend, never `git add -A`/`.`; `git add <your paths>` then
  `git commit -F <msgfile> -- <your paths>`, push to origin integration/full-production, retry lock errors. Commit and push
  after the readiness gate fix (if any) and when the rig is validated.
- **Input** `art/blender/monsters/<m>/default/SS_<M>_Mesh.blend` is read-only (accepted art). **Output**
  `art/blender/monsters/<m>/default/SS_<M>_Default.blend`.

## Reference pipeline

`docs/art/vampire/vampire-production.md` §M3, `tools/blender/vampire/rig_vampire.py` (region/island-authored weights
smoothed over adjacency, max 4 influences, mesh-joint vs bone-joint handling, sockets), `vampire_poses.py`,
`polish_review.py carry`, `carry_clearance.py`, `tools/blender/validate_skin.py`, and the contract skeleton in
`art/blender/rig/SS_Rig_Reference.blend` + `docs/art/rig-contract.md`. Use the contract's exact bone names (the 16
contract bones) and the 7 required sockets; add `X_` bones only where something must move on its own (depth 1, every leaf
bone carries geometry so the importer cannot prune it). Adapt bone placement to each body; do not copy the Vampire's.

## Readiness gate (before any weights)

Inspect shoulders, elbows, wrists, hips, knees, neck and every accessory root: edge loops across each joint, no
non-manifold or interior faces at joints, no fused parts that must move independently. Fix only what deformation needs,
keeping the silhouette, proportions, UVs/materials and about the same triangle budget. If geometry changes, re-bake or
transfer the textures so the look is unchanged (compare before/after renders). Write the gate result
(PASS / FIXED: what) into the production log.

## Weights

No raw automatic weights. Author or correct by region; check shoulder collapse, elbow candy-wrapper, wrist twist,
hip/knee collapse, neck pinch, head detachment, accessory drift, and carry-pose distortion.

## Stress renders (`docs/art/<m>/review/rig/`)

1 neutral, 2 arms wide, 3 arms forward, 4 extreme elbow bend, 5 extreme knee bend, 6 head turn, 7 body twist,
8 pumpkin Carry (REAL skinned pose: the Hero Pumpkin from `art/blender/objective/SPK_HeroPumpkin_v2.blend` at the
universal carry socket, arms/hands supporting it, gap printed, front + 3/4-back-high), 9 throw-prep, 10 the
monster-specific extreme. Tile them into `stress_sheet.png` and `carry_sheet.png`. Run `validate_skin.py` and save its
report as `docs/art/<m>/review/rig/validate_skin.json`. A failing validator means the rig is not done.

## Production log (`docs/art/<m>/<m>-production.md`, add a short RIG section)

RIG FILE / TRIANGLES / BONES / EXTRA X_ BONES / SKIN VALIDATION / CARRY CLEARANCE / STRESS TEST / KNOWN DEFORMATION ISSUE.
