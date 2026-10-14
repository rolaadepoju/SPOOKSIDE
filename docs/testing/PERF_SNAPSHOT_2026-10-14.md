# Performance snapshot: Crooked Suburb match (2026-10-14)

A scene-content snapshot of a live Keep the Pumpkin match on Crooked Suburb. It is not a device benchmark. As [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §5 says, Studio on one PC verifies server behaviour, not device performance. **PC, console, mobile and low-end phone performance remain UNPROVEN.**

Source: `crooked-suburb.project.json` built from `integration/full-production` (commit `d8d66bf`), Studio Play with one player, in the Loadout and Live phases.

## Scene content (measured in Studio)

| Measure | Value |
|---|---|
| Workspace descendants | 2,414 |
| BaseParts / MeshParts | 869 / 587 (572 kit meshes, plus character limbs) |
| Kit triangles placed (manifest triangles × instance count) | **≈ 452,000** before LOD and streaming |
| Heaviest by placed triangles | Path_Cobble ×36 (36.7k), WoodsBackdrop ×36 (29.4k), Tree_Pine ×40 (23.4k), Tree_Broad ×36 (20.1k), RingPaving ×4 (19.8k), Tree_Dead ×9 (15.8k), Fence_Iron2 ×22 (13.5k), Path_Dirt ×82 (12.8k) |
| RenderFidelity | Automatic on all 572 kit meshes (engine LOD); Precise on 15 character limbs |
| Collision | 105 meshes CanCollide with Default fidelity (MapOccluder pieces for the camera); 467 non-colliding; 15 Box |
| CastShadow | 256 meshes |
| Lights | 23 |
| StreamingEnabled | true |
| Unanchored parts | 17 (the character and the pumpkin) |
| Studio memory (whole process, both DataModels) | ≈ 2.5 GB. Not a device figure: Studio itself dominates. |

**Frame timing is not reported.** Both the server and the client read about 55–62 ms per frame. Two Studio instances were rendering at once on this machine and Studio throttles; that says nothing about the game's cost.

## Risks and candidates (for the device pass, not changed tonight)

1. **Triangle load for phones.** ≈ 452k placed kit triangles, plus up to 16 monsters at ≤ 8k each, relies on Automatic LOD and streaming. Measure on a low-end phone with the LOW quality tier before adding more dressing.
   - Cheapest wins: the woods backdrop and the tree counts (about 70k between WoodsBackdrop and Tree_Pine) and the cobble path segments.
2. **Collision geometry.** The 105 colliding occluder meshes use Default fidelity. Hull or Box would cut physics and camera-query cost. Gameplay collision is already separate invisible boxes, so this affects only the camera's Poppercam.
3. **Shadows.** 256 shadow casters under ShadowMap. Small decor (mushrooms, leaf piles, grass clumps, roots) could drop CastShadow on the LOW tier.
4. **Quality tiers.** HIGH / MEDIUM / LOW are not implemented yet. Decorative reduction has no switch today.
