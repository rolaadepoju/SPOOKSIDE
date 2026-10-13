# Werewolf production log: "The Hunchback Hunter" (default skin)

> **Production location (2026-10-13).** The Werewolf presentation now lives in the production client: `src/client/Presentation/Monsters/Werewolf.luau` (profile and the only production copy of the clip ids), on the shared `src/client/Presentation/MonsterAnimBase.luau`; the imported skin template is `assets/skins/SS_Werewolf_Default_FBX.rbxmx` (ReplicatedStorage.MonsterSkins) driven by `Presentation/SkinRig`. References below to `WerewolfAnim`, `SkinImported` and `spikes/character/shared/` describe the spike history. See [[PRESENTATION_ARCHITECTURE]] §10.

- **Branch:** `art/werewolf-production`
- **Rules:** `docs/art/art-bible.md` and `docs/art/rig-contract.md`
- **Status words:** VERIFIED / IMPLEMENTED, NOT YET VERIFIED / UNPROVEN

All renders live in `art/renders/werewolf/` (Git LFS). They come from background Blender only.

## Pass A: silhouette exploration (done 2026-10-08)

**Scripts:**
- `tools/blender/werewolf/blockout_variants.py` (round 1)
- `tools/blender/werewolf/blockout_round2.py` (round 2)

**Sources:** `art/blender/monsters/werewolf/explore/*.blend`

**Contract limits checked on every variant** (Blender space): front reach y ≥ −1.76, width ≤ 6.31, height ≤ 8.19, and nothing within 1.75 of the carry point (0, −1.5, 8.69). All passed.

### Round 1: five rough blockouts

| Variant | Idea |
|---|---|
| V1 Gorilla Hunch | massive hump, knuckle-low arms |
| V2 Barrel Brute | chest-led, no hump |
| V3 Lean Stalker | arched back, long limbs |
| V4 Crescent Hunch | C-curve hump over a low, forward head, Popeye forearms, curl tail |
| V5 Mane Triangle | mane collar on a narrow waist |

**Renders:**
- `passA_silhouette_{front,34,side}.png`
- `passA_shaded_{front,34}.png`
- `passA_gameplay.png`
- `passA_thumb.png`

**Critique:**
- At gameplay distance and thumbnail size, V1, V2, V4 and V5 read as gorilla, bear or "Michelin man", not wolf.
- V3 read most wolf-like, because its tall ears and snout survive, but it lost the mass.
- V4's crescent hunch was the most distinctive "Hunchback" shape in side and 3/4 views, but its hump hid the head and ears from the front.
- All legs read as stacked R15 capsules.
- V1 and V4 tails curled upward like a flexed arm.

### Round 2: refine V4 and compare

**Variants:**
- **V6 Hunter:** V4's crescent mass with the hump lowered so tall, outward-swept ears break above it; a projecting snout and jaw; carved fur clumps (shoulders, back ridge, cheeks, elbows, hip skirt); haunch legs; a low tail ending in a curl. The body is voxel-remeshed and smoothed into one sculpted mass.
- **V7 Prowler:** V6 with the head 0.25 lower and longer arms.

**Renders:** `passA2_*.png`.

### Decision: V6 body with V7's lower head

**Why it's strongest:**
1. Black silhouette: it is the only one that reads as *wolf* (ears plus snout) and *hunchback* (crescent hump above the head) at once, from every angle.
2. The ears survive at thumbnail and gameplay distance; in round 1 they vanished.
3. The curl-tipped tail reads as a tail, not an arm, and carries the Curl motif.
4. The mass is top-heavy and predatory, and the shoulders hide the R15 torso.
5. It stays well inside every contract limit, with a carry distance of 3.07 or more.

**Weaknesses found by self-critique, to fix in the production build:**
- The fur clumps are straight cones and read as spikes or armour (Bowser), not fur. They need curved, teardrop "carved clumps", with curls on only a few tips.
- The snout is a stubby nub. It needs a broader, longer wedge with a nose and brow, inside the reach limit.
- The legs are thin stems with flat disc feet. They need thicker shins, a fur skirt over the hip joint, and chunky paws with toe pads.
- The hands read as boxing gloves. They need broad paws with knuckle bumps and longer, curved claws.
- V7's lower head is more predatory in side view, so it's adopted.

## Pass B (rig fit) and Pass G (deformation suite), first round (2026-10-08)

**Status:** IMPLEMENTED, Blender evidence only. Not yet verified in Studio.

**Scripts:**
- Builder: `tools/blender/werewolf/build_werewolf.py`. Its output is `art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend`.
- Review renders: `tools/blender/werewolf/render_review.py`, with poses from `tools/blender/werewolf/poses.py`.

**Rig:**
- The frozen R15 gameplay rig is unchanged.
- Cosmetic `X_` bones, all rest-pose safe, chain depth ≤ 3:
  - `X_Tail_01..03`
  - `X_Ear_L/R`
  - `X_Jaw`
  - `X_Brow_L/R`
