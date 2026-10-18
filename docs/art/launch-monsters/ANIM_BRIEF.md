# Launch monster animation brief (Mummy, Patchwork, Scarecrow, Gargoyle, Slime)

Phase A (this brief): author the clips in background Blender, review sheets, export the sampled clip JSON. No uploads, no
Studio, no runtime wiring (those are phase B, after the owner settles the upload path and the ability question).

## Rules

- Background Blender only (`"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup ...`).
  No GUI, no Computer Use, no Studio, no uploads.
- Own only your monster's paths: `tools/blender/<m>/`, `art/blender/monsters/<m>/default/` (the NEW
  `SS_<M>_Default_Anim.blend` and the `export/` folder only; never re-save `SS_<M>_Default.blend` or the Mesh blends),
  `docs/art/<m>/`. Git as before: `git add <your paths>` + `git commit -F <msgfile> -- <paths>`, push, never
  pull/rebase/reset/stash, retry lock errors. Trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- Do not change the mesh, the weights, the bones or the sockets. If a clip exposes a real deformation problem, report it.

## Reference pipeline (the Vampire, read it first)

`docs/art/vampire/vampire-production.md` §M4 and the runtime sections. Tools: `tools/blender/vampire/build_animations.py`
(30 fps, `SS_<M>_<Clip>` actions, loops wrapped with CYCLES, in place: the root is server-driven, markers),
`vampire_poses.py` (poses as deltas from rest, mesh-joint pivots), `export_clips.py` (-> `export/SS_<M>_Clips.json`, the
format `tools/roblox/build-vampire-clips.mjs` reads), `leg_stretch.py` (a stretch audit). Look at how
`src/client/Presentation/Monsters/Vampire.luau` names and uses the clips (CLIP_IDS) so the set matches what the runtime
plays (Idle, Run, Carry (upper body only), CarryRun, the ability clip(s) with markers, Select, Ready, TopKeepers, Mastery).

## Clip set per monster

Idle (loop), Run (loop, `Footstep` markers), Carry (loop, upper body only: legs/hips/root unkeyed), CarryRun (loop),
the ability clip(s) with gameplay-aligned markers, Select (Monster Select presentation loop), Ready (once), TopKeepers
(loop) and Mastery (once). Carry poses aim at the canonical pumpkin centre: HumanoidRootPart (0, 5.5, -1.5), Blender
(0, -1.5, 8.69). Never move it; per-monster offsets stay empty. Verify the carry gap (>= 0.5 non-hand, no clip, face
visible) on every Carry/CarryRun frame, using the true-size Hero Pumpkin as in `docs/art/launch-monsters/carry_reconcile/`.

## Quality bar

No default Roblox feel, no copied humanoid run, no filler. Strong readable silhouettes from the 3/4-back-high gameplay
camera, asymmetry, anticipation, weight, follow-through and personality (see your monster section in the task prompt and
`docs/design/LAUNCH_ROSTER_KIT_MATRIX.md` §3 and §6). Ability timing comes from the canonical spec (the kit matrix §3 PROPOSED
numbers, or `src/shared/Catalog/AttackCatalog.luau` where the attack exists): the animation supports the gameplay timing,
it never defines it.

## Review output (`docs/art/<m>/review/anim/`)

Per clip, a key-pose strip (6-10 frames from the gameplay camera plus one side view) with frame numbers; a carry sheet with
the gap printed; a stretch audit table (max edge ratio per clip vs rest, flag > 1.5); `anim_contact_sheet.png` tiling the
strips. Then export `art/blender/monsters/<m>/default/export/SS_<M>_Clips.json`. Commit and push after the first pass and
after the correction. Stop after the first pass and report to the lead (one correction round follows).
