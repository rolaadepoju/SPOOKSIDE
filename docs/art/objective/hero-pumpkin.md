# Hero pumpkin (Keep the Pumpkin objective)

The Blender-authored look of the Keep the Pumpkin objective ([[art-bible]] §1, §5, §6, §17). It is **one visual system shared by every place that runs Keep**: Hub Casual, the dedicated Match servers, and The First Knock tutorial. The 2.5-stud physics ball from `src/server/Objective/PumpkinSpawner.luau` stays the gameplay body everywhere.

**Status (2026-10-15): v2 IMPORTED under RolaWorks and live in the shared presenter.** The template `ReplicatedStorage.ObjectiveArt.HeroPumpkin` is `assets/objective/ObjectiveArt.rbxmx`, mounted by every Rojo project that runs Keep. The TEMP orange ball (marked `TempArt`) only shows if the art is missing.

| Asset | Id (all owned by RolaWorks, group 446344096; checked with `GetProductInfo`) |
|---|---|
| Body mesh | `rbxassetid://99088119625500` |
| Stem mesh | `rbxassetid://118639085633034` |
| Colour map | `rbxassetid://78958067573984` |
| Roughness map | `rbxassetid://87825944495911` |
| Emissive mask | `rbxassetid://102693267165108` |
| Raw import model | `rbxassetid://113385070476779` |

## Source and outputs

| What | Where | In git |
|---|---|---|
| Builder, v2 (background Blender only) | `tools/blender/objective/build_hero_pumpkin_v2.py` | yes |
| Review renders and carry clearance (background Blender, read-only on the monster files) | `tools/blender/objective/render_hero_pumpkin_review.py` | yes |
| Source scene, v2 | `art/blender/objective/SPK_HeroPumpkin_v2.blend` (objects `SPK_HeroPumpkin_v2_Body`, `SPK_HeroPumpkin_v2_Stem`) | LFS |
| Textures, 1024² | `art/textures/objective/SPK_HeroPumpkin_v2_{Color,Roughness,EmissiveMask}.png` | LFS |
| FBX (both parts, textures embedded) | `art/export/objective/SPK_HeroPumpkin_v2.fbx` | no (regenerated) |
| Validation and import manifest | `assets/objective/hero_pumpkin.json` | yes |
| Review images | `docs/art/review/hero-pumpkin/` | LFS |
| Template assembly after the upload | `tools/roblox/assemble-hero-pumpkin.luau` | yes |
| v1 (superseded, kept for history) | `build_hero_pumpkin.py`, `SPK_HeroPumpkin.blend`, `assets/objective/hero_pumpkin_v1.json` | yes / LFS |

Rebuild (about 40 s, includes the model and Lit Fuse renders):

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/objective/build_hero_pumpkin_v2.py
```

Carried and gameplay-scale renders (one run per monster, then `scale`):

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/objective/render_hero_pumpkin_review.py -- werewolf
```

## Why v2 (review of v1)

v1 (4,158 tris) was judged **NEEDS REWORK**:

- ten shallow, even ribs: a generic, machine-regular pumpkin;
- a glossy vinyl read;
- a painted sticker face, one eye stretched;
- a visible UV seam line down the back;
- a thin, faceted stem and a tiny leaf.

The brief also asks for **no face by default**. v2 is a remodel, saved as a separate versioned source.

## v2 design

- **Eight deep, irregular lobes.** Each lobe has its own width, bulge, shoulder height and an off-centre crown. The grooves twist 18° and wander a little. Every groove is a vertex column, so the creases stay crisp at this budget.
- **Squat storybook silhouette.** 2.9 studs wide, a 2.1-stud body, 2.7 studs to the top of the stem hook. It reads at gameplay distance.
- **Chunky, crooked stem.**
  - Five ridges that twist along it, and a flared collar where it meets the top.
  - It rises, leans and rolls into a short hook (the Curl, at stem scale).
  - It is its own mesh, so the presenter can flick it on respawn.
- **One leaf** lies on a shoulder, following the body surface, with its tip curling up. It is a secondary silhouette.
- **No face.**
- **Painted, not vinyl:**
  - warm orange body (burnt at the base, warmer at the shoulders), each lobe a slightly different shade;
  - burnt grooves and restrained crown highlights;
  - a green-brown ring at the stem well;
  - satin-matte roughness (0.58–0.72);
  - a dark brown / green-brown stem and a muted olive leaf.
- **The UV seam sits inside a groove**, where both sides paint the same colour. That fixes v1's back seam line.
- **Emissive mask:** the grooves and the stem well. The Lit Fuse heats the same model along its seams. Nothing glows in the NORMAL state.

## Validation (Blender, 2026-10-14)

