# Patchwork ("Old Stitch", the stitched heavy): production log (mesh stage)

Status: mesh + UVs + painted bake done, no rig, no animation. Source: `art/blender/monsters/patchwork/default/SS_Patchwork_Mesh.blend`.
Textures: `art/textures/patchwork/default/SS_Patchwork_Default_{Color 1024, Roughness 512, Eyes 256}.png`. Renders: `docs/art/patchwork/review/final/`.

## Numbers
- 6,096 tris (body + eyes), body `SS_Patchwork_Default_Body` + `SS_Patchwork_Default_Eyes`, materials `M_Patchwork_Default_Body` / `_Eyes`.
- Height 6.63, width 6.27 (x -3.20..3.07), front y -1.73. Head sack 2.60 = 39% of height.
- Hero Pumpkin carry gap 1.26 (nearest vertex 0.79, -0.35, 6.61 = the curl thread; head top is about 1.4 below the pumpkin). Rule >= 0.5: OK.
- Round 1 carry gap 8.89 was a measurement bug (lineup-offset copy); all numbers are now measured at the origin.

## Design (Checkpoint A correction)
Every form is a stuffed-fabric pillow (superellipsoid with sag), not a rounded box: belly + chest cushions with a crooked stitched seam, stubby
sack legs on small clogs, big lopsided linen head sack forward/off-centre and tilted, one curling thread top knot (no antenna bars),
soft droopy stuffed arm with a cream mitten vs a heavy painted-wood barrel arm with metal bands and a big mitten fist, one shoulder higher.
Face: large amber eye low, small eye higher, lopsided stitched grin, teal cheek patch, ochre forehead patch.
Palette: plum-brown cloth, one muted teal, one ochre, painted wood brown, cream, pewter, ink thread, amber eyes.

## Pipeline
`tools/blender/patchwork/`: `patchwork_design.py` (shared geometry) -> `blockout_patchwork.py` (flat parts) / `build_patchwork.py` (final, LOD 0.78) ->
`bake_patchwork.py` (smart-project UVs, 2x subdivided painted copy baked selected-to-active, AO baked separately and multiplied, roughness by part) ->
`review_patchwork.py` (blockout renders) / `review_final_patchwork.py` (final renders).

## Known weaknesses
- Eye glow shows pale yellow in Workbench TEXTURE (emission is not shown there, same as the Vampire); real amber needs the Roblox material check.
- Smart-project UVs are fragmented (many small islands from overlapping pillows, interior caps baked); no hidden-face cleanup, so some budget is hidden geometry.
- Patch edges are slightly ragged in the bake; hands are mittens (no fingers), fine for the rig but not a hero close-up.
- Seam stitches are thread geometry, not glowing; amber seam glow not added. Head reads slightly like a toy; face could be crookeder.
- Rig readiness: shoulders/hips separable, arms clear except at the shoulder overlap; elbow/knee loops are the pillow rings only (no dedicated loops).

## Checkpoint B polish (final)
- Face: saturated ember-amber eye textures (linear 1.0/0.36/0.03 baked, shows amber in the Workbench shelf), dark pupils looking off-centre, ink sockets,
  sleepy eyelid + lash line on the big eye, rosy-plum cheek flush (painted), dark plum mouth shapes behind the grin (`mouth` part).
- Shading: Weighted Normal applied on the body, more segments on the head/torso (`PW_BIG` 1.35), lod 0.72.
- Top knot: one thick tapered yarn curl swept from a wooden button (replaces the bead chain).
- Paint: stronger value ramp (light head/shoulders, dark legs), cavity darkening into seams, hue drift between cushions, amber glow painted around the
  crooked seam and stitches (`seam` part + KD-tree `glow` attribute on the hi-res copy).
- Numbers now: 6,186 tris, front -1.73, width 6.26, head 39% of height, carry gap 1.33.
- `hero_patchwork.py` -> `review/final/hero_34.png` (EEVEE, stump plinth, amber key / teal rim / plum fill, slat fan).
- Remaining weaknesses: mouth still reads as a dark band, hero slat fan is blocky, cheek flush slightly magenta, UV islands fragmented, no hands/fingers.

