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

## ANIMATION (phase A: authored, reviewed, exported; not uploaded or wired)

Tools: `tools/blender/patchwork/` (`patchwork_clips.py` poses and clip table, `build_animations.py`, `export_clips.py`, `review_anim.py`, `export_patchwork.py`, `roundtrip_patchwork.py`). Outputs: `art/blender/monsters/patchwork/default/SS_Patchwork_Default_Anim.blend`, `export/SS_Patchwork_Clips.json` (sampled bone transforms), `export/SS_Patchwork_Default.fbx` plus the three PNGs (relative textures); review in `docs/art/patchwork/review/anim/` (per-clip strips, `carry_sheet.png`, `anim_contact_sheet.png`, `stretch_audit.md`, `validate_skin.json`). 30 fps, in place, loops wrapped with CYCLES.

Clips: Idle 0-80; Run 0-16 (Footstep 0, 9; left step 9 frames, right 7, the wood side lands harder); Carry 0-72 (upper body only); CarryRun 0-16; Select 0-170 (ShyBeat 20, ProudBeat 70, ButtonShow 120, the door-reveal personality of kit matrix 6); Ready 0-38 (FistStamp 19); TopKeepers 0-60; Mastery 0-78 (Shrug 14, Triumph 42). Presentation strips are rendered from a 3/4-front, slightly low Monster Select camera.

Personality: the wooden arm is one stiff block, keyed late; the stuffed forearm and hand trail by 1 and 2 frames. Carry: the wooden fist is under the pumpkin bearing the weight (shoulder hiked, elbow low), the stuffed mitten steadies the left flank, the torso leans to the wood side.

**SS_Patchwork_StaticSlam_Preview (0-54) is a DEV / ANIMATION PREVIEW clip: gameplay PROPOSED (kit matrix 3.3), NOT implemented, and must not be wired from this clip.** The matrix timing is an animation reference only; no number is written into `src/`. Arc: crouch, the wooden arm hauled up and behind the head with the body wound back onto the toes (stuffed arm forward as counterweight), a top hold at f12, the drop, impact f14 (fist driven into the ground in front, knees deep, torso folded, head ducked) held f14-16, then the fist drags up and the body settles with overshoot. Markers SlamStart 0, Impact 14, Recovery 17 are presentation cues only.

Audit: carry gap min 1.25 (Carry) and 1.23 (CarryRun), face never hidden by the pumpkin; max edge stretch 1.57 (Slam preview), Ready 1.55, Select 1.53, CarryRun 1.50, others <= 1.49 (knee fronts and arm folds). FBX round trip (fresh background Blender): 17 bones, 8 _Att socket markers, both materials with their textures; `validate_skin.py` RESULT PASS.
