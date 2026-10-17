# SPOOKSIDE character rig and skin contract

- **Status:**
  - Contract principles approved 2026-10-07.
  - The character-framework spike (`docs/spikes/character-framework.md`) is complete as of 2026-10-08. It filled in the measurements, the import pipeline and the implementation direction.
  - What remains open needs real launch monsters or real devices.
- **Applies to:** every monster and every skin, starting with the launch monsters Ghost, Werewolf, Witch and Skeleton.

This document separates four kinds of statement. Keep them separate when editing.

- **Locked:** approved requirements. Changing one needs explicit approval.
- **Measured:** values taken from the frozen reference rig or from spike tests.
- **Hypothesis:** starting values to test. Not binding until measured and approved.
- **Open:** unknowns that the spike or a real monster must answer.

## 1. Gameplay neutrality (locked)

- Every monster and every skin uses the same standardized gameplay rig and collision behavior.
- A skin can never change:
  - hitboxes
  - collision footprint
  - movement
  - jump
  - mass
  - ability range
  - ability timing
  - ragdoll behavior
  - gameplay sockets
  - competitive advantage
- Gameplay hit detection stays server-authoritative and independent of visual mesh geometry. In the greybox, hits are server distance checks around `HumanoidRootPart`.

## 2. Gameplay rig (locked direction)

- Early Access uses the proven R15-compatible Humanoid and joint foundation.
- Production characters are **never** built from a player's Roblox avatar proportions.
- Production uses **one frozen, standardized gameplay template** for every monster.
- All four launch monsters must fit that template visually without changing it.
- Server Authority stays the physics architecture (`docs/spikes/physics-authority.md`).

## 3. Gameplay body and visual skin (locked concept)

- **Locked:** characters are split conceptually into:
  - **A. the standardized gameplay body**
  - **B. a replaceable visual monster skin**
- **Open until the spike proves it:**
  - whether the visual body is built on the server, the client or both
  - the exact method that binds skinned visual meshes to the gameplay body

## 4. Ragdoll (locked)

- Gameplay ragdoll acts through the standardized gameplay rig.
- Skins cannot add mass, collision, gameplay constraints or physics that changes the simulation.
- Skeleton's scatter and reassembly is presentation layered on top of the standard gameplay behavior.

## 5. Blender skeleton contract

**Locked:**
- The contract skeleton is R15-compatible.
- The mandatory contract bones are identical for every monster.
- Exact names and hierarchy come from the **verified production reference rig** (`art/rig/rig_reference.json`), not from memory.

**Extra cosmetic bones (locked):**
- They may be supported with `X_` names.
- They're optional.
- They're never required for gameplay or for basic silhouette correctness.
- **Rest-pose-safe rule:** a skin must still look acceptable with every `X_` bone at rest.
- **Open:** whether they can be animated and replicated.

## 6. Monster appearance requirements (locked)

| Monster | Requirements |
|---|---|
| **Ghost** | A legless, floating silhouette. The gameplay legs still exist, invisibly. A strong, readable face. Stays readable during Phase. |
| **Werewolf** | A broad, hunched silhouette with ears, a snout, claws and a tail. Visually powerful without changing gameplay bounds. |
| **Witch** | The hat is a defining silhouette element. Robe and casting-hand identity. The hat must not interfere with objective readability. |
| **Skeleton** | Chunky stylized bones. Never thin enough to misrepresent the gameplay hull. Body segmentation that supports scatter and reassembly later. |

All four must stay identifiable from silhouette alone at phone size.

## 7. Carry clearance (locked rule, open transform)

- Skins aren't squashed or deformed to fit around the objective as a general rule.
- There is a standardized carry-clearance envelope.
- The universal carry position moves slightly up or forward so that every approved launch silhouette clears it.
- Individual skins can't move the gameplay carry socket.
- **Open:** the exact transform. The spike measures it.

## 8. Sockets (locked categories)

- **Gameplay sockets** belong to the gameplay rig. Skins can't move them:
  - carry
  - nameplate
  - telegraph
  - carrier beacon
- **Cosmetic sockets** may differ per skin, within the approved visual bounds:
  - standard head, face, back, waist and hand accessory attachments
  - the two ends of a trail
  - VFX cast and core origins
- **Open:** exact names and positions. They're frozen by the spike.

## 9. Mesh strategy (locked principle)

Use the simplest technique that achieves the intended look. Rigid, skinned and hybrid construction are all allowed.

