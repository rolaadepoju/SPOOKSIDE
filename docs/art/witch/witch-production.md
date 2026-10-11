# Witch production: "The Hat That Walks"

**Branch:** `art/witch-production`, cut from the frozen Werewolf checkpoint `82ef3c4`.
**Quality bar:** the production-ready Werewolf.

| Pass | Status | Doc / evidence |
|---|---|---|
| Silhouette Rounds 1–3 | DONE: C6 Corkscrew Sack | `witch-silhouette.md`, `art/renders/witch/passC_*` |
| Carry clearance (winner) | PASS in every carrying pose | `witch-carry-clearance.md`, `witch-rigfit.md` |
| Rig-fit blockout | DONE | `witch-rigfit.md`, `rigfit_poses.png`, `rigfit_xray.png` |
| Face and casting-hand rig | DONE (blockout density) | below; `face_expressions.png`, `hand_shapes.png`, `key_poses.png` |
| Final topology, UVs, materials, texture bake | DONE (first cut) | below; `mat_*.png`, `art/textures/witch/default/` |
| Deformation pass on final mesh | DONE | below; `deform_poses.png` |
| Animation clips (Blender) and FBX export | DONE | below; `anim_*.png` |
| Studio local import (upload OFF), Studio look and runtime | NEXT (needs Studio; see resume point) | — |

## Face and casting-hand pass (2026-10-11)

- **Builder:** `tools/blender/witch/build_witch.py`, which builds on `witch_rigfit.py` and `witch_round3.py`.
- **Output:** `art/blender/monsters/witch/default/SS_Witch_Default.blend`
- **Validator:** RESULT PASS: 7,430 triangles, 2 materials, 7 sockets, carry gap 1.74 at rest.

**Face rig.** Roblox bones carry no scale, so expression is edge motion on the glowing crescents themselves:
- `X_Eye_L/R` on UpperTorso rotate in the face plane: the inner end drops for menace and lifts for worry.
- Their children `X_Lid_L/R` carry each eye's upper edge, so the crescent narrows (squint) or opens (wide). The tips stay pinned, and the middle travels by √(1−s²).
- `X_Grin` carries the grin's lower edge along the hollow wall. The slit opens into a carved jack-o'-lantern mouth, and the snaggle tooth stays on the upper edge.
- Crescents are quad strips (upper i ↔ lower partner), so a stretched eye or grin stays clean. A single n-gon tore when the grin opened.

| Expression | Lids L/R | Tilt | Grin |
|---|---|---|---|
| idle | rest | rest (12° menace built in) | closed |
| focus | −0.045 / −0.05 | inner −8° | closed |
| casting | +0.035 / +0.04 (wide) | +4° | open 0.09 |
| menace | −0.06 / −0.07 | inner −14° | closed |
| hit | −0.09 / −0.03 (lopsided squeeze) | inner +14 / +10° (worry), eyes +0.02 | open 0.05 |
| victory | −0.065 (happy squint) | +8° | open 0.12 |

**Readability:**
- The face was lowered (centre 0.85 under the brim), and the brim front was shortened (1.55) with less droop (0.24). The eyes now clear the brim from a 20° elevated camera; in Round 3 they vanished at 14°.
- The brim still works as the brow.

**Casting hand.**
- `X_Finger_1..3` and `X_Thumb` sit on RightHand, each finger blending from the hand over its first 25%.
- Shapes: open, fist (curl 125–130°, tucks the tips under the palm), claw (40–50°, spread), splay (fingers bent back, fanned).
- Hex Gust key poses: anticipation = fist + focus; release = splay + casting; follow-through = open + casting.

**Bone count:** 28: 16 contract bones + 12 `X_` (Hat ×3, Eye ×2, Lid ×2, Grin, Finger ×3, Thumb). Maximum X depth 3 (the hat chain).

**Carry:** unchanged by this pass (throw 0.49). The carry pose now holds the palm-up hand beside the face on the casting side instead of in front of it.

## Self-critique (open items)

- **Hat:** the "person in a hat" test passes at every angle and pose; no head, neck or humanoid shoulders read.
- **Quality gap vs the Werewolf:** the Witch is still blockout-density lofted geometry with flat review colours.
  - No UVs or texture, no felt or wool material, no stitching or patches.
  - The crown crease folds on its tight inner curve (a dark sliver in side views).
  - These belong to the final-topology pass. Don't judge the Witch against the Werewolf until then.
