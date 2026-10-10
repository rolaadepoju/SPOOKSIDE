# Spike: character framework (rig, skin binding, import, animation, validator)

- **Branch:** `spike/character-framework`, from `greybox/monster-abilities`.
- **Place:** local, never-published `character-spike.rbxlx`, served by Rojo on port 34875. It reuses the greybox simulation (Server Authority) for movement, dash, carry, throw, knockback and ragdoll.
- **Dates:** 2026-10-07 and 2026-10-08.
- **Status: complete.**
- **Throwaway:** the spike code under `spikes/character/` is throwaway. The keepers are this document, `docs/art/rig-contract.md`, `art/rig/rig_reference.json`, the Blender template, and the build, export and validate tools in `tools/blender/`.

> **The placeholder geometry is not art direction.** The purple block body with the tall hat and the white sheet are technical test fixtures, ugly on purpose. They are not the Witch or the Ghost, not a skin concept, and not a reference for proportions, colour, material or quality. They must not be developed into final characters. Passing tests with them proves the architecture, not final art quality.

## Locked and verified

| Item | Result |
|---|---|
| Frozen gameplay rig | `art/rig/rig_reference.json`, measured in Studio. Players spawn as one `StarterCharacter` template, never their avatar (verified against a real avatar). |
| Visual and gameplay separation | Visual skins never collide, are massless, can't be hit or touched, and live in a cosmetic collision group. Mass was 14.2551 in every variant, and spatial queries never returned a visual part. |
| Visual-body architecture | **Built on each client, with the skin's own bones driven every frame from the gameplay joints.** Proven with a real imported FBX skin (V2import). |
| Production import format | **FBX.** |
| Export and import settings | Exact values below. Verified end to end: 17 bones, 7 sockets, correct scale and axes. |
| Gameplay neutrality | Every skin variant, including an oversized one and the imported skin, stayed inside the no-skin spread. |
| Socket contract | Names frozen. Cosmetic sockets travel through FBX as `<Socket>_Att` marker meshes. |
| Animation-controller direction | **Proven.** Gameplay-body clips are played by the server and replicate. Presentation clips play on the client skin's own Animator, layered on the driven bones. |
| Marker behaviour | **Proven.** Markers fire where the track plays, within about 0.02 s of their authored time. They don't replicate. |
| Validators | Blender: 2 of 2 placeholders pass, 14 of 14 fixtures rejected with the right code. Studio: hostile skin rejected, runtime sanitizer neutralizes it. |

## Provisional

- **Carry transform:** `(0, 5.5, −1.5)` in `HumanoidRootPart` space, with a 1.75-stud clearance radius. It's the production starting value, not final.
  - It must be revalidated against the real Witch default model and hat.
  - It must also be checked against the real Werewolf, Ghost and Skeleton silhouettes, the carry and charged-throw animations, and cinematic framing.
- **Triangle, material and texture budgets:** the starting hypotheses are 8,000 triangles, 3 materials and 1024² textures. Studio couldn't tell the variants apart.
- **Ghost transparency values:** only the principle is set: a minimum opacity plus an outline or rim, and a readable face.
- **Anything that depends on real-device performance.**

## Still unproven

- final Werewolf deformation quality
- final Witch robe behaviour, and final Witch hat clearance
- final Ghost readability in production lighting
- final Skeleton scatter quality
- final animation and art quality
- real-device performance with final content

## Uploaded test assets (owned by RolaWorks, dev only, off sale)

| Asset | ID | Owner | For sale |
|---|---|---|---|
| SPOOKSIDE DEV - Animation Marker Test | 97335531929808 | RolaWorks (group 446344096) | No |
| SPOOKSIDE DEV - Animation Playback Test | 81163407061992 | RolaWorks (group 446344096) | No |

- Ownership and sale status were verified through `economy.roblox.com/v2/assets/<id>/details`.
- Both were uploaded with Studio's "Save to Roblox", with the creator set to RolaWorks.
- **No mesh assets were uploaded.** The 3D Importer offers an "Upload to Roblox" checkbox, and with it unchecked, imports stay local, which answered every importer question. Production meshes will be uploaded later, owned by RolaWorks; the RolaWorks creator option is available in the same dialogs.

