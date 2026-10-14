# Hero pumpkin (Keep the Pumpkin objective)

The Blender-authored look of the Keep the Pumpkin objective ([[art-bible]] §1, §5, §17). It replaces the code-built orange ball **as a visual only**. The 2.5-stud physics ball from `src/server/Objective/PumpkinSpawner.luau` stays the gameplay body, so carrying, throwing, grabbing and scoring are unchanged.

**Status: MODELED and validated in Blender; NOT IMPORTED.** Importing uploads a mesh and textures to Roblox under RolaWorks, which needs the developer's approval. Until then the game shows the placeholder ball.

## Source and outputs

| What | Where | In git |
|---|---|---|
| Builder (background Blender only) | `tools/blender/objective/build_hero_pumpkin.py` | yes |
| Source scene | `art/blender/objective/SPK_HeroPumpkin.blend` | LFS |
| Textures (colour, roughness, emissive; 1024²) | `art/textures/objective/SPK_HeroPumpkin_*.png` | LFS |
| FBX (textures embedded) | `art/export/objective/SPK_HeroPumpkin.fbx` | no (regenerated) |
| Review renders | `art/renders/objective/hero_pumpkin_{front,three_quarter,top,gameplay}.png` | LFS |
| Validation and import manifest | `assets/objective/hero_pumpkin.json` | yes |

Rebuild:

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/objective/build_hero_pumpkin.py
```

## Design

- **Saturated glowing orange.** Only the objective may glow this colour during gameplay (art bible §5). The whole body has a faint emissive glow, and the carved face glows fully.
- **Carved-light face** (the SPOOKSIDE eye DNA): two big, crooked, rounded triangle eyes (the left one bigger and tilted out) and a crescent grin with two chunky teeth hanging from the upper lip. The openings glow warm candle-yellow, deepening to orange inside, and a pale-flesh band rims each cut.
  - The carve is painted only. Rejected in review:
    - a hard per-vertex carve, then a 0.06-stud dent: both stair-stepped along the diagonal edges on this grid;
    - three tiny notch teeth: they read as missing pixels.
  - The UVs are warped so the front gets about 1.6× the horizontal texels and the equator band about 1.5× the vertical ones.
- **The Curl:** a stout stem rises, leans back and rolls into a spiral. A leaf lies on the front-right of the top, with a thin tendril.
- **Crooked, not machine-made:** ten lobes twist 14° over the height, the top leans toward +X, one side bulges 4%, and the eyes are asymmetric.
- **Painted vinyl:**
  - Satin roughness (about 0.5).
  - Painted bottom-to-top gradient (burnt orange to warm top).
  - Baked groove and dimple shading, with brush drags along the ribs. No photo texture, no fine noise.
  - One material and one texture set, so one `SurfaceAppearance`.

## Validation (Blender, 2026-10-14)

| Check | Result |
|---|---|
| Triangles | 4,158 (budget 5,000: one hero object; a monster skin is 8,000) |
| Materials | 1 |
| Non-manifold edges / exposed inward islands / open islands | 0 / 0 / 0 |
| UVs | all in 0..1 (body strip u 0–0.75; stem and leaf swatches) |
| Size | 2.78 × 2.87 × 2.84 studs (X, Y up, Z) |
| Body radius (incl. leaf) | 1.50 studs (the builder's limit is 1.5, set below the art bible's 1.75 carry clearance) |
| Resting | Lowest point 1.22 below the ball centre (the ball's bottom is 1.25), so it sits on the ground with the ball |
| Body centre from the mesh's bounding-box centre (Roblox X, Y, Z) | (0.071, −0.213, −0.033) → the `BodyCentreOffset` attribute (the importer maps Blender (x, y, z) to Roblox (−x, z, y)) |
| Collision | None: CanCollide, CanQuery and CanTouch off |

**Self-critique (art bible §11):**

- At gameplay distance (`hero_pumpkin_gameplay.png`) it reads at once as the objective: a glowing orange body, a glowing face and the Curl stem.
- Close up, the face's edges are clean since the UV warp; they are still painted, not modelled.
- The crookedness is moderate (lean 0.11, 14° rib twist, asymmetric eyes) and could be pushed further.
- The dark patch in front of the stem in `hero_pumpkin_top.png` is the stem's shadow under the render's moon light, not a mesh fault.

## Runtime hook (code ready, inert until import)

`PumpkinSpawner` looks for `ServerStorage.ObjectiveArt.HeroPumpkin` (a MeshPart). If it is there, the spawner:

1. clones it as `Visual`, with CanCollide, CanQuery and CanTouch off and Massless on;
2. places it at `ball.CFrame * CFrame.new(-BodyCentreOffset)`;
3. welds it to the ball and adds a warm `CarvedGlow` PointLight (range 8);
4. makes the ball invisible.

If it is missing, nothing changes.

**Studio-verified (2026-10-14), on a local scratch build with a stand-in MeshPart as the template:**

- the clone became `Pumpkin.Visual` with CanCollide, CanQuery and CanTouch off, Massless on and unanchored;
- it is welded to the ball and has the `CarvedGlow` light;
- the ball turned invisible;
- the welded offset equals −`BodyCentreOffset`;
- a grab carried the pumpkin with the visual attached.

The real mesh's look in Studio lighting is untested until it is imported.

## Morning import (developer action; uploads under RolaWorks)

1. Rebuild the FBX with the command above. It is gitignored, so a fresh clone needs this step.
2. In Studio, open a dev place, then File → Import 3D → `art/export/objective/SPK_HeroPumpkin.fbx`.
   - Set the **Creator to RolaWorks** (group 446344096), never the personal account.
   - Import it as one MeshPart. The FBX carries colour, roughness and emissive maps, so the importer builds a `SurfaceAppearance` (art bible §14: a colour map alone imports as plain Plastic).
3. Rename the MeshPart `HeroPumpkin`. Add the attribute `BodyCentreOffset` (Vector3) = `0.071, -0.213, -0.033`.
4. Check ownership: `MarketplaceService:GetProductInfo(<meshId>)` → Creator RolaWorks. Do the same for the texture ids.
5. Right-click → Save to File → `assets/objective/HeroPumpkin.rbxmx`. Then add this to `default.project.json` under `ServerStorage` (and to the test projects that should show it):
   ```json
   "ObjectiveArt": { "$className": "Folder", "HeroPumpkin": { "$path": "assets/objective/HeroPumpkin.rbxmx" } }
   ```
6. Set `"imported": true` in `assets/objective/hero_pumpkin.json` and record the mesh and texture ids.
7. Play `crooked-suburb-test` and check:
   - the pumpkin sits on the shrine with its face lit and the ball invisible;
   - carrying, throwing, a forced drop, a steal and the Lit Fuse behave exactly as before;
   - the visual is centred on the ball. If it is offset, adjust `BodyCentreOffset` and record the value in the manifest.