- All seven sockets travel as markers.

**Validator:** `validate_skin.py` gives **PASS**.
- 7952 triangles (≤ 8000).
- Carry gap 2.41 (≥ 1.75).
- Bounds (−2.18, −1.73, 0) to (2.18, 2.80, 5.43).

### Deformation history

| Round | Weighting | Result | Renders |
|---|---|---|---|
| g1 | heat weights (ARMATURE_AUTO) | **FAIL**: massive leakage. Thigh/hip webs stretched to the wrists in arms_up and shoulder_extreme; arms_forward dragged the hump, head and chest. | deleted |
| g2 | authored region weights: each sculpt primitive declares the bones it may follow; vertices blend only within their nearest primitive's region, then are smoothed over adjacency | Leakage gone, but **webbing remained**. Root cause was fused geometry, not weights: the single voxel remesh welded the hanging forearm to the haunch. | deleted |
| g3/g4 | separate remesh **shells** (core, left arm, right arm; arm roots sink into the torso-biased shoulder mass), weighted per shell; surface fur pieces copy the body weights at their sunk base as a whole | **PASS (visual)**: no webbing and no candy-wrapping in arms up, forward and back, shoulder extreme, elbows bent, crouch, twist, the 5 Pounce keys, heavy hit and both ragdolls. | `g4_<pose>_{front,34}.png` |

### Known weaknesses (next round)
- With arms forward, the shoulder shingles bunch where the shoulder mass carries arm weight. Readable, but lumpy.
- The arm shell interpenetrates the shoulder mass at shoulder-extreme angles. It is hidden by the fur shingles in the 3/4 view, but needs a check in the side view.
- The review camera is fixed on the origin, so `pounce_flight`, `pounce_impact` and `pounce_recover` partly leave the frame. The camera should track the root (tooling fix).
- The cream panel's edge is jagged because paint is per face. Pass E will replace it with smooth texture masks.
- Budget headroom is only 48 triangles. Any further accents must be paid for elsewhere.

## Pass C: face and expressions, round 1 (2026-10-08)

**Status:** PARTIAL.
**Sheet:** `sheet_c1_faces.png`, in order Idle, Hunting, Attack, Hit, Victory. Single shots are `c1_face_<expr>_face.png`.

### Bugs found and fixed
- **Jaw opened upward through the snout.** The rotation sign in `poses.apply_face` was inverted; it is fixed now.
- **Accent pieces were mislabelled** (the nose was skinned to `X_Jaw`, giving a black streak when the jaw moved). Root cause: `bmesh.ops.create_uvsphere` frees pole vertices, and later pieces reuse those slots, so index ranges overlap. `Accents` now tags every vertex and face with an int `piece` layer instead of using index ranges, and paint and bones come from the piece id. A check found no face-bone vertex more than 1 stud from its bone.
- **The review face camera now follows the posed head,** and the body cameras follow the posed root.

### Acting
| Expression | Pose |
|---|---|
| Idle | relaxed; ears slightly up; lip line visible |
| Hunting | head down, V brow, ears pricked forward |
| Attack | roar, with the head pitched up |
| Hit | head snapped sideways and twisted; startled raised brow; ears pinned flat |
| Victory | smug cocked head, sly lowered brow, ears up, small open grin |

Attack needs the pitch-up: at neutral head pitch, the jaw swings down into the chest mass and is hidden. **Animation note:** attack reads come from head pitch plus jaw, never from jaw alone.

An upper mouth plate and throat (dark red, on Head) now sit between the snout underside and the jaw, so the open jaw reveals a cavity instead of a floating lip ring.

### Weaknesses
- At jaw angles of 30° or more, the lower jaw separates from the upper muzzle and the cream chin or chest shows in the gap. The fix is to skin the body's lower muzzle partly to `X_Jaw` (cheek-skin blend) and move the jaw pivot back and up (next round).
- The eyes have no lid or squint control. Hit and Hunting rely on the brows alone. A candidate is an `X_Lid` bone, or texture swaps in Pass E (TO VALIDATE).

## Pass D: fur language under light, round 1 (2026-10-08)

**Status:** PARTIAL.
**Script:** `tools/blender/werewolf/lighting_test.py`. It renders EEVEE with AgX tonemapping; Roblox's tonemapper is TO VALIDATE.

**Light rigs:**
- neutral studio
- `moon`: back moon plus rim
- `moonkey`: front-quarter moon plus rim
- `warm`: candle side light plus moon fill
- a gameplay-distance moon shot

**Renders:**
- Round d1 used the first preview palette.
- Round e1 used the baked textures: `sheet_e1_lighting.png`, `e1_<rig>_{34,face}.png` and `e1_moon_gameplay.png`.

