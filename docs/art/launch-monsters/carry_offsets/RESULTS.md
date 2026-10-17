# Per-monster carry offsets: measured results

Runtime pumpkin centre = Blender (0, 0, 7.91 - d); radius 1.25 sphere for gaps; Hero Pumpkin v2 shown. Cameras: front-high
(0,-48,30) and 3/4-back-high (-38,42,28), ortho. Tools: `tools/blender/launch_monsters/carry_offsets/` (`run_carry.py`).
Sheets (cols = d, rows = front-high / 3/4-back-high, numbers printed): `<monster>_carry_sheet.png`, `*_small.png` (0.25, 0.5).
Pose = IK two-hand hold fitted per d (random-restart descent), no bone translation unless marked T. Hands L/R = hand verts to
pumpkin surface. Stretch = max edge ratio, shoulder+arm region vs rest (see caveat). Head = nearest head vertex gap
(= body gap unless noted). Vis = pumpkin silhouette visible, front / back. Face hidden by pumpkin: 0% from front-high in every
row (the face is not in view from the back camera).

Caveat on stretch: the metric is dominated by the armpit skinning of an overhead raise and fails 1.4 EVERYWHERE, including at
d=0 and for the shipped Gargoyle carry clip (5.8) and stress_arms_wide (2.4). It does not discriminate between d values.
The runtime pumpkin sits straight over the head, so every monster holds it overhead.

## Gargoyle (no telescoping needed at any d)
| d | hands L/R | stretch | head/body gap | vis F/B |
|---|---|---|---|---|
| 0 | 0.07/0.06 | 3.70 | 1.21 / body 0.87 | 100/100 |
| 0.25 | 0.09/0.06 | 3.87 | 0.94 / 0.63 | 100/100 |
| 0.5 | 0.04/0.07 | 3.66 | 0.64 / 0.43 | 100/98 |
| 0.75 | 0.08/0.03 | 3.74 | 0.45 | 100/93 |
| 1.0 | 0.05/0.04 | 3.81 | 0.18 | 100/96 |
| 1.25 | 0.08/0.04 | 3.61 | 0.00 (1 vert clips) | 100/100 |
**Chosen d = 0 (none).** Reach is already comfortable (<=0.07) and every drop only shrinks the head gap (fails 0.5 from d=0.75).

## Slime (goo arms stretch by design: reach solver extends them; T)
| d | hands L/R | stretch | head/body gap | vis F/B |
|---|---|---|---|---|
| 0 | 0.07/0.00 | 7.0 | 0.19 | 100/100 |
| 0.25 | 0.07/0.00 | 6.5 | -0.02 | 100/100 |
| 0.5 | 0.08/0.01 | 6.1 | -0.25 | 100/98 |
| 0.75 | 0.07/0.00 | 5.7 | -0.46 | 100/94 |
| 1.0 | 0.07/0.00 | 5.3 | -0.68 | 99/88 |
| 1.25 | 0.08/0.01 | 5.0 | -0.89 (84 clipped verts) | 95/81 |
**Chosen d = 0 (none).** Any drop buries the pumpkin in the head. Even at d=0 the pumpkin only clears the head by 0.19 and the
solver pose reads as a pumpkin perched on the head/shoulder with the nubs mostly hidden, not a clean two-hand hold (needs a
hand-authored clip regardless of d).

## Patchwork / Mummy / Scarecrow (d = 0, then 0.75/1.0/1.25 tested)
| monster | d | hands L/R | stretch | head/body gap | vis F/B |
|---|---|---|---|---|---|
| Patchwork | 0 | 0.07/0.08 (T: shrug 0.8, ext 0.4) | 1.72 | 0.62 / body 0.44 | 100/100 |
| | 0.75 / 1.0 / 1.25 | 0.09/0.07 (T), 0.07/0.12, 0.08/0.06 | 1.4-1.6 | 0.03, -0.42, -0.56 | 100 |
| Mummy | 0 | 0.08/0.08 (T: shrug 1.1, ext 0.5) | 6.3 | 0.21 | 100/100 |
| | 0.75 / 1.0 / 1.25 | 0.08/0.11, 0.03/0.08, 0.03/0.13 | 3.3-5.4 | -0.56, -0.80, -1.05 (94-230 clipped verts) | 91-100 |
| Scarecrow | 0 | 0.03/0.08 (no T) | 2.08 | -0.20 (3 verts clip the hat) | 100/100 |
| | 0.75 / 1.0 / 1.25 | 0.07/0.02, 0.07/0.07, 0.06/0.06 | 1.7-2.1 | -0.82, -1.03, -1.11 | 84-98 |
Without telescoping (T) Patchwork reaches only 0.47/0.87 and Mummy 0.58/1.28 at d=0; their short arms need the shrug the shipped
Patchwork clip already uses. An offset does not fix that: it pushes the pumpkin into the head. **None recommended** for all three;
Mummy (0.21) and Scarecrow (-0.20) already have a head-gap problem at the runtime point that a drop makes worse.

## Shipped five at the runtime point (d = 0, rest pose, nearest vertex = head/hair/hat/brim)
Werewolf 1.29, Witch 0.39, Ghost 0.51, Skeleton 0.69, Vampire -0.03 (matches CARRY_SOCKET_PLAN.md).

## Verdict
No monster qualifies for a downward offset: lowering the centre never improves reach (already <=0.15 at d=0 where reachable) and
always cuts the head gap, because the runtime pumpkin sits over the head, not in front. The real problems are the head gaps at the
runtime point (Vampire, Scarecrow, Mummy, Slime, Patchwork body) and the short-armed telescoping; a forward component, as in
plan option D, is the only lever that helps and the owner ruled it out.
