# Spike: character framework (rig, skin binding, validator)

- **Branch:** `spike/character-framework`, from `greybox/monster-abilities`.
- **Place:** local, never-published `character-spike.rbxlx`, served by Rojo on port 34875. It reuses the greybox simulation (Server Authority) for movement, dash, carry, throw, knockback and ragdoll.
- **Dates:** 2026-10-07 and 2026-10-08.
- **Status:** done, except for the steps that need an asset upload. Those stopped before any upload, as instructed (see "Blocked").
- **Throwaway:** the spike code under `spikes/character/` is throwaway. The keepers are this document, `docs/art/rig-contract.md`, `art/rig/rig_reference.json`, the Blender template and the validators in `tools/blender/`.

> **The placeholder geometry is not art direction.** The purple block body with the tall hat and the white sheet are technical test fixtures, ugly on purpose. They are not the Witch or the Ghost, not a skin concept, and not a reference for proportions, colour, material or quality. They must not be developed into final characters.

## Results at a glance

| Question | Result |
|---|---|
| Frozen gameplay rig | **Done.** `art/rig/rig_reference.json`, measured in Studio. Players spawn as the template, never as their avatar (verified against a real avatar). |
| Blender reference template | **Done.** `art/blender/rig/SS_Rig_Reference.blend`, generated from the JSON. Bone heads match the measured joints, and validator checks pass on skins built from it. |
| Rigid visual parts follow the rig (V1) | **Pass**, built on the server or on the client. Maximum drift 0.000–0.003 studs over 34,560 samples per run, through carry, heavy ragdoll, light hits and get-up. |
| Skinned mesh bound to bones in the gameplay parts (V2) | **Failed at runtime.** It worked in Edit mode, but in a running client the mesh stayed in its rest pose. |
| Skinned mesh with its own bones driven from the gameplay joints (V2d) | **Pass at runtime.** It deforms correctly in held extreme poses and through the motion suite. |
| Mirrored visual rig (V3) | **Not built.** V1 and V2d passed, so the fallback wasn't needed. |
| Skins can't affect gameplay | **Proven** (see "Gameplay neutrality"). |
| Extra cosmetic bone | Procedural driving works. Authored clips can't be tested without an upload. |
| Ghost-style transparency | Readable at 0.4. A phase state at about 0.85 effective transparency becomes unreadable against the floor. |
| Carry clearance | The current carry point clips a tall hat by 1.2 studs. **Candidate (0, 5.5, −1.5)** clears it, and quick-throw distance changes by +0.9%. |
| Validators | Blender: 2 of 2 placeholders pass, 14 of 14 fixtures rejected with the right code. Studio: hostile skin rejected, runtime sanitizer neutralizes it. |
| FBX against glTF, and the importer round-trip | **Blocked before upload.** Both formats are exported and ready. |
| Animation controller direction | Chosen with partial evidence. Clip playback and markers are blocked on uploaded animations. |
| Budgets | Provisional only. Studio can't measure device cost. |

## 1. Frozen gameplay rig

**Source:**
- `Players:CreateHumanoidModelFromDescription` with explicit scales: Height 1, Width 1, Depth 1, Head 1, BodyType 0.3, Proportion 1.
- R15, default body parts, Studio 0.742.0.
- These are the values the greybox dummies used, so the greybox's measured tuning still applies.

**Spawning:**
- `Players.CharacterAutoLoads = false`.
- The template is placed in `StarterPlayer` as `StarterCharacter`, then the server calls `LoadCharacter()`.

**Verification:**
- The account's real avatar has scales 0.90 / 0.70 / 0.85 / 1.00, BodyType 0, Proportion 0.5 and 15 accessories.
- The spawned character had 1 / 1 / 1 / 1, BodyType 0.3, Proportion 1 and **0 accessories**.
- Its part sizes were identical to the template, with a size difference of 0.

**Measured hull:**

| Measurement | Value |
|---|---|
| Height H | 5.4573 studs |
| Width W, across the arms | 3.9453 |
| Depth | 1.1606 |
| Root above the ground | 3.1924 |
| Head top above the root | 2.2648 |
| Assembly mass | 14.2551 |
| HipHeight | 2.1924 |
| Joints | 15 `AnimationConstraint`s (kinematic, MaxTorque 3000) and 14 limited `BallSocketConstraint`s |

