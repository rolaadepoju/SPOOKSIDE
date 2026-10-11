# Witch silhouette exploration: "The Hat That Walks" (Pass A, 2026-10-10)

**Status:** EXPLORATION (blockouts only; no production geometry). The carry margins are re-measured on the production mesh later.

- **Script:** `tools/blender/witch/witch_silhouettes.py`. Run it with `-- --round2` for round 2.
- **Blends:** `art/blender/monsters/witch/explore/SS_Witch_Pass{A,B}_Silhouettes.blend`
- **Renders:** `art/renders/witch/passA_*` (round 1) and `passB_*` (round 2): silhouette front, 34 and side; shaded; gameplay; thumbnail.
- **Locked inputs:**
  - the hat is crooked, bent backward and curl-tipped;
  - bell robe;
  - one oversized casting hand on the right side (−X);
  - carved crescent eyes and a grin;
  - never a person in a costume.
- **Contract:** every variant passes the front reach (≥ −1.76), width (≤ 6.31), height (≤ 8.19) and carry-distance (≥ 1.75) checks.

## Round 1: W1–W5 — REJECTED as a direction

Lantern Bell, Hunched Crone, Tall Taper, Squat Mushroom and Ragged Hem all read as **a witch person in a dress**:
- a round head and neck under a floating brim;
- human arm chains;
- a hat that is too small for "the hat that walks".

W1 is kept as the reference for what to avoid.

## Round 2: hat-dominant (R1–R3)

The brim sits directly on a short bell body. No head or neck shows; the face is meant to glow out of the hat's shadow. The hand leaves a wide sleeve.

| Variant | Read | Verdict |
|---|---|---|
| R2 Squat Tower | Squat bell, towering crooked crown (3.4); the hat is about 60% of the silhouette | **Strongest**: unmistakably "the hat walks" |
| R1 Cap Over Bell | Taller bell under a big hat (3.0) | Second; can be read as a cone |
| R3 Cloche | The brim droops into a bell over the body | The flat cone skirt reads as a lampshade; drop it |

**Next round (R2 base):**
1. Sink the eyes and grin into a dark recess under the brim. In round 2 they sit on the robe like a painted face.
2. Give the body a lumpy fabric bell (folds, hem curl). The smooth cone reads as a traffic cone.
3. Add a sideways lean and a slightly crooked brim. From the front, the bent-back crown hides behind itself and reads straight.
4. There is height headroom: the tops are 4.8–5.4 of the 8.19 limit.
5. Then re-run the carry, throw and wobble clearance on the chosen blockout (`witch_carry_blockout.py`).
