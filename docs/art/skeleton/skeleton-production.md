# Skeleton production: "The Rattle Bruiser"

> **Production location (2026-10-13).** The Skeleton presentation now lives in the production client: `src/client/Presentation/Monsters/Skeleton.luau` (profile and the only production copy of the clip ids), on the shared `src/client/Presentation/MonsterAnimBase.luau`; the imported skin template is `assets/skins/SS_Skeleton_Default_FBX.rbxmx` (ReplicatedStorage.MonsterSkins) driven by `Presentation/SkinRig`. References below to `SkeletonAnim`, `SkinImported` and `spikes/character/shared/` describe the spike history. See [[PRESENTATION_ARCHITECTURE]] §10.

**Status: PRODUCTION-READY DEFAULT SKELETON** (2026-10-12), pending later phone and performance validation.

**Branch:** `art/skeleton-production`. **Quality bar:** the production-ready Werewolf, Witch and Ghost.
**Winner:** Round 2b D "Maw Bruiser" (`skeleton-silhouette.md`).

| Pass | Status | Evidence |
|---|---|---|
| Silhouette Rounds 1–2 | DONE: D Maw Bruiser | `skeleton-silhouette.md`, `art/renders/skeleton/s2b_*` |
| Rig-fit blockout | DONE | below; `rigfit_poses.png`, `rigfit_xray.png` |
| Face rig and expressions | DONE | below; `face_expressions.png` |
| Production builder | DONE: validator PASS | below; `key_poses.png` |
| Material | DONE: validator PASS | below; `mat_views.png`, `mat_moonkey_face.png`, `mat_lineup_*.png` |
| Deformation | DONE: rigid, stretch 1.000 | below; `deform_poses.png` |
| Clips and export | DONE: keys overlap-clean, FBX round-trip PASS | below; `anim_rattle.png`, `anim_run_idle_carry.png` |
| Studio import and validation | DONE: normals fixed, re-import verified | below |
| Clip upload (RolaWorks, by the user) | DONE: IDs in `SkeletonAnim.CLIPS` | below |
| Single-client runtime validation | PASS | below |
| 2-client gate | PASS | "2-client gate" below |
| **Status** | **PRODUCTION-READY DEFAULT SKELETON** (pending phone and performance) | |

## Rig-fit blockout (2026-10-12)

- **Script:** `tools/blender/skeleton/skeleton_rigfit.py` (shapes from `skeleton_round2.py`).
- **Blend:** `art/blender/monsters/skeleton/explore/SS_Skeleton_RigFit_Blockout.blend`
- **Renders:** `art/renders/skeleton/rigfit_poses.png` (rest, idle, run, carry, throw, Rattle brace, hit, ragdoll, extreme ragdoll, get-up, carry wobble; pumpkin at the carry point) and `rigfit_xray.png` (R15 in red, front and side).

**Rig:** the frozen R15 template plus `X_Jaw` (depth 2) under Head, hinged behind the jaw. The jaw is the signature, the main expression piece, and the piece that pops loose in Rattle Apart.

**Fit:** D is rebuilt around the R15 rest skeleton. Every chunk is centred on its own bone and every joint gap sits on a bone joint, so each chunk is **rigidly weighted to one bone**: nothing stretches, and the gaps open and close with the joints.
- Skull → Head; jaw → X_Jaw; barrel and shoulder caps → UpperTorso; pelvis and waist vertebra → LowerTorso.
- Upper arm, forearm, fist → the arm bones; femur, shin, boot → the leg bones.
- The oversized fists hang below the hand bones near knee height even at rest; the knuckle-walking stance is the idle **pose** (torso pitched forward, knees bent, long arms forward).
- 16 parts, 12,780 triangles at blockout density (the production builder lowers it).

| Check | Result |
|---|---|
| R15 hidden | **PASS**: the barrel covers UpperTorso, the skull covers Head; the R15 limb boxes are wider than the bones but invisible and non-colliding (hits are server distance checks around HRP) |
| Humanoid read | **PASS**: no avatar shoulders, elbows or knees; joints are bold gaps between chunky bones |
| Ragdoll | **PASS**: ragdoll and an extreme ragdoll (torso and head at limits, arms overhead, legs split) stay a readable skull, jaw, barrel and fists; no explosion, no beige pile |
| Rattle Apart prep | Rigid chunks per bone, so the collapse can separate and re-snap them cleanly; the brace pose tucks the fists in front of the skull |
| Carry clearance (gap = distance − 1.75) | rest 1.04, idle 1.09, run 1.26, carry 0.69, throw 1.33, brace 1.33, hit 1.32, ragdoll 1.03, extreme ragdoll 0.49, get-up 1.60, carry wobble 0.69 (after the face-pass skull move): **PASS** in every pose |
| Carry read | The big right fist rises beside the skull toward the pumpkin; the face and jaw stay visible |

