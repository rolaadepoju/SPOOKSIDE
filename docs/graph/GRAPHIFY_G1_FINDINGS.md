# Graphify G1 findings

**Graph G1** (2026-10-12, commit `f4a658f`): **844 nodes · 1894 edges · 42 communities**; 95% extracted, 5% inferred, 0% ambiguous; no import cycles. Back to [[00_HOME]]. Structure summary: [[PROJECT_GRAPH]].

This pass records findings only. **Nothing was refactored.** Only CRITICAL findings block Skeleton Round 2.

## CRITICAL

None. Nothing in the graph blocks Skeleton Round 2 silhouette exploration, which is Blender-only work.

## IMPORTANT

1. **Skeleton status mismatch (needs a decision before Round 2).** The current brief says "Round 1 rejected, Round 2 next". The canonical [skeleton-silhouette.md](../art/skeleton/skeleton-silhouette.md) records Round 2/2b complete (D "Maw Bruiser" wins), and [skeleton-production.md](../art/skeleton/skeleton-production.md) records rig-fit, face rig and a production builder at validator PASS (`f4a658f`). Decide whether "Round 2" means a new exploration that replaces D, then update the canonical docs.
2. **Duplicated monster runtime logic.** `WerewolfAnim`, `WitchAnim` and `GhostAnim` each re-implement the same shape: `attach`, `num`, `pumpkin`, `play`, `stop`, `step`, `takeMarkerLog`, `trackStates`. A fourth copy for Skeleton would multiply the drift risk. Extract a shared monster-presentation base when the Skeleton runtime is built (not during Round 2).
3. **All runtime lives outside production `src/`.** `src/` holds only `Config` and `Types`; the working framework is in `spikes/character/` (mapped by `character-spike.project.json`) and depends on `greybox/shared/Sim`. Promotion into `src/server/Systems` and `src/client/Controllers` is the largest pending integration.
4. **Monster-named shared tooling.** `WerewolfReview.keyframeSequence` is the clip builder for every monster, and `export_witch_poses.py` exports Ghost clips too. Rename or move to a neutral module on promotion.
5. **No monster registry on the client.** The spike client entry requires each `<Monster>Anim` by name, so adding Skeleton means editing the entry script. Production should use a registry or the two-phase bootstrap's drop-in pattern.

## CLEANUP LATER

- **Oversized module:** `greybox/shared/Sim.luau` (~1,370 lines) holds simulation, carry/holder, burst, mode rules, logging and step. Split on promotion.
- **Three skin paths:** `SkinBuilder` (V1 rigid), `SkinV2` and `SkinImported`. Only the imported path is production; keep `SkinV2` helpers that `SkinImported` uses and retire the rest.
- **Stale spike paths:** `spikes/character/shared/SpikeMeshes/` (Luau-encoded placeholder and early Werewolf meshes, ~8,000 lines), `export_spike_luau.py`, `build_spike_placeholders.py`. Superseded by FBX import; `EditableMesh` is a spike tool only.
- **Production builders import exploration scripts:** `build_witch.py` calls into `witch_round3.py` and `witch_rigfit.py`; the Skeleton builder reuses `skeleton_round2.ADAPT`. Workable, but exploration files are now load-bearing.
- **Near-identical bake scripts:** Ghost and Skeleton material bakes share `body_material`, `corner_colors`, `main`; Werewolf and Witch bakes are similar. Candidate for a shared bake helper.
- **Low-cohesion Blender communities** (Witch Rig Builder 0.06, Skeleton Rig-Fit 0.07, Witch Round 3 0.07, Rig Reference Template 0.08): large single-file scripts. Expected for exploration.
- **CLAUDE.md** describes the `src/` bootstrap but not where today's runtime lives. A pointer was added in this pass.

## NO ACTION

- Top god nodes are Blender geometry helpers (`slab`, `ellipsoid`, `cone`, many `main()`). Expected for tooling-heavy art production; not runtime coupling.
- `actorModels()` → `Sim.getActors()` (spike client → greybox) is the intended reuse, not accidental coupling.
- No import cycles; extraction confidence is high.
- 12 thin communities are isolated small scripts.

## Shared systems Skeleton should reuse

- **Runtime:** `SkinImported` driver (via `SkinBuilder`), `SkinV2` sanitize/placement, `Presentation`, the replicated-attribute pattern of the existing Anim modules, `Sim`'s proven ragdoll for Rattle Apart.
- **Tooling:** `spooky_rig.py`, `validate_skin.py`, `export_skin.py`, the clip JSON export, `WerewolfReview.keyframeSequence`.
- **Gates:** `Harness` neutrality and carry checks, the single-client checklist and the 2-client gate from [[CHARACTER_PIPELINE]].

## Future integration risks

- Promoting `spikes/` + `greybox/` into `src/` without first deciding module boundaries (see IMPORTANT 2, 3, 5).
- Session-only Studio state (`ServerStorage.*_Anim`, imported skins) that lives only in a Studio DataModel, not on disk.
- Clip ids are hard-coded per Anim module; production needs one source for animation ids.
- Phone/performance budgets are still unvalidated on real devices for all four monsters.

## Graphify refresh policy

| Snapshot | When |
|---|---|
| **G1** | Now (2026-10-12, `f4a658f`) |
| **G2** | After Skeleton becomes production-ready |
| Later | After major architecture milestones: production gameplay integration, UI/persistence architecture, map/runtime integration, pre-release stabilization |

Do not rebuild Graphify after every small commit. `graphify update .` (AST-only, no API cost) is fine after code changes.
