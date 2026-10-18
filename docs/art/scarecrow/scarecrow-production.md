# Scarecrow "The Straw Stalker" (Gentleman Tatters): production log

Status 2026-10-17: mesh and painted bake done, no rig, no animation (next step: rig against
`art/blender/rig/SS_Rig_Reference.blend`, as `rig_vampire.py` does for the Vampire).

## Files

| What | Path |
|---|---|
| Blockout (approved A "Coat Hanger", corrected) | `art/blender/monsters/scarecrow/explore/SS_Scarecrow_Blockout.blend` |
| Final source blend (mesh, UVs, materials, relative texture paths) | `art/blender/monsters/scarecrow/default/SS_Scarecrow_Mesh.blend` |
| Textures | `art/textures/scarecrow/default/SS_Scarecrow_Default_Color.png` (1024), `_Roughness.png` (512), `_Eyes.png` (256) |
| Scripts | `tools/blender/scarecrow/`: `blockout_scarecrow.py` (design, shared by the final), `build_scarecrow.py` (LOD, join, `part` attribute, UVs), `bake_scarecrow.py`, `review_scarecrow.py` (blockout), `review_final_scarecrow.py` |
| Renders | `docs/art/scarecrow/review/blockout/`, `docs/art/scarecrow/review/final/` (`contact_sheet.png`, `hero_34.png`) |

Rebuild: `build_scarecrow.py -- 0.55`, then `bake_scarecrow.py` on the saved blend, then `review_final_scarecrow.py -- <out>`
(all `blender -b --factory-startup`).

## Numbers

- Triangles 6,410 (body 6,242 + eyes 168), budget 4,500-6,500 (LOD 0.52). Two materials, `M_Scarecrow_Default_Body` and
  `M_Scarecrow_Default_Eyes` (emissive amber). One body object, one eyes object.
- Height 6.96 studs, width 5.66 (x -2.50..3.16, crossbar and crow tail), front y -1.58 (limit -1.76).
- Head (sack + hat) about 41% of height.
- Hero Pumpkin carry (radius 1.25 at (0, -1.5, 8.69), monster at the origin): nearest vertex gap **0.90** (rule needs
  >= 0.5), mesh to mesh 0.98.

## Design decisions

- Silhouette is horizontal and sideways: a wide floppy bent brim (low on -X, flipped up on +X) with a low pinched
  crown, a crossbar through crooked shoulders, a long thin pole-and-straw torso. No cone, no bell, no pointed top:
  the Witch owns that.
- Corrected after Checkpoint A: bent droop-then-elbow arms with pinched rope-tied cuffs, one bent knee and pigeon toes,
  a tattered hem of five uneven points, a 1.5x profile crow with beak and tail wedge, three straw bundles per cuff.
- The final is built from the same primitives as the blockout at a lower LOD (0.55), so the design stays in one
  place. Limbs are overlapping shells (`part` face attribute per region); flat patches and the crow are creased
  before subdivision so they stay crisp.

## Bake notes

2x Catmull-Clark copy painted by a shader (per-part colour, vertical value gradient, painted weave on burlap and
cloth, straw streaks, wood grain, twine twist, felt and feather sheen, cavity and warm edge from pointiness, warm
top and cool undersides, hue drift, brush strokes), selected-to-active bake onto the low UVs with a 0.12 cage and
0.3 ray (the subdivision shrinks thin limbs, short rays gave black bands). AO baked separately on the low mesh and
multiplied in. Roughness baked by part.

## Known weaknesses

- Limbs and coat are now soft swept tubes (round 12-sided sections, bulge and pinch at rope ties, elbow and knee
  fold bulges, lapel rolls); the hat brim and the crow are still a little polygonal in silhouette.
- The patches are small, the X eyes read pale yellow (Vampire Eyes values), the straw tip gradient is subtle.
- UV atlas is fragmented (about 170 shells from the overlapping primitives), so texel density is uneven (large on the
  hat brim, small on limbs). Fine at game distance, weak in close-ups.
- Overlapping shells hide interior geometry that costs triangles; a later pass could delete interior faces.
- The pumpkin overlaps the brim in the front-high projection (3D clearance is fine). The crow and straw tips thin out
  at 64 px.
- No Studio verification and no rig or animation yet.

## Polish pass (Checkpoint B)

Soft stuffed cloth (`tube()` swept sleeves and trouser legs, rope ties, knee and elbow folds, lapel rolls, rounder
coat rings), richer painted plum coat with a large-form gradient (lighter shoulders, darker hem) and fold shadows,
lighter teal/ochre patches with stitched dashed edges and a darker sewn rim (also on the burlap face patch, painted
from per-shell frames in the bake), straw root-to-tip gradient, smoother glossier crow. Front-high carry: the brim is
accepted as is; the pumpkin still overlaps it in projection while the 3D gap stays 0.90.

## RIG (launch monster rig pass)

