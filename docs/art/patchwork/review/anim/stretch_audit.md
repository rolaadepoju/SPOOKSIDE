# Patchwork stretch audit (max edge ratio vs rest, whole body mesh, flag > 1.5)

| Clip | Frames | Max ratio | At frame | Flag |
|---|---|---|---|---|
| SS_Patchwork_Idle | 0-80 | 1.377 | 28 | ok |
| SS_Patchwork_Run | 0-16 | 1.456 | 6 | ok |
| SS_Patchwork_Carry | 0-72 | 1.357 | 0 | ok |
| SS_Patchwork_CarryRun | 0-16 | 1.460 | 6 | ok |
| SS_Patchwork_StaticSlam_Preview | 0-52 | 1.514 | 24 | FLAG |
| SS_Patchwork_Select | 0-132 | 1.405 | 109 | ok |
| SS_Patchwork_Ready | 0-38 | 1.506 | 19 | FLAG |
| SS_Patchwork_TopKeepers | 0-60 | 1.449 | 2 | ok |
| SS_Patchwork_Mastery | 0-78 | 1.432 | 61 | ok |

## Carry (rule: gap >= 0.5, face visible, no clip)

| Clip | Min gap | At frame | Face hidden max |
|---|---|---|---|
| SS_Patchwork_Carry | 1.36 | 36 | 0% |
| SS_Patchwork_CarryRun | 1.46 | 7 | 0% |
