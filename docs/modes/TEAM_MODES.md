# Team modes: Capture and Hoard

The product and game-design specification for SPOOKSIDE's next two modes. **Specification only:** no gameplay runtime, MatchService, persistence, economy or UI was changed to produce it. Back to [[00_HOME]]. Mode framework: [[MODES_AND_MATCH_FLOW]].

## The modes in one line each

- **Capture the Pumpkin (8v8):** steal their pumpkin, pass it through the chaos, and bring it into your Hearth while yours is still on its stand. Two light bumps fumble a carrier. A stolen pumpkin's Candle burns down and sends it home after 60 s. Overtime is Last Stand, then Sudden Death, with a 630 s hard cap.
- **Pumpkin Hoard (4 × 4):** harvest announced waves of pumpkins, bank them in your hoard, and raid whoever is getting greedy. The bottom 3 of every pile are sealed. Only the count at the bell matters, and a stolen pumpkin still counts for its owners until the raiders bank it.
- **Lit Fuse** stays exclusive to Keep the Pumpkin.

## Pages

| Page | What it answers |
|---|---|
| [[TEAM_MODE_SHARED_RULES]] | Tags, inherited canonical rules, teams and kits, grab semantics, the Fumble rule, friendly fire, out of bounds and resets, disconnects, join in progress, contribution and anti-farm, Customs, Ranked, step order, events |
| [[CAPTURE_DESIGN]] | Capture rules, state machine, Candle, home rule, scoring, opening, anti-stall, overtime, comeback, presentation, per-attack balance |
| [[HOARD_DESIGN]] | Hoard identity, supply model, team structure, state machine, banking, raids, score and ties, phases, comeback, degenerate behaviour, per-attack balance, presentation |
| [[TEAM_MODE_MAP_REQUIREMENTS]] | Shared map rules, numeric layout targets, three archetypes per mode, marker additions |
| [[TEAM_MODE_HUD_REQUIREMENTS]] | HUD information per mode, platform priority, world indicators, audio events, accessibility |
| [[TEAM_MODE_ANALYTICS]] | Telemetry events, metrics, targets, and the decision rules that move each knob |
| [[TEAM_MODE_TEST_PLAN]] | Deterministic test matrices (pure, headless integration, Studio) and property invariants |
| [[TEAM_MODE_TUNING]] | Every candidate number in one place, with its tag and today's contract value |
| [[TEAM_MODE_IMPLEMENTATION_HANDOFF]] | Phases A–H, contract deltas, files, dependencies, acceptance, Studio checks |
| [[TEAM_MODE_DECISION_LOG]] | Alternatives considered and rejected, and open questions |
| [[TEAM_MODE_MODEL_REPORT]] | Generated output of the planning models in `tools/mode-design/` |

## Status

- Nothing here is LOCKED by this spec. Recommended defaults are tagged **BASELINE CANDIDATE** and need the developer's approval before they're recorded in [[DECISION_LOG]] and [[MODES_AND_MATCH_FLOW]].
- The existing pure contracts in `src/shared/Modes/` are **unchanged**. The differences are listed in [[TEAM_MODE_IMPLEMENTATION_HANDOFF]] §2.
- Planning models: `node tools/mode-design/check.mjs` and `node tools/mode-design/run.mjs --out docs/modes/TEAM_MODE_MODEL_REPORT.md`.