---

## 1. Frozen gameplay rig

**Source:**
- `Players:CreateHumanoidModelFromDescription` with explicit scales: Height 1, Width 1, Depth 1, Head 1, BodyType 0.3, Proportion 1.
- R15, default body parts, Studio 0.742.0.
- These match the greybox dummies, so the greybox's measured tuning still applies.

**Spawning:**
- `Players.CharacterAutoLoads = false`.
- The template is placed in `StarterPlayer` as `StarterCharacter`, then the server calls `LoadCharacter()`.

**Verification:**
- The account's real avatar has scales 0.90 / 0.70 / 0.85 / 1.00, BodyType 0, Proportion 0.5 and 15 accessories.
- The spawned character had 1 / 1 / 1 / 1, BodyType 0.3, Proportion 1, 0 accessories, and part sizes identical to the template.

**Measured hull:**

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
| Joints | 15 `AnimationConstraint`s (kinematic, MaxTorque 3000) and 14 limited `BallSocketConstraint`s |

All joint limits are in the JSON. At runtime the Humanoid turns limb collision off: only `HumanoidRootPart`, `UpperTorso`, `LowerTorso` and `Head` collide.

**Name collision:**
- Every R15 part holds a layered-clothing `WrapTarget` with the same name as the part, which collides with bone names.
- The template removes all WrapTargets. The gameplay body never wears layered clothing.

**Limb detection must be explicit:** the greybox simulation treated every direct `BasePart` child as a ragdoll limb. Production must identify gameplay parts by the contract name list or a tag.

## 2. Visual-body architecture

### Variants tested

| Variant | Built by | Binding | Result |
|---|---|---|---|
| V1 server | Server | Rigid visual parts welded to gameplay parts, in a `Skin` container | Pass. Drift 0.000. |
| V1 client | Each client | Anchored local parts, set to the gameplay part CFrame each frame | Pass. Drift ≤ 0.003. |
| V1 client weld | Each client | Local parts welded to the replicated gameplay parts | Pass. Drift 0.000. Mass unchanged. |
| V2 client | Each client | Skinned mesh plus `Bone`s inside the gameplay parts | **Fail at runtime.** The mesh stays at rest. It worked only in Edit mode. |
| V2d client | Each client | Skinned `EditableMesh` with its own bones, driven each frame | Pass, but `EditableMesh` is a spike tool only. |
| **V2import client** | Each client | **Real FBX-imported skin** (importer `RootPart` with its bone tree, MeshParts on Motor6Ds), cloned locally; each frame `RootPart` is placed on the gameplay root and every contract bone is set from its gameplay joint, keeping its imported rest rotation | **Pass.** |

**V2import results:**
- It follows extreme held poses: arm −150° and forward 90°, torso twisted 35°, leg lifted −60°.
- It held through the motion suite: carry, heavy ragdoll, get-up, light hit, and a heavy hit on the player.
- Bone drift 0.0001 studs, and the skin root sat exactly on the gameplay root.
- Mass stayed 14.2551 and queries returned 0 visual parts.
- Neutrality trials matched baseline: heavy mean 37.494, range 37.149–38.378.

### Selected architecture

- **Gameplay body:** the frozen R15 template, invisible and server-authoritative. It is the only thing that collides, has mass or can be hit.
- **Visual body:**
  - Built on each client from replicated skin ids, as a clone of the imported skin model in a client-only folder.
  - It is **never parented into the character**, so it can't join the gameplay assembly.
  - A client driver places the skin root and contract bones from the gameplay joints every frame.
  - `X_` bones and every presentation layer ride on top (see section 6).
- **Rigid-only pieces** can still follow their gameplay part directly (V1). A single imported skin can mix rigid and skinned regions.
- **Visual parts are sanitized at build time:**
  - no collision, touch or query
  - massless, in the cosmetic collision group
  - only the driven root anchored
  - no scripts, Humanoids, sounds, prompts or extra constraints