**Findings:**
- **Neutral:** the d1 palette went grey-taupe, so Pass E raised its saturation. The e1 neutral read is warm brown with a crisp cream bib.
- **Back moon:** the front falls into shadow and the read is silhouette plus amber eyes plus bone claws. At gameplay distance on a lit ground, this is a strong, intended "something's out there" read.
- **Front-quarter moon:** the big forms, cast shadows from the shoulder clumps, and the cream panel all read. Clump-tip lightening (carved light on the tips) is present, but **too subtle**, so the fur language is still carried mostly by silhouette. That is acceptable for the 60% big-shape layer; the 30/10 clump layers are under-read.
- **Warm side light:** the best of the four. The rust undertone and clump cast-shadows give the intended storybook warmth.

**Next:** stronger tip value steps (2–3 flat bands instead of a gradient, the painted-vinyl way), and 2–3 more medium clumps on the forearms and hips if the budget allows.

## Pass E: material and texture, round 1 (2026-10-08)

**Status:** IMPLEMENTED (Blender evidence). The Studio look is NOT YET VERIFIED.

**Script:** `tools/blender/werewolf/bake_textures.py`. Run it after every build.

**Outputs:**
- `art/textures/werewolf/default/SS_Werewolf_Default_Color.png` (1024²) on `M_Werewolf_Default_Fur`.
- `SS_Werewolf_Default_Eyes.png` (256²) on `M_Werewolf_Default_Eyes`.
- That is 2 materials, within the ≤ 2 `SurfaceAppearance` limit.

**How the body is painted:**
- Body regions are smooth object-space masks, replacing the stair-stepped per-face paint:
  - a cream chest panel with a carved zig-zag notch edge
  - a cream muzzle
  - a dark hump back and dark shins
  - a rust undertone low on the body
- Accents use their piece colour, with a base→tip gradient (dark sunk base, lighter point; bone claws darker at the root).
- Large-form AO is baked in at 60%.

**Pipeline notes:**
- The eyes are amber (1, .62, .08) and emissive in Blender. They are a small area, so the telegraph-colour rule (no *large* emissive regions in reserved colours) holds. How the eyes glow in Roblox (`SurfaceAppearance` has no plain emission) is **TO VALIDATE**.
- UVs are a smart projection: many islands, ~0.4% margin. Fine for flat painted colour; a hand-tidied layout would be needed for any painted detail pass.

## Pass F: validation and export, round 1 (2026-10-08)

**Validator:** `validate_skin.py` gives **PASS**.
- 7946 triangles, 2 materials.
- Carry gap 2.41.
- Bounds (−2.18, −1.73, 0) to (2.18, 2.80, 5.43).

**FBX export:** `export_skin.py` writes `art/export/werewolf/default/SS_Werewolf_Default.fbx` (gitignored build output). A round-trip re-import in background Blender found:
- 24 bones, including all 8 `X_` bones.
- 7 `_Att` socket markers.
- The body mesh with 23 bone groups and UVs; the eyes mesh.
- Both materials, referencing the 1024² and 256² textures.

**Studio local import:** **NOT YET VERIFIED, deliberately not attempted unattended.**
- The 3D Importer's modal queue keeps per-item "Upload to Roblox" settings (spike finding).
- One wrong checkbox would upload a production monster asset, which is a hard-stop item.
- This is the first thing to do with a human present: Import 3D, **Upload unchecked**, then check skinning against the R15 driver, the sockets, and how the textures and `SurfaceAppearance` look.

## Pass H: custom animation, round 1 (2026-10-08)

**Status:** PARTIAL. Blender keys only; NOT YET VERIFIED in Roblox (no import and no upload).

**Script:** `tools/blender/werewolf/build_animations.py`.
- Output: `art/blender/monsters/werewolf/default/SS_Werewolf_Default_Anim.blend`. The skin .blend is never saved by this script, so the skin export stays animation-free.
- Sheets: `sheet_h1_{idle,run,pounce}.png`.

**Clips** (30 fps, on the frozen gameplay rig plus `X_` bones):

| Clip | Length | Content |
|---|---|---|
| `SS_Werewolf_Idle` | 72 f loop | A heavy breathing hunch. Root rise 0.06; the torso straightens on the in-breath; the head drifts and turns. Tail sway and ear/brow/jaw breathing are the secondary motion. |
| `SS_Werewolf_Run` | 20 f loop | A heavy forward-leaning lope: opposite arm and leg; the root dips at contact and rises at passing. `Footstep` markers at f0 and f10. In place (the root is server-driven). |
| `SS_Werewolf_Pounce` | 34 f | Keyed to the server-authoritative greybox timing (`SimConfig.ABILITIES.wolf`: WINDUP 0.15 s, DURATION 0.35 s). Anticipation f0–4 lands inside the windup. `AttackRelease` and `TrailOn` at f5; flight f5–15; launch uses a BACK overshoot. `Impact` and `CameraImpulse` at f16, a CONSTANT hold (hit-stop feel). `TrailOff` at f17. `Recovery` from f22 back to the idle pose at f34. |

