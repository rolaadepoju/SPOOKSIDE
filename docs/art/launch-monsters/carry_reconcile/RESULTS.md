# Carry regression: OLD vs CANDIDATE pumpkin placement (all ten monsters)

Hero Pumpkin v2 at TRUE size (origin = ball centre, never scaled), identity orientation. Placements in Blender (x, y, z):
OLD runtime (0, 0, 7.9124) = HRP (0,4.72,0); CANDIDATE (0, -1.5, 8.6924) = HRP (0,5.5,-1.5). Blender y = Roblox z (monsters face -Y,
which the pose modules also assume with CARRY = (0,-1.5,8.69)); the brief's `-z` would put the pumpkin behind the monster, so it was not used.
Cameras (ortho 16): front-high = in front, 20 deg elevation, target (0,0,5.6); 3/4-back-high = behind-right (az 135), 25 deg.

Poses (the REAL carry, not a refit): shipped five = `SS_<M>_Carry` action of `SS_<M>_Default_Anim.blend`, frames 0 and 36, worst of the two.
New five = `POSES["carry"]` from `tools/blender/<m>/<m>_poses.py` applied to `SS_<M>_Default.blend`. Only ONE carry version exists for each; none
is a no-translation variant for Gargoyle and Patchwork (both use `__shift__` bone translation/telescoping); Mummy, Scarecrow (IK) use none; Slime
uses its reach solver (stretchy goo by design). The poses are identical at both placements: only the pumpkin moves.

Metrics: gap = exact mesh-to-mesh min distance pumpkin to every non-hand/forearm vertex (hand+LowerArm weights > 0.5 excluded; includes head,
hat, hair, torso, upper arms); head/torso listed separately; sphere-0.5 = (nearest non-hand/forearm vertex to centre - 1.25) - 0.5 (contract, must be >= 0;
informational, not a PASS criterion); hands = hand verts to pumpkin surface L/R; vis F/B = pumpkin silhouette visible %; face hidden = % of the face
(eyes) object hidden BY THE PUMPKIN from front-high. Stretch = max edge ratio, only edges with both verts weighted to UpperArm/LowerArm (>0.15), vs
rest (sanity: 1.0000 at rest for all ten).
PASS = gap >= 0.15, face hidden <= 10%, vis >= 80% both cameras, stretch <= 1.5, both hands <= 1.5 from the surface.

