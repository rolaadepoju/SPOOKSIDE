# Ghost production: "The Taffy Phantom"

**Branch:** `art/ghost-production`. **Quality bar:** the production-ready Werewolf and Witch.

| Pass | Status | Doc / evidence |
|---|---|---|
| Silhouette Rounds 1–2 | DONE: R2H "Pull Hook" | `ghost-silhouette.md`, `art/renders/ghost/g2c_*` |
| Rig-fit blockout | DONE | below; `rigfit_poses.png`, `rigfit_xray.png` |
| Face rig, material, Phase look | NEXT | — |
| Deformation, animation, export, Studio | not started | — |

## Rig-fit blockout (2026-10-11)

- **Script:** `tools/blender/ghost/ghost_rigfit.py` (builds on `ghost_round2.py` and the Witch rig-fit helpers).
- **Blend:** `art/blender/monsters/ghost/explore/SS_Ghost_RigFit_Blockout.blend`
- **Renders:**
  - `art/renders/ghost/rigfit_poses.png`: rest, idle, locomotion, carry, throw / Phase anticipation, Phase glide, hit, ragdoll, get-up; pumpkin at the carry point.
  - `rigfit_xray.png`: R15 parts in red, front and side.

**Rig:** the frozen R15 template plus `X_Tail_01..03` (depth 3) along the curl, parented to LowerTorso. The tail's late reaction is presentation, driven through `X_Tail_*`.

**Weights (legless):**

| Region | Weights |
|---|---|
| Head mass | UpperTorso, with up to 65% Head toward the crown so the face can track |
| Wrapper waist | Blends UpperTorso → LowerTorso |
| Tail | Rides LowerTorso, then the X_Tail chain |
| Thief arm | Rope follows its sweep parameter (torso → upper arm → lower arm → hand); mitt and fingers rigid on RightHand |
| Nub | Left upper arm |

The body never follows the legs. Small keep-alive weights stop the 3D Importer pruning unweighted bones (the Witch lesson):
- the legs: 2–4% on the tail root;
- Head;
- the hidden left forearm and hand: 4–6% on the nub tip.

**Fixed during the pass:** the mitt and fingers inherited shoulder weights, because their own small sweeps restart the sweep parameter. That made spikes in every pose. They're now tagged (piece 21) and rigid on the hand.

| Check | Result |
|---|---|
| Legless read | **PASS**: the lower body is the tail; no feet or shins show |
| R15 coverage | **PASS** for the colliding parts: HRP, both torsos and Head are inside the head mass and waist. The R15 legs sit outside the tail in X-ray; they're invisible and don't collide at runtime, and hits are server distance checks around HRP. |
| Humanoid read | **PASS**: the shoulders are buried in the head mass, and the nub and long arm read as taffy, not limbs |
| Thief arm | **PASS**: it hangs long and hooks open; the front reach at rest is inside −1.76 |
| Carry | **PASS**: the thief hand rises beside the head (not across the face); the face and pumpkin stay visible |
| Carry clearance (gap = distance − 1.75) | Rest 1.02, idle 1.02, locomotion 1.00, carry 1.06, throw 0.98, throw + 15° tail-forward wobble 0.98, Phase anticipation 1.27, Phase glide 1.20, hit 1.45, ragdoll 1.27, get-up 1.19. The nearest geometry is the crown; the Ghost has no hat, so it has comfortable margins. |
| Triangles | 11,350 at blockout density, over the 8,000 budget. The production build lowers the density, as the Witch did. |

**Note:** from the front-right 3/4 the curl hides behind the body; it reads from the front, side, back and the other 3/4 (the Round 2 silhouettes). Presentation tail motion (sway) also exposes it in motion.