**Hitbox honesty:** the still Pounce key poses exaggerate root travel (up to 1.3 studs) for silhouette review. The clip clamps horizontal root drift to ≤ 0.35 studs, because the server moves the `HumanoidRootPart`, and a larger drift would put the visual ahead of the hitbox. Vertical root offsets (crouch, lift) are kept.

**Weaknesses and TO VALIDATE:**
- Whether FBX pose markers come through Roblox's animation import as `KeyframeMarker`s is TO VALIDATE. Fallback: author the markers in the Animation Editor.
- The run has no paw follow-through or spine wave yet, and the tail lags in idle only. Next round: offset the tail and ears 2–3 frames behind the torso in the run and the Pounce.
- With arms forward, the lope's shoulder shingles bunch (the Pass G weakness) and show in the side view.
- The anticipation has only 4 frames to read. That is very fast at gameplay distance; it relies on the 0.15 s server windup plus the telegraph VFX. A longer readable anticipation would be a gameplay change (not an art decision), so it's flagged for design.

## Pass I: INK SNAP impact prototype, Pounce (2026-10-08)

**Status:** PROTOTYPE (Blender render). Not implemented in Roblox; production `src/` is untouched.

**Script:** `tools/blender/werewolf/ink_snap_prototype.py`. The victim is a placeholder capsule.
**Sheet:** `sheet_i1_inksnap.png`. Single frames: `i1_<beat>.png`.

| Beat | Frame (30 fps) | Treatment |
|---|---|---|
| pre | f15 | Normal night shading; the claws arrive. |
| **ink** | **f16 = `Impact`** | The world goes ink-plum (no white). The attacker becomes a flat ink silhouette (amber eyes stay lit). The victim becomes a pale exaggerated silhouette: squashed across, stretched away, tilted back. Three cream claw-rake shards follow the attack direction, with a warm local light pulse. |
| hold | f17 | Hit-stop hold. Colour returns, the world is still plum-tinted, the shards are still bright and the pulse is at half. |
| follow | f19 | Normal shading. The shards stretch and fade; the victim launches into the ragdoll. |
| settle | f24 | A clean read again. |

**Safety:**
- One ink frame per heavy hit: a Pounce has a 7 s cooldown, so this stays far below 3 Hz.
- No full-screen white. The brightest element on the ink frame (the victim fill) was dimmed after review so it never reads as a flash.

**Roblox implementation sketch (for the presentation framework, client only):**
- Trigger on the **server-authoritative impact event**, never on a client animation marker.
- **Plum world:** a `ColorCorrectionEffect` tween (TintColor toward plum, brightness −0.15, contrast +0.2) for 2 frames, then ease back over about 0.15 s. Local to the attacker's and victim's clients, plus spectators within range.
- **Attacker ink silhouette:** a `Highlight` with an ink FillColor, FillTransparency 0 and a cream OutlineColor, for 1–2 frames.
- **Victim exaggeration:** the victim's own ragdoll launch pose, plus a 1-frame `Highlight` in pale cream at 0.4 FillTransparency.
- **Claw rakes:** 3 pre-authored crescent meshes, or a Beam with a texture, oriented along the server's hit direction. Scale-in over 1 frame, then fade and stretch over 6.
- **Pulse:** a `PointLight` at the contact, warm, ramping 0 → peak → 0 over 4 frames.
- **Camera:** an FOV punch of +5° over about 150 ms (art bible §13 heavy tier) plus a short decaying impulse of about 0.2 s (local player only, with a reduced-motion setting).

**Weaknesses:** from this camera, the attacker's mass overlaps the victim, which muddles the contact. Ink-frame staging should favour a side-on pair. The rakes are a single bright value; a two-tone cream/amber rake would add depth.

## Pass J: gameplay camera review, round 1 (2026-10-08)

**Status:** DONE for round 1 (Blender approximation of Roblox cameras). NOT YET VERIFIED in Studio.

**Script:** `tools/blender/werewolf/camera_review.py`.
**Renders:** `j1_follow.png` (follow camera, vFOV 70, about 13 studs behind the local player), `j1_wide.png`, `j1_back.png`.

**Scene:**
- 4 werewolves: rest + carrier, crouch, Pounce anticipation, arms forward.
- 2 player stand-ins.
- Moonlight plus one warm lamp.

