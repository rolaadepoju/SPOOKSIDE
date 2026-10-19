# Last Train: first Studio run (2026-10-19)

| Field | Value |
|---|---|
| Build | `2759180c`, place `last-train-test.rbxlx` (`last-train.project.json`) |
| Environment | Roblox Studio Play (solo), unconfigured place, TEMP greybox (kit not imported) |
| Device / input | Desktop; Grab via `GameplayInput.Grab:Fire`, teleports via the Studio MCP |
| Real clients | 1 |

| Scenario | Expected | Observed | Result |
|---|---|---|---|
| Map build | Builds without warnings | `[LastTrain] map: 143 colliders (100 NoRest) ... 195 TEMP greybox pieces`; `last_train markers checked: 0 problem(s)`; lighting `last_train_moonlit` | PASS |
| Capture staging | Two stands, team pods | pumpkins at x = ±146 on their stands; team 1 spawned in its pod (-159, -91) | PASS |
| Route timing (engine pathfinding, walk 16) | Main route 14-22 s | stand to stand 286 studs = 17.9 s; spawn to own stand 6.7 s; spawn to centre 12.0 s; spawn to enemy stand 21.0 s | PASS |
| Steal and capture | Scores on the real stands | steal CARRIED, capture 1-0, scored pumpkin HOME_REARMING | PASS |
| Keep | Shared pumpkin on the dais, flank spawns | pumpkin (0, 2.7, 0); player spawned at (94, 62) | PASS |
| Console | No script errors | none (Roblox core UIBlox warnings and an engine asset-type warning for an id not in this repo) | PASS |

Not verified: walking every route by hand, Vampire/Gargoyle reaching NoRest tops, camera in lanes and under the canopy/gantry, the 111-stud sightline feel, phone, 16 players, the art kit (not imported).
