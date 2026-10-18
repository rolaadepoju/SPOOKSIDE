# Skin sources (not mounted)

No Rojo project mounts this folder (a static check enforces it). It keeps only clip sources:
`anims/` holds the KeyframeSequences built by `tools/roblox/build-vampire-clips.mjs` and
`tools/roblox/build-monster-clips.mjs` before they were uploaded.

Since 2026-10-18 every launch monster ships: the skin templates live in `assets/skins/`
(`SS_<Monster>_Default_FBX.rbxmx`, the production `ReplicatedStorage.MonsterSkins` mount) and the
RolaWorks ownership manifests in `assets/skin_manifests/`.
