# Ghost production: "The Taffy Phantom"

**Branch:** `art/ghost-production`. **Quality bar:** the production-ready Werewolf and Witch.

| Pass | Status | Doc / evidence |
|---|---|---|
| Silhouette Rounds 1–2 | DONE: R2H "Pull Hook" | `ghost-silhouette.md`, `art/renders/ghost/g2c_*` |
| Rig-fit blockout | DONE | below; `rigfit_poses.png`, `rigfit_xray.png` |
| Face rig, material, Phase look | DONE | below; `face_expressions.png`, `key_poses.png`, `mat_*.png` |
| Deformation, animation clips, export | DONE | below; `deform_poses.png`, `anim_*.png` |
| Runtime controller (spike) | WRITTEN, not yet run | below |
| Studio import and runtime | BLOCKED on the user: import with Upload OFF, then clip uploads | resume point below |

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

## Runtime controller (written, not yet run in Studio)

**`spikes/character/shared/GhostAnim.luau`** (spike code; routed in `spikes/character/client/init.client.luau`). It follows the Witch's verified pattern, driven only by replicated authoritative state:
- locomotion from root velocity;
- carry from the pumpkin's `holder`;
- Phase from a new `phEnd`;
- nothing while ragdolled.

**Phase look:**
- The **body** MeshPart drops to 0.55 transparency (a review value).
- A cyan `Highlight` outline appears.
- A cyan-to-lavender echo `Trail` runs from `SS_TrailTop` to `SS_TrailBottom` (the tail curl).
- The **face** MeshPart stays opaque.
- The look lasts the server duration (0.6 s).

`CLIPS` is empty until the rebuilt KeyframeSequences are uploaded. The Phase look works without clips; with no clips the skin follows the gameplay bones.

## Resume point (2026-10-11)

**Everything Blender-side is done:** silhouette, rig-fit, face rig, material, Phase look, deformation, clips, FBX export and clip samples.

**Remaining gates need the user, as with the Witch.** One Studio sitting:
1. **Import** `art/export/ghost/default/SS_Ghost_Default.fbx` with **Upload to Roblox unchecked**, verified on screen.
2. The agent then:
   - prepares `SpikeAssets.SS_Ghost_Default_FBX` and sets `SkinImport_ghost`;
   - validates the import (26 bones, 7 sockets, materials, neutrality);
   - builds the 4 KeyframeSequences from `art/export/ghost/animations/SS_Ghost_Clips.json` with `WerewolfReview.keyframeSequence`.
3. **Save to Roblox** the 4 KeyframeSequences under **RolaWorks**. This is a hard stop: it is the user's action.
4. The agent then fills in `GhostAnim.CLIPS` and runs:
   - runtime playback;
   - markers against the Phase start;
   - the Phase look in a real night map;
   - the 2-client gate (the user launches Test → Clients and Servers).
