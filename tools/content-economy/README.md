# Content economy planner (PLANNING ONLY)

A small deterministic model behind [docs/content/](../../docs/content/EARLY_ACCESS_CONTENT_SLICE.md). It answers content questions the economy simulation does not:

- When does a player reach each Monster Mastery level (so rewards exist before players arrive)?
- How much Coin-priced content does each release window add?
- How many producer-days does each work package cost, and at a given capacity when do the day-1 list, the Mastery set, "EA content complete" and Season 1 land (`production`, `timeline`)?
- For a light spender, a one-monster main, a multi-monster regular, a ranked-focused main, a collector, a grinder and a completionist: what do they want to buy against what they earn by the start and end of Season 1, with the preseason as long as the build takes (`scenarios`)?
- How do capacity and price change that (`sensitivity`)?
- How much new Coin content per season would keep a veteran's surplus under a target (`steady`)?
- Which kinds of content absorb the most wanted Coins per producer-day (`efficiency`)?

**It is not the economy.** It never reads or changes `src/`, never re-implements a reward formula, and nothing here is used by the game. It consumes the economy lane's *published* numbers (copied into `inputs/economy-baseline.json` with their source and status) and the content lane's plan. The economy simulator (`tools/balance/`, branch `cloud/economy-and-balance`) stays the source of truth for earning; this tool only uses its outputs and checks itself against them (the `calibration` block: its Mastery-rate rows are real checks, the grinder row only shows the inputs agree).

## Commands

| What | Command |
|---|---|
| Print every block | `node tools/content-economy/run.mjs` |
| Refresh the generated blocks in `docs/content/*.md` | `node tools/content-economy/run.mjs --write` |
| Fail if a generated block is stale | `node tools/content-economy/run.mjs --check` |

Needs only `node` (no packages). `--check` is not wired into CI (CI covers `src` and `tests`); the integrator can add it. A generated block sits between `<!-- content-economy:begin NAME -->` and `<!-- content-economy:end NAME -->`; edit the inputs, never the block.

## Inputs

| File | Holds | Status |
|---|---|---|
| `inputs/economy-baseline.json` | Season Coins and hours per archetype, matches per week, XP per match, Mastery curve, play-style shares, attack bands, cosmetic price bands, pass shape, Premium/group Coins, calibration anchors | Copied from BALANCE_REPORT / ECONOMY (BASELINE CANDIDATE, PLACEHOLDER bands); `xpPerMatch` and `matchesPerWeek` are DERIVED |
| `inputs/content-plan.json` | The planned content as rows (window, priority, plan: `lean` in both / `full` only in the full plan / `leanOnly` as the lean plan's cheaper stand-in, source, kind, scope, count, `urgent` for work built right after the day-1 list), effort per kind, release windows (the preseason length is only a floor; the real length comes from the work and the capacity), capacity, the EA date used to print dates | Content lane BASELINE CANDIDATE; every effort, capacity and date number is PLACEHOLDER |
| `inputs/scenarios.json` | Spending scenarios (which archetype's earning, play style, want rates, attack policy), category appeal, the surplus target | PLACEHOLDER (NEEDS TELEMETRY) |

The model refuses a plan row that tries to carry power (`stat`, `rp`, `multiplier`…), an attack from any source but a Mastery + Coins unlock, or a Coin-priced row without a price band.

## When the economy changes

1. Regenerate the economy lane's report (`node tools/balance/run-balance.mjs --report`).
2. Copy the changed values into `inputs/economy-baseline.json` (keep `source` and `status` honest) and bump `economyVersion`.
3. Run `--write`, read the `calibration` block (it must still match), then read the diff of the generated blocks.

## When telemetry arrives

Replace the want rates and appeal in `inputs/scenarios.json` with measured purchase and preview data, and the effort numbers in `inputs/content-plan.json` with the measured cost of the first Finish, Costume, pumpkin skin and universal emote ([CONTENT_ANALYTICS_PLAN](../../docs/content/CONTENT_ANALYTICS_PLAN.md)).