- **Why not V2:** binding to bones placed inside the gameplay parts didn't deform at runtime.

### EditableMesh is a spike tool only

- **Budget:** about 8 meshes of 1,000 triangles per client before Roblox refuses ("reaching memory budget limits").
- **Replication:** its content doesn't replicate.
- **Leak:** a mesh that isn't destroyed keeps holding budget.
- **Conclusion:** skins are imported mesh assets.

## 3. Gameplay neutrality

**Motion suite** (dummy carries, takes a heavy hit and ragdolls, light hit on the moving dummy, abilities, heavy hit on the player). Heavy-hit distances on the player:

| Variant | Distance | Ragdoll |
|---|---|---|
| None | 36.59–36.73 studs | 0.75 s |
| V1 server | 37.07–37.16 | 0.75–0.77 s |
| V1 client | 37.27 | 0.75 s |
| V1 client weld | 36.76 | 0.75 s |
| V2d | 36.73 | 0.75 s |
| V2import | 36.73–38.08 | 0.75 s |

Spatial queries returned **0 visual parts** in every variant.

**Repeated dummy trials** (6 to 8 each):

| Variant | Heavy mean (range) |
|---|---|
| None, run 1 | 37.351 (37.038–37.720) |
| None, run 2 | 37.539 (37.149–**38.378**) |
| V1 server | 37.426 |
| V1 server, oversize ×1.8 | 37.609 (max **38.378**) |
| V2import | 37.494 (37.149–38.378) |

- **Light hits:** identical ranges, 5.961–6.566.
- **Ragdoll:** 0.747–0.750 s in every variant.
- **Mass:** 14.2551 everywhere, on the server and on the client.

**Hostile skin:**
- A skin carrying a script, a Humanoid, a sound, a constraint, collision, mass and query on, a `SS_Carry` attachment and a 9 × 12 stud part was rejected by the Studio validator.
- `strip` removed the 4 forbidden objects and `sanitize` neutralized the physics.
- Welded on, mass stayed at 14.2551.

**Prediction cost:** resimulated steps varied between runs with no clear signal; the no-skin baseline alone gave 32 and 45. Device cost still needs measuring.

## 4. 3D Importer: FBX against glTF (local import, no upload)

| | FBX | glTF (GLB) |
|---|---|---|
| Bone hierarchy and exact names | All 16 contract bones plus `X_Tail_01`, correct parents | Same |
| Rig container | Generated `RootPart` (2 × 2 × 1) at the root bone, holding the bone tree, plus an `AnimationController` and an `InitialPoses` folder | Same, but `RootPart` sits at the ground origin |
| Meshes | One MeshPart per Blender mesh, each on a Motor6D to `RootPart` | **Splits a mesh per material** (Segments became Segments and Segments2) |
| Skinning and 4-influence weights | Deforms correctly. Bending `LeftUpperArm` 120° stretched the blended shoulder region. | Same skin data |
| Rigid regions (100% to one bone) | Track their bone | Same |
| Extra `X_` bone | Preserved | Preserved |
| Scale | Needs `global_scale=0.01` plus applied unit scale (default export read 100× too large) | Correct with defaults |
| Axes | Correct, with no axis options needed in the importer (World Forward Front, World Up Top) | Correct |
| Normals | Correct, flat-shaded faces | Correct |
| Materials | Base colours **not** imported: grey Plastic | Same |
| Sockets | **Empties dropped. A mesh named `<Socket>_Att` becomes Attachment `<Socket>`** in `RootPart` at the exact position. | **No Attachments at all** (the marker imports as a MeshPart) |
| Physics defaults | MeshParts arrive collidable and not massless | Same |
| Manual cleanup | None, with the settings below | Sockets can't be carried; must re-merge split meshes |

**Choice: FBX.** It matches glTF on rig preservation and skinning. glTF loses sockets and splits meshes. FBX's only extra need is a fixed export setting.

### Exact Blender export settings (`tools/blender/export_skin.py`)

