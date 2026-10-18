# Slime stretch audit (max edge ratio vs rest; flag > 1.5)

Edges with length > 0.2 at rest (shorter edges give meaningless ratios), every frame of each clip. `non-arm` excludes edges touching arm-weighted vertices (the known raised-arm goo-rib / armpit skinning is what dominates the raw max; see slime-production.md RIG).

| Clip | frames | max | at f | p99.5 | max non-arm | flag | carry gap min (non-hand) |
|---|---|---|---|---|---|---|---|
| Idle | 0-72 | 1.32 | 57 | 1.173 | 1.32 | ok |  |
| Run | 0-16 | 5.633 | 3 | 2.932 | 5.633 | FLAG |  |
| Carry | 0-72 | 6.686 | 1 | 3.524 | 3.956 | FLAG | 0.725 |
| CarryRun | 0-16 | 8.795 | 0 | 3.694 | 5.633 | FLAG | 0.781 |
| SludgeSlide_Preview | 0-38 | 5.852 | 8 | 2.77 | 5.217 | FLAG |  |
| Select | 0-120 | 3.822 | 76 | 2.011 | 2.476 | FLAG |  |
| Ready | 0-40 | 5.771 | 12 | 2.383 | 3.004 | FLAG |  |
| TopKeepers | 0-60 | 3.237 | 0 | 2.053 | 2.07 | FLAG |  |
| Mastery | 0-78 | 6.334 | 32 | 2.482 | 3.177 | FLAG |  |
