# Balance simulator

Headless, deterministic economy simulations that run the **real production modules** (profile schema, `MatchSettlement`, `ChallengeService`, Daily, Playtime, Premium, group, Battle Pass, Ranked eligibility and rating math, attack unlocks). Nothing here re-implements a reward formula: change `src/shared/Economy` (or any rule) and the simulations change with it. Canonical rules: [docs/architecture/ECONOMY.md](../../docs/architecture/ECONOMY.md).

## Commands

| What | Command |
|---|---|
| All specs (incl. economy invariants and idempotency) | `node tools/tests/run-luau-tests.mjs` |
| Economy specs only | `node tools/tests/run-luau-tests.mjs Economy` |
| One scenario | `node tools/balance/run-balance.mjs --scenario archetypes [--players 24] [--days 56] [--seed 1] [--only regular,casual]` |
| Every scenario | `node tools/balance/run-balance.mjs` |
| Compare a preset | `node tools/balance/run-balance.mjs --scenario archetypes --preset conservative` |
| Regenerate the report | `node tools/balance/run-balance.mjs --report` (~3 min) → [docs/balance/BALANCE_REPORT.md](../../docs/balance/BALANCE_REPORT.md) |

Needs `node` and the pinned `luau` CLI (`rokit install`). Output JSON goes to `tools/balance/output/<preset>/<scenario>.json` (gitignored). Same code + preset + seed + sizes = byte-identical output.

## Scenarios

| Scenario | Answers |
|---|---|
| `config` | does the economy validate; every value's tuning status |
| `rewards` | XP/Coins by placement in 16-player lobbies; winner/last ratio; engagement shortfall for genuine low-skill players |
| `meta` | Daily by claim pattern, Playtime by session length, Premium and group value |
| `archetypes` | per archetype over a season: Level 5/10 timing, attack unlocks, Mastery, pass, Coins/hour, source budget, challenge completion |
| `abuse` | AFK, minimum-motion, objective avoider, join sniper, reconnect, Custom, playtime idler, claim spammer vs a legitimate player |
| `mastery` | Mastery and attack unlocks for main / explore / rotate on the launch roster and a hypothetical 12-monster roster |
| `population` | a seeded population mix: P10/P25/P50/P75/P90 at day 1, 7, 30, 56 |
| `ranked` | a Ranked season through the real rating math: tiers, rating spread, skill correlation, volume effect, AFK probe, delta by placement |
| `content` | launch content planning targets vs the real catalogs |

## Layout

- `sim/` (Luau, mounted at `ServerStorage.Balance.sim`): `Rng` (seeded xorshift streams), `Assumptions` (every modelling guess, NEEDS TELEMETRY), `Archetypes`, `MatchModel` (synthetic lobbies frozen with the real `MatchResult` rules), `PlayerSim`, `RankedSim`, `Scenarios`, `Stats`, `Json`.
- `presets/`: simulation-only overrides of `src/shared/Economy` domains (`legacy` = the pre-candidate placeholders, `conservative`, `slow_progression`, `fast_test`). A preset replaces values inside the simulation bundle only; production always has exactly one config.
- `content/LaunchContent.luau`: launch content planning targets.
- `runner.mjs` (library), `run-balance.mjs` (CLI), `report.mjs` (report generator). They reuse the spec runner's virtual DataModel (`tools/tests/luau-bundle.mjs`).

## After real data arrives

1. Replace guesses in `sim/Assumptions.luau` and `sim/Archetypes.luau` with Early Access telemetry (`match_rewards`, `economy_earned`/`economy_spent`, session analytics).
2. Retune `src/shared/Economy/*`, bump `EconomyConfig.VERSION`, rerun the specs and `--report`.
3. Review the report's red flags and the diff of `BALANCE_REPORT.md`; promote values to BASELINE CANDIDATE only when the simulations and the playtest agree.

New monsters or attacks need no simulator change beyond what the catalogs already say; the `mastery` scenario's future roster uses the same price bands.