- **Run:** `blender -b --factory-startup <skin>.blend --python tools/blender/export_skin.py -- <out_dir> fbx`, in background Blender only.
- **Before export:**
  - Socket empties become 0.05-stud marker meshes named `<Socket>_Att`.
  - Everything is set to rest pose.
- **`export_scene.fbx` settings:**
  - `use_selection=True`, `object_types={ARMATURE, MESH, EMPTY}`
  - **`global_scale=0.01`, `apply_unit_scale=True`**, `apply_scale_options=FBX_SCALE_NONE`
  - `axis_forward=-Z`, `axis_up=Y`
  - `use_mesh_modifiers=False`, `mesh_smooth_type=FACE`
  - `use_armature_deform_only=False`, `add_leaf_bones=False`
  - `primary_bone_axis=Y`, `secondary_bone_axis=X`, `armature_nodetype=NULL`
  - `bake_anim=False`, `path_mode=AUTO`
- **Source conventions:** 1 Blender unit = 1 stud, Z-up, facing −Y, origin on the ground under the root, transforms applied.

### Exact Studio 3D Importer settings

**File General:**
- Import Only as a Model: on
- **Upload to Roblox:** on for production, **Creator: RolaWorks**. Off for local tests.
- Import as Package: off
- Add to Workspace: on
- Insert Using Scene Position: off
- Keep Zero Influence Bones: off
- Set Pivot to Scene Origin: on
- Anchored: off
- Uses Cages: off

**Rig General:** Rig Type **Custom**.

**File Transform:** World Forward **Front**, World Up **Top**.

**File Geometry:**
- Scale Unit **Stud**, Scale Factor **1**
- Merge Meshes off, Invert Negative Faces off
- Check that File Dimensions equal the Blender size: 4.10 × 7.72 × 3.38 for placeholder A.

**Final pipeline check:** the final export imported with 17 bones, 4 MeshParts and all 7 sockets as Attachments at their exact offsets (hat 1.70 above the root, `SS_VFX_Cast` at the right hand).

**Framework duties after import:**
- Attach the imported Attachments from `RootPart` to their bones or visual parts.
- Sanitize the physics.
- Never parent the skin into the gameplay character.

**Materials:** base colours don't survive import. The material workflow has to use textures and `SurfaceAppearance`. That's untested with placeholders.

## 5. Rigid against skinned

- Both work through import and runtime driving, and one skin can mix them.
- The placeholder is too crude to judge deformation quality, such as shoulder candy-wrapping under extreme ragdoll. That needs a real Werewolf torso.

## 6. Extra cosmetic bones (`X_Tail_01`)

- **Importer:** preserved under `LowerTorso`, with the right name and position.
- **Procedural driving:** setting bone `CFrame` from script works.
- **`Bone.Transform`:** setting it from script had no visible effect under a live character Animator. Presentation code should drive bone `CFrame`, or play clips through an Animator.
- **Authored clip on the skin's own `AnimationController`, on the client:**
  - `X_Tail_01` swung ±32.8° (authored ±35°) and `UpperTorso` swayed ±5.6°.
  - The gameplay-driven pose stayed locked: maximum `LowerTorso` bone error 0.001 studs.
  - **The driver's per-frame `CFrame` and the Animator's `Transform` compose**, so authored presentation motion layers on top of the gameplay pose.
- **Rest-pose safe:** confirmed on placeholder A.

## 7. Animation playback and markers (uploaded clips)

**Clips:**
- **Marker Test** (97335531929808): 1.2 s, not looping, Action priority, R15 gameplay hierarchy. Arms and torso wind up, release, hold on impact and recover. It carries all 9 presentation markers.
- **Playback Test** (81163407061992): 1.0 s, looping, Idle priority, the imported skin's bone hierarchy (`RootPart > HumanoidRootPart > LowerTorso > UpperTorso / X_Tail_01`). It carries a `Footstep` marker.

**Results:**

