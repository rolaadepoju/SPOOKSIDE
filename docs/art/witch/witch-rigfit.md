# Witch rig-fit blockout (2026-10-11)

**Status:** DONE (blockout on the production gameplay rig; Blender evidence). Final topology not started.
**Branch:** `art/witch-production`.

- **Script:** `tools/blender/witch/witch_rigfit.py` (builds on the `witch_round3.py` shape vocabulary)
- **Blend:** `art/blender/monsters/witch/explore/SS_Witch_RigFit_Blockout.blend` (rest pose, reference parts removed)
- **Renders:**
  - `art/renders/witch/rigfit_poses.png`: rest, idle, walk, run, carry, throw / Hex anticipation, release, follow-through, hit, ragdoll, get-up. Pumpkin at the carry point.
  - `art/renders/witch/rigfit_xray.png`: R15 parts in red inside the skin. Rest, walk, carry, Hex release, hit and get-up, front and side.
- **Validator:** `validate_skin.py` RESULT PASS: 7,430 triangles, 2 materials, carry gap 1.74 at rest, bounds (−2.49, −1.73, 0.02)..(2.19, 2.44, 6.98).

## Rig

- **Rig:** the frozen R15 template, unchanged.
- **Hat chain:** `X_Hat_01..03` (depth 3) along the crown path, parented to **UpperTorso**, not Head.
  - The gameplay Head carries no skin. The hat *is* the head, and only presentation moves it.
  - Humanoid head nods therefore can't swing the brim through the face or sleeves. The hat stays an independent identity.
- **Weights:**

| Part | Weights |
|---|---|
| Robe | UpperTorso above z 2.9, blending to LowerTorso by z 2.3. The hem gives up to 50% to the upper legs, which shows the stride without turning the bell into trousers. |
| Face hollow and features | UpperTorso, rigid |
| Sleeves | Follow their own path: UpperTorso at the root (attached under the brim), then upper arm, then lower arm |
| Hands | Rigid on the hand bones |
| Brim | X_Hat_01, rigid |
| Crown | Blends along the X_Hat chain |

- **Sockets:** all seven cosmetic sockets.
  - `HatAttachment` on the hat band (X_Hat_01).
  - `SS_VFX_Core` sits *inside* the face hollow, where the planned candle light goes.
  - `SS_VFX_Cast` at the casting fingertips.
- **Materials:** 2: `M_Witch_Default_Body` and `M_Witch_Default_Glow`. The review colours are a corner colour attribute.

## Fit verdicts

| Check | Result |
|---|---|
| R15 disappears | **PASS.** The head and shoulders are buried in the crown base, the torso sits behind the face hollow, and the hips and legs are inside the bell. No limb segmentation shows. The R15 upper arms sit under the brim outside the robe at rest; they're invisible in game and don't collide at runtime. |
| Hull honesty | **PASS.** The opaque silhouette covers HRP, torso and head. The hat adds soft envelope above, with the top at 6.98, inside 1.5 × H. |
| Casting arm | **PASS.** The Hex Gust poses (wound-back anticipation, horizontal release, cross-body follow-through) read at distance. The hand leads the Gust. |
| Off arm | **PASS.** Tucked across the belly in every action pose. |
| Hat identity | **PASS.** It never deforms with the arms. It tilts with the torso and adds its own lag through X_Hat. |
| Ragdoll / get-up | **PASS** (blockout). In the crouched get-up the R15 lower legs leave the hem, but they're invisible. |

**Pose rule (authoring):** keep the casting upper arm at or below about horizontal. The R15 shoulders (z 4.04) sit above the brim (3.75), so a raised upper arm drives the sleeve through the brim. Carry therefore holds the pumpkin with a forward, palm-up hand under the brim edge (a hex tether, not raised arms). Hit flings the arms down and out.

## Carry clearance (Round 3 winner)

The carry point is unchanged at (0, 5.5, −1.5), with a 1.75 clearance radius. Gap is the minimum distance minus 1.75.

To get here, the crown was swept further back and slightly lowered from the Round 3 render. The top is now 2.8 above the brim, at y 2.05. This took the throw gap from 0.02 to 0.49. The hat is not squashed; it is swept back, and the corkscrew hook still reads from the front.

| Pose (while carrying) | Gap |
|---|---|
| rest / idle | 1.24 |
| walk | 1.07 |
| run | 0.81 |
| carry | 1.38 |
| carry + 10° forward wobble per hat bone | 1.11 |
| **throw** (UpperTorso pitched forward about 17.5°) | **0.49** (the old blockout: 0.22) |
| throw + 10° sideways wobble (left / right) | 0.83 / 0.35 |
| throw + 5° / 7° / 10° forward wobble per hat bone | 0.18 / 0.07 / **−0.12** |
| throw recovery (half pitch) + 10° forward wobble | 0.34 |
| Hex anticipation / release / follow-through | 1.00 / 0.98 / 1.16 |
| mild cast | 1.24 |

Not a carry state (the pumpkin drops on ragdoll): get-up −0.20, ragdoll 1.17, hit 2.15.

**Result: PASS** for every carrying pose, with a neutral hat and with the realistic secondary.

**Witch validator-profile rule (TO ADD):**
- At full throw pitch the hat lags *back*, never forward.
- Forward secondary is ≤ 5° per hat bone at full throw pitch and ≤ 10° per bone at half pitch or less.
- The full-pitch + 10° case is the only collision, and real secondary never produces it: the hat lags while the torso pitches forward and swings forward only on recovery.

## Secondary motion plan (not polished)

- **Hat, X_Hat_01..03:** a one-beat lag behind the torso, damped spring per bone, with the tip bone taking the most.
  - Forward is limited as above.
  - Sideways is free to ±10° per bone.
  - Brim acting ("brim lowers") is X_Hat_01 pitching forward, up to 9°.
- **Robe:** no extra bones planned. The torso blend and the hem's 50% leg share give the sway. Add an `X_Robe` back flap only if run and turn look stiff in Studio.
- **Sleeve and hand follow-through:** keyed in the clips (the sleeve is on the arm chain). No cloth simulation.

## Hex Gust language (blockout poses, timing stays server-authoritative)

| Phase | Pose |
|---|---|
| Anticipation | Torso winds −28°, the casting hand retracts low and back as a fist, the brim lowers 9°, the tip lags |
| Release | Torso unwinds to +30°, the arm sweeps forward horizontally under the brim edge, the open hand leads, the tip whips back and to the side |
| Follow-through | Torso +38°, the hand crosses the body, the tip trails a further beat |
| Recovery | The body settles and the hat catches up (to key in the clip pass) |

## Known blockout artifacts and next steps

- A dark crease sliver shows where the crown bends hardest (the swept tube folds on its inside curve). The production hat gets real modelled buckle creases and a hinge loop above the brim.
- Next: final topology and the face pass. The face rig is planned as dark lid plates on `X_Eye_L/R` that slide over the glow crescents (squint for menace, open for casting) and an `X_Grin` plate, all depth 1 on UpperTorso, because Roblox bones carry no scale.