## RIG
- **Readiness gate: PASS** (no geometry changed, textures/UVs untouched). The body is one mesh of overlapping closed pillow islands (76 islands): shoulders, hips, head, scarf, wood barrels, bands and mittens are all separate islands, so nothing is fused. Weak spot: the soft-arm and leg sacks are coarse (52-62 verts, 6 rings), so soft bends are low-resolution.
- **RIG FILE:** `art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend` (`tools/blender/patchwork/rig_patchwork.py`, poses `patchwork_poses.py`, renders `render_rig_patchwork.py`).
- **TRIANGLES:** 6,186 (unchanged). **BONES:** 17 = 16 contract bones + 1 X_ bone. **EXTRA X_ BONES:** `X_Curl` (the yarn top-knot curl, depth 1 under Head, carries the curl island). 7 required sockets added.
- **Weighting:** per island. Heavy wooden arm (Right) is rigid per segment (upper barrel+band, lower barrel+band+buckle, fist+thumb); the bends happen between barrels. Soft stuffed arm (Left) blends softly over the sack overlaps (elbow z 2.15, wrist z 1.2) with adjacency smoothing. Patches/buttons/stitches/scarf take one weight per island.
- **SKIN VALIDATION:** PASS (`docs/art/patchwork/review/rig/validate_skin.json`).
- **CARRY CLEARANCE:** real skinned carry with the Hero Pumpkin: both arms extended up and slightly forward with the shoulders shrugged up (pose translation 1.65 soft, 2.1 wood). Hand to pumpkin surface: soft mitten 0.15, wooden fist 0.13 (target <= 0.15). The head stays clear and the face is visible from front-high. Max edge stretch in the carry 1.17x.
- **STRESS TEST:** `review/rig/stress_sheet.png` (10 poses x front + 3/4), `carry_sheet.png`. Max edge stretch: twist 1.18x, elbow 1.51x, knee 1.61x, slam 1.62x (wider torso and soft-arm blends, shoulder pillows weighted uniformly).
- **KNOWN DEFORMATION ISSUE:** the knee and slam-windup leg folds reach about 1.6x on the coarse sack legs, and knees barely read because the belly overhangs the stubby legs; the carry shrug hunches the shoulder pillows.

## Animation pass 1 (phase A: authored and reviewed, not uploaded or wired)

Tools: `tools/blender/patchwork/` (`patchwork_clips.py` poses and clip table, `build_animations.py`, `export_clips.py`, `review_anim.py`). Output: `art/blender/monsters/patchwork/default/SS_Patchwork_Default_Anim.blend`, `export/SS_Patchwork_Clips.json`, review in `docs/art/patchwork/review/anim/` (per-clip strips, `carry_sheet.png`, `anim_contact_sheet.png`, `stretch_audit.md`). 30 fps, in place, loops wrapped with CYCLES.

Clips: Idle 0-80, Run 0-16 (Footstep 0, 9; left step 9 frames, right 7, lopsided and right foot lands harder), Carry 0-72 (upper body), CarryRun 0-16, StaticSlam_Preview 0-52, Select 0-132, Ready 0-38 (FistStamp 19), TopKeepers 0-60, Mastery 0-78 (Shrug 14, Triumph 42). Personality: the wooden arm is keyed late and stiff, the stuffed forearm and hand trail by 1 and 2 frames.

**SS_Patchwork_StaticSlam_Preview is a DEV / ANIMATION PREVIEW clip: DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented.** Static Slam (kit matrix 3.3) is not implemented in gameplay and must not be wired from this clip. The matrix timing (0.45 s windup, about 14 frames) is used as an animation reference only; no number is written into `src/`. Markers SlamStart 0, Impact 14, Recovery 17 are presentation cues only; frames 14-16 hold the impact pose (Ink Snap potential).

Audit (first pass): carry gap min 1.36 (Carry) and 1.46 (CarryRun), face never hidden by the pumpkin; max stretch 1.51 (Slam preview, Ready 1.51), all other clips <= 1.46 (knee front folds are the worst edges). Known for the correction round: the carry reads near-symmetric (wood fist under / mitten steadying is not yet distinct), and the Slam and Ready knee folds sit at about 1.5.
