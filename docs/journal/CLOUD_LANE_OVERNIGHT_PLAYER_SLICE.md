# Cloud lane report: overnight player-slice UX

Dedicated report for the `cloud/overnight-player-slice-ux` lane (kept out of [[SESSION_JOURNAL]] to avoid merge collisions). Back to [[00_HOME]]. The spec: [overnight player slice](../ux/overnight-player-slice/README.md).

## Scope

2026-10-14, overnight, in parallel with the local runtime builder (Hub → Current Game → Monster/Attack → Ready → Match → Keep → Results → Rewards → Hub). Player-facing UX for the first playable vertical slice only. Not touched: `main`, `integration/full-production`, profile, teleport, match, settlement, routing, economy, maps, art, Figma files.

## Branch and base

- Branch `cloud/overnight-player-slice-ux` from `origin/integration/full-production` at `feb2b5c` (the local checkout was behind at `8bc248c`; fast-forwarded first).
- Additive only: new files under `docs/ux/overnight-player-slice/`, this report, four pure modules in `src/shared/UX/`, two spec files.

## Delivered

- Screen-by-screen canonical spec for 19 P0 screens (13 fields each), component map with the runtime data contracts still missing, state diagrams (parsed with the Mermaid parser), slice copy deck with budgets, mobile/controller matrix, accessibility checklist, implementation order, contradictions (`OPS-01…45`), morning handoff.
- Code: `Countdown` (server-deadline timers), `FocusGraph` (focus-contract validator), `SliceFocusMaps` (contracts for every interactive slice screen), `MatchScreens` (phase/staging → screen, local skip rules, post-match decision). 29 specs.

## Findings that matter most

- No results, scores or Lit Fuse heat reach clients; settings never apply on the client; gameplay input is live under every menu and B is also Dash; the pumpkin is not sent home at `Live`; Crooked Suburb is still `planned`, so PLAY cannot start a match; a Casual arrival during `Locked`…`Countdown` is bounced to the Hub silently (OPS-36); the tutorial is never fed and still waits for `AttackHit`; parties do not survive a match (OPS-40); the graduation teleport is re-sent every 2 s forever on failure (OPS-41).
- Since the reconciliation (`2bd7ab8`): the Hub no longer starts a match but now has no monster presentation at all (stock avatars); `PlaceConfig` holds real dev-universe ids.

## Review

An independent fact-check pass of every runtime claim in the pack against `src/` found about 30 corrections (code tables, read-only behaviour, `beginner.next` server choice, graduation retry loop, party scope on Match servers, live-config qualifiers); all were applied before the final push.

## Checks

`stylua --check src tests tools/balance` clean; headless specs 525 passed, 0 failed (61 files); type check clean (33 pure roots); Rojo builds of all five projects; selene 0/0 with a local stand-in for the Roblox standard library (the real one could not be downloaded in the container). No Studio, device or Figma verification is claimed.
