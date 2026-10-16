# Launch monster sprint brief: Patchwork, Scarecrow, Gargoyle, Slime (2026-10-16)

One worker per monster. The lead only reviews, approves or rejects silhouettes, gives one focused correction,
reviews the final materials and checkpoints. The workers do all the modeling, painting and rendering.

## Hard rules

- **Blender = background Blender Python only:**
  `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python <script> [-- args]`
  (or open a .blend first: `blender.exe -b --factory-startup <file.blend> --python <script>`).
  The live Blender MCP is not connected, and four workers must never share one live Blender. Never launch the
  Blender GUI. No Computer Use, no mouse/keyboard control, no window focus, no Roblox Studio, no Chrome, no uploads.
- **Own only your files** (paths below). Never edit, delete, move or re-render another monster's files. Never touch
  `src/`, `assets/`, the shipped monster .blend files (read-only references) or other tools folders. You may READ
  and import from `tools/blender/vampire/*.py` and `tools/blender/*.py`, never edit them.
- **Git (shared checkout, other workers commit at the same time):**
  - Never `git pull/rebase/reset/stash/checkout/switch/merge`, never `git add -A` or `git add .`, never `--amend`.
  - Commit only your own paths: write the message to a file in your scratch dir, then
    `git add <your paths>` and `git commit -F <msgfile> -- <your paths>`, then `git push origin integration/full-production`.
  - If you get `index.lock` / ref-lock errors, wait a few seconds and retry (up to 5 times).
    If the push is rejected as non-fast-forward, do NOT pull. Leave it committed and say so in your report.
  - End every commit message with `Co-Authored-By: Claude Fable 5.1 <noreply@anthropic.com>`.
  - Checkpoint aggressively: commit and push after the blockout, after the correction, after the bake and at the end.
    Usage is nearly exhausted; work that is not pushed can be lost.
- Keep your reports short.

## Files per monster (`<m>` = patchwork / scarecrow / gargoyle / slime, `<M>` = Patchwork ...)

| What | Path |
|---|---|
| Scripts | `tools/blender/<m>/` (build_<m>.py, bake_<m>.py, review_<m>.py ...) |
| Blockout | `art/blender/monsters/<m>/explore/SS_<M>_Blockout.blend` |
| **Final source blend** (mesh + UVs + materials, textures linked by relative path) | `art/blender/monsters/<m>/default/SS_<M>_Mesh.blend` |
| Textures | `art/textures/<m>/default/SS_<M>_Default_Color.png` (1024), `_Roughness.png` (512), `_Eyes.png` (256) |
| Review renders | `docs/art/<m>/review/blockout/`, `docs/art/<m>/review/final/` |
| Short production log (numbers, status, known weaknesses; no essays) | `docs/art/<m>/<m>-production.md` |

No rig and no animation in this sprint. The mesh stage feeds the later rig step, exactly like
`SS_Vampire_Mesh.blend` -> `rig_vampire.py`.

## The family and the rules to read first (skim, do not rediscover the project)

- `docs/art/art-bible.md` §1 identity and DNA, §2 monster directions, §3 shapes, §4 materials, §5 colour, §10 anti-slop,
  §17 authored-mesh rule.
- Your monster in `docs/design/LAUNCH_ROSTER_KIT_MATRIX.md` (§3.3-3.6 kit, §6 art direction). Where it disagrees with the
  lead brief in your task prompt, the lead brief wins.
- The reference pipeline is the Vampire: `docs/art/vampire/vampire-production.md` and `tools/blender/vampire/`:
  `build_vampire.py` (face attribute `part` + `mi` regions for painting), `bake_vampire.py` (UV + painted bake),
  `review_vampire.py` (helpers `rv.setup/camera/render/tile/upscale_nearest/label/flat_mat`, `rv.CARRY`),
  `review_vampire_r5.load_ref(name)` (loads a shipped monster at rest WITH its textures, read only; works for
  Ghost, Werewolf, Witch, Skeleton and Vampire), `review_final.py` (textured shelf, night and studio light),
  `polish_review.py` (64 px silhouettes). Import these helpers (`sys.path.insert(0, ".../tools/blender/vampire")`)
  instead of rewriting them.