## Face rig and expressions (2026-10-12)

- **Script:** `tools/blender/skeleton/skeleton_face.py`; evidence `art/renders/skeleton/face_expressions.png` (face close-up on top, elevated gameplay camera below).
- **No flesh, no lips:** the face is carved construction. Four X_ bones under Head:
  - `X_Jaw`: opens, clenches and skews the lantern jaw (the main expression piece);
  - `X_Brow`: tilts the brow shelf down over the sockets (squint, grit) or up (shock), and rolls it (the one-sided stubborn scowl);
  - `X_Eye_L` / `X_Eye_R`: slide the ember carved-light slits inside the sockets (focus, glance).
  - The sockets stay on the skull, so the brow lowering over them is the squint.
- **Expressions:** idle stubborn (rolled scowl, jaw set), attack grit (brow down, squint, jaw clenched), hit (brow up, jaw dropped and skewed), collapse surprise (brow high, jaw wide), victory (cocked scowl, open grin, fist up). All read from the gameplay camera.
- **Fixes during the pass:**
  - The jaw's first hinge sat above its centre, so opening swung it back into the barrel (hit and collapse lost the jaw). The hinge is now at the jaw's top-back corner, the skull sits further forward and the barrel slightly back: opening drops the chin.
  - The ember slits are larger (0.6 × 0.34 of the socket) so they read at gameplay distance.
- X bones so far: Jaw, Brow, Eye ×2 = 4; maximum depth 2.

## Production builder (2026-10-12)

- **Builder:** `tools/blender/skeleton/build_skeleton.py` → `art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend`; key poses `art/renders/skeleton/key_poses.png` (idle stubborn, run grit, carry victory, throw grit, hit, collapse surprise).
- **Two meshes** (a Roblox MeshPart carries one SurfaceAppearance; only the ember slits glow):
  - `SS_Skeleton_Default_Body`: every bone chunk, each a separate island weighted 1.0 to its own bone;
  - `SS_Skeleton_Default_Face`: the ember carved-light slits on `X_Eye_L/R`.
- **Budget:** resolution scales with piece size (`skeleton_round2.ADAPT`), so teeth, knuckles and sockets stay cheap while the skull dome and jaw keep their curve; fewer rib-band and shaft segments. 12,878 → **7,230 triangles** (body 7,134, face 96).
- **Validator:** RESULT PASS, 2 materials, carry gap 1.54, bounds x −2.36..2.10, front −1.71, top 6.01.
- **Bones:** 16 contract + `X_Jaw`, `X_Brow`, `X_Eye_L`, `X_Eye_R` = 20; maximum X depth 1 (all under Head). Every leaf bone carries geometry, so the 3D Importer can't prune one (the Witch lesson).

## Material (2026-10-12)

