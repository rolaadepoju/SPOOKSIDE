# Witch production: "The Hat That Walks"

> **Production location (2026-10-13).** The Witch presentation now lives in the production client: `src/client/Presentation/Monsters/Witch.luau` (profile and the only production copy of the clip ids), on the shared `src/client/Presentation/MonsterAnimBase.luau`; the imported skin template is `assets/skins/SS_Witch_Default_FBX.rbxmx` (ReplicatedStorage.MonsterSkins) driven by `Presentation/SkinRig`. References below to `WitchAnim`, `SkinImported` and `spikes/character/shared/` describe the spike history. See [[PRESENTATION_ARCHITECTURE]] §10.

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
| Studio validation, round 1 | PARTIAL: import, neutrality and VFX pass; 3 skin fixes and 4 clip rebuilds wait on two user actions | below; `art/renders/witch/studio/s1_*` |
| Studio validation, round 2 (runtime) | PASS except the 2-client run (needs the Studio Test UI) | below; `art/renders/witch/studio/s2_*` |
| Studio validation, round 3 (2-client gate) | PASS | below; `studio/s3_*` |
| **Status** | **PRODUCTION-READY DEFAULT WITCH** (pending phone and performance) | below |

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

## Studio validation, round 1 (2026-10-11)

**Environment:**
- The `character-spike.rbxlx` Studio session.
- The Witch had already been imported by the user (`Workspace.SS_Witch_Default`). I validated that model and **did not run the 3D Importer**: no desktop control was available to confirm Upload OFF on screen.
- The import was moved, not deleted, to `ServerStorage.WI_Import`. A prepared copy became the skin template `ReplicatedStorage.SpikeAssets.SS_Witch_Default_FBX`.
- The Rojo plugin wasn't connected and can't be clicked from here. Spike sources were mirrored from the repo through a localhost-only read server, with `HttpEnabled` switched on only inside each sync call and restored to `false`. Every synced file was checked byte-for-byte against the disk.

**Spike code** (`spikes/character/`, not production `src/`):

| File | Change |
|---|---|
| `SkinImported.templateFor` | Per-monster skin templates (`SkinImport_witch`), so the Witch and the Werewolf can stand side by side |
| `WitchAnim.luau` | Presentation controller. Clips with explicit priorities (Idle, Movement, Action, Action2). Hex Gust starts from the authoritative `gsAt`, and its gust fires on `gsFired`. Carry tether held by the casting hand. Ragdoll fades the tracks; get-up blends back. |
| `Presentation.hexTelegraph` / `hexGust` | Magenta outline of the authoritative cone during the 0.2 s windup, then three S-curl ribbons unfurling from the casting hand (beams only, LightEmission 0.4, gone in 0.48 s) |
| `WerewolfReview.keyframeSequence` | Accepts another monster's sampled clip |

**Results:**

