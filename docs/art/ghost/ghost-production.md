# Ghost production: "The Taffy Phantom"

> **Production location (2026-10-13).** The Ghost presentation now lives in the production client: `src/client/Presentation/Monsters/Ghost.luau` (profile and the only production copy of the clip ids), on the shared `src/client/Presentation/MonsterAnimBase.luau`; the imported skin template is `assets/skins/SS_Ghost_Default_FBX.rbxmx` (ReplicatedStorage.MonsterSkins) driven by `Presentation/SkinRig`. References below to `GhostAnim`, `SkinImported` and `spikes/character/shared/` describe the spike history. See [[PRESENTATION_ARCHITECTURE]] §10.

**Status: PRODUCTION-READY DEFAULT GHOST** (2026-10-12), pending later phone and performance validation.

**Branch:** `art/ghost-production`. **Quality bar:** the production-ready Werewolf and Witch.

| Pass | Status | Doc / evidence |
|---|---|---|
| Silhouette Rounds 1–2 | DONE: R2H "Pull Hook" | `ghost-silhouette.md`, `art/renders/ghost/g2c_*` |
| Rig-fit blockout | DONE | below; `rigfit_poses.png`, `rigfit_xray.png` |
| Face rig, material, Phase look | DONE | below; `face_expressions.png`, `key_poses.png`, `mat_*.png` |
| Deformation, animation clips, export | DONE | below; `deform_poses.png`, `anim_*.png` |
| Runtime controller (spike) | RUN in play mode (Phase look reworked, carry beacon added) | below |
| Studio import and validation | DONE | "Studio validation" below |
| Clip upload and single-client runtime | DONE (IDs below) | "Single-client runtime validation" below |
| 2-client gate | PASS | "2-client gate" below |

## Rig-fit blockout (2026-10-11)

- **Script:** `tools/blender/ghost/ghost_rigfit.py` (builds on `ghost_round2.py` and the Witch rig-fit helpers).
- **Blend:** `art/blender/monsters/ghost/explore/SS_Ghost_RigFit_Blockout.blend`
- **Renders:**
  - `art/renders/ghost/rigfit_poses.png`: rest, idle, locomotion, carry, throw / Phase anticipation, Phase glide, hit, ragdoll, get-up; pumpkin at the carry point.
  - `rigfit_xray.png`: R15 parts in red, front and side.

**Rig:** the frozen R15 template plus `X_Tail_01..03` (depth 3) along the curl, parented to LowerTorso. The tail's late reaction is presentation, driven through `X_Tail_*`.

**Weights (legless):**

| Region | Weights |
|---|---|
| Head mass | UpperTorso, with up to 65% Head toward the crown so the face can track |
| Wrapper waist | Blends UpperTorso → LowerTorso |
| Tail | Rides LowerTorso, then the X_Tail chain |
| Thief arm | Rope follows its sweep parameter (torso → upper arm → lower arm → hand); mitt and fingers rigid on RightHand |
| Nub | Left upper arm |

The body never follows the legs. Small keep-alive weights stop the 3D Importer pruning unweighted bones (the Witch lesson):
- the legs: 2–4% on the tail root;
- Head;
- the hidden left forearm and hand: 4–6% on the nub tip.

**Fixed during the pass:** the mitt and fingers inherited shoulder weights, because their own small sweeps restart the sweep parameter. That made spikes in every pose. They're now tagged (piece 21) and rigid on the hand.

| Check | Result |
|---|---|
| Legless read | **PASS**: the lower body is the tail; no feet or shins show |
| R15 coverage | **PASS** for the colliding parts: HRP, both torsos and Head are inside the head mass and waist. The R15 legs sit outside the tail in X-ray; they're invisible and don't collide at runtime, and hits are server distance checks around HRP. |
| Humanoid read | **PASS**: the shoulders are buried in the head mass, and the nub and long arm read as taffy, not limbs |
| Thief arm | **PASS**: it hangs long and hooks open; the front reach at rest is inside −1.76 |
| Carry | **PASS**: the thief hand rises beside the head (not across the face); the face and pumpkin stay visible |
| Carry clearance (gap = distance − 1.75) | Rest 1.02, idle 1.02, locomotion 1.00, carry 1.06, throw 0.98, throw + 15° tail-forward wobble 0.98, Phase anticipation 1.27, Phase glide 1.20, hit 1.45, ragdoll 1.27, get-up 1.19. The nearest geometry is the crown; the Ghost has no hat, so it has comfortable margins. |
| Triangles | 11,350 at blockout density, over the 8,000 budget. The production build lowers the density, as the Witch did. |