- Quality bar to look at: `docs/art/vampire/review/final/shelf_textured.png` and `head_compare.png`.

## Shared technical targets

- Units are studs (1 Blender unit = 1 stud). Ground z = 0, the monster faces **-Y**, centred on x = 0.
  The family stands about 5.5-7 studs tall (measure the shipped five with `load_ref`; it prints MEASURE lines).
  Front bound y >= -1.76. Large expressive head (shipped heads are roughly 30-45% of total height).
- **Triangles: 4,500-6,500** for the whole monster (body + eyes). A small justified overage is fine; report it.
- **Two materials, same as the Werewolf and Vampire:** `M_<M>_Default_Body` (Color 1024 + Roughness 512) and
  `M_<M>_Default_Eyes` (256, emissive warm amber). One body mesh object `SS_<M>_Default_Body` and one
  `SS_<M>_Default_Eyes`. The final image textures must be wired as the active Image Texture node so the
  Workbench TEXTURE shelf shows them.
- **Painted material standard (the Vampire bake method):** hi-res subdivided copy painted by a shader, baked
  selected-to-active to the low UVs; large-form vertical value gradient, painted cavity and warm edge light from
  pointiness, cool undersides, low-frequency hue/value drift, AO baked SEPARATELY on the low mesh and multiplied in,
  roughness by part. Coherent palette: plum/teal moonlight compatible, warm amber accents. No flat colours, no
  procedural noise soup, no per-sample AO specks.
- **Rig readiness:** a rest pose that fits the contract skeleton (`art/blender/rig/SS_Rig_Reference.blend`, read only):
  clean, separable shoulders and hips, arms clear of the torso, no fused hands, enough loops at elbows/knees/neck.
- **Hero Pumpkin carry:** append the real pumpkin from `art/blender/objective/SPK_HeroPumpkin_v2.blend` (read only),
  scale it to radius about 1.25 and place it at `rv.CARRY` = (0, -1.5, 8.69). Rule: nearest monster vertex to the
  carry point minus 1.25 >= 0.5 at rest. The face, the pumpkin and the monster's identity feature must all stay visible
  from the gameplay camera (front-high and 3/4-back-high).

## Pipeline (do not stop after the blockout unless your task says to wait for the lead)

1. Silhouette concept: 2-3 quick silhouette options as flat black shapes, pick one in one line.
2. Blockout in Blender (shapes and proportions, flat palette colours).
3. 64 px silhouette lineup: Ghost, Werewolf, Witch, Skeleton, Vampire, <you> (the polish_review `sil` method:
   ortho, about 64 px per figure height, plus a x4 nearest-neighbour copy).
4. Family shelf (same camera, scale and lighting as `review_final.py`), shaded front / 3/4 / side / back,
   carry front / side / 3/4 with the gap number written on the image.
5. Lead critique (Checkpoint A). 6. ONE focused correction pass. 7. Final geometry. 8. UVs. 9. Painted bake.
10. Final renders. 11. Optimise to budget. 12. Save the final source blend.

### Final render set (`docs/art/<m>/review/final/`)
front, 3/4 hero, side, back, 64 px silhouette lineup (+x4), textured family shelf (night + studio), material close-up
(head and one material area, next to the Vampire head at the same camera size), Hero Pumpkin carry (front, side, 3/4,
gap printed), and a single `contact_sheet.png` tiling the main ones.

## Self-check before every report

FAMILY MATCH / UNIQUE SILHOUETTE / 64 PX READ / CONFUSABLE WITH AN EXISTING MONSTER / PUMPKIN CLEARANCE: answer each
YES or NO honestly from your own renders. If the 64 px read fails, fix the silhouette before any detail.