**Findings:**
1. **Front read: PASS.** At follow distance each werewolf reads on its own: amber eye pairs, cream bib, bone claws, ears. The poses are distinct (crouch vs anticipation vs reach).
2. **Back read: PARTIAL.** Hump, crest hackles, ears and tail curl make the silhouette unmistakably *werewolf* with no eyes visible. But two overlapping werewolves merge into one dark mass, because the back fur is uniformly dark. Candidate fix: a slightly lighter, cooler rim band along the crest hackles (value separation), TO VALIDATE.
3. **Carried pumpkin: ISSUE (presentation, not gameplay).**
   - At the contract carry point (rest-pose height about 8.7, radius 1.25), the pumpkin floats about 2.4 studs above the ear tips. In both the follow and wide views, *which* werewolf holds it is ambiguous, especially in a cluster.
   - The carry point is gameplay-locked, so the fix belongs to presentation:
     - (a) a custom **carry pose** (arms raised and splayed toward the pumpkin, head tilted up) for the carry animation slot;
     - (b) a subtle tether/glow linking the pumpkin to the carrier's `HatAttachment`;
     - (c) a carrier-only ground ring in the pumpkin's colour.
   - Recommend (a) plus (b). Design should confirm whether the gap may shrink; that would be a gameplay change, so no art decision is taken here.
4. **Warm-light colour collision: minor.** Under a warm lamp, the rust-brown fur shifts toward the pumpkin's orange family. The pumpkin's emissive keeps it dominant, but the fur's rust undertone shouldn't increase further.
5. **Ears and pumpkin: MEASURED.** `tools/blender/werewolf/carry_clearance.py` measures the posed mesh against the carry sphere. The carry point follows the root's translation, not the visual pose. Every one of the 21 review poses has a gap of at least **1.53** (the validator's rule is ≥ 0.5).
   - Rest: 2.40.
   - Minimum: `shoulder_extreme` at 1.53 (a raised paw).
   - Ragdolls: 1.56–1.62.
   - Pounce keys: 2.08–2.10.
   - Face poses: at least 2.08.

## Pass D/E: round 2, value bands (2026-10-08)

- **Change:** accent clumps now use painted-vinyl value **bands** instead of a soft gradient: a sunk base at 0.68×, the body colour, then a carved-light tip.
  - Base-fur tips go warm (`TIP_LIGHT`).
  - Dark back-fur tips go cool and moonlit (`TIP_COOL`).
- **Renders:** `sheet_e2_lighting.png`; `j1_*` was re-rendered with the new textures.
- **Result: PARTIAL improvement.**
  - Front-quarter moonlight: tip bands now read on the crest hackles and shoulder clumps.
  - Back view (`j1_back`): barely changed. The merging mass is the **dark hump body surface**, not the accents.
  - Next round: a cooler, lighter spine/crest band in the body mask, and possibly less of the dark hump region.

## Pass K: fixes round 3 and Studio validation round 1 (2026-10-10)

### Art fixes (Blender, validator PASS: 7,950 triangles, 2 materials, carry gap 2.41)

| Known issue | Cause | Fix | Result |
|---|---|---|---|
| Jaw/snout separation at wide jaw (Pass C) | The lower jaw was a separate rigid piece; the gap showed the cream chin and chest | One dark-red mouth-cavity sack plus two fur lip-corner webs, weighted Head → `X_Jaw` by height (`@jaw` pieces, `JAW_BLEND_TOP/BOTTOM`). They replace the palate plate, throat and jaw plate. | **PASS**: a continuous cavity at 38° in Blender (`k1_face_attack_*`) and in Studio (`studio/s1_face_attack.jpg`) |
| Pack merges from behind (Pass D/J) | The dark saddle covered the whole hump | A smaller dark saddle plus a cool, lighter spine band (`SPINE`) down the ridge | **PASS** in Studio night: every back keeps its own light ridge (`studio/s1_night_pack_back.jpg`) |
| Shoulder shingle bunching when the arms reach forward (Pass G) | The shoulder `@surface` clumps copied the full UpperArm share and levered upright | The arm share is damped to 35% (`SHOULDER_ARM_DAMP`); the arm slides under the clumps | **PASS**: no upright clumps (`k1_arms_forward_*`, `studio/s1_shoulders.jpg`). Residual: the shoulder ball still reads a little round in extreme reaches. |

**New carry pose** (`carry`, `carry_b`, clip `SS_Werewolf_Carry`, 72-frame loop): the paws reach up toward the pumpkin and the head tilts up. Carry gap 0.63, which meets the ≥ 0.5 rule (the 1.75 radius). The carry point is unchanged at (0, 5.5, −1.5).

### Studio validation path (spike-only, no upload)

The 3D Importer could not be driven in this session: there is no desktop-control tool, and `AssetImportService` can't be called from scripts. The Werewolf was instead rebuilt in `character-spike.rbxlx` through the spike's EditableMesh path, which is local only:
- `tools/blender/export_spike_luau.py --chunked --texture 512` writes the mesh, weights, UVs and a 512² colour-map preview. The output is JSON split into chunk ModuleScripts, because Studio caps a script's Source below 200k characters (gitignored `SpikeMeshes/SS_Werewolf_*`).
- `tools/blender/werewolf/export_studio_poses.py` samples every review pose and clip frame.
- `spikes/character/shared/WerewolfReview.luau` poses the gameplay template from those samples.
- Spike `SkinV2` gained UVs, an `EditableImage` texture, chained `X_` bones, and the carved-light eyes as separate rigid parts (`SkinEyes` Neon amber, `SkinPupils` dark).
- **Finding:** an unskinned EditableMesh part renders its vertices relative to the part origin, with no recentring.

