# Launch monsters: production wiring

Since 2026-10-18 all ten launch monsters ship in the DEFAULT production build. The four starters
(Werewolf, Witch, Ghost, Skeleton) still unlock through the First Knock and the Yard (Levels 2-4,
`Economy/RosterUnlockConfig.LAUNCH`, unchanged). The six Coin monsters (Vampire, Mummy, Patchwork,
Scarecrow, Gargoyle, Slime) are live everywhere and sold for the LOCKED 600 Coins from Level 5 in the
Hub (`Economy/LaunchCatalogPricing`, `Meta/MonsterStore`). Kits and the launch lock:
[LAUNCH_ROSTER_KIT_MATRIX](../../design/LAUNCH_ROSTER_KIT_MATRIX.md) §3.

## Where each piece lives

| Piece | Location |
|---|---|
| Catalog | `MonsterCatalog` (live, no `devOnly`, no gate flag), `SkinCatalog` `<m>_default`, `AttackCatalog` real rows: `bat_burst`, `tangle_wrap`, `static_slam`, `crow_scatter`, `stone_drop`, `sludge_slide` |
| Abilities | `src/shared/Gameplay/AttackBehaviors/` (`BatBurst`, `TangleWrap`, `StaticSlam`, `CrowScatter`, `StoneDrop`, `SludgeSlide`); movement, Dash and grab-range effects in `Gameplay/Modifiers` (slows never stack) |
| Skin templates | `assets/skins/SS_<M>_Default_FBX.rbxmx` (plus the Vampire's `SS_Vampire_Skin_Alt_FBX` / `_Premium_FBX`), mounted as `ReplicatedStorage.MonsterSkins` by `default.project.json` and every project built on it |
| Ownership | `assets/skin_manifests/<m>_assets.json` (RolaWorks, group 446344096) |
| Presentation | `src/client/Presentation/Monsters/<M>.luau`: idle/run/carry/carryRun, select/ready/topKeepers/mastery, and the ability clip played from the authoritative stamps (`ssAt`, `csAt`, `sdAt`/`sdDive`/`sdLand`, `slAt`/`slN`) with `Effects.groundRing` telegraphs (beams only, no new assets). The ability clips are the uploaded `_Preview` assets, reused unchanged |
| Results | `Top3StagePresenter.RESULT_CLIPS` = victory, then `topKeepers`, then idle |
| Clip sources | `assets/skins_draft/anims/` (not mounted by any project) |

`ui-static-checks.mjs` enforces it: no project mounts `assets/skins_draft`; every catalog template
exists in `assets/skins` with the same root name; every asset id in a Coin monster's templates and
profile is in its manifest, and every manifest clip is in the profile.

## DEV gates (Studio shortcuts only)

`Flags/DevTestGate` (`vampireTest`, `mummyTest`, `launchMonsterTest`) no longer hides any monster.
Only `production-test.project.json` sets the attributes, and they open only the Studio grants on a
session-memory profile: `/spk test-vampire` (and `test-vampire-premium`) and
`/spk test-launch-monsters` (the five other Coin monsters). The catalog `devOnly` mechanism is kept
for a future pipeline-proof monster.

## Studio validation (owed; nothing here was run in Studio)

1. `rojo build production-test.project.json -o production-test.rbxlx`, open it, Play (solo).
2. `/spk test-level5`, then `/spk test-launch-monsters` and `/spk test-vampire` (or `/spk test-coins 3600` and buy in the Shop).
3. Pick each monster in the Locker or Monster Select and use the attack: Static Slam rings and hits,
   Crow Scatter zone slow and grab cut, Stone Drop rise / dive / landing ring, Sludge Slide trail.
4. Check carry and carryRun, the Top 3 pose (topKeepers) and the Mastery shrine for each.
