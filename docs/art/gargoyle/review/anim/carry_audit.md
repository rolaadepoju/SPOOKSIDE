# Gargoyle carry audit

Pumpkin = true-size Hero Pumpkin v2 at the canonical point (Blender (0,-1.5,8.69), Roblox HumanoidRootPart (0,5.5,-1.5)), following the root bone translation. gap = nearest distance from every non-hand/forearm vertex (hand+LowerArm weight > 0.5 excluded) to the pumpkin surface over every frame. Rule: gap >= 0.5, no clip, face visible (front-high, sampled every 6th frame).

| Clip | min gap (non-hand) | frame | head gap | max hand distance | face hidden max |
|---|---|---|---|---|---|
| SS_Gargoyle_Carry | 1.191 | 36 | 2.334 | 0.000 | 0.0% |
| SS_Gargoyle_CarryRun | 1.311 | 3 | 2.353 | 0.890 | 0.0% |