| Check | Result | Evidence |
|---|---|---|
| Skinning on the gameplay rig (V2d driven), 24 bones incl. `X_` chains | **PASS** | `studio/s1_*` |
| Texture / colour read (MeshPart `TextureContent`) | **PASS** at day, night and dark. The painted-vinyl `SurfaceAppearance` look is **UNPROVEN** (it needs importer output). | `s1_rest_day`, `s1_dark_front` |
| Carved-light eyes | **PASS**: Neon amber plates plus dark slit pupils read at gameplay distance and in the dark preset. Neon ignores face colours, so the pupils are a separate part. | `s1_eyes_pupils`, `s1_dark_front` |
| Hidden R15 structure | **PASS**: no blocks read through | `s1_shoulders` |
| Deformation: shoulders, armpits, neck, hips, jaw, Pounce keys, both ragdolls | **PASS** (static poses through Roblox skinning) | `s1_shoulders`, `s1_pounce_keys`, `s1_ragdolls` |
| Runtime follow in play (3 actors, live knockback/ragdoll) | **PASS**: the skin follows the body | `s1_runtime_play` |
| Gameplay neutrality, werewolf skin live | **PASS**: mass 14.2551; heavy 37.534 (37.170–38.378); light 5.961–6.566; ragdoll 0.744–0.749 s; queries return 0 visual parts. All inside the no-skin spread. | Harness `neutrality(4)`, `queryCheck()` |
| Readability: front, side, back, gameplay distance, dark, 4 Werewolves | **PASS** | `s1_lineup_carry`, `s1_night_pack_*`, `s1_dark_front` |
| Carrier readability: carry pose, beacon `Highlight` and curl tether (`Presentation.carrier`) | **PASS**: the owner is unambiguous inside a night cluster, from behind and from the front | `s1_night_pack_beacon`, `s1_dark_front` |
| Ink Snap ink frame (`Presentation.inkFrame`): plum grade, ink attacker with cream rim, pale victim with a thin red outline, billboard claw slashes, warm pulse; no white | **PASS** (static frame, side and attacker camera). The release timing, FOV punch, camera impulse and sound are implemented or sketched, and **UNPROVEN** at runtime. The slashes tint pink under the plum grade. | `s1_inksnap_*` |
| Preview budget | The EditableMesh memory budget failed 2 small pupil meshes with 3 Werewolves on one client. This is a preview-path limit only; production uses imported mesh assets. | console |

**Still UNPROVEN:**
- The 3D Importer import itself: bones, 7 socket Attachments, `SurfaceAppearance`. This needs a human click with Upload unchecked, or desktop control.
- Roblox Animation playback and `KeyframeMarker`s, which need uploaded clips. That is a hard stop: Studio-only clips don't play.
- Phone readability.

**Pounce:** the anticipation already spans the whole 0.15 s server windup (f0–f4 of 4.5 frames), and the coiled pose reads strongly in Studio. Gameplay timing is unchanged.

## Pass L: real Studio 3D Importer validation (2026-10-10)

**Import:** the Studio 3D Importer was driven through desktop input automation: clear the queue, open `SS_Werewolf_Default.fbx`, and check the settings in the real UI.
- **The importer defaults Upload to Roblox to ON with Creator "Me".** It was unchecked by hand both times and verified in a screenshot before Import (`studio/s2_importer_upload_off.png`).
- All other settings match `docs/spikes/character-framework.md` §4: Custom rig, Front/Top, Stud ×1, 4.35 × 5.43 × 4.53, 8,034 polygons including the socket markers.
- A Werewolf import of unknown provenance was already in the workspace at session start. It was moved, not deleted, to `ServerStorage.WW_PrevImport`.