**Note:** from the front-right 3/4 the curl hides behind the body; it reads from the front, side, back and the other 3/4 (the Round 2 silhouettes). Presentation tail motion (sway) also exposes it in motion.

## Production builder, face rig and material (2026-10-11)

- **Builder:** `tools/blender/ghost/build_ghost.py` → `art/blender/monsters/ghost/default/SS_Ghost_Default.blend`.
  - Two meshes: `SS_Ghost_Default_Body` (taffy body, thief arm, nub) and `SS_Ghost_Default_Face` (carved sockets, luminous irises, mouth). Phase fades the body while the face stays opaque.
  - Validator: RESULT PASS, 7,716 triangles, 2 materials, carry gap 1.52.
- **Face rig** (no bone scale in Roblox, so expression is plate motion):
  - `X_Eye_L/R` on UpperTorso tilt the eye.
  - Their children `X_Lid_L/R` squash the socket and iris in proportion to height, so edges never cross; `X_Iris_L/R` (children) do the glance.
  - `X_Mouth` opens the mouth's lower edge.
  - Expressions: sly, thief, Phase, grab, hit, victory (`art/renders/ghost/face_expressions.png`).
  - X bones: Tail ×3, Eye ×2, Lid ×2, Iris ×2, Mouth = 10. Maximum depth 3.
- **Face plates:** concentric rings projected per vertex, not fans. A flat fan let the head's curvature poke through as white slivers.
- **Key poses:** idle (sly), locomotion (thief), carry (victory), Phase anticipation (grab), Phase glide (Phase), hit (`key_poses.png`, from the tail side).
- **Material:** `bake_ghost.py`.
  - `SS_Ghost_Default_Color.png` (1024²): lavender-white milk glass deepening to violet at the underside and tail, a brighter crown, a soft inner glow behind the face, carved paint on the wrapper pleats, AO.
  - Glossy satin roughness, 0.3 (`SS_Ghost_Default_Roughness.png`): milk glass, not Plastic.
  - `SS_Ghost_Default_Face.png` (256²), used as both colour and emissive map: only the moon-mint irises glow.
  - Cyan stays out of the textures; it is the runtime Phase signal.
  - The gradient also paints the thief mitt a dark violet, which reads as a thief's glove. Kept on purpose.
- **Review:** `review_ghost.py`, EEVEE.
  - Evidence: `mat_views.png` (neutral, moon 3/4, front, side, Phase glide), `mat_moonkey_face.png`, `mat_lineup_close.png` and `mat_lineup_gameplay.png` (beside the production Witch and Werewolf).
  - **Phase look** (`mat_lineup_phase.png`, `mat_views.png` last tile): the body at about 45% opacity (a review value, not locked) with a cyan Fresnel rim; the face stays opaque. The tail curl and face read through Phase at gameplay distance. Trailing echoes are runtime VFX, still to do.
- **Same game:** yes. Chunky toy forms, carved-light faces, the same moonlight; a distinct value and hue identity (milk glass vs teal felt vs brown fur).

## Deformation, clips and export (2026-10-11)

**Deformation:** `deform_ghost.py`, the Witch metric (edge stretch, posed / rest, micro-edges ignored). Evidence: `deform_poses.png`.
- **Fix:** the left nub's root stretched up to 10× when the hidden arm swung. The nub now mostly rides the torso (at most 60% upper arm, at the tip).
- **Result:** p99 1.06–1.48 and max ≤ 2.6 in every gameplay pose; arms-up extreme 3.3.
- **Legs split:** p99 1.06. The hidden legs barely move the tail, as the legless design requires.

**Clips:** `ghost_animations.py` → `SS_Ghost_Default_Anim.blend`. Strips: `anim_phase.png`, `anim_run_idle_carry.png`.

