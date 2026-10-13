# tools/mode-design (PLANNING ONLY)

Deterministic planning models for the Capture and Hoard design specs in `docs/modes/`. Nothing here is used by the game, mapped by Rojo, or run by CI. It doesn't implement gameplay and must never be imported by runtime code.

| File | What it does |
|---|---|
| `maps.mjs` | Six **conceptual** map archetypes (3 Capture, 3 Hoard) as small route graphs. Each is authored as one team's half or quarter and rotated, so the teams are symmetric by construction. These aren't production layouts. |
| `map-checks.mjs` | Checks each concept against the numeric targets in `docs/modes/TEAM_MODE_MAP_REQUIREMENTS.md`: route times, independent routes (no single mandatory choke), spawn depth, hoard exits, centre bypass. Walk and dash speeds are **read from `src/shared/Gameplay/Config.luau`**, so retuning movement re-times every concept. |
| `capture-pacing.mjs` | Rules-stress model for Capture. Two abstract teams attack at assumed rates, and the model applies the proposed objective rules (Candle, own-pumpkin-home, pending capture, Last Stand, Sudden Death, draw bound). |
| `hoard-economy.mjs` | Four-team economy model for Hoard: harvest waves, loose cap, deposits, safe floor, raid interval, owner recovery, Witching Hour. A per-tick audit enforces pumpkin conservation. |
| `run.mjs` | Prints the Markdown report, or writes it with `--out docs/modes/TEAM_MODE_MODEL_REPORT.md`. |
| `check.mjs` | Self-check: determinism, Capture time bounds, the Candle bound on standoffs, no same-step double capture under the home rule, Hoard conservation, map targets. |
| `lib/rng.mjs`, `lib/graph.mjs` | Seeded PRNG (mulberry32); graph helpers (Dijkstra, node-disjoint routes, k-disjoint shortest routes by min-cost flow, symmetric rotation). |

```
node tools/mode-design/check.mjs
node tools/mode-design/run.mjs --out docs/modes/TEAM_MODE_MODEL_REPORT.md
```

## How to read the output

- **Map checks** are geometry-free: an edge is a walkable connection with a length factor. They answer "is the carrier route 14–22 s" and "is there a single node every route must cross". They can't answer "is this fun" or "can you see the pedestal from here".
- **The pacing and economy models use assumed rates** (steal rate, fumble hazard, raid success). Their absolute numbers aren't predictions. Use them to compare rule variants under the same assumptions, to check that the rules are **bounded** (no endless overtime or standoff), and to see which way a knob pushes.
- **Real values come from Early Access telemetry** (`docs/modes/TEAM_MODE_ANALYTICS.md`). When telemetry arrives, replace the assumed rates with measured ones before trusting any number here.

## Rules for this folder

- Planning only. Don't copy production gameplay formulas here. Read production constants instead, as `map-checks.mjs` does.
- Every model must be deterministic for a given seed. `check.mjs` enforces that.
- If a rule in `docs/modes/` changes, update the model and re-run `check.mjs` and `run.mjs`.