- Skeleton can mostly use rigid segments.
- Werewolf may use skinned deformation where the shoulders and torso need it.
- Witch may use skinned deformation for the robe and body where needed.
- Ghost may use a skinned sheet or body where needed.

Priorities, in order, without ignoring any of them:
1. recognizable custom art
2. robustness
3. mobile performance
4. production speed

Don't sacrifice the identity of a launch monster just to avoid skinned meshes.

## 10. Budgets

**Locked:** budgets exist, and these principles apply now:
- a low draw-call and material count
- restrained transparency
- no unnecessary mesh parts
- no skin physics that affects gameplay
- reasonable texture memory
- visual readability on mobile
- telegraphs always dominate cosmetics visually

**Hypotheses** (starting values for the spike, not binding):

| Item | Starting value |
|---|---|
| Base skin (body plus head) | ≤ 6,000 triangles |
| All equipped accessories together | ≤ 2,000 triangles |
| Mesh parts per skin | ≤ 8 |
| Colour atlas per skin | 1024² |
| Optional normal map | 1024² |
| Accessory textures | 512² |
| `SurfaceAppearance`s per skin | ≤ 2 |
| `SurfaceAppearance`s per accessory | 1 |
| Core envelope | width 0.8–1.3 × W, height 0.85–1.2 × H |
| Soft envelope | up to 1.5 × H tall and 1.6 × W wide, and ≤ about 15% of the silhouette area |
| Forward reach | ≤ about 0.3 × W past the front of the hull |
| Ground contact | within about 1 stud of the ground |

Studio measurements can make these provisional. Anything that depends on device performance stays provisional until real-device testing.

## 11. Telegraph safety (locked)

- Gameplay telegraph shapes and timing are fixed.
- Cosmetics may restyle the flavor, but can't hide or change what a telegraph means.
- No dangerous high-frequency flashing: nothing above 3 flashes per second (WCAG 2.3.1).
- The fuse glow stays smooth.
- Skins can't use large emissive regions in the reserved telegraph colours:
  - red (Pounce)
  - magenta (Gust)
  - yellow (Collapse)
  - cyan (Phase)
  - the orange-to-red fuse range

## 12. Animation contract (locked)

- **Architecture:** shared animations, with per-monster slots.
- **Mandatory custom clips per monster for Early Access:** idle, locomotion, ability.
- **Shared clips may cover:**
  - jump, fall and land
  - the base dash
  - grab
  - carry
  - quick throw and charged throw
  - light hit
  - get-up
- **Heavy hits** stay a physics ragdoll.
- **Victory:** the slot is supported, but a custom clip isn't mandatory for the deadline.
- **Timing:** animation timing never controls gameplay timing. The server simulation is authoritative.
- **Open:** how the animation controller is implemented. The spike picks a direction.

## 13. Skin and customization framework requirements (locked)

The framework must support:

- one default skin per monster
- full-body, monster-specific skins
- radically different visual skins that still obey the gameplay envelope
- alternate heads and faces, where a monster declares them
- shared accessories where they fit, and fitted monster-specific variants
- trails
- VFX variants
- ragdoll and reassembly presentation variants
- mastery, seasonal and premium skins
- victory and emote slots
- per-monster player loadouts
- stable cosmetic ids
- ownership and compatibility validation
- graceful fallback to default assets

Default skins use the same skin pipeline as unlockable skins, with no special-case default character.

## 14. Monetization (locked)

- All four launch monsters are free.
- No paid stats, no paid abilities and no stronger monsters.
- Customization is the monetization surface.
- The shop and catalog content aren't built yet.

## 15. Blender asset pipeline (locked)

- Blender is the source of truth. The canonical sources are the `.blend` files and texture source files, and `.blend` files are stored in Git LFS.
- Exports are generated artifacts.
- Final assets aren't uploaded yet.

**Folders:**

```
art/rig/rig_reference.json                 measured gameplay rig (text)
art/blender/rig/SS_Rig_Reference.blend     Blender reference template
art/blender/monsters/<monster>/<skin>/SS_<Monster>_<Skin>.blend
art/textures/<monster>/<skin>/...          texture sources
art/export/...                             generated exports (gitignored)
tools/blender/                             build, export and validation scripts
```

**Naming:**

| Item | Pattern |
|---|---|
| Objects | `SS_<Monster>_<Skin>_<Region>` |
| Contract bones | exact reference-rig names |
| Extra bones | `X_<Name>_<NN>` |
| Skeleton segments | `SEG_<Bone>` |
| Materials | `M_<Monster>_<Skin>_<Use>` |

