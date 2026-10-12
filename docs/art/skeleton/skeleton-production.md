# Skeleton production: "The Rattle Bruiser"

**Branch:** `art/skeleton-production`. **Quality bar:** the production-ready Werewolf, Witch and Ghost.
**Winner:** Round 2b D "Maw Bruiser" (`skeleton-silhouette.md`).

| Pass | Status | Evidence |
|---|---|---|
| Silhouette Rounds 1–2 | DONE: D Maw Bruiser | `skeleton-silhouette.md`, `art/renders/skeleton/s2b_*` |
| Rig-fit blockout | DONE | below; `rigfit_poses.png`, `rigfit_xray.png` |
| Face rig and expressions | next | |
| Production builder, material, deformation, clips, export | to do | |

## Rig-fit blockout (2026-10-12)

- **Script:** `tools/blender/skeleton/skeleton_rigfit.py` (shapes from `skeleton_round2.py`).
- **Blend:** `art/blender/monsters/skeleton/explore/SS_Skeleton_RigFit_Blockout.blend`
- **Renders:** `art/renders/skeleton/rigfit_poses.png` (rest, idle, run, carry, throw, Rattle brace, hit, ragdoll, extreme ragdoll, get-up, carry wobble; pumpkin at the carry point) and `rigfit_xray.png` (R15 in red, front and side).

**Rig:** the frozen R15 template plus `X_Jaw` (depth 2) under Head, hinged behind the jaw. The jaw is the signature, the main expression piece, and the piece that pops loose in Rattle Apart.

**Fit:** D is rebuilt around the R15 rest skeleton. Every chunk is centred on its own bone and every joint gap sits on a bone joint, so each chunk is **rigidly weighted to one bone**: nothing stretches, and the gaps open and close with the joints.
- Skull → Head; jaw → X_Jaw; barrel and shoulder caps → UpperTorso; pelvis and waist vertebra → LowerTorso.
- Upper arm, forearm, fist → the arm bones; femur, shin, boot → the leg bones.
- The oversized fists hang below the hand bones near knee height even at rest; the knuckle-walking stance is the idle **pose** (torso pitched forward, knees bent, long arms forward).
- 16 parts, 12,780 triangles at blockout density (the production builder lowers it).

| Check | Result |
|---|---|
| R15 hidden | **PASS**: the barrel covers UpperTorso, the skull covers Head; the R15 limb boxes are wider than the bones but invisible and non-colliding (hits are server distance checks around HRP) |
| Humanoid read | **PASS**: no avatar shoulders, elbows or knees; joints are bold gaps between chunky bones |
| Ragdoll | **PASS**: ragdoll and an extreme ragdoll (torso and head at limits, arms overhead, legs split) stay a readable skull, jaw, barrel and fists; no explosion, no beige pile |
| Rattle Apart prep | Rigid chunks per bone, so the collapse can separate and re-snap them cleanly; the brace pose tucks the fists in front of the skull |
| Carry clearance (gap = distance − 1.75) | rest 1.09, idle 1.11, run 1.24, carry 0.69, throw 1.25, brace 1.28, hit 1.43, ragdoll 1.03, extreme ragdoll 0.49, get-up 1.49, carry wobble 0.69: **PASS** in every pose |
| Carry read | The big right fist rises beside the skull toward the pumpkin; the face and jaw stay visible |
