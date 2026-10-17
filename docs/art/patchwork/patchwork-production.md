# Patchwork ("Old Stitch", the stitched heavy): production log (mesh stage)

Status: mesh + UVs + painted bake done, no rig, no animation. Source: `art/blender/monsters/patchwork/default/SS_Patchwork_Mesh.blend`.
Textures: `art/textures/patchwork/default/SS_Patchwork_Default_{Color 1024, Roughness 512, Eyes 256}.png`. Renders: `docs/art/patchwork/review/final/`.

## Numbers
- 6,096 tris (body + eyes), body `SS_Patchwork_Default_Body` + `SS_Patchwork_Default_Eyes`, materials `M_Patchwork_Default_Body` / `_Eyes`.
- Height 6.63, width 6.27 (x -3.20..3.07), front y -1.73. Head sack 2.60 = 39% of height.
- Hero Pumpkin carry gap 1.26 (nearest vertex 0.79, -0.35, 6.61 = the curl thread; head top is about 1.4 below the pumpkin). Rule >= 0.5: OK.
- Round 1 carry gap 8.89 was a measurement bug (lineup-offset copy); all numbers are now measured at the origin.

## Design (Checkpoint A correction)
Every form is a stuffed-fabric pillow (superellipsoid with sag), not a rounded box: belly + chest cushions with a crooked stitched seam, stubby
sack legs on small clogs, big lopsided linen head sack forward/off-centre and tilted, one curling thread top knot (no antenna bars),
soft droopy stuffed arm with a cream mitten vs a heavy painted-wood barrel arm with metal bands and a big mitten fist, one shoulder higher.
Face: large amber eye low, small eye higher, lopsided stitched grin, teal cheek patch, ochre forehead patch.
Palette: plum-brown cloth, one muted teal, one ochre, painted wood brown, cream, pewter, ink thread, amber eyes.

## Pipeline
`tools/blender/patchwork/`: `patchwork_design.py` (shared geometry) -> `blockout_patchwork.py` (flat parts) / `build_patchwork.py` (final, LOD 0.78) ->
`bake_patchwork.py` (smart-project UVs, 2x subdivided painted copy baked selected-to-active, AO baked separately and multiplied, roughness by part) ->
`review_patchwork.py` (blockout renders) / `review_final_patchwork.py` (final renders).

## Known weaknesses
- Eye glow shows pale yellow in Workbench TEXTURE (emission is not shown there, same as the Vampire); real amber needs the Roblox material check.
- Smart-project UVs are fragmented (many small islands from overlapping pillows, interior caps baked); no hidden-face cleanup, so some budget is hidden geometry.
- Patch edges are slightly ragged in the bake; hands are mittens (no fingers), fine for the rig but not a hero close-up.
- Seam stitches are thread geometry, not glowing; amber seam glow not added. Head reads slightly like a toy; face could be crookeder.
- Rig readiness: shoulders/hips separable, arms clear except at the shoulder overlap; elbow/knee loops are the pillow rings only (no dedicated loops).

## Checkpoint B polish (final)
- Face: saturated ember-amber eye textures (linear 1.0/0.36/0.03 baked, shows amber in the Workbench shelf), dark pupils looking off-centre, ink sockets,
  sleepy eyelid + lash line on the big eye, rosy-plum cheek flush (painted), dark plum mouth shapes behind the grin (`mouth` part).
- Shading: Weighted Normal applied on the body, more segments on the head/torso (`PW_BIG` 1.35), lod 0.72.
- Top knot: one thick tapered yarn curl swept from a wooden button (replaces the bead chain).
- Paint: stronger value ramp (light head/shoulders, dark legs), cavity darkening into seams, hue drift between cushions, amber glow painted around the
  crooked seam and stitches (`seam` part + KD-tree `glow` attribute on the hi-res copy).
- Numbers now: 6,186 tris, front -1.73, width 6.26, head 39% of height, carry gap 1.33.
- `hero_patchwork.py` -> `review/final/hero_34.png` (EEVEE, stump plinth, amber key / teal rim / plum fill, slat fan).
- Remaining weaknesses: mouth still reads as a dark band, hero slat fan is blocky, cheek flush slightly magenta, UV islands fragmented, no hands/fingers.
