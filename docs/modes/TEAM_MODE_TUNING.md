# Team-mode tuning tables

The single place for every candidate number in Capture and Hoard. Tags: [[TEAM_MODE_SHARED_RULES]] §0. "Contract today" is the value in the existing pure contracts (`src/shared/Modes/*`). This lane didn't edit those contracts; [[TEAM_MODE_IMPLEMENTATION_HANDOFF]] §2 lists the changes. Back to [[TEAM_MODES]].

Every value lives in mode config at implementation time, never in rules code ([[MODES_AND_MATCH_FLOW]] §1). Gameplay numbers that already exist (movement, hit tiers, throws, attacks) are **not changed** here.

## 1. Shared (both team modes)

| Key | Proposed | Contract today | Tag | Notes |
|---|---|---|---|---|
| Player ceiling | 16 | 16 (`ModeCatalog.MAX_PLAYERS`) | LOCKED PRODUCT RULE | |
| `FUMBLE_HITS` | 2 | none | BASELINE CANDIDATE + NEEDS TELEMETRY | Enemy light hits within the window that make a carrier fumble |
| `FUMBLE_WINDOW` | 3.0 s | none | PLACEHOLDER + NEEDS TELEMETRY | Each Jostle expires this long after it lands |
| `PICKUP_PROTECTION` | 0.8 s | 0.8 (Keep) | BASELINE CANDIDATE (reuse) | Hits during it neither drop nor Jostle |
| `REGRAB_LOCKOUT` | 0.6 s | 0.6 (Keep) | existing | |
| `CARRIER_KNOCK_MULT` | 1.3 | 1.3 (Keep) | existing | |
| `CARRIER_SPEED_MULT` | 1.0 | none | BASELINE CANDIDATE | Lever only; carriers keep full speed |
| `FRIENDLY_FIRE` | false | none | BASELINE CANDIDATE | Custom "friendly knockback" is FUTURE and never Jostles |
| `RETURN_TRAVEL` | 1.25 s | none | PLACEHOLDER | Wisp flight home; can't be grabbed |
| `NO_REST_GRACE` | 3 s | none | PLACEHOLDER | |
| `JIP_PROTECTION` | 2 s | none (platform has a generic spawn protection) | PLACEHOLDER | Ends early on any attack, dash or grab |
| `TEAM_SEAT_HOLD` | 60 s | none (Casual reconnect window 120 s) | PLACEHOLDER | Seat reserved for the same user |
| `EMPTY_TEAM_FORFEIT` | 30 s | none | PLACEHOLDER | |
| `ESCORT_RADIUS` | 12 studs | none | PLACEHOLDER | |
| `ESCORT_COOLDOWN` | 4 s | none | PLACEHOLDER | |
| Repetition guard | > 2 moves of the same id between the same two teams in 60 s | none | PLACEHOLDER | No individual credit after that |
| Team kits | Moon / Moss / Moth / Bone | none | PLACEHOLDER | Final via Figma and art direction |
| Lit Fuse in team modes | off | `CaptureThePumpkin.LIT_FUSE = false` | BASELINE CANDIDATE | Custom toggle FUTURE |

## 2. Capture the Pumpkin

| Key | Proposed | Contract today | Tag | Evidence / notes |
|---|---|---|---|---|
| `TEAM_COUNT` × `TEAM_SIZE` | 2 × 8 | 2 × 8 | LOCKED PRODUCT RULE | |
| Casual start minimum | 6 | `minPlayers = 4` | PLACEHOLDER | |
| `MATCH_DURATION` (regulation) | 480 s | 600 | BASELINE CANDIDATE + NEEDS TELEMETRY | Model: 540 and 600 give more wins by target and fewer draws, at a longer p90 |
| `CAPTURES_TO_WIN` | 3 | 3 | BASELINE CANDIDATE | |
| `REQUIRE_HOME_TO_CAPTURE` | true | true | BASELINE CANDIDATE | [[CAPTURE_DESIGN]] §5 |
| Return rule | grab-return (`"touch"` in the contract means the same thing) | `"touch"` | BASELINE CANDIDATE | Owners never carry their own pumpkin |
| `CAPTURE_RADIUS` | 8 studs, centred on the stand | 8 | BASELINE CANDIDATE | Co-located with the home stand |
| `CANDLE_TIME` | 60 s | none | BASELINE CANDIDATE + NEEDS TELEMETRY | Model: bounds standoffs at 60 s (148–356 s without) and doesn't change win rates |
| `CANDLE_WARNING` | 10 s left | none | PLACEHOLDER | Visual and audio only |
| `LOOSE_RETURN` (idle) | 12 s | `DROPPED_AUTO_RETURN = 20` | PLACEHOLDER | The Candle bounds the run, so the idle return can be short |
| `HOME_REARM` | 3 s | none | PLACEHOLDER | After a return |
| `CAPTURE_REARM` | 6 s | none | PLACEHOLDER | After being captured |
| `STEAL_CREDIT_DISTANCE` | 20 studs | none | PLACEHOLDER | |
| `RETURN_CREDIT_DISTANCE` | 15 studs | none | PLACEHOLDER | |
| Last Stand | on, max 30 s | none | BASELINE CANDIDATE | |
| `OVERTIME` | on, max 120 s, home rule lifted | `{ enabled = true, duration = 120 }` | BASELINE CANDIDATE + NEEDS TELEMETRY | Model: 120 s gives 4.6% / 0.3% draws vs 6.4% / 1.2% at 90 s |
| Hard maximum | 630 s | none | BASELINE CANDIDATE | 480 + 30 + 120 |
| Join-in-progress cut-off | 90 s before regulation end; closed in Last Stand and overtime | platform 30 s | PLACEHOLDER | |
| `KITE_BURN_MULT` | not used (lever: 2×) | none | NEEDS TELEMETRY | S12 |

