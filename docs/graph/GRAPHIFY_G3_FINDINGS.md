# Graphify G3 findings (2026-10-12)

Code-only AST refresh (`graphify update .`) after the production-runtime integration session. Back to [[00_HOME]]. Previous: [[GRAPHIFY_G1_FINDINGS]], G2 summary in [[PROJECT_GRAPH]].

| | G2 (`7a547e1`) | G3 (`62401c3`) |
|---|---|---|
| Nodes | 1,218 | 1,470 |
| Edges | 2,560 | 2,899 |
| Communities | 80 | 94 (39 renamed by hub; run `graphify label` with an LLM key to refresh names) |

## Findings

- **Monster runtime duplication resolved.** The four `*Anim` controllers are now profiles on `MonsterAnimBase`; the spike client dispatches through the MonsterCatalog instead of four name checks ([[MONSTER_SYSTEMS]]).
- **Monster-specific branching left the gameplay Sim.** Attacks dispatch on AttackCatalog `behavior`; the remaining monster names in the Sim are the greybox test keys (`SimConfig.MONSTERS`) and the `mon` attribute default.
- **No new god modules.** The top connected nodes are still Blender builders and canonical docs; `PRODUCT_BLUEPRINT` joins them as a doc hub (expected).
- **No require cycles in `src/`.** Verified mechanically: the headless runner loads every production module and fails on any cycle.
- **Extractor limits (unchanged from G2).** The AST extractor reports syntax errors on Luau type annotations in 42 files and does not resolve `require(script.Parent.X)` chains as edges, so `graphify path` cannot trace module dependencies. Use the runner/type check for dependency facts, Graphify for orientation.
- **Production runtime still split.** `src/shared` now holds catalogs, pumpkin rules, modes, match, profile, ranked and input data; the authoritative simulation itself still lives in `greybox/shared/Sim.luau` and the character framework in `spikes/character/` (both consume `src/shared`).

## Next structural step

Move `Sim` (split into actors, objective, knockback, attack behaviors and mode rules) and the character framework into `src/`, with production place settings in `default.project.json` (Server Authority, NextGenerationReplication, Input Action System), so the greybox and spike projects become thin harnesses.
