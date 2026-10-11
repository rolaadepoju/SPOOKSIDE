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

## Round 3: Squat Tower refined (C1–C6, 2026-10-11)

- **Script:** `tools/blender/witch/witch_round3.py` (lofted cloth, swept crown, oval brim; no primitive stacks).
- **Blend:** `art/blender/monsters/witch/explore/SS_Witch_PassC_Round3.blend`
- **Renders:** `art/renders/witch/passC_*`: silhouette front, 34, side, back; shaded front and 34; gameplay; thumb; `face_expressions` (idle, casting, menace) and `face_gameplay` (elevated camera).
- **Proportions follow the R15 joints:** the brim sits at about shoulder height (3.75), so the gameplay shoulders and head are buried in the crown base, the face hollow covers the UpperTorso front and the robe covers hips and legs.

All six pass the contract at rest: front ≥ −1.73, width ≤ 4.99, top ≤ 7.40, carry distance ≥ 2.51.

| Variant | Read | Verdict |
|---|---|---|
| C1 Leaning Tower | Crown leans left and curls back | From the front the bent-back top reads as a sock; parrot head in 3/4 |
| C2 Slumped Sack | Crown kinked over the casting side | Gnome / sleeping cap. Dropped after the first render |
| C3 Corkscrew | Crown corkscrews; the hooked tip shows from the front | Best crown, but the narrow body loses the squat read |
| C4 Top-Heavy | Huge brim, fat crown, slim body | Maximum hat, same sock top as C1 |
| C5 Squat Top-Heavy | C1 body under C4 hat | Strong mass, weak crown read from the front |
| **C6 Corkscrew Sack** | C5's squat lumpy sack and oval brim under a scaled-up C3 corkscrew | **WINNER** |

**Why C6 won:** the hat is about 60% of the silhouette from every angle. The corkscrew hook reads crooked from the front, 3/4, side and the gameplay camera, and doesn't depend on the backward bend. The squat folded sack keeps the creature read with no neck or head, and the oval brim (2.15 at the sides, 1.7 at the front, inside the front-reach limit) leaves strong negative space under it.

**The three Round 2 weaknesses:**
1. **Face:** a hood-like hollow carved into the robe under the brim, painted toward void, with carved crescent eyes, a grin and one snaggle tooth projected onto it. The casting-side eye is 18% bigger, giving a lopsided glare. Idle, casting and menace read distinctly.
2. **Body:** an irregular bell with low folds, lumps, an uneven hem and a slight lean. It no longer reads as a cone.
3. **Crooked from the front:** a sideways lean plus the corkscrew hook, two felt buckle creases, and a tilted, wavy, drooping oval brim.

**Self-critique:**
- From the elevated gameplay camera the brim hides most of the face. That's intended (the creature hides), but the eyes need an in-engine candle light under the brim (CROOKED & CANDLELIT) to read on mobile. TO VALIDATE in Studio.
- The tucked off-hand stub can read as a short arm; keep it small.
- The rim highlight around the hollow shows faint grey streaks in workbench (cavity artifact on the rim bulge); fix in topology.
