# SPOOKSIDE Home

The dashboard for the project knowledge base. These notes **index and summarize**. The canonical docs they link to stay the source of truth: when a summary disagrees with a canonical doc, the canonical doc wins.

Canonical roots: [PROJECT_STATE.md](../PROJECT_STATE.md) · [ROADMAP.md](ROADMAP.md) · [CLAUDE.md](../CLAUDE.md)

## Current status

| Monster | Status |
|---|---|
| Werewolf | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |
| Witch | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |
| Ghost | **PRODUCTION-READY DEFAULT MONSTER**, pending later phone/performance validation |
| Skeleton | **ACTIVE PRODUCTION.** Round 1 rejected as generic. Round 2 is next. |

> Repo note (2026-10-12): [skeleton-silhouette.md](art/skeleton/skeleton-silhouette.md) also records a completed Round 2/2b (winner D "Maw Bruiser"), and [skeleton-production.md](art/skeleton/skeleton-production.md) records rig-fit, face rig and a production builder at validator PASS (commit `f4a658f`). Confirm which round "Round 2" refers to before starting. See [[GRAPHIFY_G1_FINDINGS]].

**Next action:** Skeleton Round 2 silhouette exploration.

## Core gameplay

- **Keep the Pumpkin**: the flagship mode ([PROJECT_STATE.md](../PROJECT_STATE.md), Decision 3)
- **Lit Fuse**: the signature pumpkin burst ([monster-abilities.md](greybox/monster-abilities.md))
- **Server Authority**: the server owns movement validation, hits, knockback and objective ownership ([physics-authority.md](spikes/physics-authority.md))
- **Universal carry system**: one carry point for every monster ([rig-contract.md](art/rig-contract.md), "Carry")

## Architecture

- [[RUNTIME_ARCHITECTURE]]: gameplay body vs client skin, animation layers, markers
- [[CHARACTER_PIPELINE]]: Blender → validator → FBX → Studio → RolaWorks clips → gates
- [[PROJECT_GRAPH]]: the useful structure of the Graphify graph
- [[SYSTEMS]] index

## Monsters

- [[MONSTERS]] index and [[MONSTER_SYSTEMS]] (abilities)
- Werewolf: [werewolf-production.md](art/werewolf/werewolf-production.md)
- Witch: [witch-production.md](art/witch/witch-production.md)
- Ghost: [ghost-production.md](art/ghost/ghost-production.md)
- Skeleton: [skeleton-production.md](art/skeleton/skeleton-production.md), [skeleton-silhouette.md](art/skeleton/skeleton-silhouette.md)

## Art

- **Crooked & Candlelit** identity, **carved-light eyes**, **Ink Snap** impact language: [art-bible.md](art/art-bible.md)
- Character production pipeline: [[CHARACTER_PIPELINE]], [[ART_PIPELINE]] index

## Testing

[[TESTING]] index:
- Blender validation
- Studio real import
- single-client runtime
- 2-client gate
- later phone/performance validation

## Deferred

- phone/performance
- production map
- final UI
- persistence
- audio
- FTUE
- full EA integration

## Knowledge base

- [[GRAPHIFY_G1_FINDINGS]]: graph health, risks and refresh policy
- [[DECISION_LOG]]: established decisions with their canonical sources