| Clip | Length | Content |
|---|---|---|
| `SS_Ghost_Idle` | 72 f loop | Hover bob. The tail sways a beat after the body (its peaks 12 frames later), and the sly eyes glance from side to side. |
| `SS_Ghost_Run` | 20 f loop | Stretch forward, reach (the tail lags far back), snap back (the tail whips through), settle. The legs stay tucked; there's no foot read. |
| `SS_Ghost_Carry` | 72 f loop, upper body and face only | The tail keeps locomotion's lag. The thief hand holds the pumpkin up beside the head; smug, then victory face. |
| `SS_Ghost_Phase` | 30 f | Server timing: `SimConfig.ABILITIES.ghost`, DURATION 0.6 s, no windup. A 2-frame squash, the glide stretch held f3–f20 with a tail ripple, a squash on exit (BACK snap), an overshoot, settle. Markers: WindupStart 0; AttackRelease, TrailOn, VFX and SFX 3; TrailOff 20; Recovery 22. |

The glide pitch was reduced from 33° to 19° (and the run lean to 13–24°) so the face stays crisp during Phase, as the brief requires; the tail carries the elongation.

**Export:**
- `export_skin.py` → `art/export/ghost/default/SS_Ghost_Default.fbx`. The round-trip is **PASS**:
  - 26 bones: 16 contract + 10 `X_`;
  - Body: 18 bone groups (every contract leaf bone is weighted, so the importer can't prune it), UV, colour and roughness;
  - Face: 8 groups, emissive.
- `export_witch_poses.py` (generalized: `-- <out.json> SS_Ghost_`) → `art/export/ghost/animations/SS_Ghost_Clips.json`, for the proven Studio KeyframeSequence build (not FBX animation import, which flipped the Witch).

## Runtime controller (run in Studio play mode)

**`spikes/character/shared/GhostAnim.luau`** (spike code; routed in `spikes/character/client/init.client.luau`). It follows the Witch's verified pattern, driven only by replicated authoritative state:
- locomotion from root velocity;
- carry from the pumpkin's `holder`;
- Phase from a new `phEnd`;
- nothing while ragdolled.

**Phase look:**
- The **body** MeshPart swaps to the cyan ForceField material (see "Studio validation": the original 0.55 transparency + `Highlight` rim rendered as plain transparency).
- A cyan-to-lavender echo `Trail` runs from `SS_TrailTop` to `SS_TrailBottom` (the tail curl).
- The **face** MeshPart stays opaque.
- The look lasts the server duration (0.6 s).

`CLIPS` is empty until the rebuilt KeyframeSequences are uploaded. The Phase look works without clips; with no clips the skin follows the gameplay bones.

## Studio validation (2026-10-11)

The user imported the FBX with the real 3D Importer, Upload OFF. The template is `ReplicatedStorage.SpikeAssets.SS_Ghost_Default_FBX`, with `SkinImport_ghost` set; the raw import is kept at `ServerStorage.GH_Import`.

| Check | Result |
|---|---|
| Import | 26 bones (16 contract + 10 `X_`), exact hierarchy; Body + Face MeshParts; Studio SkinValidator PASS (top 6.15, width 3.73, carry gap 1.29) |
| Sockets | All 7 at their Blender positions in template space |
| Material | Body: colour + roughness (milk glass); Face: emissive mask. The pale mint iris blew out to white at the importer's emissive strength, so `bake_ghost.py` now bakes a saturated mint (re-exported; needs a re-import). The session template uses `EmissiveTint (0.45, 1, 0.65)` as a stand-in. |
| Look | Pull Hook, tail hook, waist, carved eyes, dark thief mitt and glossy milk glass all survive; same game as the Werewolf and Witch. From the front-right 3/4 the curl hides, but the face, mitt arm and hover still read: documented, no redesign. |
| Gameplay neutrality | Mass 14.2551; heavy hit 37.82 (baseline range 37.15–38.38); light 6.16; ragdoll 0.754 s; spatial queries return 0 visual parts; the skin is client-only, CanCollide/CanQuery off |
| Clips on the real skin | The 4 KeyframeSequences posed onto template clones: no flips, faces read, the carry mitt rises beside the head |
| Deformation (runtime) | Heavy-hit ragdoll snapshots (0.2 s airborne, 0.5 s down, 1.6 s get-up) and a synthetic extreme (torso 60°, arms ±120°, legs split): no tears or spikes; mitt and nub intact. Under a hard airborne torso bend the wrapper waist creases briefly. Acceptable. |
| Carry | Production point `(0, 5.5, −1.5)` (via the `CarryOffset` attribute; the spike's greybox default is `(0, 4.5, 0)`): pumpkin clear of the crown, beacon outline, curl tether from the crown socket, face visible |

**Fixes made in Studio validation:**
- **Phase look.** Studio proved that a `Highlight` never draws on a part with any `Transparency` (or `LocalTransparencyModifier`, or ForceField). So "body at 0.55 + cyan Highlight rim" rendered as plain transparency. A runtime clone of the skinned body as a rim shell doesn't deform (it stays in rest pose). The Phase body now swaps its SurfaceAppearance (parked, then restored) for the **ForceField** material in the Phase cyan: a see-through body with a bright Fresnel rim. The face stays opaque. Compared at gameplay distance, day and night, against the old look and a cyan-tinted 0.45 glass: it is the only one that reads as phasing; never invisible, tail and face read. In play: the look lasts 0.616 s for the 0.6 s server Phase, and the original material, colour and SurfaceAppearance come back.
- **Echo trail.** Was a broad, solid slab; now 0.16 s, tapering width (1 → 0.2), 0.55 → 1 transparency, emission 0.6. Moving, it reads as a short streak from the upper back to the tail curl, behind the motion; not a second body, no particles, and nowhere near the pumpkin.
- **Socket offset (all imported skins).** `SkinImported` put the skin's `RootPart` on the gameplay HumanoidRootPart, but the imported RootPart is at the ground with the HRP bone 3.19 above it. So every RootPart socket (trail, hat, face, VFX) rendered 3.19 studs high. The root now goes the HRP bone's rest offset below; bones are driven in world space, so the mesh is unchanged (HRP bone error 0.0000). The Werewolf and Witch tether code positions in world space and is unaffected.
- **Carry beacon.** `GhostAnim` now shows the carrier beacon and curl tether (from `HatAttachment`), cleared on drop or ragdoll, like the Werewolf and Witch. During Phase while carrying, the beacon outline skips the ForceField body (Highlight limit); the tether stays.

**KeyframeSequences** (built in `ServerStorage.GH_Anim` from `SS_Ghost_Clips.json` with `WerewolfReview.keyframeSequence`):

| Name | Priority | Loop | Keyframes | Notes |
|---|---|---|---|---|
| `SS_Ghost_Idle` | Idle | yes | 73 | |
| `SS_Ghost_Run` | Movement | yes | 21 | |
| `SS_Ghost_Carry` | Action | yes | 73 | HRP, LowerTorso, legs and `X_Tail_*` masked (weight 0) |
| `SS_Ghost_Phase` | Action2 | no | 31 | Markers: WindupStart 0; AttackRelease, PhaseStart, TrailOn, VFX, SFX, CameraImpulse 3; TrailOff 20; Recovery 22 |

## Single-client runtime validation (2026-10-12)

**Clips** (rebuilt KeyframeSequences, saved under RolaWorks by the user) in `GhostAnim.CLIPS`: Idle `72039772377605` (Idle), Run `138291475238747` (Movement), Carry `97734452909422` (Action), Phase `121359508122961` (Action2). No other Ghost clip IDs are referenced. The re-imported skin (saturated mint iris) is the template; the previous one is kept at `ServerStorage.GH_PrevTemplate`.

Evidence was taken on the real imported skin in play mode. Snapshot clones copy each bone's `Transform` (a plain `Clone()` drops it and shows the rest pose).

| Check | Result |
|---|---|
| Idle | Upright hover; tail curl sways a beat behind the body; sly eyes. Loops (first and last keys identical). |
| Run | Idle → Run switches on speed (tracks: run w1, idle w0). Upper body leans and leads, the tail trails back in its curl and whips through; no foot read. |
| Carry | Layers over Idle and Run (carry w1 with idle or run w1). Pumpkin at `(0, 5.50, −1.50)`; thief arm holds high toward it; face and pumpkin visible; beacon and crown tether on. |
| Phase | Anticipation squash, glide lean with the waist thinning and the tail stretched back, face crisp, exit squash and upright settle in milk glass. The original material, colour and SurfaceAppearance restore after every Phase. |
| Phase timing | Server: `phEnd − start` = 0.600 s, set without waiting on any marker. Client markers after the Phase is seen: WindupStart 0.013; AttackRelease, PhaseStart, TrailOn, VFX, SFX, CameraImpulse 0.096 (f3 = 0.100); TrailOff 0.680 (f20 = 0.667); Recovery 0.746 (f22 = 0.733). ForceField look on for 0.616 s. The echo is removed with the look at the server end (0.614), before the cosmetic TrailOff marker. |
| ForceField Phase | Cyan Fresnel body, never invisible, opaque face, readable tail, day and night. |
| Echo | A short streak from the upper back to the tail curl behind the motion; no second body, no particles; the pumpkin stays readable. |
| Phase while carrying | Supported by the server; holder kept; carry pauses during the Phase clip and resumes. The beacon outline skips the ForceField body (Highlight limit); the tether stays. |
| Heavy hit while carrying | Forced drop, ragdoll 0.749 s, upright get-up, Idle resumes; re-grab works and Carry and beacon resume. |
| Socket fix | Ghost and Witch: HRP bone error 0.0000, RootPart 3.191 below the HRP, sockets on the body (Witch cast socket at the hand, hat socket at the brim). Werewolf: sockets inside the body (hat +1.37, face +0.90, trail on the hump); its root-bone offset is its animated idle. Tethers place in world space (Witch) or on the gameplay Head (Werewolf); unaffected. |
| Iris (re-import) | No white blowout. Reads as a luminous aqua-mint in day, at night and through Phase; distinct from the bluer Phase cyan. A mint `EmissiveTint` barely changes it, so none is set. |
| Neutrality | Mass 14.2551; heavy 37.454 (baseline 37.149–38.378); light 6.163; ragdoll 0.749 s; spatial queries return 0 visual parts. |
| Deformation | No tears, spikes, face separation, mitt spike or nub stretch in idle, run, carry or Phase; hit, ragdoll, extreme ragdoll and get-up as in the Studio validation (same mesh). |
| Console | No errors; only `[Greybox]` gameplay logs (fuse bursts at 9 s are gameplay). |

The client harness probe now carries Ghost track states (`gh_<actor>`) and the Phase marker log (`ghm_<actor>`), like the Werewolf and Witch.

## 2-client gate (2026-10-12): PASS

Studio Test → Clients and Servers, 2 Players, both Ghosts, production carry point. Player1 acted; Player2's client observed.

| Check | Result |
|---|---|
| Skins | Both clients build both Ghost skins (Body + Face); HRP bone error 0.000; drift 0 |
| Idle / Run | Replicate: idle w1 at rest; run w0.89 → 1 when moving |
| Phase (remote) | Server 0.600 s. Remote markers WindupStart 0.016; release group 0.099; TrailOff 0.683; Recovery 0.750 (cosmetic; the server never waits on them). Remote snapshots: anticipation, cyan glide with the tail stretched, readable face, milk-glass recovery; material restores. |
| Echo (remote) | A short pale streak behind the glide; not a second player |
| Carry chain (remote) | grab → heavy hit: drop, ragdoll 0.75 s, get-up, Idle → re-grab → carry; beacon and tether follow the holder and clear on drop |
| Phase while carrying (remote) | Holder kept; ForceField body, readable face, crown tether and pumpkin clear; carry resumes |
| Tracks | No doubled tracks at any sample; no stuck tracks (Phase fades out, Idle resumes) |
| Console | No project errors. Client 1 showed only Roblox CoreGui errors (PlayerList/TopBar, `Invalid value for enum CreatorType`), which are Studio multi-client noise. |

**Deferred:** phone and performance validation.

## Validator follow-up: inward-facing island (2026-10-12, diagnostic only)

The upgraded `validate_skin.py` (inward closed islands classified by ray parity) reports **1 partly exposed** inward island on `SS_Ghost_Default_Body`: centre (−0.92, −1.14, 1.85), about 0.6 studs across, 32 faces (front-left, mid-height: the thief-arm region). Read-only run; the approved asset was not changed. Needs a close-up check in Studio before any fix (see the Werewolf doc for the method).