| Check | Result |
|---|---|
| Real import: look | **PASS**, with the defects below. It reads beside the Werewolf as the same game: hat with patch and band, carved-light face, cream glove, stitched hem (`studio/s1_import_beside_werewolf.jpg`). |
| Bones | **DEFECT → FIXED in Blender.** The import has 23 of 28 bones: the importer prunes leaf bones with no weights (Head, both lower legs, both feet), so the Studio SkinValidator fails `BONE_MISSING` ×5. `build_witch.keep_contract_bones` now gives them small real influences: a hem kick at each foot, and a touch of Head on the robe ring hidden under the brim. Validator PASS (7,797 tris); FBX round-trip 28 bones, 22 body bone groups. |
| Sockets | **PASS**: 7 Attachments in `RootPart` |
| Materials | **PASS**: the body `SurfaceAppearance` has Color + Roughness; the glow has an emissive mask (strength 1.5). |
| Glow | **DEFECT → FIXED in Blender**: it blew out to white. The glow palette is now more saturated candle-yellow to amber. |
| Hat | **DEFECT → FIXED in Blender**: a hole into the crown interior showed above the brim, because the deleted crown-base cap left the tilted base ring open. The cap is kept now. |
| Studio SkinValidator | **FAIL** on this import: bones (fixed above, needs re-import) and an advisory carry gap of 0.46. The advisory gap is the hat's bounding box top (`triangles=0`: the Studio check can't read mesh data). The authoritative Blender mesh check is 1.74 at rest and 0.49 at the throw. Bounds and sockets PASS (top 6.98, width 4.68). |
| Gameplay neutrality, real Witch skin on every actor | **PASS**: mass 14.2551; heavy 37.128 (36.721–37.332); light 5.961–6.566; ragdoll 0.748 s; 0 visual query hits; player heavy 36.73 studs, ragdoll 0.75 s, upright again. All match the Werewolf and no-skin baselines. |
| Hex Gust, authoritative | **PASS**: the client sees the server release 0.199 s after the cast (WINDUP 0.2), which matches AttackRelease at f6 |
| Hex Gust VFX | **PASS**, with one tuning change: the telegraph outline was too thin at gameplay distance, so its width went from 0.16–0.2 to 0.3–0.36. The ribbons read as curls from the casting hand, with no white flash and no particles; the pumpkin and the Werewolf stay readable (`studio/s1_hex_telegraph.jpg`, `s1_hex_gust.jpg`). |
| **Uploaded clips** (137690384224461, 127365813959015, 117605532114064, 136103635026885) | **FAIL: they can't be used.** Studio's FBX animation import applied the keys against a different bone rest frame than the 3D Importer's rig: LowerTorso Transform 180° and other flips. The Witch plays upside down and crushed into the ground (`studio/s1_fbx_anim_upload_flipped.jpg`). The import also dropped every marker. |
| **Rebuilt clips** | **READY, not uploaded.** `tools/blender/witch/export_witch_poses.py` samples the four actions. `WerewolfReview.keyframeSequence`, the Werewolf pipeline with zero bone error, built `ServerStorage.WI_Anim.SS_Witch_{Idle,Run,Carry,HexGust}` on the real import: loop flags, priorities, Carry with hips, legs and root at weight 0, and markers (Run 2, Hex Gust 6). Applying their Pose transforms to the real skin gives the correct idle, run, Hex wind-up / release / follow-through and carry poses (`studio/s1_keyframesequence_poses.jpg`). |
| Runtime clip playback, markers on real tracks, 2-client test, carry and ragdoll transitions with clips | **BLOCKED** on the rebuilt clips being uploaded. The 2-client launch also needs the Studio Test UI, which isn't reachable from here. |

**Session-only state:** `ServerStorage.WI_Anim` (rebuilt KeyframeSequences), `WI_Import`, `WI_Review` and `SpikeAssets.SS_Witch_Default_FBX` live in this Studio session. They survive only if the place is saved. To rebuild the clips:
1. Run `export_witch_poses.py`.
2. Serve the JSON on localhost.
3. Call `WerewolfReview.keyframeSequence(template, name, loop, priority, mask, clip)` for each clip.

## Resume point (2026-10-11, after Studio round 1)

**Two user actions, in one Studio sitting:**
1. **Re-import** `art/export/witch/default/SS_Witch_Default.fbx` (28 bones, the hat and glow fixes) with **Upload to Roblox unchecked**, verified on screen. Replace `SpikeAssets.SS_Witch_Default_FBX` with the new import after `SkinImported.prepareTemplate`.
2. **Save to Roblox** the four KeyframeSequences in `ServerStorage.WI_Anim`, with Creator **RolaWorks**, verified on screen.
   - Overwriting the four existing asset IDs keeps `WitchAnim.CLIPS` valid.
   - New IDs need a one-line `CLIPS` update.
   - The rig rests are unchanged by the fixes, so these sequences are valid on the re-import too. They don't key the five newly kept bones, which therefore hold rest.

**Then (agent):**
- the Studio SkinValidator on the new import;
- runtime playback of all four clips;
- marker timing;
- carry with movement;
- ragdoll and get-up transitions;
- the 2-client test (needs the Test > Clients UI);
- the night lighting look;
- then mark **PRODUCTION-READY DEFAULT WITCH**.

## Studio validation, round 2: runtime (2026-10-11)

