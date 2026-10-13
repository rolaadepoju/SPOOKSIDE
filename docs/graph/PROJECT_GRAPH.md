# Project graph

A summary of the Graphify graph (G1: 844 nodes at `f4a658f`; G2: 1,218 nodes, 2,560 edges, 80 communities at `7a547e1`; G4: 1,683 nodes, 3,301 edges, 115 communities at `ce7b1d0`, see [[GRAPHIFY_G4_FINDINGS]]). The raw graph is `graphify-out/graph.json`; the generated report is `graphify-out/GRAPH_REPORT.md`. Back to [[00_HOME]].

## Where the code lives

| Area | Path | Rojo project | Status |
|---|---|---|---|
| Production game | `src/shared`, `src/server`, `src/client/Controllers` | `default.project.json` | Pure foundations: `Catalog/` (monsters, attacks, skins, loadout), `Pumpkin/` (LitFuse, GrabArbiter, PossessionTracker), `Modes/`, `Match/`, `Profile/`, `Ranked/`, `Input/`; server `CatalogSystem` and `Input/InputContexts`. Mounted as `ReplicatedStorage.Shared` in the greybox and spike projects too |
| Greybox gameplay | `greybox/{shared,server,client}` | `greybox-monsters.project.json` | Validated prototype of the loop and the four abilities |
| Character framework spike | `spikes/character/{shared,server,client}` | `character-spike.project.json` | Live runtime for the three production-ready skins; reuses `greybox/shared` |
| Blender tooling | `tools/blender/` (shared) and `tools/blender/<monster>/` | n/a | Builders, validators, bakes, exporters |
| Studio tooling | `tools/studio/WRBoot.luau` | n/a | Studio-side helper |

The authoritative simulation and character framework still run from `greybox/` and `spikes/`, but they now read monsters, attacks, the Lit Fuse and grab rules from production `src/shared` (2026-10-12). G3 graph: [[GRAPHIFY_G3_FINDINGS]].

## Runtime systems (Luau)

| Module | Role | Graph community |
|---|---|---|
| `src/shared/Gameplay/` | Authoritative gameplay simulation (migrated 2026-10-12): Context, Actor, Movement, Objective, Knockback, Ragdoll, Combat, Attacks + AttackBehaviors, ActorRules, KeepThePumpkinRules, MapWorld, Simulation | |
| `greybox/shared/Sim.luau` | Facade: starts the production Simulation with the greybox arena World | Gameplay Simulation Harness |
| `greybox/shared/SimConfig.luau` | Greybox tuning | |
| `greybox/server`, `greybox/client` | Arena, actions, visuals for the greybox place | Greybox Prototype Scripts |
| `spikes/character/server/init.server.luau` | Spike server entry: builds the template, prepares actors, wires `Sim` | Greybox Prototype Scripts |
| `spikes/character/server/Harness.luau` | Scripted checks: place, carry, knock, pumpkin, motion suite, neutrality | Spike Test Harness |
| `spikes/character/client/init.client.luau` | Spike client entry: skins and per-monster animation | |
| `SkinBuilder.luau` → `SkinV2.luau` / `SkinImported.luau` | Harness skin variants; `SkinImported` picks the harness template and delegates to the production `Presentation/SkinRig` | Runtime Skin Builders |
| `src/client/Presentation/*` (production) | `MonsterPresentation`, `PresentationRegistry`, `ActorBook`, `MonsterAnimBase`, `Monsters/*`, `Effects`, `SkinRig`, `BodyVisibility` ([[PRESENTATION_ARCHITECTURE]] §10); mounted in the spike at `ReplicatedStorage.Presentation` | |
| `SkinValidator.luau` | Studio-side skin checks | |
| `WerewolfReview.luau` | Review rig and `keyframeSequence()` builder, used for every monster's clips | |

## Shared character framework

- **Gameplay body:** the frozen R15 template, invisible and authoritative (see [[RUNTIME_ARCHITECTURE]]).
- **Visual body:** production `Presentation/SkinRig` drives the imported FBX skin from gameplay joints (templates in `assets/skins/`); the harness's `SkinBuilder`/`SkinV2` keep the older skin-variant experiments.
- **Presentation:** production `src/client/Presentation/` (one profile per monster on `MonsterAnimBase`, catalog dispatch, generic fallback).

## Monster-specific modules

| Monster | Runtime | Blender tooling (`tools/blender/<monster>/`) |
|---|---|---|
| Werewolf | `Presentation/Monsters/Werewolf`, `WerewolfReview` (harness) | model builder, blockout variants, poses, carry clearance, bake, clips, camera review |
| Witch | `Presentation/Monsters/Witch` | rounds, rig-fit, rig builder, carry blockout, bake, clips, pose export |
| Ghost | `Presentation/Monsters/Ghost` | rounds 1–2, rig-fit, rig builder, material bake, clips |
| Skeleton | `Presentation/Monsters/Skeleton` (Rattle scatter over the collapse ragdoll) | rounds 1–2, rig-fit, face, production builder (outward normals), material bake, review, deform, animations |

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
- Every `Presentation/Monsters/*` profile **depends on** `MonsterAnimBase`, `Effects` and `SkinRig`; the harness's `SkinV2` reads the bone anchors from `SkinRig`.
- Both the production client and the harness dispatch through MonsterCatalog `presentation` keys (`PresentationRegistry`).
- No import cycles were detected.