| Test | Result |
|---|---|
| Server plays on the server-owned dummy (Server Authority) | Arm −90° to +70°, as authored. Length 1.20, stopped at 1.20. |
| Marker timing on the server | All 9 fired: WindupStart 0.02, TrailOn 0.32, AttackRelease 0.40, Impact, VFX, SFX and CameraImpulse 0.45, TrailOff 0.75, Recovery 0.90 (authored 0.00, 0.30, 0.40, 0.45, 0.75, 0.90). Values arrived. |
| Remote visibility, server-played clip | The client saw the dummy's arm −86.7° to +66.1° (interpolated). |
| Server plays on the player's own predicted character | The owning client saw the full motion (−86.7° to +66.1°). 18 of 18 markers fired on the server. |
| Markers and tracks on clients for server-played clips | **None.** `AnimationPlayed` didn't fire on the client, and no markers arrived. Markers fire only where the track is played. |
| Client plays on its own predicted character | **Only partly applied:** −67.7° to +31.1°. Over about 3 loops only 1 of the expected markers fired. Client tracks on the predicted gameplay rig conflict with Server Authority prediction. |
| Client plays on the client skin's own `AnimationController` | **Full playback**, looping, with `Footstep` firing every loop (0.52, 1.50, 2.50 s), layered over the driven bones. |
| Priority over locomotion (server, walking dummy) | Locomotion alone swung the arm −68.4° to +26.1°. Action over locomotion reached −90.0° to +46.7° while it kept walking. `Stop(0.3)` returned to −68.3° to +26.7°. |
| Ragdoll and get-up during a looping clip | Normal heavy ragdoll (0.75 s, upright after). The track stayed playing and resumed its full −90° to +70° after get-up. |
| Errors and warnings during all of the above | **0.** |

### Selected animation-controller architecture

1. **Gameplay-body layer (server):**
   - Locomotion, carry, throw, ability poses and get-up.
   - Driven from server-authoritative state, and played by the server or by the Server Authority `Animate` path inside the simulation.
   - It replicates to every client, including the owner. Clients don't play tracks on the predicted gameplay rig.
2. **Presentation layer (each client):**
   - Authored clips on the client skin's own `AnimationController` and Animator, layered on top of the gameplay-driven bones.
   - Covers custom idles and locomotion flavour, attack anticipation, impact holds, follow-through and recovery accents, `X_` bones and secondary motion, Skeleton segment offsets, Ghost stretch, hero and reveal poses, victory animation, and cinematic playback.
   - **Markers come from these client tracks.** Each client starts its presentation track from a replicated, authoritative gameplay event. Server-played tracks can't give clients markers.
**Verified with the production Werewolf (2026-10-10):**
- Uploaded clips play on the imported skin's AnimationController while `SkinImported` runs in presentation mode: root bone from the gameplay root, contract bones at rest.
- Ragdoll hands the bones back to physics, with a 0.25 s blend on get-up.
- Presentation tracks start from replicated attributes on every client (`spikes/character/shared/WerewolfAnim.luau`).
- Pounce markers fire within 20 ms of the authoritative release on owner and remote clients.

3. **Gameplay never waits on a marker.** The server owns timing and hit validation. Markers only synchronize VFX, sound, camera and UI around the authoritative event.

This supports the locked presentation and combat requirements (rig contract sections 17 and 18) without limiting monsters to default R15 motion. A cinematic sequence can drive the presentation layer, or a dedicated client-only rig, with no change to gameplay.

## 8. Ghost-style transparency (placeholder B)

- **Authored transparency 0.4:** readable, legless sheet.
- **Phase at about 0.85 effective:** almost invisible against the floor. **Rejected as a target.**
  - Phase must keep a minimum opacity plus an outline, rim or silhouette treatment.
  - Players must never have to track an almost invisible character.
- **Transparency is per MeshPart**, so a readable face must be a separate opaque part or use per-texel alpha.
- **Final opacity values** are an art-direction decision.

## 9. Carry clearance (provisional)

