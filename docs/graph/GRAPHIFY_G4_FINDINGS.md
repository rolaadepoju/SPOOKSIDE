# Graphify G4 findings (2026-10-12, second session)

Code-only AST refresh (`graphify update .`) after the gameplay migration into `src/`. Back to [[00_HOME]]. Previous: [[GRAPHIFY_G3_FINDINGS]].

| | G3 (`62401c3`) | G4 (`ce7b1d0`) |
|---|---|---|
| Nodes | 1,470 | 1,683 |
| Edges | 2,899 | 3,301 |
| Communities | 94 | 115 (44 renamed by hub; `graphify label` needs an LLM key) |
| Production `src/` modules | 25 | 60 |

## Findings

- **No god modules.** The most connected nodes are still Blender builders and canonical docs. The largest production module is `Gameplay/Objective.luau` (327 lines); the 1,400-line greybox Sim is now a 40-line facade.
- **No dependency cycles.** The headless runner loads all 60 production modules and fails on any require cycle. The gameplay modules avoid upward requires through `Context.hooks` (reassembled, hit, released), wired once by `Simulation.init`.
- **Gameplay/presentation coupling is one-way.** Presentation reads replicated attributes (`hBy`, `hitImmEnd`, `pwStart`…) and the pure `Gameplay/HitEvents`; gameplay never requires presentation. The lifecycle publishes cues and never waits for them.
- **Monster-specific leakage removed.** Attacks dispatch on catalog behaviors; the Werewolf Ink Snap no longer depends on the victim's monster. Remaining monster-key reads: `Gameplay/Actor` (the `mon` attribute, by design), the spike `SkinImported` template lookup, and the throwaway greybox client visuals.
- **Persistence/gameplay coupling: none.** Gameplay fills `PossessionTracker`; `Match/KeepThePumpkinResult` freezes a result; only `Profile/MatchSettlement` touches a profile, behind `Match/Eligibility`.
- **Duplicated rules: none found.** Eligibility lives only in `Match/Eligibility` (on top of `RewardRules`); tier rules only in `Knockback.decideTier`; greybox config is pinned to production config by parity specs.
- **Extractor limits unchanged.** Type-annotated Luau still reports syntax errors (64 files) and `require(script.Parent.X)` chains are not resolved as edges. Use the runner and type check for dependency facts.

## Next structural step

See [[NEXT_IMPLEMENTATION_PLAN]]: production character bodies, then MatchService wiring the lifecycle, result builder and settlement.