- **Readiness gate: PASS, no mesh change.** Every shell is manifold; no interior faces at joints. Sleeves and trouser legs
  are 12-sided swept tubes with 3 rings within 0.2 studs of each elbow and 4 around each knee plus overlapping fold
  ellipsoids; shoulders have 0.17-stud ring spacing. Forearm and shin ring spacing near the wrists/ankles (about 0.4) is
  sparse but those ends are rope-pinched cuffs. Brim, crow, crossbar, straw bundles are separate rigid shells. The
  polygonal brim/crow and the front-high pumpkin overlap are untouched. Overlapping shells deform coherently because
  weights are continuous functions of position along the mesh joint polylines, not per shell.
- **RIG FILE:** `art/blender/monsters/scarecrow/default/SS_Scarecrow_Default.blend` (scripts `tools/blender/scarecrow/`:
  `rig_scarecrow.py`, `scarecrow_poses.py`, `rig_review.py`).
- **TRIANGLES:** 6,410 (unchanged).
- **BONES:** 17 = 16 contract bones + 1 extra, 7 required sockets.
- **EXTRA X_ BONES:** `X_Crow` (under UpperTorso, rises through the crow, which is 100% on it; eyes of the crow too).
  The crossbar is NOT a bone: one rigid wooden bar through the shoulders, 100% UpperTorso (with its straw tuft); the
  UpperArm bones already move the sleeves and an independent roll would fight them. The brim is 100% Head (no X_Brim), so
  it cannot collapse into the face on a head turn. Straw bundles are 100% on the Hand bones.
- **SKIN VALIDATION:** `validate_skin.py` PASS (`docs/art/scarecrow/review/rig/validate_skin.json`).
- **CARRY CLEARANCE:** rest 0.90 (mesh-to-mesh 0.97). Real skinned carry pose (hero pumpkin at the carry point, torso
  leaning 12 degrees, both hands under the pumpkin sides): gap -0.01 against the 1.25 sphere, mesh-to-mesh 0.07
  (hands just touch; the arms only reach it with the lean). `docs/art/scarecrow/review/rig/carry_sheet.png`.
- **STRESS TEST:** `docs/art/scarecrow/review/rig/stress_sheet.png` (10 poses incl. Crow Scatter).
- **KNOWN DEFORMATION ISSUE:** the outer elbow edges stretch up to about 1.8x (0.2-stud edges) when the arms are flung
  up or wide, from the sparse elbow rings. The mesh joints sit above/outside the contract bone heads, so animation must
  carry the pivot translation as the Vampire clips do.

## ANIMATION (phase A: first pass plus one correction)

- **Source:** `art/blender/monsters/scarecrow/default/SS_Scarecrow_Default_Anim.blend` (`tools/blender/scarecrow/build_animations.py`; poses in `scarecrow_anim_poses.py` and `scarecrow_clip_poses.py`; `review_anim.py`, `stretch_where.py`, `export_clips.py`, `export_scarecrow.py`). 30 fps, in place, every key floor-locked to the leg vertices, X_Crow carried by an offset. No upload, no Studio, no runtime wiring yet.
- **Clips:** Idle 0-90 (CrowPeck 38, 44), Run 0-20 and CarryRun 0-20 (Footstep 0, 10), Carry 0-72 (upper body only), Select 0-120 (CrowPeck 40, HatTip 92), Ready 0-46 (CrowCaw 15), TopKeepers 0-60 (CrowFlap 15, 45), Mastery 0-90 (CrowHop 32, ShrugPuff 64). The presentation clips are reviewed from the front, slightly low, with the head tipped back (`pres_a`) so the X eyes and the stitched grin read under the brim.
- **SS_Scarecrow_CrowScatter_Preview: DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented (kit matrix 3.4), 0-36.** Markers ScatterStart 0, Release 9, Recovery 15 are presentation cues only; no kit-matrix number is written into `src/`. Gather and coil, whipped-open release with the crow launching off, hold, limp recovery, the crow glides back and lands.
- **Elbow stretch:** the sparse elbow rings pinch with the relative rotation of upper arm and forearm. `relax_elbows` keeps 30% of the authored forearm and wrist bend (no weight edits): max edge ratio now Run 1.54, Scatter preview 1.64, TopKeepers 1.62 (shoulder edges), the rest at or under 1.5. The IK carry arms stay 1.83 (the arms must reach the pumpkin nearly straight). No visible pinch from the gameplay camera in the strips.
- **Carry:** non-hand gap to the true-size Hero Pumpkin min 1.01 (Carry), 0.58 (CarryRun); crow at least 2.0 away; hands within 0.05 of the surface. CarryRun feet are planted (lowest leg vertex -0.00 to 0.03 over the clip) by a shorter stride and a per-frame root lift.
- **Export:** `export/SS_Scarecrow_Default.fbx` plus the three PNGs (relative textures), `export/SS_Scarecrow_Clips.json`. FBX round trip in background Blender: 17 bones, 7 sockets (as `_Att` markers), 2 materials with textures. `validate_skin.py` PASS on the source blend; on the round-tripped file only the known importer artifacts fail (sockets read back as `_Att` meshes, leaf-bone tails raise the measured rig height to 6.30), every joint, weight and transform check passes.
- **Review:** `docs/art/scarecrow/review/anim/` (`*_strip.png`, `carry_sheet.png`, `anim_contact_sheet.png`, `anim_audit.md`).
