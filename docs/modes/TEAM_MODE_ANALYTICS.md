# Team-mode analytics plan

Telemetry needed to balance Capture and Hoard in Early Access. **Plan only.** No analytics code is written in this lane. New events are **additive** contracts in the style of `src/shared/Analytics/AnalyticsEvents.luau` (named events, typed scalar fields, optional fields), so they need no change to the existing pipeline's shape. Back to [[TEAM_MODES]].

## 1. Principles

- **Summaries over streams.** Each match emits a handful of per-run, per-raid and per-match summaries, not one event per hit. Estimated budget: Capture about 55 events per match, Hoard about 90 (§5).
- **No raw positions.** Movement is recorded as **route-zone ids** (the `RouteZone` volumes in [[TEAM_MODE_MAP_REQUIREMENTS]] §6), never coordinates.
- **Same identifiers as the existing pipeline:** `matchId`, `userId`, `matchType`, `mode`, `map`; `platform` is optional and client-reported (breakdowns only).
- **Customs are logged with `matchType = "custom"`** for popularity, and **excluded from every balance dashboard** (custom rules distort them). Customs never feed progression (LOCKED PRODUCT RULE); analytics isn't progression.
- **The server emits every gameplay event**, from the authoritative semantic events ([[TEAM_MODE_SHARED_RULES]] §16). The client reports nothing gameplay-relevant.

## 2. Proposed events (additive contracts)

