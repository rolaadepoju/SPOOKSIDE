# Slime "The Drippy Menace" (Gloop Gobbet): mesh stage log

Status: mesh + UVs + painted bake done (no rig, no animation). Source: `art/blender/monsters/slime/default/SS_Slime_Mesh.blend`.
Textures: `art/textures/slime/default/SS_Slime_Default_{Color 1024, Roughness 512, Eyes 256}.png`.
Renders: `docs/art/slime/review/final/` (contact_sheet, hero_34, shelf, 64 px, carry, head_compare); blockout in `review/blockout/`.

## Numbers
- Height 6.91 studs, width 6.16 (x -3.16..3.00), front y -1.67, back +2.16. Upper mass (head + crest + curl) about 55% of height.
- Triangles: body 5,598 (quadriflow, about 2,800 even quads) + eyes 576 = 6,174 (budget 4,500-6,500).
- Materials: `M_Slime_Default_Body` (Color + Roughness), `M_Slime_Default_Eyes` (emissive amber). Objects `SS_Slime_Default_Body`, `SS_Slime_Default_Eyes`.
- Face attribute `part` on the body: 0 puddle, 1 torso, 2 head (for the later rig/weights).
- Carry: socket unchanged (`rv.CARRY`); nearest vertex 3.11 from it, gap 1.86 (rule >= 0.5). Review-only raised arms in `carry_*.png`; the shipped mesh has the arms fused to the body.

## Design
One continuous leaning teardrop, tallest on the viewer's left, right shoulder sagging into a wide puddle skirt (no waist crease); open soft-serve Curl; two thick nub arms (right raised with a drip, left low); four big drips; two puddle lobes. Carved face: big + small amber eyes, big crooked grin with an amber glint, one embedded plum button. Opaque painted goo: deep teal core, lighter rim, plum moonlit undersides, painted highlights.

## Pipeline (tools/blender/slime/)
`slime_shape.py` (shape, face, masks) -> `blockout_slime_d.py` (flat blockout) -> `bake_slime.py` (voxel hi-res 88k tris, quadriflow low, UV smart project, painted emission bake selected-to-active, separate AO) -> `review_slime.py -- final|blockout`, `review_slime_extra.py` (head compare, EEVEE hero).

## Known weaknesses
- The silhouette is a big bell/cone with a hook; the drips are readable but not dramatic at 64 px.
- Painted highlight blobs are a bit irregular on the crest and arm.
- Arms are fused to the torso, so a later rig needs weight painting (or a split) to raise them.
- Eyes sit on the surface; eye lids / squint not modelled. Roughness map is a flat 0.38.
- Mouth edge is slightly stair-stepped on the 1024 texture.
