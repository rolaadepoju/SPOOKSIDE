# Monster systems

Ability summaries only. Canonical results: [monster-abilities.md](../greybox/monster-abilities.md). Art and runtime: each production doc. Back to [[00_HOME]].

| Monster | Ability | Greybox result (summary) | Runtime presentation | Production doc |
|---|---|---|---|---|
| Werewolf | **Pounce** | Long lunge with heavy hits; while carrying, a shortened lunge with a light hit that keeps the pumpkin | `WerewolfAnim` | [werewolf-production.md](../art/werewolf/werewolf-production.md) |
| Witch | **Hex Gust** | A forward cone shove; off-axis or distant targets untouched; nudges a loose pumpkin | `WitchAnim` (telegraph, hand world position) | [witch-production.md](../art/witch/witch-production.md) |
| Ghost | **Phase Glide** | ~19–21 stud glide; light hits ignored during the phase, heavy hits land | `GhostAnim` (phase on/off, ForceField look, echo) | [ghost-production.md](../art/ghost/ghost-production.md) |
| Skeleton | **Rattle Apart** | Collapses with the proven ragdoll; light hits ignored, a heavy hit cancels reassembly | none yet (currently in art production) | [skeleton-production.md](../art/skeleton/skeleton-production.md) |

## Shared rules

- Ability timing, hits and carry outcomes are server-owned (`greybox/shared/Sim.luau`).
- Presentation reacts to replicated state; markers never gate gameplay (see [[RUNTIME_ARCHITECTURE]]).
- Skeleton scatter/reassembly is presentation only; the rigid per-bone chunks exist so Rattle Apart can separate and re-snap them.

Related: [[MONSTERS]], [[GRAPHIFY_G1_FINDINGS]] (duplicated Anim logic).
