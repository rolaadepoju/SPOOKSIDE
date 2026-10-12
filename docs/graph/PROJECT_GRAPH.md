# Project graph

A summary of the Graphify graph (G1: 844 nodes at `f4a658f`; G2: 1,218 nodes, 2,560 edges, 80 communities at `7a547e1`). The raw graph is `graphify-out/graph.json`; the generated report is `graphify-out/GRAPH_REPORT.md`. Back to [[00_HOME]].

## Where the code lives

| Area | Path | Rojo project | Status |
|---|---|---|---|
| Production game | `src/shared`, `src/server/Systems`, `src/client/Controllers` | `default.project.json` | Scaffold only: `Config.luau`, `Types.luau`; no systems or controllers yet |
| Greybox gameplay | `greybox/{shared,server,client}` | `greybox-monsters.project.json` | Validated prototype of the loop and the four abilities |
| Character framework spike | `spikes/character/{shared,server,client}` | `character-spike.project.json` | Live runtime for the three production-ready skins; reuses `greybox/shared` |
| Blender tooling | `tools/blender/` (shared) and `tools/blender/<monster>/` | n/a | Builders, validators, bakes, exporters |
| Studio tooling | `tools/studio/WRBoot.luau` | n/a | Studio-side helper |

Today, **all runtime behaviour lives in `greybox/` and `spikes/`**. Production `src/` has not received any of it yet.

## Runtime systems (Luau)

| Module | Role | Graph community |
|---|---|---|
| `greybox/shared/Sim.luau` (~1,370 lines) | Authoritative gameplay simulation: actors, carry/holder, burst, mode rules, step | Gameplay Simulation Harness |
| `greybox/shared/SimConfig.luau` | Greybox tuning | |
| `greybox/server`, `greybox/client` | Arena, actions, visuals for the greybox place | Greybox Prototype Scripts |
| `spikes/character/server/init.server.luau` | Spike server entry: builds the template, prepares actors, wires `Sim` | Greybox Prototype Scripts |
| `spikes/character/server/Harness.luau` | Scripted checks: place, carry, knock, pumpkin, motion suite, neutrality | Spike Test Harness |
| `spikes/character/client/init.client.luau` | Spike client entry: skins and per-monster animation | |
| `SkinBuilder.luau` → `SkinV2.luau` / `SkinImported.luau` | Client visual body: build, sanitize, drive bones from gameplay joints | Runtime Skin Builders |
| `Presentation.luau` | Shared presentation helpers used by the Anim modules | Ghost Animation Runtime |
| `WerewolfAnim`, `WitchAnim`, `GhostAnim`, `SkeletonAnim` | Per-monster presentation tracks, telegraphs, markers | Ghost Animation Runtime |
| `SkinValidator.luau` | Studio-side skin checks | |
| `WerewolfReview.luau` | Review rig and `keyframeSequence()` builder, used for every monster's clips | |

## Shared character framework

- **Gameplay body:** the frozen R15 template, invisible and authoritative (see [[RUNTIME_ARCHITECTURE]]).
- **Visual body:** `SkinBuilder` chooses a skin path; `SkinImported` drives the imported FBX skin from gameplay joints; `SkinV2` holds the shared bone placement, sanitize and glow helpers.
- **Presentation:** `Presentation` plus one `<Monster>Anim` module per monster, all built on `SkinImported`.

## Monster-specific modules

| Monster | Runtime | Blender tooling (`tools/blender/<monster>/`) |
|---|---|---|
| Werewolf | `WerewolfAnim`, `WerewolfReview` | model builder, blockout variants, poses, carry clearance, bake, clips, camera review |
| Witch | `WitchAnim` | rounds, rig-fit, rig builder, carry blockout, bake, clips, pose export |
| Ghost | `GhostAnim` | rounds 1–2, rig-fit, rig builder, material bake, clips |
| Skeleton | `SkeletonAnim` (Rattle scatter over the collapse ragdoll) | rounds 1–2, rig-fit, face, production builder (outward normals), material bake, review, deform, animations |

## Server/client boundary

- **Server:** `Sim` state, hits, knockback, carry ownership, ability timing; gameplay-body animation.
- **Client:** skin build and drive, presentation tracks, markers, VFX/SFX/camera.
- **Contract between them:** replicated attributes and authoritative events. Clients never report gameplay results.

## Art and tooling areas

- **Shared Blender tools:** `spooky_rig.py` (contract helpers), `build_reference_template.py`, `validate_skin.py`, `export_skin.py` (FBX/glTF, sockets → markers), `build_validator_fixtures.py`.
- **Legacy spike tools:** `build_spike_placeholders.py`, `export_spike_luau.py` (Luau mesh export to `spikes/character/shared/SpikeMeshes/`).
- **Blend files:** `art/blender/monsters/<monster>/{explore,default}/`. **Renders:** `art/renders/<monster>/`.

## Validation and test tooling

See [[TESTING]]. Blender: `validate_skin.py` plus fixtures. Studio: `SkinValidator.luau`, `Harness.luau`, `ThrowProbe.luau`, and the 2-client Studio test.

## Dependencies worth knowing

- `spikes/character` **depends on** `greybox/shared` (`Sim`, `SimConfig`). The spike is not standalone.
- Every `<Monster>Anim` **depends on** `Presentation` and `SkinImported`; `SkinImported` depends on `SkinV2`.
- The spike client **hard-requires** each monster's Anim module by name.
- No import cycles were detected.
