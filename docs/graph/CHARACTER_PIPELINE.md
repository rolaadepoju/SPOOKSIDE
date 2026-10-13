# Character pipeline

The proven path for Werewolf, Witch and Ghost. Canonical: [rig-contract.md](../art/rig-contract.md) §15–16, [character-framework.md](../spikes/character-framework.md) §4, §7, §12, and each monster's production doc. Back to [[00_HOME]].

## Steps

1. **Blender**: build in a background Blender (`blender -b --factory-startup`) from `tools/blender/<monster>/build_<monster>.py`.
2. **Validator**: `tools/blender/validate_skin.py` must report PASS (contract bones, budgets, carry gap, bounds).
3. **FBX export**: `tools/blender/export_skin.py` (sockets become markers).
4. **Studio Import 3D**: clear the import queue first.
5. **Upload to Roblox OFF** for local validation. A fresh file defaults to ON with Creator "Me", so uncheck it on every import.
6. **Real skin validation**: sockets, `SurfaceAppearance`, neutrality, carry clearance on the real import.
7. **Studio KeyframeSequence preparation**: sample the Blender clips to JSON, then build KeyframeSequences in Studio with `WerewolfReview.keyframeSequence`.
8. **Manual RolaWorks animation upload**: the user saves the clips with Creator **RolaWorks**, verified on screen. This is a hard stop that needs explicit approval.
9. **Runtime animation IDs**: written into the monster's Anim module (`src/client/Presentation/Monsters/<Monster>.luau` `CLIPS`; the skin template is extracted to `assets/skins/` with `tools/roblox/extract-skin-templates.mjs`).
10. **Single-client validation**: idle, run, carry, ability, markers, VFX, ragdoll and get-up.
11. **2-client gate**: remote playback, markers, ragdoll, re-grab, drift 0, no stuck or doubled tracks.
12. **Production-ready status**, pending later phone/performance validation.

## Lessons from Werewolf, Witch and Ghost

- **Raw FBX animation import can cause rest-frame issues.** The Witch's first uploads played flipped because Studio applied the keys against a different rest.
- **Studio-rebuilt KeyframeSequences are the proven workflow** (zero bone error against direct posing).
- **Gameplay never waits on animation markers.**
- **The Creator must be RolaWorks** for production animation uploads.
- **Model validation imports stay local** (Upload OFF).
- **Sockets and cosmetic bones cannot affect gameplay.**
- **The hidden gameplay rig stays authoritative.**
- Every leaf bone needs geometry, or the 3D Importer prunes it (the Witch lesson).
- A colour map alone gives Plastic + `TextureID`; any PBR map makes the importer build a `SurfaceAppearance`; an emissive map becomes `EmissiveMaskContent`.
- Studio-only temporary clips (`KeyframeSequenceProvider`) don't play or fire markers at runtime. Real uploaded assets do.

Related: [[ART_PIPELINE]], [[TESTING]], [[RUNTIME_ARCHITECTURE]].