| Event | When | Fields (required) | Optional |
|---|---|---|---|
| `team_assigned` | Team assignment at start, on join in progress, on rejoin | matchId, userId, mode, team, reason (`start`, `join`, `rejoin`), secondsIntoMatch | partySize, platform |
| `capture_run` | A Capture away-run ends (any reason) | matchId, owner (team), thief (team), startedAt (s), seconds, outcome (`captured`, `recovered`, `candle`, `idle`, `outOfBounds`, `noRest`, `correction`), carriers, passes, passesCaught, fumbles, heavyDrops, maxDepth (0–1 progress toward the thief's Hearth), routeZones (comma list, deduped, ordered), scoreState (`lead`, `tie`, `trail` for the thief), phase | pendingSeconds, kiteSeconds |
| `capture_match_summary` | Capture result frozen | matchId, map, players, teamSizes (`8v7`), completion, seconds, score1, score2, lastStand (bool), overtime (bool), overtimeSeconds, doubleStealSeconds, doubleStealMax, pendingSeconds, candleReturns, joins, leaves, spawnHits | defendersInHearthLead / Tie / Trail (5 s samples, averaged) |
| `hoard_raid` | A raid ends (banked, recovered, idle return, taken by a third team, out of bounds) | matchId, raider (team), victim (team), victimRank, raiderRank, victimCountBefore, outcome, seconds, raiderMonster, raiderAttack, defendersNear (within 20 studs at the pop), routeZones | thirdTeam |
| `hoard_standings_sample` | Every 30 s of Live and at the bell | matchId, t, counts (`"12,9,7,3"` by team id), loose, carried, phase | |
| `hoard_match_summary` | Hoard result frozen | matchId, map, players, teamSizes (`4,4,4,3`), completion, seconds, finalCounts, winners (`"2"` or `"1,3"`), leadChanges, leaderAt180, leaderAt60Left, lastAt240, tieAtBell (bool), overtimeSeconds, tieBreakUsed (`none`, `deposits`, `raidsAgainst`, `shared`), raidsAttempted, raidsCompleted, recoveries, deposits, lobDeposits, depositsCentre, depositsBorder, wilts, looseIdleAvg, zeroCountTeamSeconds | |
| `team_mode_player_result` | Result frozen, one per player | matchId, userId, mode, team, teamResult (`win`, `loss`, `draw`, `sharedWin`), joinedAt, playedSeconds, monster, attack, participation, carrySeconds, carryStuds, passesThrown, passesCaught, jostlesDealt, fumblesCaused, heavyDrops, plus the mode counters (captures, assists, steals, returns, interceptions, carrierStops, escorts / banked, raidsCompleted, recoveries, lobDeposits) | leftAt, platform |

Notes:

- `team_mode_player_result` complements the existing `player_match_result` (which keeps placement, score, possession and participation). It doesn't replace it.
- Attack balance is derived from `team_mode_player_result` (monster and attack are on every row) plus `capture_run`/`hoard_raid`, so **no per-hit events** are needed.

## 3. Capture metrics

| Metric | Formula / source | Target or watch | Decides |
|---|---|---|---|
| Average match time | `capture_match_summary.seconds` p50/p90 | p50 5–8 min | Regulation 480 vs 540 (D-07) |
| Score distribution | Final score pairs; share 3–x, 2–1, 1–0, 0–0 | ≥ 85% with ≥ 1 capture | Captures to win; Fumble numbers |
| Route usage | `capture_run.routeZones` share by lane (main, left, right, vertical, shortcut); captures per lane | No lane > 60% of completed runs; every lane ≥ 10% | Map pass; S7 |
| Stalemate duration | `doubleStealSeconds` p50/p90/max; `pendingSeconds` | Double-steal p50 ≤ 25 s | Candle length (D-05) |
| Pumpkin hold time | `capture_run.seconds` by outcome | Captured runs p50 ≈ main route time × 1.2–1.8 | Fumble numbers (D-01) |
| Recovery frequency | Runs ending `recovered` / all runs; by `maxDepth` | 40–70% recovered | Grab-return (D-02), Fumble |
| Double-stolen duration | as stalemate | | |
| Overtime rate | `overtime` true; `lastStand` true; `completion = draw` | OT ≤ 20%, draws ≤ 5% | Overtime cap (D-08) |
| Spawn pressure | `spawnHits` per match | ≈ 0 | S6 |
| Comeback rate | Matches won by a team that trailed by ≥ 1 at any point / matches with a lead | 20–40% | D-14 (no rubber-banding holds) |
| Attack usage vs win | Pick rate by attack; team win rate by count of each monster on the team; `fumblesCaused`/`heavyDrops` by attack; carry survival studs by carrier monster | No attack's team win-rate delta > 5 points at ≥ 1,000 matches | Mode modifiers (§16 of [[CAPTURE_DESIGN]]) |
| Join-in-progress impact | Win rate of the team that received a joiner; joiner participation and early-leave rate; `team_assigned.reason = join` timing | Joiner team win rate within ±5 points of the trailing baseline | Cut-off (90 s), team choice rule |
| Pass usage | `passes`, `passesCaught` per run | Completion ≥ 40% | Throw windows, catch-range lever |
| Kite time | `kiteSeconds` (holding the enemy pumpkin while your team could capture and you're not in your Hearth) | p90 ≤ 20 s | S12 lever (`KITE_BURN_MULT`) |
| Turtle signal | Defenders in the Hearth by score state; steal success vs defender count | Steal success ≥ 15% even vs 6+ defenders | S2 lever (steal protection) |

## 4. Hoard metrics

| Metric | Formula / source | Target or watch | Decides |
|---|---|---|---|
| Score distribution | `finalCounts` spread; winner's share of all banked | Winner's share 28–40% | Wave size, safe floor |
| Lead changes | `leadChanges` | ≥ 4 per match | Raid economy |
| Bank concentration | Gini/HHI of `finalCounts`; samples over time | Not rising monotonically after 4:00 | Safe floor, waves |
| Raid frequency | `raidsAttempted`, `raidsCompleted`, per minute | 8–25 completed per match | Steal interval, floor |
| Raid targeting | `hoard_raid.victimRank` distribution; neighbour vs opposite | Decides between the **richest** and **nearest** behaviour assumptions | **Safe floor 3 vs 2** (D-21) |
| Neutral pickup frequency | Pickups per wave; time to first pickup per wave; deposits centre vs border | Every wave picked within 15 s | Wave cadence and layout |
| Team snowball | P(leader at 3:00 wins) from samples | ≤ 45% | Whole economy |
| Comeback rate | P(last at 4:00 finishes top 2) | ≥ 15% | Whole economy |
| Objective idle time | `looseIdleAvg`, `wilts` | ≤ 10 s; wilts rare | Loose cap, waves |
| Average possession by team | Share of carried-pumpkin seconds by team (from samples) | No team > 40% sustained | Map symmetry |
| Final-minute volatility | P(leader at 1:00 left isn't the sole winner); raids completed in the last 60 s | 20–45% | Witching harvest size |
| Ties | `tieAtBell`, `overtimeSeconds`, `tieBreakUsed` | OT resolves ≥ 80%; shared wins rare | OT length, tie-break chain |
| Zero-count frustration | `zeroCountTeamSeconds` after 2:00 | ≤ 5% of team-seconds | Safe floor |
| Attack balance | As Capture, with raid completion by raider monster and raid failure by defending monster nearby | Same 5-point rule | [[HOARD_DESIGN]] §13 |
| Join-in-progress impact | As Capture | | |

## 5. Volume estimate

| Mode | Events per match (16 players) |
|---|---|
| Capture | 16 `team_assigned` + about 20 `capture_run` + 1 summary + 16 player results ≈ 55 |
| Hoard | 16 `team_assigned` + about 40 `hoard_raid` + 17 samples + 1 summary + 16 player results ≈ 90 |

## 6. Decision rules (what changes when telemetry arrives)

Each NEEDS TELEMETRY value in [[TEAM_MODE_TUNING]] has a rule. Change one knob at a time, behind live config where possible.

| If (at ≥ 500 official matches) | Then |
|---|---|
| Capture double-steal p90 > 45 s, or Candle returns > 0.5 per match | Shorten the Candle to 45 s |
| Capture p50 < 4 min and ≥ 80% end by target | Raise captures to win to 4, or lengthen the Candle to 75 s |
| Capture draws > 5% | Lengthen overtime to 150 s, or regulation to 540 s |
| Recovered runs < 30% and captures frequent (carriers too hard to stop) | Fumble window → 3.5 s |
| Recovered runs > 75% and captures rare (carriers too fragile) | Fumble hits → 3, or window → 2.5 s |
| One attack's team win-rate delta > 5 points | Apply that attack's candidate mode modifier ([[TEAM_MODE_SHARED_RULES]] §7.1); re-measure |
| Hoard leader at 3:00 wins > 45% | Lower the safe floor to 2, or move one wave's worth of supply into the Witching harvest |
| Hoard raids target the nearest hoard rather than the richest, and zero-count seconds > 5% | Keep floor 3 (or raise it to 4) |
| Hoard ties at the bell > 25% | Raise wave size (larger totals mean fewer ties) |
| Every wave not picked within 15 s | Reduce wave size or cadence |
