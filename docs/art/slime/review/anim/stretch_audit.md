# Slime stretch audit (max edge ratio vs rest; flag > 1.5)

Edges with length > 0.2 at rest (shorter edges give meaningless ratios), every frame of each clip. `non-arm` excludes edges touching arm-weighted vertices (the known raised-arm goo-rib / armpit skinning is what dominates the raw max; see slime-production.md RIG).

| Clip | frames | max | at f | p99.5 | max non-arm | flag | carry gap min (non-hand) |
|---|---|---|---|---|---|---|---|
| Idle | 0-72 | 1.32 | 57 | 1.173 | 1.32 | ok |  |
| Run | 0-16 | 4.687 | 15 | 2.517 | 4.687 | FLAG |  |
| Carry | 0-72 | 7.466 | 1 | 3.61 | 3.936 | FLAG | 0.8 |
| CarryRun | 0-16 | 9.792 | 4 | 3.755 | 4.687 | FLAG | 0.891 |
| SludgeSlide_Preview | 0-38 | 6.523 | 8 | 3.033 | 5.851 | FLAG |  |
| Select | 0-120 | 3.258 | 76 | 1.925 | 2.476 | FLAG |  |
| Ready | 0-40 | 8.112 | 12 | 2.407 | 3.549 | FLAG |  |
| TopKeepers | 0-60 | 3.237 | 0 | 2.053 | 2.07 | FLAG |  |
| Mastery | 0-78 | 8.966 | 33 | 2.872 | 3.799 | FLAG |  |