All joint limits are in the JSON.

**Runtime collision differs from a fresh clone:**
- The Humanoid turns limb collision off at runtime.
- Only `HumanoidRootPart`, `UpperTorso`, `LowerTorso` and `Head` collide.
- The JSON records this runtime state.

**Name collision found:**
- Every R15 part holds a layered-clothing `WrapTarget` **with the same name as the part**, which collides with skin bones named after the contract bones.
- The gameplay template removes all WrapTargets. The gameplay body never wears layered clothing.

**Limb detection must be explicit:**
- The greybox simulation treated every direct `BasePart` child of a character as a ragdoll limb.
- Production must identify gameplay parts by the contract name list or a tag, never as "all parts".
- The spike patched this with a `cosmetic` attribute.

## 2. Visual-body architecture

### Variants tested

| Variant | Built by | Binding | Result |
|---|---|---|---|
| V1 server | Server | Visual parts welded to gameplay parts, in a `Skin` container | Pass. Drift 0.000. |
| V1 client | Each client | Anchored local parts, set to the gameplay part CFrame each frame | Pass. Drift ≤ 0.003. |
| V1 client weld | Each client | Local parts welded to the replicated gameplay parts | Pass. Drift 0.000. Client-side mass unchanged. |
| V2 client | Each client | Skinned mesh plus `Bone`s inside the gameplay parts | **Fail at runtime.** Mesh stays at rest. |
| V2d client | Each client | Skinned mesh with its own `Bone`s, driven each frame from the gameplay joints | **Pass.** |

### V2 runtime failure, in detail

**Edit mode:** a skinned MeshPart parented directly under a Humanoid rig was deformed by bones inside the rig's other parts.

**Running client:**
- The same setup stayed at rest, even though the gameplay limbs had moved: a held pose with an arm at −150°, the torso twisted 35° and a leg at −60°.
- Removing the Animator didn't change it.
- A skinned mesh whose bones are **inside the mesh part** does deform in the running client.
- A skinned mesh in a **nested** Model never picked up bones from the character's parts, even in Edit mode.

### Selected direction

- **Gameplay body:** the frozen R15 template, invisible, server-authoritative. It is the only thing that collides, has mass or can be hit.
- **Visual body:** built on each client from replicated skin ids.
  - Rigid regions follow their gameplay part (V1).
  - Skinned regions carry their own bones, which a client driver sets every frame from the gameplay joints (V2d).
  - The same driver is where presentation offsets live:
    - `X_` bones
    - Skeleton segment scatter
    - Ghost stretch
    - impact holds
  - None of that ever touches gameplay.
- **Why built on the client:**
  - The skinned path (V2d) is client-driven anyway.
  - It adds nothing to server physics or network traffic: the server never holds visual parts, so they can't affect the simulation.
  - Presentation and cinematic layering naturally belongs there.
  - V1 built on the server also passed and remains viable for rigid-only cases.
- **Still unproven, needs an imported asset:** V2d with a real imported skinned mesh, meaning importer-created bones and a real asset instead of an `EditableMesh`.

**Visual-part rules, enforced by sanitizing at build time:**
- `CanCollide`, `CanTouch` and `CanQuery` false
- `Massless` true
- in a cosmetic collision group that collides with nothing
- never anchored when welded
- no scripts, Humanoids, sounds, prompts or constraints other than the skin's own welds

### EditableMesh is a spike tool only

- **Budget:** about **8 meshes of 1,000 triangles per client** before Roblox refuses with "reaching memory budget limits".
- **Replication:** its content doesn't replicate.
- **Leak:** a mesh that isn't destroyed keeps holding budget.
- **Conclusion:** production skins must be imported mesh assets.

## 3. Gameplay neutrality

**Motion suite, every variant:**
- the dummy carries
- it takes a heavy hit and ragdolls for 0.75 s
- a light hit on the moving dummy
- abilities
- a heavy hit on the player