- **Bake:** `tools/blender/skeleton/bake_skeleton.py` on the builder output (re-run after every `build_skeleton.py`; it consumes the builder's region attributes). Shared helpers from `bake_witch.py`.
  - `SS_Skeleton_Default_Color.png` (1024²): warm toy-ivory bone, a duller shade bone on the pelvis, sternum and spine, dark plum cavities (sockets, nose, mouth, barrel core), cool-mauve down planes, a warm lift on top planes, carved edges catching light, soft crease darkening, large-form AO.
  - `SS_Skeleton_Default_Roughness.png` (512²): bone 0.45, shade bone 0.5 (art bible: bone 0.35–0.5), cavities 0.85.
  - `SS_Skeleton_Default_Face.png` (64²), colour and emissive: saturated ember amber on the carved-light slits only (a pale colour blows out to white at the importer's emissive strength, the Ghost lesson). No cyan: that is the Ghost's Phase signal.
- **Review:** `tools/blender/skeleton/review_skeleton.py`, EEVEE, the shared neutral and moonlight rigs. Evidence: `mat_views.png` (neutral 3/4; moon 3/4, front, side, back), `mat_moonkey_face.png`, `mat_lineup_gameplay.png` and `mat_lineup_close.png` (beside the production Witch, Werewolf and Ghost).
- **Fix during the pass:** the first bake's ivory went cold grey under moonlight, close to the Ghost's pale milk-glass value, and its bone roughness (0.55) sat outside the art bible range. The ivory, top, edge and shade colours are warmer, the shadow planes cool mauve instead of blue-grey, and the roughness lowered. Under moonlight the Skeleton now reads warm bone-cream against the Ghost's lavender, the Werewolf's brown and the Witch's teal.
- **Validator:** RESULT PASS after the bake: 7,230 triangles, 2 materials, carry gap 1.54, bounds unchanged.
- **Same game:** chunky carved toy forms, carved-light ember eyes, the same moonlight; a distinct value and hue identity in the lineup.

## Deformation (2026-10-12)

**Script:** `tools/blender/skeleton/deform_skeleton.py`. Evidence: `deform_poses.png` (the rig-fit suite, Rattle brace and brace-open, victory, and three R15 extremes: arms up, shoulders back, legs split).

- **Edge stretch** (the Witch metric, posed / rest): **1.000 min and max in every pose.** Every chunk is rigid on one bone, so nothing stretches; this verifies the weighting.
- **Chunk interpenetration** is the Skeleton's real deformation risk. The script counts triangle overlaps between chunks on different bones (BVH), new against rest:
  - **Clean:** idle, Rattle brace-open, shoulders back, legs split.
  - **Authored rig-fit reference poses** (run, carry, throw, Rattle brace, hit, get-up, carry wobble, victory): fists and forearms pass through the jaw and skull, and the fists graze the shins in the run. These are blockout reference poses, not clips. **Rule for the clip pass:** every authored key must have zero new overlaps.
  - **Physics-only poses** (ragdoll, extreme ragdoll, arms up): overlaps are accepted. The visual skin has no collision; the R15 ragdoll limits govern, and the check there is readability (skull, jaw, barrel and fists stay readable, see the rig-fit pass).

## Clips and export (2026-10-12)

**Clips:** `tools/blender/skeleton/skeleton_animations.py` → `SS_Skeleton_Default_Anim.blend` (30 fps; the root never drifts horizontally). Strips: `anim_rattle.png`, `anim_run_idle_carry.png`.

| Clip | Length | Content |
|---|---|---|
| `SS_Skeleton_Idle` | 72 f loop | The knuckle stance breathes: the barrel heaves, the fists shift weight, the jaw chews; stubborn, chew and a one-sided scowl. |
| `SS_Skeleton_Run` | 20 f loop | Knuckle-bruiser lope, torso pitched; the fists pump wide of the shins and below the jaw. `Footstep` at 0 and 10. |
| `SS_Skeleton_Carry` | 72 f loop, upper body and face only | The right fist holds the pumpkin up beside the skull, the left fist guards low; victory, then stubborn. Carry gap 1.00–1.01. |
| `SS_Skeleton_Rattle` | 24 f | f0 is a one-frame brace (gritted face, small whole-body dip). Server timing: `SimConfig.ABILITIES.skel`, DURATION 0.5 s, no windup; the server ragdolls the gameplay body for the collapse. **Presentation only, layered over the ragdoll:** it keys scatter translations on rest rotations plus the face, so it never fights the ragdoll. Burst f0–2 (skull up, jaw loose, fists wide), rattle loose f2–13 with skull wobble, re-snap f15 (the reassembly shove), whole-body drop f17, overshoot f20, settle f24. Markers: WindupStart, Collapse, VFX, SFX 0; Reassemble, AttackRelease, Impact, VFX, SFX, CameraImpulse 15; Recovery 18. |

- **Chunk-overlap rule** (from the deformation pass): every key has **zero new overlaps**; the script refuses to save otherwise.
- **Fix during the pass:** the first re-snap squash pulled the chunks inward (reversed scatter) and drove them into each other, because many chunks already touch at rest. The squash is now a whole-body drop.

**Export:**
- `export_skin.py` → `art/export/skeleton/default/SS_Skeleton_Default.fbx`. **Round-trip PASS** (fresh background Blender):
  - 20 bones: 16 contract + `X_Jaw`, `X_Brow`, `X_Eye_L`, `X_Eye_R`;
  - Body: 7,134 triangles, 17 bone groups, UV, colour and roughness;
  - Face: 96 triangles, 2 groups (`X_Eye_L/R`), emissive;
  - 7 socket markers. Every leaf bone is weighted, so the importer can't prune one.
- `export_witch_poses.py -- art/export/skeleton/animations/SS_Skeleton_Clips.json SS_Skeleton_` → 4 clips (Carry 73, Idle 73, Rattle 25, Run 21 frames; 11 markers), for the proven Studio KeyframeSequence build.
- `art/export/` is a gitignored build output; regenerate it with the commands above.

## Runtime controller (written, not yet run in Studio)

**`spikes/character/shared/SkeletonAnim.luau`** (spike code; routed in `spikes/character/client/init.client.luau`, harness probe `sk_<actor>` / `skm_<actor>`). It follows the Ghost's verified pattern, driven only by replicated authoritative state:
- locomotion from root velocity; carry from the pumpkin's `holder` (beacon and tether from `HatAttachment`);
- **Rattle Apart** from a newly set `collEnd`. The Rattle clip keeps playing **through the collapse ragdoll** (it keys only scatter translations, which compose on the physics-driven bones). Any other ragdoll stops every track.
- A heavy hit during the collapse clears `collEnd` without a new `reasmAt`: logged as `Broken`, the clip stops, the normal ragdoll shows. A reassembly sets `reasmAt`: logged as `Reassembled`, and the clip's snap, drop and settle play out over locomotion.

`CLIPS` is empty until the rebuilt KeyframeSequences are uploaded; with no clips the skin follows the gameplay bones. The Werewolf, Witch and Ghost controllers are unchanged; the duplicated controller shape is recorded in `docs/graph/GRAPHIFY_G1_FINDINGS.md` (IMPORTANT 2) for a later extraction.

## Studio validation (2026-10-12)

The user imported `SS_Skeleton_Default.fbx` with the real 3D Importer, Upload OFF. Template: `ReplicatedStorage.SpikeAssets.SS_Skeleton_Default_FBX` (`SkinImported.prepareTemplate`), `workspace.SkinImport_skel` set; raw import kept at `ServerStorage.SK_Import`.

| Check | Result |
|---|---|
| Import | 20 bones (16 contract + `X_Jaw`, `X_Brow`, `X_Eye_L/R`), exact hierarchy, every leaf kept; Body + Face MeshParts; 7 sockets at their Blender positions; Body size 4.46 × 6.01 × 2.99 (matches Blender) |
| Studio SkinValidator | **PASS** (root-relative): top 6.01, width 4.46, carry gap 1.44, bones and sockets present, physics flags clean |
| Material | Body: colour + roughness `SurfaceAppearance`; Face: colour + emissive mask (EmissiveStrength 1.5, as the other monsters). Warm bone-cream, dark plum cavities; no cold-grey regression; distinct beside the Werewolf, Witch and Ghost by day and at night |
| Read | Heavy brow shelf, under-slung lantern jaw with teeth, barrel ribs, chunky fists, deliberate gaps; no bead-chain limbs, no ladder ribs, not a stock cartoon skeleton |
| **Defect found: inside-out islands** | The ember slits showed as dark sockets with thin yellow crescents. Depth probes and a body-transparency test proved the placement correct (slit front −1.708, socket floor −1.60…−1.66): the slit meshes were **inside-out**, so Roblox (which back-face culls) drew only their back cap and side walls. A signed-volume scan found **17 of 66 body islands** inside-out too (brow, limb shafts, feet, a shoulder cap, a jaw tusk, a cheek piece), rendering as their interiors. Blender draws back faces, so its renders hid it. **Fix:** `build_skeleton.outward()` (commit `a9c95f1`); rebuilt, rebaked, validator PASS, 0 inside-out islands in the re-exported FBX. **Needs a re-import** (bones unchanged, so the KeyframeSequences stay valid). |
| Gameplay neutrality (Skeleton skin on the measured dummy) | Mass 14.2551; heavy 37.48 [37.22–37.72] (baseline 37.15–38.38); light 6.20; ragdoll 0.747 s; spatial queries return 0 visual parts; skin parts client-only, CanCollide/CanQuery/CanTouch off, massless, `SpikeCosmetic`; drift 0 |
| Carry | Pumpkin at `(0, 5.50, −1.50)` in HRP space (`CarryOffset`); beacon outline on the skin; curl tether from the skull-top `HatAttachment` (2.81 above HRP) to the pumpkin; face and jaw clear |
| Ragdoll on the real skin | Mid-collapse and heavy-hit ragdoll snapshots: skull, jaw, barrel and fists stay readable; no chunk explosion; no R15 leakage |
| Rattle runtime (no clips yet) | Server: `collEnd`/`ragEnd` 0.5 s, `reasmAt` at 0.516 with the shove; a heavy hit at 0.2 s clears `collEnd` with no `reasmAt` and extends the ragdoll. Client `SkeletonAnim`: `Collapse 0.000 → Reassembled 0.465`, and `Collapse 0.000 → Broken 0.200`. Gameplay never waits on a marker. |
| Clips on the real skin | The four KeyframeSequences posed onto template clones: **max bone error 0.00001 studs, 0.028°** against direct Blender-sample posing (no flips). Rattle reads brace → burst (skull up, jaw loose, fists wide) → loose → re-snap → drop → settle, no garbage; carry fist rises beside the skull toward the pumpkin; run is a wide-fisted knuckle lope |

Note: the session's Ghost template (`SS_Ghost_Default_FBX`) was never run through `prepareTemplate`, so it fails only the physics flags in the Studio validator; the runtime sanitize covers it. Not changed.

**KeyframeSequences** (built in `ServerStorage.SK_Anim` from `SS_Skeleton_Clips.json` with `WerewolfReview.keyframeSequence`; not uploaded):

| Name | Priority | Loop | Keyframes | Notes |
|---|---|---|---|---|
| `SS_Skeleton_Idle` | Idle | yes | 73 | |
| `SS_Skeleton_Run` | Movement | yes | 21 | Footstep 0, 10 |
| `SS_Skeleton_Carry` | Action | yes | 73 | HRP, LowerTorso and legs masked (weight 0) |
| `SS_Skeleton_Rattle` | Action2 | no | 25 | WindupStart, Collapse, VFX, SFX 0; Reassemble, AttackRelease, Impact, VFX, SFX, CameraImpulse 15; Recovery 18 |

**Session-only state:** `ServerStorage.SK_Anim`, `SK_Import`, `SpikeAssets.SS_Skeleton_Default_FBX` and `SkinImport_skel` live in this Studio session and survive only if the place is saved.

## Single-client runtime validation (2026-10-12)

**Clips** (rebuilt KeyframeSequences, saved under RolaWorks by the user) in `SkeletonAnim.CLIPS`: Idle `136242297327834` (Idle), Run `76878438340651` (Movement), Carry `80064033798911` (Action), Rattle `78034010887962` (Action2). No other Skeleton clip IDs are referenced.

**Re-import:** the user re-imported the outward-normals FBX (Upload OFF). It is the template; the previous one is kept at `ServerStorage.SK_PrevTemplate` (raw: `SK_PrevImport`). The Studio Animation Editor had added an `AnimSaves` ObjectValue to the import; it was removed from the template (forbidden class). Studio SkinValidator **PASS** (top 6.01, width 4.46, carry gap 1.44), 20 bones, 7 sockets.

Evidence was taken on the real imported skin in play mode; snapshot clones copy each bone's `CFrame` and `Transform`.

| Check | Result |
|---|---|
| Eyes and normals | Ember slits render as full glowing lozenges by day and at night (no crescents); the brow is a solid shelf; jaw and tusks correct; no inside-out pieces visible. Warm bone-cream, plum cavities, no cold-grey regression; distinct beside the Werewolf, Witch and Ghost |
| Idle | Hunched knuckle stance, heavy fists down, ember eyes, set jaw; loops (first and last keys identical); Idle w1 at rest |
| Run | Idle → Run switches on speed (run w1, idle w0); torso pitched, shoulders lead, a heavy fist drives forward, short punchy stride |
| Carry | Layers over locomotion (carry w1 with idle w1); pumpkin at `(0, 5.50, −1.50)`; the big right fist rises beside the skull toward it; face and jaw visible; beacon on the skin, tether from the skull-top `HatAttachment` |
| Rattle (real track over the ragdoll) | Brace, skull pops clear of the barrel, jaw loose, gaps open and fists flung while the body slumps, then a clean snap back upright and settle; no stray geometry, no fight with the ragdoll (the scatter rides on the physics-driven bones) |
| Normal Rattle timing | Server: `collEnd`/`ragEnd` at 0.016 s, ragdoll end, `reasmAt` and the reassembly shove at 0.516 s (server state). Client markers after the collapse was seen: Collapse, WindupStart, VFX, SFX 0.015; Reassemble, AttackRelease, Impact, VFX, SFX, CameraImpulse 0.514 (f15 = 0.500); Recovery 0.615 (f18 = 0.600); controller `Reassembled` 0.499 |
| Heavy-hit break | Heavy hit at 0.2 s: server clears `collEnd` at 0.216 with no `reasmAt`, ragdoll extended to 1.10 s, get-up. Client `Broken` 0.196; the Rattle track stops, no Reassemble markers fire; the normal ragdoll shows |
| Tracks | After both paths: Rattle stopped, locomotion at w1, nothing doubled or stuck |
| Carry chain | carry → heavy hit → forced drop (holder 0) → ragdoll 0.747 s → get-up → re-grab (holder back); beacon clears on drop and returns on re-grab; a fuse burst drops it again and Carry fades out |
| Neutrality | Mass 14.2551; heavy 37.454 [37.288–37.720] (baseline 37.149–38.378); light 6.264; ragdoll 0.748 s; spatial queries return 0 visual parts; drift 0. (One earlier run had a 48.74 heavy outlier: that trial began while the dummy still carried the pumpkin, `[carrier x1.3]` in the log, so it was harness contamination and was re-run clean.) |
| Ragdoll and overlap | Heavy hit snapshots (launch, mid-air tumble, landing, get-up, idle) and the Rattle collapse: skull, jaw, barrel and fists readable; no chunk explosion; no R15 leakage; no persistent interpenetration |
| Console | No project errors; only `[Greybox]` gameplay logs |

Gameplay never waits on a marker: the collapse length, the reassembly and the shove all come from server state (`SimConfig.ABILITIES.skel.DURATION` 0.5 s).

## 2-client gate (2026-10-12): PASS

Studio Test → Clients and Servers, 2 Players, both set to `mon = skel`, production carry point. Player1 acted; Player2's client observed (and Player1's own client for the owner view).

| Check | Result |
|---|---|
| Skins | Both clients build both Skeleton skins (Body + Face); drift 0 throughout |
| Idle / Run | Replicate: idle w1 at rest; remote run w1 at 16 studs/s |
| Carry (remote) | carry w1 over idle; pumpkin at `(0, 5.50, −1.50)`; beacon and tether on the carrier's skin; big right fist, face and jaw read |
| Rattle (remote) | Burst (skull pop, loose jaw, fists flung, gaps open), slumped scatter, clean reassembly; readable beside another player and the pumpkin; no chunk explosion |
| Server timing | Collapse 0.016–0.517 s, then `reasmAt` and the reassembly shove (`rattle 1 hit on 2: LIGHT` logged before `skeleton 1 reassembled`) |
| Markers | Remote: Collapse group 0.007, Reassemble group 0.505, Recovery 0.608. Owner: 0.024 / 0.514 / 0.616. Cosmetic only |
| Heavy-hit break | Server clears `collEnd` at 0.215, no `reasmAt`, no shove, ragdoll to 1.10 s; remote `Broken` 0.201, owner 0.193; Rattle track stops; normal ragdoll and get-up |
| Rattle while carrying | Pumpkin drops on activation (server), Rattle plays, pumpkin stays readable |
| Chains | idle → heavy hit → ragdoll (0.749 s) → get-up → idle; carry → heavy hit → drop → get-up → Player2 grabs → Player1 re-grabs → carry |
| Ownership swap | Beacon and tether move to the new holder's skin on both clients and clear on drop |
| Tracks | No doubled or stuck tracks at any sample; both players end at idle w1 |
| Console | Server: only `[Greybox]` gameplay logs; both clients: empty |

**Observation (not a Skeleton defect):** on the owner's own client, a server-triggered Rattle ended the local ragdoll about 0.18 s before the server (`Reassembled 0.333` vs the server's 0.517). The Rattle track and every marker still ran on time, and the server owns the collapse, reassembly and shove. It comes from the greybox Sim's client-side ragdoll timing, not the Skeleton controller; revisit in production gameplay integration.

**Deferred:** phone and performance validation.