| Check | Result |
|---|---|
| Bones | **PASS**: 24, exact contract hierarchy plus `X_Ear_L/R`, `X_Jaw`, `X_Brow_L/R`, `X_Tail_01→03` |
| Sockets | **PASS**: all 7 Attachments in `RootPart`, positions equal to Blender within 0.001 stud |
| Skinned and rigid regions | **PASS**: the body (skinned, 4 influences) and the eyes (100% Head) follow the bones |
| Materials, first import | **DEFECT**: a colour map alone imports as a plain `TextureID` on Plastic, so the satin painted-vinyl roughness was lost. The eyes did get a `SurfaceAppearance`, because the emissive map is converted to `EmissiveMaskContent` (strength 1.5). |
| Fix | `bake_textures.py` now bakes a 512² linear roughness map per paint id (fur 0.62, cream 0.58, bone 0.45, nose 0.32, mouth 0.38) and wires it to the BSDF. The FBX carries it, and the importer builds a `SurfaceAppearance` (ColorMap plus RoughnessMap) on the body. Validator PASS, 7,950 triangles. |
| Look (re-import) | **PASS**: satin vinyl sheen on the big forms; fur shingles, crest and spine band read; emissive amber eyes with dark slit pupils; no R15 blocks read through (`studio/s2_import_*`) |
| Known fixes survive the importer | **PASS**: jaw cavity (`s2_import_face_attack`), rear spine band separating 4 Werewolves at night (`s2_import_night_pack_beacon`), shoulders with no upright clumps (`s2_import_shoulders`). The shoulder is still slightly round in extreme reach; not visibly weak, so left as is. |
| Deformation | **PASS**: identical to the preview across arms forward and up, shoulder extreme, crouch, twist, heavy hit, all Pounce keys and both ragdolls (`s2_import_pounce_keys`, `s2_import_ragdolls`) |
| Studio SkinValidator | **PASS** after template prep. Fixes made: the allowlist now accepts the importer's own Motor6D, AnimationController and InitialPoses CFrameValues; the bounds skip the importer's invisible RootPart; `SkinImported.prepareTemplate` sanitizes the raw parts. Top 5.43, width 4.35. |
| Runtime, V2import with the real skin (3 actors) | **PASS**: skins built on every client and sanitized (no collide, query or touch, massless). Mass 14.2551. Heavy 37.329 (36.913–37.720), light 5.961–6.566, ragdoll 0.748–0.749 s, 0 visual query hits. Motion suite: player heavy 36.73 studs, ragdoll 0.75 s, upright again afterwards (get-up), matching the documented no-skin value. No warnings or errors in the output. |
| Carry | **PASS**: carry pose, beacon outline and curl tether on the real import; pumpkin visible; carry gap 0.63 (≥ 0.5) at the unchanged (0, 5.5, −1.5) |
| Animation shape | **PASS (key poses only)**: idle, run contacts and passes, and Pounce f0/f4/f6/f11/f16/f19/f28 on the real import (`s2_import_anim_shapes`). The anticipation coil fills the 0.15 s windup; gameplay timing is unchanged. |
| Runtime animation playback | **NOT VERIFIED**: it needs uploaded Animation assets (a hard stop) |

**Ink Snap colour fix:** the claw slashes went pink/magenta because the cream core was multiplied by the plum grade. The core is now counter-tinted, (255, 90, 52) × plum ≈ (176, 41, 40), so it reads as Pounce signal red, with an ink edge and billboard brightness at 1.15. Verified on the real import from the side and the attacker camera: no white, the victim stays readable, the pumpkin is unobstructed (`s2_inksnap_red_*`).

**Status: ART/IMPORT READY.** Not runtime-animation verified.

## Pass M: runtime animation verification (2026-10-10)

**Uploads.** The clips were built in Studio as KeyframeSequences from the Blender samples (`WerewolfReview.keyframeSequence`; zero bone error against direct posing) and saved with "Save to Roblox".
- **Every dialog defaulted Creator to "Me"; each was switched to RolaWorks and verified on screen before Save** (`studio/s3_upload_creator_rolaworks.png`).
- `MarketplaceService` confirms all of them: Animation (type 24), Creator RolaWorks (group 446344096), not for sale, no price. Nothing else was uploaded.

| Clip | Asset ID | Notes |
|---|---|---|
| `SS_Werewolf_Idle` | 107371389190778 | in use |
| `SS_Werewolf_Run_v2` | 101984463401076 | in use: bounding lope (v1 83975290573336 superseded) |
| `SS_Werewolf_Carry_v2` | 118676114644979 | in use: upper body only (v1 103457365753590 superseded) |
| `SS_Werewolf_Pounce` | 133996030685822 | in use |

**Controller.** `spikes/character/shared/WerewolfAnim.luau` is the client presentation layer. It plays on the imported skin's own AnimationController, started only from replicated authoritative state: root velocity, the pumpkin's `holder`, `pwStart`, `ragEnd`.
- `SkinImported` presentation mode: the root bone follows the gameplay root and the contract bones hold rest, so clips don't stack on the gameplay body.
- Ragdoll returns the bones to physics; get-up blends back over 0.25 s.