| Variant | Heavy hit on the player | Ragdoll | Spatial queries returning visual parts |
|---|---|---|---|
| None | 36.59–36.73 studs | 0.75 s | 0 |
| V1 server | 37.07 | 0.75 | 0 |
| V1 client | 37.27 | 0.75 | 0 |
| V1 client weld | 36.76 | 0.75 | 0 |
| V2 client | 36.73 | 0.75 | 0 |
| V2d | 36.73 | 0.75 | 0 |

**Repeated identical dummy trials (6 to 8 each):**

| Variant | Heavy mean (range) | Light mean (range) | Ragdoll |
|---|---|---|---|
| None, run 1 | 37.351 (37.038–37.720) | 6.062 (5.961–6.566) | 0.748 s |
| None, run 2 | 37.539 (37.149–**38.378**) | 6.491 (5.961–6.566) | 0.749 s |
| V1 server | 37.426 (37.119–37.720) | 6.264 (5.961–6.566) | 0.749 s |
| V1 server, oversize ×1.8 | 37.609 (37.332–**38.378**) | 6.264 (5.961–6.566) | 0.748 s |

**Reading the numbers:**
- The oversize skin's highest value equals the no-skin highest value exactly, so every skinned result falls inside the no-skin spread.
- **Assembly mass was 14.2551 in every variant**, on the server and on the client.

**Hostile skin test:**
- A skin carrying a script, a Humanoid, a sound, a ball-socket constraint, collision, mass and query on, a `SS_Carry` attachment and a 9 × 12 stud part was rejected by the validator.
- `strip` removed the 4 forbidden objects and `sanitize` neutralized the physics.
- Welded to the dummy, mass stayed at 14.2551.

**Prediction cost:** resimulated steps per motion-suite run varied from 29 to 60 across all variants, including two no-skin runs at 32 and 45. There is no clear signal in Studio. The cost on real devices still needs measuring.

## 4. Rigid against skinned

- **Rigid (V1):** works with no deformation logic. It's the natural fit for Skeleton segments and anything that shouldn't bend.
- **Skinned (V2d):**
  - The blended torso, shoulder and upper-arm region of placeholder A deformed smoothly in a held extreme pose: arm raised 150°, arm forward 90°, torso twisted 35°, leg lifted 60°.
  - Rigid pieces inside the same mesh, weighted 100% to one bone, tracked their bones.
  - A single merged mesh can mix both, so the contract doesn't need two pipelines.
- **Placeholder limits:** the placeholder is far too crude to judge deformation quality, such as candy-wrapping at the shoulders under extreme ragdoll. That needs a real Werewolf torso.

## 5. Extra cosmetic bones (`X_Tail_01`)

- An `X_` bone under its contract bone inside the skin mesh can be driven procedurally on the client by setting the bone's **`CFrame`**. The tail visibly swung.
- **Setting `Bone.Transform` from script had no visible effect** on bones under a character with a live Animator. Presentation code should drive bone `CFrame`, or go through the Animator with real clips.
- **Authored clips are blocked.** Clips registered with `KeyframeSequenceProvider` (temporary, Studio-only ids) loaded and reported playing, but moved nothing and fired no `KeyframeMarker`s. That held on a client, on the server, and on a plain local rig with an `AnimationController`. Testing authored clips needs an uploaded Animation asset.
- **Replication:** client-built visuals don't replicate, and that's fine. Each client derives `X_` bone motion from replicated gameplay state and presentation events.
- **Rest-pose safe:** placeholder A looks correct with `X_Tail_01` at rest, as the contract requires.

## 6. Ghost-style transparency (placeholder B)

- **Authored transparency 0.4:** the legless sheet reads clearly and the background shows through.
- **Phase on top** (an extra 0.75 through `LocalTransparencyModifier`, about 0.85 effective): **almost invisible against the floor**, with only the head reading against the sky. That fails readability.
  - Phase needs a minimum opacity plus an outline or rim effect, as the greybox did with a Highlight.
  - It must not depend on near-total transparency.
- **Transparency is per MeshPart.** In the merged mesh the black eyes went translucent too, so a readable Ghost face must be a separate opaque part, or use per-texel alpha.
- **Sorting:** no artifacts seen in the angles captured. A real map and lighting still need checking.