**Production format: FBX** (verified 2026-10-08). The exact Blender export and Studio import settings are in `docs/spikes/character-framework.md`, section 4. Key points:

- **Export:** `tools/blender/export_skin.py` with `global_scale=0.01` and `apply_unit_scale=True`.
- **Sockets:** exported as 0.05-stud marker meshes named `<Socket>_Att`. The importer drops empties but turns these into Attachments.
- **Import:** Rig Type Custom, World Forward Front, World Up Top, Scale Unit Stud, factor 1.
- **Uploads:** production uploads use Creator **RolaWorks**.
- **Materials:** base colours don't survive import, so materials use textures and `SurfaceAppearance`.

**Blender safety rule (locked 2026-10-08):**
- Destructive build, reset and export scripts run only in a dedicated background Blender (`blender -b --factory-startup`), and the scripts refuse otherwise.
- Never factory-reset or reload an artist's interactive Blender session.
- Never close or alter unrelated Blender files.
- Don't change saved preferences.
- Verify the target process and file before any destructive scene operation.

## 16. Validation (locked concept)

There are two stages: a Blender pre-export check and a Studio post-import check. Together they eventually cover:

- the contract skeleton
- sockets
- bounds
- collision and physics neutrality
- scripts and forbidden objects
- scale
- weights
- animation compatibility
- texture, material and mesh budgets
- readability (a manual review)

Exact numeric limits are set after the spike.

## 17. Presentation quality (locked 2026-10-07)

- **Target:** presentation polish at the level of the reference you provided, or better.
- **Benchmark only:** don't copy its characters, UI, branding, maps, animation assets, effects, names or recognizable designs. SPOOKSIDE keeps its own art direction.

**The game must eventually support:**
- cinematic monster reveals, and boss- or event-style presentation where it fits
- short in-engine cutscenes, and map and mode intros
- hero poses, and polished character animation with anticipation, impact, follow-through and recovery
- cinematic camera paths, FOV animation, camera impulse and shake, subject framing
- animated title cards and layered UI motion
- lighting changes for key moments, and authored particles and VFX
- smooth transitions between cinematic cameras and gameplay
- polished winner and end-of-round sequences
- a high-quality Lit Fuse presentation
- presentation specific to each of Ghost, Werewolf, Witch and Skeleton

**Architecture requirements:**
- The rig and animation architecture must not limit monsters to stiff, default-R15-looking motion. The underlying rig stays R15-compatible, but monsters must look and move like fully custom characters.
- Gameplay timing stays server-authoritative. Cinematic and character animation conforms to it.

**Plan for a later reusable Presentation/Cinematic framework with:**
- camera paths, look-at targets, FOV changes and easing
- camera impulses
- character animation, VFX, sound and UI title-card triggers
- lighting and post-processing cues
- sequence cancellation and gameplay-camera restoration
- multiplayer synchronization where needed

**Mobile:** must keep the composition and the important gameplay and readability cues. Secondary particles and expensive effects can scale down.

**Not the finished quality bar:** stock-looking final animation, generic tween-only cinematics and placeholder-looking presentation.

## 18. Combat and ability animation (locked 2026-10-07)

- **Custom attacks:** every monster gets custom-authored attack and ability animation.
- **Not acceptable:**
  - stock Roblox attack animations
  - moving the character with no body acting
  - shared arm swings reused across monsters
  - tween-only attacks
  - the same attack language for every monster
- **Attack language:** every major attack considers anticipation (a readable wind-up), release (a strong key pose and clear force direction), contact and impact, follow-through, and recovery.
- **Impact treatment is authored around the keyframe, never random particles.**
  - **Possible tools:**
    - stylized impact poses and short hit-stop
    - overshoot, recoil, squash and stretch
    - smear shapes, directional shock shapes and speed lines
    - background darkening behind the subjects
    - silhouette or colour-isolated impact frames
    - camera impulse and a small FOV punch
    - sound transients and controlled light pulses
  - **No** giant full-screen white flashes.

**Impact tiers:**

| Tier | Treatment |
|---|---|
| **Light** | A small reaction, subtle hit-stop if any, small directional VFX and sound, almost no camera. |
| **Heavy** | A strong contact pose, noticeable hit-stop, an impact-frame treatment, stronger VFX, a camera impulse, a stronger sound transient, and a visible launch into ragdoll. |
| **Signature ability and Lit Fuse burst** | The highest tier: dramatic anticipation, a custom impact frame, a stronger camera and FOV impulse, layered VFX, a lighting accent and a unique sound. |

