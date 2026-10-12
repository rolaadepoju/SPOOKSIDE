# Graphify G1 findings

**Graph G1** (2026-10-12, commit `f4a658f`): **844 nodes · 1894 edges · 42 communities**; 95% extracted, 5% inferred, 0% ambiguous; no import cycles. Back to [[00_HOME]]. Structure summary: [[PROJECT_GRAPH]].

This pass records findings only. **Nothing was refactored.** Only CRITICAL findings block Skeleton production.

## CRITICAL

None. Nothing in the graph blocks Skeleton production.

## IMPORTANT

1. **Skeleton status mismatch (RESOLVED 2026-10-12).** A brief said "Round 2 next"; the repo is authoritative. D "Maw Bruiser" is selected ([skeleton-silhouette.md](../art/skeleton/skeleton-silhouette.md)) and rig-fit, face rig and the production builder have passed ([skeleton-production.md](../art/skeleton/skeleton-production.md)). No further silhouette rounds.
2. **Duplicated monster runtime logic.** `WerewolfAnim`, `WitchAnim` and `GhostAnim` each re-implement the same shape: `attach`, `num`, `pumpkin`, `play`, `stop`, `step`, `takeMarkerLog`, `trackStates`. A fourth copy for Skeleton would multiply the drift risk. Extract a shared monster-presentation base when the Skeleton runtime is built.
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
| **G2** | Done 2026-10-12 at `7a547e1`, after Skeleton became production-ready (see below) |
| Later | After major architecture milestones: production gameplay integration, UI/persistence architecture, map/runtime integration, pre-release stabilization |

Do not rebuild Graphify after every small commit. `graphify update .` (AST-only, no API cost) is fine after code changes.

## G2 (2026-10-12, commit `7a547e1`)

**1,218 nodes · 2,560 edges · 80 communities** (G1: 844 · 1,894 · 42); 95% extracted, no import cycles. Refreshed with `graphify update .` after the final Skeleton commit.

**Where the growth came from:** new Skeleton Blender tooling (129 nodes: bake, review, deform, animations, builder fix) and Markdown docs now indexed (canonical docs plus this knowledge base). The only new runtime module is `SkeletonAnim.luau`. No runtime architecture drift.

**All four monster runtime paths are represented:** `WerewolfAnim`, `WitchAnim`, `GhostAnim` and `SkeletonAnim`, each importing `Presentation` and `SkinImported` and routed by `spikes/character/client/init.client.luau`.

| Class | Finding |
|---|---|
| CRITICAL | None. |
| IMPORTANT | **Duplication grew from three to four controllers.** `SkeletonAnim` repeats the same shape (`attach`, `num`, `pumpkin`, `play`, `stop`, `step`, `takeMarkerLog`, `trackStates`). Extract a shared monster-presentation base when the runtime moves into `src/` (still deferred; not refactored). |
| IMPORTANT | **Runtime still lives outside `src/`** (unchanged since G1): promotion of `spikes/` and `greybox/` is the next architecture milestone. |
| IMPORTANT | **Mesh-normal check belongs in the pipeline.** The Skeleton's inside-out islands were invisible in Blender and only found in the Studio import. `build_skeleton.outward()` fixes the Skeleton; `validate_skin.py` does not yet check closed-island orientation. The Werewolf (54 flagged islands, possibly open shells) and Ghost (1) need an audit. |
| IMPORTANT | **Owner-client ragdoll timing:** on the owner's client a server-triggered Rattle ended the local ragdoll about 0.18 s before the server (cosmetic only; server authoritative). Greybox Sim behaviour, to revisit in production gameplay integration. |
| CLEANUP LATER | The clip-JSON exporter (`tools/blender/witch/export_witch_poses.py`) and the KeyframeSequence builder (`WerewolfReview.keyframeSequence`) now serve all four monsters under monster-specific names. |
| CLEANUP LATER | Skeleton tooling reuses Witch and Ghost scripts (`bake_witch`, `review_witch`, `review_ghost`, `deform_witch`, `witch_animations`); exploration files remain load-bearing. |
| NO ACTION | Unchanged G1 items (Sim size, three skin paths, stale spike mesh exports) stand as recorded above. |
