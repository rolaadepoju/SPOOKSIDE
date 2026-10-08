# SPOOKSIDE character rig and skin contract

- **Status:** contract principles approved 2026-10-07. The character-framework spike (`docs/spikes/character-framework.md`) fills in the measurements and chooses the implementation.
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

**Open:** exact FBX or glTF settings. The spike sets them.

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

## Measured values

Filled in by the spike from `art/rig/rig_reference.json`. Nothing here yet.

## Chosen implementation

Filled in by the spike. Nothing chosen yet.

## Open questions

The spike starts with the open items marked in each section above. Its findings record what it resolved and what still needs a real launch monster.