## 7. Carry clearance

**Current position:**
- The greybox carries the pumpkin 4.5 studs straight above the root.
- The pumpkin has a 1.25-stud radius, so its underside sits 0.985 studs above the head top.
- Placeholder A's hat, tip at 4.515 studs above the root, **intersects it by 1.20 studs**.

**Sweep against every triangle of placeholder A** (gap in studs, positive is clear):

| Forward \ Up | 4.5 | 5.0 | 5.5 | 6.0 | 6.5 |
|---|---|---|---|---|---|
| 0 | −1.20 | −0.76 | −0.26 | 0.24 | 0.74 |
| 1.0 | −0.20 | −0.09 | 0.19 | 0.57 | 1.00 |
| 1.5 | 0.30 | 0.37 | **0.59** | 0.90 | 1.27 |
| 2.0 | 0.78 | 0.86 | 1.02 | 1.28 | 1.60 |

**Throw test** (quick throws, real key input, 2 trials each, deterministic):

| Carry point | Distance | Peak |
|---|---|---|
| (0, 4.5, 0) | 32.33 studs | 7.68 |
| (0, 5.5, −1.5) | 32.62 studs | 8.68 |

**Recommended rule:**
- The universal carry point is **(0, 5.5, −1.5)**: 5.5 studs up and 1.5 forward from `HumanoidRootPart`. This is a candidate pending approval.
- No skin geometry may come within **1.75 studs** of it (pumpkin radius plus a 0.5 margin).
- The Blender validator checks this exactly with a BVH (`CARRY_CLEARANCE`). The Studio check uses part bounding boxes and is advisory only, because the box over-reports on merged skinned meshes.
- A Witch hat therefore has to lean back or stay under about 4.5 studs above the root over the head's centre, instead of the pumpkin being moved per skin.
- The throw's release point moves with the carry point, so the throw and fuse feel needs re-checking once real animation exists.

## 8. Animation controller direction

**Evidence:**
- Under Server Authority, the gameplay rig's joints are animated inside the simulation by Roblox's `Animate` module.
- A track played on the gameplay character from a client didn't move the joints.
- The client visual layer can be posed freely through driven bone `CFrame`s.

**Direction (pending clip tests):**
1. **Gameplay-body animation:**
   - Authored clips uploaded as Animation assets (idle, locomotion, ability, carry, throw, get-up and so on).
   - A production controller that replaces `Animate`, selects clips from server-replicated gameplay state, and conforms to server timing.
   - It must keep handling the `FallingDown` ragdoll state, as the greybox did.
2. **Presentation layer**, on the client and on top of the visual skeleton:
   - `X_` bones and secondary motion
   - Skeleton segment offsets
   - Ghost stretch
   - impact holds and hit-stop poses
   - VFX, sound and camera cues synchronized to authoritative gameplay events
3. **Animation markers** (`WindupStart`, `Impact`, `TrailOn` and so on) are for presentation only. Gameplay never waits on a client marker.

**Still to prove**, once an animation upload is approved:
- custom clips through the replacement controller under Server Authority
- markers firing
- clips driving `X_` bones
- blending between locomotion and ability layers

## 9. Validators

**Blender pre-export** (`tools/blender/validate_skin.py`). It checks:
- contract bones: names, parents and positions within 0.02 studs
- `X_` naming and depth (at most 3)
- unknown bones
- transforms applied
- scale: rig height within 1%
- skinning: present, every vertex weighted, at most 4 influences, weights summing to 1
- triangles, materials and texture sizes
- envelope: height, width, minimum width, forward reach, ground
- carry clearance
- required cosmetic sockets present and no gameplay socket names
- embedded text blocks

**Results:**
- Placeholders A and B pass.
- **14 of 14** fixtures (`art/blender/spike/fixtures/`, expected codes in `EXPECTED.txt`) are rejected with the expected code.
- It also caught a real bug in the placeholder builder: weights normalized before small influences were dropped, which the builder now does in the right order.