| Monster | OLD | CANDIDATE | OLD key numbers | CANDIDATE key numbers | Failing criterion (OLD / CANDIDATE) |
|---|---|---|---|---|---|
| Werewolf | FAIL | FAIL | gap 1.30 (head 1.35, torso 1.30), sphere-0.5 0.83, hands 0.03/0.02, stretch 4.15 (p99.5 2.29), vis F/B 100/100%, face hidden 0% | gap 2.39 (head 2.39, torso 2.41), sphere-0.5 2.03, hands 0.52/0.52, stretch 4.15 (p99.5 2.29), vis F/B 100/100%, face hidden 0% | stretch<=1.5 / stretch<=1.5 |
| Witch | FAIL | FAIL | gap 0.37 (head 0.37, torso 2.94), sphere-0.5 0.07, hands 3.50/2.41, stretch 5.64 (p99.5 3.86), vis F/B 100/100%, face hidden 0% | gap 1.70 (head 1.70, torso 3.70), sphere-0.5 1.38, hands 4.27/2.99, stretch 5.64 (p99.5 3.86), vis F/B 100/100%, face hidden 0% | stretch<=1.5,hands<=1.5 / stretch<=1.5,hands<=1.5 |
| Ghost | FAIL | FAIL | gap 0.58 (head 0.58, torso 1.55), sphere-0.5 0.00, hands n/a/1.64, stretch 2.18 (p99.5 2.06), vis F/B 100/100%, face hidden 0% | gap 1.44 (head 1.44, torso 2.23), sphere-0.5 1.06, hands n/a/2.03, stretch 2.18 (p99.5 2.06), vis F/B 100/100%, face hidden 0% | stretch<=1.5,hands<=1.5 / stretch<=1.5,hands<=1.5 |
| Skeleton | FAIL | FAIL | gap 0.70 (head 0.70, torso 2.24), sphere-0.5 0.23, hands 4.03/0.87, stretch 1.00 (p99.5 1.00), vis F/B 100/100%, face hidden 0% | gap 1.48 (head 1.48, torso 3.14), sphere-0.5 1.01, hands 4.71/1.47, stretch 1.00 (p99.5 1.00), vis F/B 100/100%, face hidden 0% | hands<=1.5 / hands<=1.5 |
| Vampire | FAIL | FAIL | gap 0.00 (head 0.00, torso 2.66), sphere-0.5 -0.70, hands 2.49/2.70, stretch 3.79 (p99.5 2.65), vis F/B 100/100%, face hidden 0% | gap 0.94 (head 0.94, torso 3.58), sphere-0.5 0.66, hands 3.12/3.23, stretch 3.79 (p99.5 2.65), vis F/B 100/100%, face hidden 0% | gap>=0.15,stretch<=1.5,hands<=1.5 / stretch<=1.5,hands<=1.5 |
| Mummy | FAIL | FAIL | gap 0.28 (head 0.28, torso 2.61), sphere-0.5 -0.23, hands 2.08/2.27, stretch 3.28 (p99.5 2.77), vis F/B 100/100%, face hidden 0% | gap 1.09 (head 1.09, torso 3.46), sphere-0.5 0.68, hands 2.60/2.90, stretch 3.28 (p99.5 2.77), vis F/B 100/100%, face hidden 0% | stretch<=1.5,hands<=1.5 / stretch<=1.5,hands<=1.5 |
| Patchwork | FAIL | PASS | gap 0.18 (head 0.18, torso 2.93), sphere-0.5 -0.18, hands 0.00/0.02, stretch 1.17 (p99.5 1.14), vis F/B 79/96%, face hidden 0% | gap 1.48 (head 1.48, torso 3.76), sphere-0.5 1.13, hands 0.01/0.01, stretch 1.17 (p99.5 1.14), vis F/B 100/97%, face hidden 0% | vis>=80% / - |
| Scarecrow | FAIL | FAIL | gap 0.00 (head 0.00, torso 1.79), sphere-0.5 -0.60, hands 0.00/0.04, stretch 1.83 (p99.5 1.63), vis F/B 96/100%, face hidden 0% | gap 0.79 (head 0.79, torso 2.64), sphere-0.5 0.35, hands 0.01/0.08, stretch 1.83 (p99.5 1.63), vis F/B 100/100%, face hidden 0% | gap>=0.15,stretch<=1.5 / stretch<=1.5 |
| Gargoyle | FAIL | FAIL | gap 0.61 (head 1.19, torso 0.61), sphere-0.5 0.42, hands 0.01/0.00, stretch 5.85 (p99.5 4.42), vis F/B 94/96%, face hidden 0% | gap 1.96 (head 2.09, torso 1.96), sphere-0.5 1.69, hands 0.00/0.02, stretch 5.85 (p99.5 4.42), vis F/B 100/100%, face hidden 0% | stretch<=1.5 / stretch<=1.5 |
| Slime | FAIL | FAIL | gap 0.07 (head 0.07, torso 2.79), sphere-0.5 -0.30, hands 0.02/0.00, stretch 15.50 (p99.5 10.21), vis F/B 91/100%, face hidden 0% | gap 1.06 (head 1.06, torso 3.36), sphere-0.5 0.77, hands 0.02/0.03, stretch 15.50 (p99.5 10.21), vis F/B 100/98%, face hidden 0% | gap>=0.15,stretch<=1.5 / stretch<=1.5 |

## Reading the table
- Stretch is a property of the pose, not the placement (same OLD/CANDIDATE), and fails for 9/10 because the metric catches armpit skinning of
  raised arms (the same caveat as `carry_offsets/RESULTS.md`; only Skeleton, with rigid bones, is 1.00 and Patchwork 1.17 passes). It never decides placement.
- Shipped five: the existing `SS_<M>_Carry` actions do NOT hold the pumpkin with the hands at either point (hands 0.5 to 4.7 from its surface; Werewolf 0.03 at OLD, 0.52 at
  CANDIDATE). They are arms-up/out poses with the pumpkin floating over the head, so "hands within 1.5" fails for Witch, Ghost (one arm only: the left arm has no
  real weights), Skeleton and Vampire at both placements. The CANDIDATE point is further from the hands for Werewolf/Witch/Skeleton/Vampire/Ghost.
- Head gaps: Vampire OLD 0.00 (touching/clipping, sphere rule -0.70) -> CANDIDATE 0.94. Scarecrow OLD 0.00 (hat, sphere -0.60) -> CANDIDATE 0.79.
  Every other monster's head/body gap improves at CANDIDATE (gap 0.94 to 2.39 vs 0.00 to 1.30), and no CANDIDATE gap or visibility criterion fails.
- CANDIDATE failures are only stretch (pose, 9 monsters) and hands > 1.5 (Witch, Ghost, Skeleton, Vampire: the authored carry poses were not fitted to the pumpkin).
  Only Patchwork passes everything at CANDIDATE (and fails OLD on front vis 79%).
- Face hidden by the pumpkin is 0% for all, at both placements (front-high 20 deg).

Sheets: `<monster>_carry_reconcile.png` (columns OLD / CANDIDATE, rows front-high / 3/4-back-high; the worst of the sampled frames is shown, numbers printed),
`lineup_candidate_back34_high.png`. Tools: `tools/blender/launch_monsters/carry_reconcile/` (`run_reconcile.py`, `lineup.py`, `summarize.mjs`). No .blend was saved.
