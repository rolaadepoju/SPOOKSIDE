# Skeleton production: "The Rattle Bruiser"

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
| Clips, export | to do | |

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
