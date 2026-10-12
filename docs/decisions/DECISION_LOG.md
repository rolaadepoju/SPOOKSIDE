# Decision log

Already-established decisions only, each with its canonical source. Back to [[00_HOME]].

| Decision | Summary | Source |
|---|---|---|
| **Server Authority** | `Workspace.AuthorityMode = Server` for greybox and production; the client supplies inputs, the server decides hits, knockback and objective ownership | [physics-authority.md](../spikes/physics-authority.md) §4 |
| **Standardized hidden R15 gameplay body** | The frozen R15 template, invisible and authoritative, shared by every monster; skins never change hull, hitbox or carry point | [rig-contract.md](../art/rig-contract.md) §1–3, "Chosen implementation" |
| **Client visual skins** | Each client clones the imported skin outside the character and drives it from gameplay joints; sanitized, never part of physics | [character-framework.md](../spikes/character-framework.md) §2 |
| **FBX production format** | FBX through the Studio 3D Importer (glTF splits meshes per material) | [character-framework.md](../spikes/character-framework.md) §4 |
| **Studio KeyframeSequence animation workflow** | Clips sampled from Blender, rebuilt as Studio KeyframeSequences, uploaded under RolaWorks; raw FBX animation import is not used | [witch-production.md](../art/witch/witch-production.md), [ghost-production.md](../art/ghost/ghost-production.md) |
| **Gameplay never waits on markers** | Markers only sync VFX, sound, camera and UI around authoritative events | [character-framework.md](../spikes/character-framework.md) §7 |
| **Universal carry transform** | Carry point `(0, 5.5, −1.5)` in HRP space with a 1.75-stud reserved volume, enforced by the Blender validator (provisional starting value) | [rig-contract.md](../art/rig-contract.md), "Carry" |
| **Crooked & Candlelit** | The locked art identity, approved 2026-10-08 | [art-bible.md](../art/art-bible.md) §1 |
| **No external human playtesting until substantial EA assembly** | Testing policy locked 2026-10-07; internal verification continues | [PROJECT_STATE.md](../../PROJECT_STATE.md), "Testing policy" |

New decisions are recorded in their canonical doc first, then indexed here.