**Flashes:** controlled, short and local. No repeated full-screen flashing, no strobing, and nothing that hides the objective or an opponent. The no-flashing-above-3-Hz rule still applies.

**Monster-specific attack identity:**

| Monster | Motion |
|---|---|
| **Werewolf** | Animal weight, shoulder- and head-led, a crouch before Pounce, a violent launch with claws extended, a heavy landing, an aggressive recovery. |
| **Ghost** | Less physical: stretches and deforms, a trailing silhouette, smooth acceleration with spectral snaps. Impacts distort the body or outline rather than reading as a punch. |
| **Witch** | Expressive casting through the shoulders, torso and casting arm. Robe and hat secondary motion. Magic visibly comes from the pose, with follow-through after release. |
| **Skeleton** | Exaggerated cartoony motion. Segments lag and overshoot. Impacts briefly offset segments. Rattle Apart has a strong collapse pose and a satisfying reassembly snap. |

**Future actions:** the framework must not be hard-coded to the current four abilities. It must allow melee, lunges, slams, throws, ranged casts, charge and multi-stage attacks, and special cinematic attacks.

**Animation events:**
- Authored markers for presentation only, for example `WindupStart`, `AttackRelease`, `Impact`, `VFX`, `SFX`, `CameraImpulse`, `Footstep`, `TrailOn`, `TrailOff` and `Recovery`.
- Gameplay never depends on a client marker firing. The server owns timing and hit validation, and presentation synchronizes to the authoritative event.

**Quality bar:** a player should recognize the monster from its motion alone. Production includes key poses, silhouette checks, timing and spacing, exaggeration, secondary motion, an impact pass, camera, VFX and audio integration, and a polish pass.

## Measured values (character-framework spike, 2026-10-07)

**Source:** `art/rig/rig_reference.json`. Details in `docs/spikes/character-framework.md`.

**Rig:**
- R15, `HumanoidDescription` scales Height 1, Width 1, Depth 1, Head 1, BodyType 0.3, Proportion 1, default body parts.
- Players spawn as `StarterCharacter`, verified to ignore their avatar.

**Hull:**

| Measurement | Value |
|---|---|
| Height H | 5.4573 studs |
| Width W, across the arms | 3.9453 |
| Body collision width (LowerTorso) | 1.9914 |
| Depth | 1.1606 |
| Root above the ground | 3.1924 |
| Head top above the root | 2.2648 |
| Assembly mass | 14.2551 |
| HipHeight | 2.1924 |

**Joints:**
- 15 `AnimationConstraint`s (kinematic, MaxTorque 3000) and 14 limited `BallSocketConstraint`s, with limits in the JSON.
- At runtime only `HumanoidRootPart`, `UpperTorso`, `LowerTorso` and `Head` collide.

**Contract bones:**
- The 16 R15 part names, `HumanoidRootPart` through `RightFoot`, with the hierarchy in the JSON.
- Each bone's head sits at the joint that drives its part. The Blender template `art/blender/rig/SS_Rig_Reference.blend` is generated from the JSON.

**Coordinates:**
- 1 Blender unit = 1 stud.
- Blender = (−X, Z, Y + 3.1924) of Roblox root space. The template is Z-up and faces −Y, with the origin on the ground under the root.
- Verified through Studio's 3D Importer with FBX: bone positions and socket offsets arrive exact.

**Envelope update:** the minimum width is measured against the body collision width (0.9 × 1.9914), not against W. W spans the arms and would fail an armless Ghost.

## Chosen implementation (verified by the spike, 2026-10-08)

**Gameplay body:**
- The frozen template, invisible, with layered-clothing `WrapTarget`s removed: they share their part's name and collide with skin bone names.
- Gameplay parts are identified by the contract name list or a tag, never as "every BasePart child".