**User actions done:**
- Re-imported the fixed FBX: it is now the template `SpikeAssets.SS_Witch_Default_FBX`. The v1 template and the source import were moved to `ServerStorage.WI_Import`.
- Uploaded the rebuilt KeyframeSequences under RolaWorks.

| Clip | Asset ID |
|---|---|
| Idle | 96794988229251 |
| Run | 133635730011759 |
| Carry | 106303553708436 |
| Hex Gust | 131123373436817 |

`WitchAnim.CLIPS` is updated. The broken first uploads are no longer referenced.

| Check | Result |
|---|---|
| Skin: re-import | **PASS**: 28 bones (12 `X_`), 7 sockets, body Color + Roughness `SurfaceAppearance`, glow emissive mask (1.5). The glow now reads candle-yellow, and the hat hole is gone. Studio SkinValidator: bones, bounds (top 6.98, width 4.68) and sockets PASS. The only flag is the advisory bounding-box carry gap of 0.46; the exact Blender mesh check is 1.74 at rest and 0.49 at the throw (rig contract: the Blender check is authoritative). |
| Gameplay neutrality, new skin on every actor | **PASS**: mass 14.2551; heavy 37.306 (37.254–37.332); light 5.961–6.566; ragdoll 0.749 s; 0 visual query hits |
| Idle | **PASS**: only the new clip plays (Idle priority, 2.40 s), looping seamlessly. Upright (LowerTorso Transform 0°; the first upload was 180°). The hat tip sways 0.17 studs a beat behind the bob. Casting hand ready, glowing face, blink. Reads as a creature, not stock Roblox (`studio/s2_runtime_idle_beside_werewolf.jpg`). |
| Run | **PASS**: 16 studs/s ground speed; the run plays at 1.33× at full weight, with idle at 0. Forward lean, swinging casting arm, hat lagging back. The feet are under the robe, so no sliding is visible; the hem kicks with the stride (`s2_runtime_run.jpg`). |
| Carry | **PASS**: the upper-body carry plays at full weight over the run, and over idle when standing. Face visible, palm-up hand holding the amber curl tether, pumpkin clear above the hat, beacon on (`s2_runtime_carry_front.jpg`). Nearest hat bone to the pumpkin centre is 2.5 studs. Note: this spike place carries at (0, 4.5, 0); the contract point (0, 5.5, −1.5) is proven in Blender. |
| Hex Gust | **PASS**. Anticipation: fist drawn in, brim lowered over the face, torso wound. Release and follow-through: torso unwinds, the casting hand leads the sweep, the hat tip trails a beat behind. Recovery settles back to idle (`s2_runtime_hex_anticipation.jpg`, `s2_runtime_hex_follow.jpg`). |
| Markers (real track, against the authoritative release) | **PASS**: WindupStart 0.014 s; AttackRelease, VFX and SFX 0.198 s; server release seen at 0.199 s (1 ms apart); CameraImpulse 0.231 (authored 0.233); Recovery 0.464 (authored 0.467). Gameplay never waits on them: the server Sim fires the gust at `gsAt`, and markers are only logged and used for presentation. |
| Hex Gust presentation | **PASS**: the thickened magenta cone outline reads at an elevated gameplay angle, and the curl ribbons start at the casting hand. No white flash, no particles; opponents and the pumpkin stay readable, including with several Witches together (`s2_runtime_hex_vfx_pack.jpg`). |
| Transitions | **PASS**. Timeline: idle → idle + carry → ragdoll (0 tracks for 0.75 s) → idle → re-grab → carry again. At most 2 tracks; none stuck or doubled. Knock 28.7 studs, upright again. |
| Remote actors | **PASS** for server-driven, replicated actors: the dummies wear the Witch skin and animate from replicated state alone, through the same `WitchAnim` path a remote player uses |
| **2-client test** (server + 2 player clients) | **NOT RUN**: launching it needs Studio's Test > Clients and Servers UI, which this session can't reach |
| Warnings and errors | **None** in the output (greybox gameplay logs only) |

