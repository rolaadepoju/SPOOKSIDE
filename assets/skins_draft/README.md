# Draft skin templates (NOT mounted in any production project)

`SS_Vampire_Default.rbxmx` is the Vampire v1 import (2026-10-16): 22 bones, 7 sockets, a body
SurfaceAppearance (Color + Roughness) and emissive eyes, body 4.64 x 6.86 studs, sanitized like the
shipped templates (no collide/touch/query, massless).

It is a draft because:

- Its mesh and textures are owned by the owner's personal account (immaNickuh), not RolaWorks.
  Studio's 3D Importer created the asset ids although "Upload to Roblox" was unchecked.
- The art has an open polish list (docs/art/vampire/vampire-production.md).

Mounting: ONLY `production-test.project.json` mounts it, as `MonsterSkins.SS_Vampire_Default_FBX`
(the name `SkinCatalog` expects), together with the `SS_VampireTest` place attribute that opens the
DEV-ONLY Vampire gate. `default.project.json` and every other project must not (the static UI checks
fail if one does). Move the file to `assets/skins/SS_Vampire_Default_FBX.rbxmx` only after the
polished mesh is imported and uploaded under RolaWorks.

`anims/` holds the KeyframeSequences built by `node tools/roblox/build-vampire-clips.mjs` from
`art/blender/monsters/vampire/default/export/SS_Vampire_Clips.json` (rebuild after any clip change).
They are not playable until published as Animation assets (the lead's step); see
docs/art/vampire/vampire-production.md "Runtime integration".