Capture points and caps (all PLACEHOLDER):

| Counter | Points | Per-match cap feeding rewards |
|---|---|---|
| Capture | 5 | none (max 3 by rule, plus Sudden Death) |
| Capture assist | 2 (≤ 3 per capture) | 6 |
| Steal (left 20 studs) | 2 | 6 |
| Carrier stop | 2 | 10 |
| Stop assist | 1 | 10 |
| Return (≥ 15 studs) | 2 | 8 |
| Interception bonus | +1 | 6 |
| Escort | 1 | 6 |

## 3. Pumpkin Hoard

| Key | Proposed | Contract today | Tag | Evidence / notes |
|---|---|---|---|---|
| `FORMAT` | 4 × 4 | 4 × 4 | BASELINE CANDIDATE | [[HOARD_DESIGN]] §3 |
| Casual start minimum | 8 | `minPlayers = 4` | PLACEHOLDER | |
| `MATCH_DURATION` | 480 s | 480 | BASELINE CANDIDATE + NEEDS TELEMETRY | |
| Score | Hoard count at the bell (pile + own-tagged pumpkins out) | banks only | BASELINE CANDIDATE | Model: deposit scoring makes the early leader win 45–48% (vs 28–29%) |
| `SCORE_TARGET` (early win) | off (Custom option) | 40 | BASELINE CANDIDATE | |
| Opening harvest | 8 (4 centre + 1 per border) | `PUMPKINS_ACTIVE = 6` (trickle) | PLACEHOLDER | |
| `WAVE_INTERVAL` | 45 s | `RESPAWN_TIME = 8` (trickle) | PLACEHOLDER + NEEDS TELEMETRY | Model: trickle inflates supply to about 200 and kills comebacks |
| `WAVE_SIZE` | 4 | none | PLACEHOLDER + NEEDS TELEMETRY | |
| `WAVE_TELEGRAPH` | 5 s | none | PLACEHOLDER | |
| Witching Hour | last 60 s; harvest of 6 (2 centre + 1 per border); no rule changes | none | BASELINE CANDIDATE | Model: dropping the floor in the final minute changed nothing |
| Total supply | 50 | none | PLACEHOLDER | Derived from the schedule |
| `MAX_LOOSE` | 12 | `PUMPKINS_ACTIVE = 6` | PLACEHOLDER | Extra sprouts wait for a slot |
| `NEUTRAL_IDLE_RESEED` | 25 s, then re-sprout (never destroyed) | none | PLACEHOLDER | |
| `OWNER_IDLE_RETURN` | 8 s | none | PLACEHOLDER | |
| `BANK_RADIUS` (maw) | 8 studs | 8 | existing | |
| `SAFE_FLOOR` | 3 | none | BASELINE CANDIDATE + NEEDS TELEMETRY | Model: helps comebacks when players raid the nearest hoard (30.8% vs 22.4%), hurts slightly when they raid the richest (30.4% vs 36.6%). Telemetry on raid targets decides it. |
| `BANK_STEAL_INTERVAL` | 1.0 s per hoard | none | PLACEHOLDER | |
| `STEAL_PER_RAID` | 1 | 1 | existing | |
| `MAX_CARRY` | 1 | 1 | LOCKED PRODUCT RULE (carry system) | |
| Lob-in deposits | on | none | BASELINE CANDIDATE | |
| `RECOVERY_CREDIT_DISTANCE` | 12 studs | none | PLACEHOLDER | |
| Overtime (Sudden Harvest) | ties for first only; max 60 s; 2 centre sprouts | none | BASELINE CANDIDATE | Model: about 20–23% of matches tie for first at the bell |
| Tie-break chain | count, then deposits, then fewest raids against, then shared placement | none | BASELINE CANDIDATE | |
| Hard maximum | 540 s | none | BASELINE CANDIDATE | |
| Join-in-progress cut-off | Witching Hour and overtime | platform 30 s | PLACEHOLDER | |
| Ranked | not eligible | `rankedEligible = false` | BASELINE CANDIDATE | |

Hoard points and caps (all PLACEHOLDER; point values match the existing contract where one exists):

| Counter | Points | Contract today | Per-match cap feeding rewards |
|---|---|---|---|
| Deposit (carried or lob-in) | 1 | `DEPOSIT_PLAYER_SCORE = 1` | 20 |
| Raid completed (stealer) | 2 | `STEAL_PLAYER_SCORE = 2` (credited at the steal today) | 8 |
| Recovery (≥ 12 studs) | 1 | `RECOVERY_PLAYER_SCORE = 1` | 10 |
| Interception bonus | +1 | none | 6 |
| Carrier stop | 1 | none | 10 |
| Escort | 1 | none | 6 |

## 4. Not tuned here (existing, unchanged)

Walk 16, Dash 70 × 0.18 s with 1.2 s cooldown, light and heavy knockback, ragdoll 0.75 s, throw speeds 45–80, charge 0.8 s, heavy-throw charge 0.6, ground damping 4, every attack tunable in `AttackCatalog`. Source: `src/shared/Gameplay/Config.luau`, `src/shared/Modes/KeepThePumpkin.luau`, `src/shared/Catalog/AttackCatalog.luau`.