**Status: RUNTIME-VERIFIED, one check outstanding.** Every runtime check passes except the true 2-client run. The status becomes **PRODUCTION-READY DEFAULT WITCH** (pending phone and performance) once that passes.

## Resume point (2026-10-11, after Studio round 2)

**One user action:** in Studio, Test → Clients and Servers → 2 players → Start.

**Then (agent):**
1. Drive the server and both client windows through the Studio MCP and set `SkinMode = V2import` and both players to `mon = witch`.
2. Check:
   - remote Witch animation on each client;
   - visual-body drift (probe `maxDrift`);
   - hat secondary motion;
   - ragdoll and get-up;
   - no stuck or doubled tracks;
   - carry resume.
3. Then mark **PRODUCTION-READY DEFAULT WITCH** and begin Ghost silhouette exploration only.

## Studio validation, round 3: 2-client gate (2026-10-11)

**Setup:** Studio Test with a server plus 2 player clients (launched by the user). The agent drove all three windows through the Studio MCP. Both players wear the Witch skin (`mon = witch`, `SkinMode = V2import`).

| Check | Result |
|---|---|
| Both clients build the Witch skin | **PASS**: each client built `Player1` and `Player2` Witch skins (plus the dummies) |
| Idle replicates | **PASS**: both clients play the new idle for both players, in phase |
| Run replicates | **PASS**: Player2 sees Player1 go idle → run at 16 studs/s (full weight) → idle, with clean fades. Real keyboard input was used: a scripted `Humanoid:MoveTo` only moves the locally predicted body under Server Authority and never reaches the server. |
| Carry replicates | **PASS**. Remote timeline: idle + carry → heavy hit (drop) → ragdoll → get-up → idle → re-grab → idle + carry |
| Hex Gust replicates | **PASS**. The remote client plays anticipation → release → follow-through → recovery; the hat tip trails a beat behind. Markers on the remote client, measured from when it sees the cast: WindupStart 0.016, AttackRelease, VFX and SFX 0.198, CameraImpulse 0.231, Recovery 0.466. On the casting client: AttackRelease 0.200 against the server release seen at 0.202. |
| Server-authoritative release | **PASS**. The server fired the gust at `gsAt` ("gust 1 hit on 2: LIGHT"). The remote client sees `gsFired` at 0.266 and spawns the ribbons then, in step with the knockback it receives; nothing waits on a marker. |
| Heavy hit from idle (remote) | **PASS**: idle → ragdoll (0 tracks) → get-up (0.77 s) → idle |
| Visual-body drift | **PASS**: probe `maxDrift` 0 on both clients |
| Stuck or doubled tracks | **PASS**: at most 2 tracks per skin (locomotion plus carry or Hex Gust); none stuck |
| Hex Gust readability with the other player in the cone | **PASS**: the magenta cone outline and the curl ribbons from the casting hand read from the target's client; the pumpkin stays readable; no white flash or particles (`studio/s3_2client_hex_remote.jpg`) |
| Warnings and errors | **PASS** for the skin, animation and presentation code. The only error is Roblox's own CoreScripts `ChatScript` `SetCore CoreGuiChatConnections`, a Studio multi-client platform message unrelated to SPOOKSIDE code. |

## Final status (2026-10-11)

**PRODUCTION-READY DEFAULT WITCH**, pending real-device phone and performance validation.

**Deferred:**
- phone and performance validation on real devices;
- the night and candle lighting look in a real map (the candle `PointLight` at `SS_VFX_Core`);
- the Witch carry rule in the validator profile (forward hat secondary ≤ 5° per bone at full throw pitch, ≤ 10° at half pitch);
- the Studio SkinValidator's carry check is bounding-box-based (advisory 0.46). The exact Blender check is authoritative (1.74 at rest, 0.49 at the throw);
- the final production mesh and texture upload under RolaWorks, when the game build needs it.

**Clips (RolaWorks):**

| Clip | Asset ID |
|---|---|
| Idle | 96794988229251 |
| Run | 133635730011759 |
| Carry | 106303553708436 |
| Hex Gust | 131123373436817 |

The first FBX-import uploads (137690384224461, 127365813959015, 117605532114064, 136103635026885) are broken and superseded.