**Studio post-import** (`spikes/character/shared/SkinValidator.luau`). It checks:
- an allowlist of classes, which rejects scripts, Humanoids, sounds, prompts and constraints
- physics neutrality
- gameplay socket names
- contract bones and `X_` rules
- required sockets
- bounds against the envelope
- triangle budget, from an attribute
- an advisory carry check

**Results:**
- The hostile skin was rejected on every code.
- The V2d skinned mesh passed the bone and physics checks.
- The carry box check over-reports on merged meshes, as noted above.

**Runtime safety net:** `SkinBuilder.strip` and `sanitize`, proven by the hostile-skin test.

**Not covered yet:** animation compatibility, meaning playing every required clip on a skin and checking its bounds on each frame. It needs uploaded clips.

**Envelope correction:** the minimum width is now measured against the body's collision width (LowerTorso, 1.99) at 0.9×, not 0.8 × W. W spans the arms, so an armless Ghost sheet would wrongly fail.

## 10. Budgets (provisional)

- **Studio couldn't tell the variants apart.** Per-category client memory (`GraphicsMeshParts`, `GraphicsTexture`, `PhysicsParts`, `Animation`) moved by less than 0.1 MB across them with 3 skinned characters.
- **Resimulation cost** showed no signal, as noted in section 3.
- **The validators enforce the starting hypotheses:** at most 8,000 triangles per skin including its accessories, at most 3 materials, textures at most 1024².
- **Placeholder sizes:** A is 1,056 triangles with 3 materials. B is 322 triangles with 2 materials.
- **Nothing here proves phone performance.** Every device-dependent budget stays provisional until real-device testing with a real monster.

## 11. Export format

- **Exports:** FBX and GLB of A, B and the scale probe are in `art/export/spike/`, which is gitignored and regenerated by `tools/blender/export_skin.py`.
- **Candidate FBX settings:**
  - forward −Z, up Y
  - scale 1.0, `FBX_SCALE_NONE`
  - no leaf bones
  - primary bone axis Y
- **Candidate GLB settings:** Y-up, skins on, no animation.
- Studio's 3D Importer dialog lists FBX, OBJ, GLB and GLTF.
- **Format not chosen.** Importing was blocked before any upload.

**Our own data path is verified:** the scale and axis conversion from Blender to Roblox root space round-trips exactly. Exported bone heads equal the joints measured in Studio, for example `LeftUpperArm` at (−0.9716, 0.8465, 0).

## Blocked (needs approval)

1. **The 3D Importer test** (FBX against glTF, importer bone and socket handling, real skinned mesh with V2d). Selecting a file for the importer was refused by the session's permission check, and the importer may upload the placeholder mesh to Roblox.
   - **Needed:** approval to import the placeholder FBX and GLB and, if Roblox requires it, upload them as free assets owned by RolaWorks.
   - **Local alternative:** none for the importer path itself. `EditableMesh` stood in for runtime binding only.
2. **Authored animation playback and markers.** Locally registered clips don't play at runtime.
   - **Needed:** approval to upload one or two placeholder animation clips owned by RolaWorks.

## Still unprovable until a real launch monster exists

- whether real art quality fits the budgets, and silhouette readability at phone size
- Werewolf shoulder and torso deformation in extreme ragdoll poses
- the Witch robe in ragdoll, and a final hat against the carry volume
- Ghost readability with its real phase treatment against real map lighting
- Skeleton scatter and reassembly presentation quality
- custom animation feel, and how the shared clips look on each monster's proportions
- device performance with 8 final monsters, the map and VFX
- final confirmation that the shared R15 skeleton is enough for every final shape

## Tooling incidents in this spike

- **Blender factory reset:** an early version of the template script called `read_factory_settings` inside the artist's live Blender. That unloaded the MCP add-on and reset in-memory preferences.
  - Nothing was lost: the scene was the default cube, and the saved preferences file was backed up and untouched.
  - The broken instance was stopped, and the MCP add-on was re-enabled in the remaining instance.
  - **Rule:** build scripts run only in a separate background Blender (`blender -b --factory-startup`), and refuse to run otherwise.
- **Duplicate app windows:** asking the computer-use tool to open an app that was already running started a second instance, once for Blender and once for Studio. The extra instances were closed. Bring existing windows forward by process instead.
