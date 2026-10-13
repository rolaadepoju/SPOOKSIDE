# Monster systems

Ability summaries only. Catalog data (ids, starter attacks, tunables, carrier rules): [[MONSTER_AND_ATTACK_EXPANSION]], `src/shared/Catalog/`. Canonical results: [monster-abilities.md](../greybox/monster-abilities.md). Art and runtime: each production doc. Back to [[00_HOME]].

| Monster | Ability | Greybox result (summary) | Runtime presentation | Production doc |
|---|---|---|---|---|
| Werewolf | **Pounce** | Long lunge with heavy hits; while carrying, a shortened lunge with a light hit that keeps the pumpkin | `WerewolfAnim` | [werewolf-production.md](../art/werewolf/werewolf-production.md) |
| Witch | **Hex Gust** | A forward cone shove; off-axis or distant targets untouched; nudges a loose pumpkin | `WitchAnim` (telegraph, hand world position) | [witch-production.md](../art/witch/witch-production.md) |
| Ghost | **Phase Glide** | ~19–21 stud glide; light hits ignored during the phase, heavy hits land | `GhostAnim` (phase on/off, ForceField look, echo) | [ghost-production.md](../art/ghost/ghost-production.md) |
| Skeleton | **Rattle Apart** | Collapses with the proven ragdoll; light hits ignored, a heavy hit cancels reassembly | `SkeletonAnim` (Rattle scatter over the collapse ragdoll) | [skeleton-production.md](../art/skeleton/skeleton-production.md) |

## Shared rules

- Ability timing, hits and carry outcomes are server-owned (`greybox/shared/Sim.luau`).
- Presentation reacts to replicated state; markers never gate gameplay (see [[RUNTIME_ARCHITECTURE]]).
- Production (2026-10-13): each monster's presentation is a profile in `src/client/Presentation/Monsters/<Monster>.luau` on `src/client/Presentation/MonsterAnimBase.luau` ([[PRESENTATION_ARCHITECTURE]] §10); the `<Monster>Anim` names in this table are the spike history. Previously every `<Monster>Anim` was a profile on the shared `spikes/character/shared/MonsterAnimBase.luau` (attach, clip loading, markers, ragdoll fade, locomotion, carry layer, carrier beacon/tether). The spike client picks the controller through the MonsterCatalog `presentation` keys, not by monster name. Refactor verified in Studio 2026-10-12 (all four signatures, carry, ragdoll; see [[SESSION_JOURNAL]]).
- Skeleton scatter/reassembly is presentation only; the rigid per-bone chunks exist so Rattle Apart can separate and re-snap them.

Related: [[MONSTERS]], [[GRAPHIFY_G1_FINDINGS]] (the duplicated Anim logic it flagged is now consolidated).
