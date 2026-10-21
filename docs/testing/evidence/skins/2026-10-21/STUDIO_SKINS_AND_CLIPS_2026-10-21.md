# Studio check: Coin finishes, premium skins, presentation clips (2026-10-21)

Studio, `production-test.rbxlx` built at `8b888f8c` (the production `ReplicatedStorage.MonsterSkins` templates and the RolaWorks clip ids). Back to [[00_HOME]].

## Skins (Edit mode)

All twenty templates were cloned from `ReplicatedStorage.MonsterSkins` onto a neutral stage, Coin finish (`SS_<M>_Skin_Alt_FBX`) left and premium (`SS_<M>_Skin_Premium_FBX`) right, and captured close.

| Monster | Coin finish | Premium |
|---|---|---|
| Werewolf | PASS | PASS (Moonlit Inspector: hat, monocle) |
| Witch | PASS | PASS |
| Ghost | PASS | PASS |
| Skeleton | PASS | PASS |
| Vampire | PASS | PASS |
| Mummy | PASS | PASS |
| Patchwork | PASS | PASS |
| Slime | PASS | PASS |
| Scarecrow | PASS | PASS |
| Gargoyle | PASS | PASS |

PASS = the RolaWorks textures load (no grey or missing texture), the eyes read, the silhouette and accessories are intact. Captures: `STUDIO_Skins_*.jpg` in this folder. Not covered: the skins worn on a moving player in a round (the DEV Player wore the Werewolf Coin finish, Rainwalker, after a trunk open).

## Presentation clips (Play, server)

Each of the 25 clips in `assets/skin_manifests/presentation_clips_upload.json` (Select, READY, Top Keepers and Mastery for the four starters, and the nine personality emotes) was loaded on a clone of its own monster's default template and played. Every id is also registered in the client (`Presentation/Monsters/*.luau` or `Presentation/EmoteClips.luau`).

| Result | |
|---|---|
| Load | 25 of 25 |
| Length | equals the authored seconds (looping clips one frame shorter, as authored) |
| Rig driven | 9-24 bones moved per clip (Mummy Unwind Wave 9 of 22, the lowest; every other clip 11+) |

Not covered: playback at each UI moment for every monster (Select screen, READY, Top 3 podium, Hub emote), which specs and the registry readers cover.