**Visual body:**
- Each client clones the **imported FBX skin model** (the importer's `RootPart` with its bone tree, plus MeshParts on Motor6Ds) into a client-only folder. It is never parented into the gameplay character.
- Every frame, a client driver puts `RootPart` on `HumanoidRootPart` and sets each contract bone to its gameplay joint frame, keeping the bone's imported rest rotation.
  - Verified through extreme held poses and through carry, ragdoll and get-up.
  - Bone drift 0.0001 studs.
  - Gameplay unchanged.
- Bones placed inside the gameplay parts didn't deform a skin at runtime, so they aren't used.
- **Rigid-only pieces** may follow their gameplay part directly. One skin can mix rigid and skinned regions.
- **Sanitized at build time:**
  - no collision, touch or query
  - massless
  - cosmetic collision group
  - only the driven root anchored
  - no scripts, Humanoids, sounds, prompts or extra constraints
- Imported sockets arrive in `RootPart`. The framework attaches them to their bone or visual part.

**Skin meshes:** imported mesh assets. Runtime `EditableMesh` is budget-limited (about 8 × 1,000 triangles per client) and doesn't replicate, so it's a test tool only.

**Animation (verified with uploaded RolaWorks clips):**
- **Gameplay-body layer:**
  - Played by the server, or by the Server Authority `Animate` path, from authoritative state.
  - It replicates the motion to every client, including the owner. Action priority overrides locomotion, and it survives ragdoll and get-up.
  - Clients don't play tracks on the predicted gameplay rig: there they only partly applied and dropped markers.
- **Presentation layer:**
  - Client tracks on the skin's own `AnimationController`, layered on the driven bones. The driver sets `CFrame` and the Animator sets `Transform`, and they compose.
  - Covers custom idle and locomotion flavour, anticipation, impact holds, follow-through, `X_` bones, Skeleton offsets, Ghost stretch, hero, reveal, victory and cinematic playback.
- **Markers:**
  - They fire only where the track plays, within about 0.02 s of their authored time, and don't replicate.
  - Each client starts presentation tracks from replicated authoritative gameplay events and takes its markers from them.
  - Gameplay never waits on a marker.
- Script-driven cosmetic bone motion uses `Bone.CFrame`. Setting `Transform` from script is overwritten by a live character Animator.

**Carry (provisional production starting value):**
- The universal carry point is `(0, 5.5, −1.5)` in `HumanoidRootPart` space.
- **Reserved volume:** no skin geometry within 1.75 studs of it.
- The Blender validator enforces this exactly. The Studio check is advisory.
- It must be revalidated with the real Witch hat and the other launch silhouettes, with carry and charged-throw animation, and with cinematic framing.

## Socket contract (frozen names; positions as noted)

**Gameplay sockets** belong to the gameplay template in `HumanoidRootPart` space. Skins can't define or move them.

| Socket | Position | Status |
|---|---|---|
| `SS_Carry` | (0, 5.5, −1.5) visible pumpkin centre | Canonical. Runtime reconciled 2026-10-17: attachment `Config.CARRY_OFFSET` (0, 5.28, −1.5) + presenter lift 0.22 (was (0, 4.5, 0), 0.78 lower and over the head). Optional per-monster drop: `Catalog/CarryOffsets` (empty) |
| `SS_Beacon` | Follows `SS_Carry` | Provisional |
| `SS_Nameplate` | (0, 7.5, 0) | Provisional: above the carried pumpkin's top |
| `SS_Telegraph` | (0, −3.1924, 0) | Provisional: the ground under the root |

**Cosmetic sockets** are supplied by every skin and may move within the bounds. The defaults used by the placeholders, as `bone: offset from the bone head in Blender space`:

| Socket | Default |
|---|---|
| `HatAttachment` | Head: (0, 0, 0.6) |
| `FaceFrontAttachment` | Head: (0, −0.6, 0) |
| `BodyBackAttachment` | UpperTorso: (0, 0.55, 0.6) |
| `SS_TrailTop` | UpperTorso: (0, 0.55, 1.2) |
| `SS_TrailBottom` | LowerTorso: (0, 0.55, 0) |
| `SS_VFX_Cast` | RightHand: (0, −0.25, −0.2) |
| `SS_VFX_Core` | UpperTorso: (0, 0, 0.85) |

Roblox's other standard R15 attachments (`HairAttachment`, `FaceCenterAttachment`, `NeckAttachment`, `WaistBackAttachment`, the grip attachments) remain available.

**Importer handling (verified):**
- Blender empties are dropped.
- Author each cosmetic socket as an empty. `export_skin.py` writes it as a marker mesh `<Socket>_Att`, which the FBX importer turns into Attachment `<Socket>` at the exact position.
- glTF can't carry sockets.

## Open questions

**Provisional:**
- the carry transform, until the real Witch and the other launch monsters are validated
- triangle, material and texture budgets
- Ghost phase opacity values. Phase must keep a minimum opacity and an outline, rim or silhouette, with a separately readable face.
- the positions of the gameplay sockets other than `SS_Carry`
- anything that depends on device performance

**Still unproven (needs real monsters or devices):**
- Werewolf deformation quality
- Witch robe behaviour and final hat clearance
- Ghost readability in production lighting
- Skeleton scatter quality
- final animation and art quality
- real-device performance with final content