| Check | Result |
|---|---|
| Idle | **PASS**: 2.4 s loop with identical start and end keys (no seam), heavy breathing hunch, ears and tail alive |
| Run | **FIXED, then PASS**. v1 pedalled: planted-paw speed swung −5.5 to +8.2 studs/s against a 16 studs/s walk. v2 is a 16-frame bounding lope (contact, down, push-off and suspension per side; the paw stays within ±0.09 stud of the ground for f0–f3, travelling about 10.4 studs/s), speed-matched in playback. It reads strongly at gameplay distance (`studio/s3_runtime_run_v2.png`, `sheet_h1_run.png`). |
| Carry | **FIXED, then PASS**. v1 was full-body, which froze the legs while moving. v2 keys the upper body only (hips, legs and tail at weight 0), so it plays over run. Moving carrier: the paws reach the pumpkin, the face stays visible, beacon and curl tether follow the authoritative holder, the pumpkin is obvious (`studio/s3_runtime_carry_run.png`). Carry gap 0.63 at the locked (0, 5.5, −1.5) (Blender; the spike place defaults the pumpkin to (0, 4.5, 0)). |
| Pounce, actual playback | **PASS**: anticipation coil, release, flight, contact, follow-through, recovery (`studio/s3_runtime_pounce_inksnap.png`). The authored f0–f5 anticipation is squeezed into the 0.15 s windup, so AttackRelease lands at the end of the server windup. |
| Pounce markers (against the authoritative release) | **PASS**: all 7 fire. WindupStart about −0.135 s (authored −0.15, one frame of detection latency), AttackRelease and TrailOn −0.018 to 0.000, Impact and CameraImpulse 0.362–0.367 (authored 0.367), TrailOff 0.396–0.400, Recovery 0.563–0.566. **Error ≤ 20 ms.** Gameplay never waits on them. |
| 0.15 s anticipation | **Readable; gameplay timing kept.** A one-to-two-frame coil, then an explosive launch at follow-camera distance. Marginal at long range, so it is a watch item for the human playtest, not a tuning change. |
| Ink Snap at runtime | **PASS**: the attacker's clip snaps to its contact pose on the authoritative knock (within 14 studs), so pose, Impact and the ink frame land on the real contact. Plum isolation for about 135 ms, ink silhouette with cream rim, pale victim with red outline, red slashes (not magenta), pumpkin visible, +5° FOV punch, no white or strobe. |
| Transitions | **PASS**: idle, run, carry and Pounce each go through heavy hit, ragdoll (0.75 s), get-up and back to the correct track. One playing track per Animator (none stuck or doubled). No drift: bones derive from the gameplay root. |
| Multi-client (server plus 2 clients) | **PASS**: both clients build all 4 skins and both see Player1's server-started Pounce with every marker (remote AttackRelease 0 ms, Impact 365 ms) |
| Gameplay neutrality, live | **PASS**: player heavy 36.73 studs, 0.75 s ragdoll, upright again, unchanged from no-skin |
| Warnings and errors | **None** from the skin or animation (only the MCP's own camera-reset notices) |

**Known limits:**
- The tail and `X_` bones hold rest during the 0.75 s ragdoll; tracks stop while physics owns the body.
- The camera impulse is tuned for the Custom camera.

**Status: PRODUCTION-READY DEFAULT MONSTER** for the current phase, pending phone and performance validation on real devices.

## NEXT ACTION (resume point, 2026-10-10, after Pass M)

The Werewolf is production-ready for the current phase. **Witch Production has started:** silhouette Pass A is in `docs/art/witch/witch-silhouette.md` (R2 "Squat Tower" leads). Next: a Witch round 3 on R2 (shadow-recessed eyes, a fabric bell body, a sideways lean), then clearance on the chosen blockout.

Later, for the Werewolf:
- phone and performance validation on real devices;
- tail flop during ragdoll;
- production mesh and texture upload (RolaWorks) when the game build needs it.

## Validator follow-up: inward-facing islands (2026-10-12, diagnostic only)

`tools/blender/validate_skin.py` now classifies closed islands whose faces point inward (negative signed volume) by testing their vertices against the rest of the mesh (ray parity): **enclosed** (hidden inside other geometry: WARN) or **exposed / partly exposed** (FAIL). Self-test: `tools/blender/test_inside_out.py`.

Read-only run on `SS_Werewolf_Default.blend` (background Blender, nothing saved): **53 partly exposed, 0 exposed, 1 enclosed** inward islands on `SS_Werewolf_Default_Body`, mostly mirrored ±X pairs: an ear-height pair (z≈4.7, 73 faces each), shoulder and back fur clumps (31–46 faces), four finger-claw shells at z≈1.18, three toe shells at z≈0.10, and small muzzle pieces. The imported body MeshPart has `DoubleSided = false`, so these shells are back-face culled in Roblox.

Studio close-up of an unsaved rest-pose clone (`art/renders/werewolf/validator_inward_islands_studio_2026-10-12.jpg`): ears, claws and toes read as solid with no holes; the shoulder fur shingles show dark streaks that could be painted strokes or culled back faces. **Not decisive.** The approved asset was not changed.

Next (art pass, not automatic): orbit close-ups of the shoulder shingles and ears under the production lighting; if the streaks are culling artifacts, recalculate outward normals for the flagged islands in the Werewolf builder (as the Skeleton fix did), re-export, re-import and repeat Pass L/M checks.