- **Studio-only unknowns (TO VALIDATE):**
  - how the Glow material reads in Roblox (the Werewolf's emissive-mask path is the expected route);
  - the candle light in the hollow at `SS_VFX_Core`;
  - mobile readability of the eyes under the brim.
- **Review renders:** Workbench studio specular painted grey streaks inside the dark hollow. The review renders now disable specular. This was a render artifact, not geometry; verified by an A/B render.

## Material direction (for the final-topology pass)

| Area | Direction |
|---|---|
| Hat | Heavy felt, deep teal-black, broad soft value shifts and visible felt creases. No procedural noise. |
| Robe | Thick wool, the same teal-black family a step lighter. Big painted fold shadows, restrained stitching, one or two patches. |
| Lining and band | Plum (sleeve cuffs, robe hem inside, hat band) |
| Casting hand | Bone-cream glove with painted knuckle shading |
| Accent | Small magenta signal only: band stitch or a patch thread. Never large, because magenta borders the telegraph colours. |
| Finish | Painted-collectible satin, like the Werewolf's vinyl, with a roughness map so the importer keeps the `SurfaceAppearance` |

## Final-topology and material pass, first cut (2026-10-11)

- **Builder:** `build_witch.py`.
  - Joins the parts into `SS_Witch_Default_Body` (skinned) plus `SS_Witch_Default_Glow` (eyes and grin).
  - Tags paint regions.
  - Deletes the two caps the brim always hides (robe top, crown base).
- **Bake:** `bake_witch.py`, Cycles, object-space paint at rest pose:
  - `SS_Witch_Default_Color.png` (1024²) and `SS_Witch_Default_Roughness.png` (512²), linear, so the importer builds a `SurfaceAppearance`;
  - `SS_Witch_Default_Glow.png` (256², emissive);
  - all in `art/textures/witch/default/`.
- **Review:** `review_witch.py`, EEVEE with the Werewolf's rigs plus the Witch's candle point light at `SS_VFX_Core`.
  - Evidence: `art/renders/witch/mat_views.png`, `mat_face_candle.png`, `mat_lineup_close.png` and `mat_lineup_gameplay.png` (beside the production Werewolf).
- **Robe upgrade after the first lineup** (the smooth robe read cheaper than the Werewolf):
  - carved folds: round ridges between sharp V creases;
  - three tattered V notches in the hem;
  - curvature-driven carved paint (ridges catch moonlight, creases sink, the same on the glove knuckles);
  - warmer candle-yellow glow (it read white).
- **Validator:** RESULT PASS: 7,765 triangles, 2 materials, front −1.74, carry 1.74 at rest. Carry poses unchanged (throw 0.49).

**Paint:**

| Area | Paint |
|---|---|
| Hat | Felt, darkest teal-black. Moonlit sheen up the crown toward the curl, a worn lighter brim edge, a faded plum-felt crown patch sewn with the **only magenta** (tiny stitches) |
| Robe | Wool, a step lighter, darker toward the hem. A bone-thread hem stitch and a greener stitched wool patch at the back left |
| Plum | Sleeve cuffs, hat band, inside the hem |
| Glove | Bone-cream, darker nail tips |
| Face hollow | Painted to near-black |
| Everywhere | Large-form AO (0.7 distance) and a broad low-contrast value drift (never fine cloth noise) |

**Self-critique (honest):**
- **Same game:** yes. Chunky toy forms, the same moon and candle language, and carved-light eyes, with a value and hue identity distinct from the Werewolf.
- **Quality:** close to the Werewolf, not yet equal.
  - The Werewolf's painted value design (cream chest panel, spine band, clump tips) is richer than the Witch's mostly dark mass. The Witch relies on the glow face, the cream hand and the patches.
  - Candidates for the next pass: a lighter plum-lining flash where the robe parts at a notch, painted fold-shadow accents on the hat band, and a second crown crease.
- **Glow:** reads cream-white under AgX. In Roblox it goes through the emissive mask (the Werewolf's path).
- **Smart-project UVs:** they waste space on the robe's hem cap. Acceptable at 1024², and worth repacking before the final upload.
- **Shadow:** a jagged moon shadow from the casting sleeve falls on the robe front in the moonkey rig. It's lighting, not paint (checked against the texture).

## Deformation pass (2026-10-11)

- **Tool:** `tools/blender/witch/deform_witch.py`.
  - Measures edge stretch (posed / rest) on the final skinned body, ignoring micro-edges under 0.03.
  - Renders the textured body per pose: `art/renders/witch/deform_poses.png`.
- **Fix found by the pass:** sleeve and crown weights came from nearest-point projection onto their paths. Where the flared sleeve and the tight crown curl fold back on themselves, the projection jumped, giving 9–18× edge spikes at the crown middle and the inner sleeve. Every sweep now stores its exact ring parameter (`st`), and the sleeves and crown are weighted on it. The crown spike is gone.

| Pose | p1 / p99 stretch |
|---|---|
| walk | 0.87 / 1.28 |
| run | 0.77 / 1.47 |
| carry | 0.85 / 1.24 |
| throw | 0.85 / 1.96 |
| Hex anticipation / release / follow-through | 0.91 / 2.01, 0.92 / 1.66, 0.91 / 1.71 |
| hit | 0.75 / 2.03 |
| ragdoll | 0.62 / 2.62 |
| get-up | 0.66 / 1.94 |
| R15 arms straight up (physics extreme) | 0.99 / 1.42 |
| shoulders at the back limit | 0.99 / 1.76 |
| legs split | 0.72 / 1.19 |

**Verdict: PASS (visual).** No tearing, collapse or candy-wrapping in any pose. The p99 tail is the sleeve stretching from its UpperTorso-anchored root, which reads as cloth.

**Residuals (not visible at gameplay scale):**
- The off-arm sleeve's inner bend has a local maximum of 7–8× on short edges where the tuck folds the forearm across the belly.
- The arms-straight-up extreme drives the sleeve through the brim, as the rig-fit pose rule predicts. Witch clips never author it; only physics ragdoll can reach it, briefly.

## Animation clips and export (2026-10-11)

- **Script:** `tools/blender/witch/witch_animations.py`.
  - Output: `art/blender/monsters/witch/default/SS_Witch_Default_Anim.blend`. The skin .blend is never saved by this script, so the skin export stays animation-free.
  - Strips: `art/renders/witch/anim_hexgust.png` and `anim_run_idle_carry.png`.
- **Clips** (30 fps, gameplay rig plus `X_` bones; the root never drifts horizontally):

| Clip | Length | Content |
|---|---|---|
| `SS_Witch_Idle` | 72 f loop | A breathing bob. The hat sways a beat late, the casting fingers flex, a quick blink at f49–54 (lids). |
| `SS_Witch_Run` | 16 f loop | A scuttle under the robe: 15° forward lean, ±8° torso swing, the casting arm swinging, a hop at the passing positions. The hat lags back and wobbles opposite the step. `Footstep` at f0 and f8. |
| `SS_Witch_Carry` | 72 f loop, **upper body only** (root, hips and legs unkeyed, so it layers over run, as the Werewolf's Carry v2 does) | The palm-up casting hand holds the pumpkin beside the face; victory face; hovering finger flex |
| `SS_Witch_HexGust` | 30 f | Server timing: `SimConfig.ABILITIES.witch` WINDUP 0.2 s = 6 f. Anticipation f0–5 (fist, wind −28°, brim lowers 9°, tip lags) with a BACK snap into the release. `AttackRelease`, `VFX` and `SFX` at f6, `CameraImpulse` at f7. Release sweep f6–8 (the splayed hand leads, the tip whips back), follow-through to f13, `Recovery` at f14, settle at f19 (the hat catches up), idle at f30. |

- **FBX:** `export_skin.py` writes `art/export/witch/default/SS_Witch_Default.fbx` (gitignored build output). The round-trip re-import is **PASS**:
  - 28 bones, including all 12 `X_` bones;
  - 7 `_Att` socket markers;
  - Body: 17 bone groups, UVs, colour and roughness maps;
  - Glow: 6 groups, emissive map.

## Resume point (2026-10-11)

**Not done in this session:** the Studio 3D Importer local import. Studio wasn't running, and the importer defaults Upload to Roblox to ON (Werewolf Pass L). An unattended UI-driven import risks an irreversible production upload, so it waits for an attended Studio session.

**Next steps, in order:**
1. **Import.** Studio → Import 3D → `art/export/witch/default/SS_Witch_Default.fbx`, with **Upload unchecked** (verify on screen). Settings as Werewolf Pass L: Custom rig, Front/Top, Stud ×1.
2. **Check the import:** bones (28), sockets (7), `SurfaceAppearance` (Color + Roughness on the body, the emissive mask on the glow), skinning under the R15 driver (`SkinImported`), Studio SkinValidator, runtime neutrality (mass, heavy and light knock, ragdoll).
3. **Look:**
   - the glow under the brim at gameplay and mobile distance;
   - the candle `PointLight` at `SS_VFX_Core`, which is a presentation-script addition, not part of the skin.
4. **Runtime animation:** the clips need KeyframeSequence uploads under RolaWorks. That is a **hard stop**: get explicit approval before any upload.
5. **Validator profile:** add the Witch carry rule (forward hat secondary ≤ 5°/bone at full throw pitch, ≤ 10° at half pitch).

**Art candidates if the Studio look shows the Witch below the Werewolf bar:**
- richer painted value design (lining flashes at the hem notches, band shading);
- a second modelled crown crease;
- a UV repack (the hem cap wastes atlas space).