| Check | Result |
|---|---|
| Triangles | 4,488 (Body 3,888, Stem 600; budget 5,000) |
| Materials | 1 (one texture set; one SurfaceAppearance per part) |
| Non-manifold edges / exposed inward islands / open islands | 0 / 0 / 0 |
| UVs | all in 0..1 |
| Size | 2.88 × 2.73 × 2.84 studs (X, Y up incl. stem, Z) |
| Horizontal radius | 1.65 (art bible carry clearance 1.75) |
| Resting | Lowest point 1.22 below the ball centre (the ball's bottom is 1.25): it sits on the ground with the ball |
| Part centres from the ball centre (Roblox axes) | Body (−0.088, −0.163, 0.041); Stem (−0.174, 0.954, 0); StemBase (−0.09, 0.538, 0) |

**Self-critique (art bible §11):**

- It reads at once as the objective at gameplay distance (`HeroPumpkin_GameplayScale.png`).
- The silhouette is lumpy and crooked, not machine-made.
- The stem hook is the strongest secondary shape.
- In the top-view render, the sharp light and dark wedges are the moon's shadows of the stem and leaf, not mesh faults.
- What it can't show yet:
  - the seam glow in Roblox lighting (needs the import);
  - whether Roblox's emissive multiplies the colour map (the runtime numbers are tuned once it is in Studio).

## Scale and carry poses (checked against the four launch monsters)

The carry point is the gameplay one: `Config.CARRY_OFFSET` (0, 4.5, 0) from HumanoidRootPart. The carried body keeps the root's orientation. Each monster's real carry animation (its `_Anim.blend` `Carry` action) was checked over the whole loop with a BVH test:

| Monster | Result | Nearest gap |
|---|---|---|
| Werewolf | **Hands grip only.** The claws hold the underside; no head, ear or body contact. | 0 (the grip) |
| Witch | **Clear.** The hat tip passes under it. | 0.18 studs |
| Ghost | Clear | 0.36 studs |
| Skeleton | Clear | 0.48 studs |

The numbers are in `docs/art/review/hero-pumpkin/carry_clearance_<monster>.json`.

**Scale decision: 1.0 as modelled** (`PumpkinVisual.SCALE`). It reads as the objective against all four monsters, rests on the ground with the 2.5-stud ball, and keeps the Witch hat clear.

## Runtime: one shared system

| Piece | Where | Role |
|---|---|---|
| Gameplay body | `src/server/Objective/PumpkinSpawner.luau` | The standardized 2.5-stud ball. It owns position, collision, queries, pickup, throw physics, scoring and the Lit Fuse state. **Nothing is welded to it.** Its own orange look is the TEMP placeholder (`TempArt = true`). |
| Visual contract | `src/shared/Pumpkin/PumpkinVisual.luau` | Pure: art source and finality, the Lit Fuse looks, the burst and respawn motion, the visual-only pose. Specs: `tests/HeroPumpkin.spec.luau`. |
| Presenter | `src/client/Presentation/Objective/PumpkinPresenter.luau` (started by `Controllers/PumpkinController`) | The only client code that builds the pumpkin's look or its Fuse light. The First Knock calls `PumpkinPresenter.reveal()`. The old `FuseController` was removed. |
| Respawn cue | `Objective.reset` sets the body's `resetAt` | The client plays the respawn beat. |
| Ownership rule | `tools/tests/ui-static-checks.mjs` rule 10 | Fails CI if any other client file builds pumpkin visuals or Fuse lights, if the server attaches a visual, or if the tutorial stops using the shared reveal. |

**The visual never touches gameplay.**

- Its parts are anchored, with CanCollide, CanQuery and CanTouch off, and are moved by the presenter every frame.
- So they can't join the body's assembly or change its mass, collision, pickup range, throws or scoring.
- The presenter hides the ball only locally (`LocalTransparencyModifier`) while a real model stands in for it.

**Lit Fuse on the same model** (the body's `fuse` attribute 0–3). There is no number and no meter.

| State | Seams (EmissiveStrength) | Fuse light | Pulse | Other |
|---|---|---|---|---|
| NORMAL | 0 | off | none | nothing glows |
| LIT | 8, amber | 0.9, range 7 | 0.6 Hz breathing | faint warm seams |
| HOT | 20, orange | 1.8, range 10 | 1.1 Hz | stronger groove glow |
| NEAR POP | 42, red-orange | 2.8, range 13 | 1.8 Hz plus a 1.618× harmonic (irregular, under the 3 Hz cap) | slight squash (6%) |
| BURST | flares to 60, then out | warm flare to 5, gone in 0.6 s | none | clench to 72% height, snap out to 118%, settle |

- The EmissiveStrength values are calibrated in Studio: Roblox needs about 8 for faint warm seams, 20 for strong and 50 for bright (the Blender render analogs were 0.45, 1.3 and 3.0).
- The Body's SurfaceAppearance tint `PumpkinVisual.BODY_TINT` (152, 122, 110) keeps it a rich orange. Untinted, the painted map overexposed to a glowing yellow with a bloom halo under the yard's night grade and lamps; the plain orange ball did the same in a side-by-side Studio comparison.
- While carried, the visual rides `PumpkinVisual.CARRY_LIFT` (0.22 studs) above the body. Visual only: it opens the Witch hat clearance from 0.18 to about 0.4 studs.
- No white flash, no beeps, no screen shake, no particles.
- Reduced Flash holds the pulse steady and softens the flares.
- Reduced Motion drops the squash, the tumble and the stem flick.

**Respawn** (a reset, out of bounds, stranded, or a tutorial stage moving it home): it settles in from 0.7 studs above with a squash on landing, its stem flicks back and springs, and a candle flare warms it (0.6 s). There is never a pop from nothing.

**Pose (visual only):**

- **Carried:** it takes the carrier's facing, blended over 0.15 s on grab and release.
- **In flight:** it tumbles forward along its travel, faster the harder it was thrown (a quick throw spins less than a heavy one).
- **On the ground:** it rolls while it is fast, then rights itself, stem up, to the next upright ahead, with a small landing wobble.
- The physics ball underneath rolls however physics rolls it.

**The First Knock's hero moment.**

- At GRAB, `PumpkinPresenter.reveal()` plays the respawn beat plus a warm swell of light (range 16, up over 0.5 s, down over 1.6 s), with the `Tutorial_PumpkinReveal` audio hook.
- Same model, same presenter as every Keep match.

**Art sources** (`PumpkinVisual.chooseSource`):

1. `ReplicatedStorage.ObjectiveArt.HeroPumpkin` (hero, final);
2. in Studio, a DEV preview built locally from the Blender export (see below);
3. otherwise the TEMP ball, warned once in Studio. `PumpkinVisual.isFinal` is true only for the hero art.

### Studio verification (2026-10-14, Tutorial place, play mode)

Verified:

- The new presenter runs on the client, and `FuseController` is gone.
- With no hero art, the body stays the visible TEMP ball (2.5 studs, Massless, unchanged), with one `FuseGlow` light, off at NORMAL. The presenter warned once: "TEMP: the hero pumpkin art is not imported".
- HOT gave range 10 with brightness pulsing 1.35–1.8. NEAR POP gave range 13 with an irregular 1.8–2.7 pulse.
- A burst cue flared to 4.75 at range 16 and was gone in 0.6 s.
- A reset cue gave a 1.5 candle flare fading over 0.6 s.
- The real out-of-bounds safety net reset the pumpkin and wrote `resetAt`, which the client picked up.
- Found and fixed: attribute-changed signals don't fire on the client for the predicted objective part, so the presenter now compares `burstAt` and `resetAt` every frame.

Not verified in Studio, because it needs the mesh:

- the model following the body;
- the tumble;
- the carry poses in-engine;
- the seam glow.

## DEV preview (Studio only, no upload)

`hero-pumpkin-preview.project.json` is the production project plus `dev/hero-pumpkin/client`. It contains:

- `HeroPumpkinPreviewData`, generated by `tools/blender/objective/export_pumpkin_preview_luau.py`;
- a LocalScript that rebuilds the v2 mesh with EditableMesh and EditableImage and registers it through `PumpkinPresenter.useDevPreview`.

The preview has no SurfaceAppearance, so it can't show the seam glow.

**Blocked:** Studio refuses EditableMesh for this universe: "EditableMesh is not accessible. Go to the Security Tab in Experience Settings to enable this API." That is an experience setting, so it needs the developer's go-ahead. The import makes the preview unnecessary.

## Import (done 2026-10-15; how to redo it)

Files to upload:

- `art/export/objective/SPK_HeroPumpkin_v2.fbx`: the two meshes, Body and Stem;
- `art/textures/objective/SPK_HeroPumpkin_v2_Color.png`;
- `art/textures/objective/SPK_HeroPumpkin_v2_Roughness.png`;
- `art/textures/objective/SPK_HeroPumpkin_v2_EmissiveMask.png`.

Steps:

1. Rebuild the FBX with the command above. It is gitignored, so a fresh clone needs this step.
2. In Studio, open a dev place. File → Import 3D → the FBX.
   - Set the **Creator to RolaWorks** (group 446344096), never the personal account.
   - Leave the model in Workspace as `SPK_HeroPumpkin_v2`.
3. Upload the three PNGs as images under RolaWorks (Asset Manager → Bulk Import). Note their ids.
4. Put the ids in `tools/roblox/assemble-hero-pumpkin.luau` and run it in Edit mode. It builds `ReplicatedStorage.ObjectiveArt.HeroPumpkin` to the contract: pivot at the ball centre, `Body` and `Stem` with SurfaceAppearances (the Body's has the emissive mask), and `StemBase`.
5. Check ownership: `MarketplaceService:GetProductInfo(id)` → Creator RolaWorks, for both meshes and all three images.
6. Right-click `ObjectiveArt` → Save to File → `assets/objective/ObjectiveArt.rbxmx`. Mount it in `default.project.json` (and the test projects) as `ReplicatedStorage.ObjectiveArt`.
7. Set `"imported": true` in `assets/objective/hero_pumpkin.json` and record the ids.
8. Play the Tutorial and a Keep match, and check:
   - the ball is hidden and the model sits on it;
   - grab, carry, quick and heavy throws, a forced drop, the burst and a reset;
   - the four Lit Fuse states (tune `PumpkinVisual.LOOKS` if Roblox's emissive reads differently from Blender's);
   - the carry pose with each monster.