- **Current position:** the greybox carries 4.5 studs straight up, which **clips a tall hat by 1.20 studs**.
- **Sweep against every triangle of placeholder A:** forward 1.5 and up 5.5 gives a 0.59-stud gap.
- **Throw test** (quick throws, deterministic): 32.33 studs at (0, 4.5, 0) and 32.62 at (0, 5.5, −1.5). That's +0.9%, which is acceptable.
- **Starting value:** `(0, 5.5, −1.5)`, with no skin geometry within **1.75 studs** of it.
  - The Blender validator enforces this exactly with a BVH. The Studio check is advisory only.
  - Skins are never squashed to fit.
  - It needs revalidation with the real Witch hat and the other launch monsters.

## 10. Validators

- **Blender pre-export** (`tools/blender/validate_skin.py`), checking:
  - bones, `X_` rules, transforms and scale
  - skinning: weights present, at most 4 influences, normalized
  - triangles, materials and textures
  - envelope
  - carry clearance
  - sockets
  - **Result:** both placeholders pass and **14 of 14 fixtures are rejected** with the expected code. Re-run 2026-10-08: unchanged.
- **Studio post-import** (`spikes/character/shared/SkinValidator.luau`): class allowlist, physics neutrality, gameplay socket names, bones, sockets, envelope, triangles, and an advisory carry check.
  - **Result:** the hostile skin is rejected, and the runtime sanitizer is proven.
- **Envelope correction:** the minimum width is measured against the body's collision width (0.9 × 1.99), not against W, which spans the arms.
- **Not covered yet:** an automated animation-compatibility pass that plays every shared clip on a skin and checks its bounds on each frame. Clip playback is now proven, so this is buildable in production.

## 11. Budgets (provisional)

- **Studio couldn't tell the variants apart:** per-category client memory moved by less than 0.1 MB with 3 skinned characters.
- **Starting hypotheses**, enforced by the validators: at most 8,000 triangles, 3 materials and 1024² textures per skin.
- **Placeholder sizes:** A is 1,056 triangles with 3 materials. B is 322 triangles with 2 materials.
- **Nothing here proves phone performance.**

## 12. Workflow rules learned

- **Blender safety:**
  - Destructive build, export and reset scripts run only in a dedicated background Blender (`blender -b --factory-startup`), and the scripts refuse otherwise.
  - Never factory-reset or reload the artist's interactive session, never close or alter unrelated Blender files, and don't change saved preferences.
  - Before any destructive scene operation, verify the target process and file.
  - Incident: an early template script called `read_factory_settings` in the live Blender. Only the default cube was open, and saved preferences were backed up and untouched. The MCP add-on was re-enabled in the surviving instance.
- **Windows:**
  - Asking the computer-use tool to open an already-running app started a second instance (Blender and Studio). Bring existing windows forward by process instead.
  - Identify the Studio window by title and the Rojo session by project name before connecting.
- **3D Importer queue:**
  - The queue keeps earlier files, each with its own upload and creator settings, and the preview dialog is modal.
  - Clear the queue before each import, and confirm Upload and Creator on the active item before clicking Import.
  - **Verified 2026-10-10:** a freshly opened file defaults to **Upload to Roblox ON with Creator "Me"** (the personal account). Uncheck it on every import; the Import Queue's Creator column stays blank either way, so it is no evidence of the upload state.
- **Materials through the importer (verified on the Werewolf):**
  - A colour map alone becomes `MeshPart.TextureID` on Plastic, with no `SurfaceAppearance`.
  - Adding a roughness map (or any other PBR map) makes the importer build a `SurfaceAppearance`.
  - An emissive map becomes `EmissiveMaskContent`.

## Tooling notes

- **Studio-only temporary clips:** clips registered with `KeyframeSequenceProvider` (temporary ids) load but don't play or fire markers at runtime. Real uploaded Animation assets do.
- **Group-owned animations:** they played in this local, unpublished Studio place. Live servers will need the experience owned by RolaWorks, as the dev experience is.
- **Session-only state:** the imported placeholder skin (`ReplicatedStorage.SpikeAssets`) and the clip sources (`ServerStorage.SpikeAnimations`) live only in this Studio session's DataModel. `character-spike.rbxlx` is a gitignored build output. The FBX can be regenerated with `tools/blender/export_skin.py`, and the clips are uploaded assets.
