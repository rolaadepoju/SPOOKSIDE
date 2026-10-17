# Slime "The Drippy Menace" (Gloop Gobbet): mesh stage log

Status: mesh + UVs + painted bake done (final polish pass: melting-pear body, teardrop drips, glossy goo paint) (no rig, no animation). Source: `art/blender/monsters/slime/default/SS_Slime_Mesh.blend`.
Textures: `art/textures/slime/default/SS_Slime_Default_{Color 1024, Roughness 512, Eyes 256}.png`.
Renders: `docs/art/slime/review/final/` (contact_sheet, hero_34, shelf, 64 px, carry, head_compare); blockout in `review/blockout/`.

## Numbers
- Height 6.91 studs, width 7.75 (x -3.85..3.89; over the 6.31 contract on purpose: the puddle skirt is about 1.3x the body width), front y -1.81, back +2.67. Upper mass about 50% of height.
- Triangles: body 5,696 (quadriflow, about 2,850 even quads) + eyes 576 = 6,272 (budget 4,500-6,500).
- Materials: `M_Slime_Default_Body` (Color + Roughness), `M_Slime_Default_Eyes` (emissive amber). Objects `SS_Slime_Default_Body`, `SS_Slime_Default_Eyes`.
- Face attribute `part` on the body: 0 puddle, 1 torso, 2 head (for the later rig/weights).
- Carry: socket unchanged (`rv.CARRY`); nearest vertex 3.11 from it, gap 1.86 (rule >= 0.5). Review-only thick tapered goo tendrils cup the pumpkin in `carry_*.png` (not part of the mesh); the shipped mesh has the arms fused to the body.

## Design
One continuous leaning teardrop, tallest on the viewer's left, right shoulder sagging into a wide puddle skirt (no waist crease); open soft-serve Curl; two thick nub arms (right raised with a drip, left low); four big drips; two puddle lobes. Carved face: big + small amber eyes, big crooked grin with an amber glint, one embedded plum button. Opaque painted goo: deep dark teal core where thick, saturated aqua where thin (thickness proxy baked from geometry), lighter rim band on side-facing edges, plum moonlit undersides, 2 crisp vinyl highlight streaks, a faint amber bounce under the eyes, the button under a soft haze. Roughness 0.2.

## Pipeline (tools/blender/slime/)
`slime_shape.py` (shape, face, masks) -> `blockout_slime_d.py` (flat blockout) -> `bake_slime.py` (voxel hi-res 88k tris, quadriflow low, UV smart project, painted emission bake selected-to-active, separate AO) -> `review_slime.py -- final|blockout`, `review_slime_extra.py` (head compare, EEVEE hero).

## Known weaknesses
- Body is still a bell/pear; the walls are only gently bulged. Puddle lobes read as separate pads.
- Width 7.75 exceeds the 6.31 contract (puddle); the gameplay footprint is the body, about 5.
- Amber bounce under the eyes and the button haze are subtle; the button is faint at hero distance.
- Arms are fused to the torso, so a later rig needs weight painting (or a split) to raise them.
- Roughness map is flat 0.2; mouth edge slightly stair-stepped.
