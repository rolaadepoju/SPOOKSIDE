# Vampire skin template (test place only)

`SS_Vampire_Default.rbxmx` is the POLISHED Vampire (lead shelf review: passes as the fifth shipped
monster). Every asset it references is owned by RolaWorks; see `vampire_assets.json`, verified with
GetProductInfo.

It stays in this unmounted folder, mounted only by `production-test.project.json`, until the owner
releases the Vampire to the live private build. Then move it to `assets/skins/` (the production
MonsterSkins mount) and lift the `vampireTest` gate.

Animations are not uploaded yet, so `CLIP_IDS` in `Monsters/Vampire.luau` is empty.
