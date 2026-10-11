# Witch carry-clearance blockout (2026-10-08)

**Status:** DONE (blockout measurement, Blender evidence).
**Branch:** `art/werewolf-production`.

- **Script:** `tools/blender/witch/witch_carry_blockout.py`
- **Blockout:** `art/blender/monsters/witch/explore/SS_Witch_CarryBlockout.blend` (hat height 2.0)
- **Renders:** `art/renders/witch/wc_*.png` and `sheet_wc_hat.png`

## Question

How tall can the Witch's hat be, and must it bend?

- The gameplay carry point is Roblox (0, 5.5, −1.5) from the `HumanoidRootPart`, which is Blender (0, −1.5, 8.69).
- Clearance radius is **1.75**: the pumpkin's 1.25 plus the 0.5 validator margin.
- The carry point follows the root's translation, never the visual pose.

## Blockout

- A wide-brim hat with a crown on a 3-bone cosmetic chain `X_Hat_01..03` (parented to Head; depth 3; rest-pose safe).
- A bell robe, bell sleeves and an oversized casting hand (RightHand).
- Rigid per-part binding; the brim is rigid on Head.
- Brim at z 5.3.

## Results

Gap = minimum distance minus 1.75. Negative means the hat or body intrudes into the carry zone.

| Hat height above brim | Pose | Straight hat | Hat bent back |
|---|---|---|---|
| 1.4 | idle | 0.76 | 1.61 |
| 1.4 | carry (arms up, head tilted back) | 1.10 (arms nearest) | 1.10 |
| 1.4 | throw (head and torso pitched forward) | **0.43** | 1.79 |
| 2.0 | idle | 0.32 | 1.61 |
| 2.0 | carry | 1.09 | 1.10 |
| 2.0 | throw | **−0.16 COLLIDE** | 1.79 |
| 2.6 | idle | **−0.03 COLLIDE** | 1.61 |
| 2.6 | carry | 0.97 | 1.10 |
| 2.6 | throw | **−0.73 COLLIDE** | 1.79 |

## Findings

1. **The forward head pitch in the throw is the worst case,** not the carry. Carrying tilts the head *back*, which swings a straight crown away from the pumpkin.
2. **A straight hat is safe up to about 1.4 studs** above the brim in every tested pose (minimum margin 0.43, in the throw). A classic tall witch hat (2.0 or more) is not.
3. **A crooked hat bent back clears at every height tested,** with a minimum of 1.10, where the hands in the carry pose are the nearest geometry and not the hat.

## Recommendation

PROVISIONAL; it fits CROOKED & CANDLELIT.

- **Model the Witch hat crooked at rest:** a tall crown (2.0–2.6) already bent back and to one side. The silhouette is iconic, and the carry clearance holds in every pose without depending on animation.
- **Use `X_Hat_01..03` only for secondary wobble and squash,** and limit forward swing so the tip never pitches forward past vertical. That limit is a rig-fit rule to add to the Witch's validator profile (TO VALIDATE).
- A straight hat is allowed only at 1.4 studs or less.

**Blockout artifact, not a design issue:** the crown's lowest band stretches between the Head-bound base ring and the first bent segment, so in side renders it can look like a tilted brim. A production hat needs a hinge edge loop just above the brim.

## Locked hat: crooked, bent back, curl-tipped (verified 2026-10-10)

- **Run:** `blender -b --factory-startup --python tools/blender/witch/witch_carry_blockout.py -- --crooked`
- **Model:** the crown is modelled along the bent-back path (the old `HAT_BEND` directions), with a hooked curl at the tip, so the rest pose is already crooked. `X_Hat_01..03` follow the path. No squash.
- **Secondary:** each hat bone swings 10° forward (toward the pumpkin), the worst case for wobble.
- **Renders:** `art/renders/witch/wc2_crooked26_*_secondary.png`.

Gap = distance minus 1.75:

| Hat height | Pose | Rest | + 10° forward secondary |
|---|---|---|---|
| 2.0 | idle | 1.20 | 1.11 |
| 2.0 | carry | 1.10 (arms) | 1.10 (arms) |
| 2.0 | throw | 0.78 | 0.51 |
| 2.6 | idle | 1.11 | 0.98 |
| 2.6 | carry | 1.10 (arms) | 1.10 (arms) |
| 2.6 | throw | 0.59 | **0.22** |

**Result: PASS everywhere.**
- The throw with the head pitched forward is still the worst case.
- **Rig rule for the Witch validator profile:** forward secondary swing of 10° or less per hat bone at a 2.6 crown. A 2.0 crown has twice the margin.

**Scope:** this is blockout validation only. The 0.22 margin must not be used to freeze final Witch hat geometry; re-measure on the production mesh.

## Re-measured on the Round 3 winner (2026-10-11)

Measured on the rig-fit blockout, with the crown swept further back. **PASS** in every carrying pose:
- the throw gap is 0.49 (was 0.22);
- the realistic throw-recovery wobble is 0.34;
- forward wobble during the full-pitch throw is limited to 5° or less per hat bone.

Details: `docs/art/witch/witch-rigfit.md`.
