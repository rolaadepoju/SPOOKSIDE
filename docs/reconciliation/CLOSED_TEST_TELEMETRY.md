# Closed test telemetry

The smallest telemetry package that makes the private closed test (CT-1) worth running: what to measure, which events measure it, and which decision each metric settles. Specification only; nothing is implemented here. Existing contracts: `src/shared/Analytics/AnalyticsEvents.luau`, [UX_ANALYTICS_PLAN](../ux/UX_ANALYTICS_PLAN.md), [ECONOMY](../architecture/ECONOMY.md) §14, [CONTENT_ANALYTICS_PLAN](../content/CONTENT_ANALYTICS_PLAN.md). Back to [CANONICAL_STATE](CANONICAL_STATE.md).

## 1. The gap to close first

- **No event leaves the server.** `Server/Analytics/AnalyticsService` validates events against the contracts, keeps a 500-entry in-memory buffer and prints in Studio; `drain()` has no caller (`AnalyticsService.luau:19-57`). Roblox's built-in analytics is not used anywhere in the repo (C-24).
- **Seven contract events are defined but never emitted:** `tutorial_started`, `tutorial_step`, `tutorial_complete`, `session_exit`, `reconnect_attempt`, `reconnect_result`, `client_performance`. The FTUE, drop-off and device questions depend on exactly these.

**Destination (DECISION, recommendation):** forward the already-validated contract events from the one server sink to **Roblox's built-in experience analytics** (its custom, funnel and economy event types), so CT-1 needs no external service, no HTTP endpoint and no extra personal data. Before building, confirm the current `AnalyticsService` method names, parameters, rate limits and dashboard latency in the Roblox creator documentation and in Studio; do not plan against remembered names. If a needed breakdown is not available there, add a second destination later; CT-1 does not wait for it.

## 2. Rules

- Server-emitted from authoritative data; UserId only; no names, chat or free text.
- A client-reported event is allowed only for a presentation fact the server cannot see (a prompt escalated, a sequence skipped), through a strict schema and rate limit, and it never feeds rewards, eligibility or anything competitive.
- Every event carries `econVersion` (`EconomyConfig.VERSION`), the place role and an environment tag (`studio`, `devTest`), so internal Studio sessions never pollute CT-1 data.
- Volume: server events per action; client events sampled where noisy; FTUE events never sampled (small population, high value).

## 3. The package

### 3.1 FTUE

| Metric | Built from | Status | Starting target (TELEMETRY) |
|---|---|---|---|
| Time to first action (move, jump, dash, grab, throw, attack) | `ux_first_action` (S) `{ action, secondsSinceControl }` | New | Median move ≤ 5 s, grab ≤ 60 s |
| Stage funnel and time per stage | `tutorial_started`, `tutorial_step` + optional `seconds`, `tutorial_complete` | **Defined, wire it** (needs the tutorial hooks) | Yard median ≤ 2:30, P90 ≤ 5:00 |
| Lesson retries and confusion | `ux_tutorial_prompt` (C) `{ stage, level L0–L4 }`; attack fallback used `{ monster, fallback = true }` on `tutorial_step` for `attack` | New | ≤ 25% of players reach L2 on any lesson |
| First match completion | `player_match_result` with `matchIndex` (new optional field: the player's nth official match) | Field new | ≥ 85% of tutorial completers finish match 1 |
| Drop-off point | `session_exit` + optional `level`, `onboardingPhase` (firstLogin / tutorial / beginner / graduationPending / hub), `tutorialStage` | **Defined, wire it** + fields new | Watch where the curve breaks |

### 3.2 Beginner

| Metric | Built from | Status |
|---|---|---|
| Matches and minutes to Level 5 | `beginner_graduated` `{ level, matches }` + optional `playedSeconds` | Exists (emitted on `graduation.complete`) + field new |
| Wait between Beginner matches, lone-player waits | `ux_beginner_next` (S) `{ choice, waitSeconds, alone }` | New (settles C-37 and D-04) |
| Quit point by level | `session_exit` fields above | as 3.1 |
| Graduation completion | `beginner_graduated` ÷ players who reached Level 5 (from `level_up`) | Exists |
| Graduation sequence | `ux_graduation_sequence` (C) `{ variant, skipped, secondsWatched }` | New, P1 |

Starting targets: Level 5 in 8–16 matches and 40–80 minutes (BASELINE CANDIDATE estimate 12 / 56); graduation completion ≥ 98%.

### 3.3 Match

| Metric | Built from | Status |
|---|---|---|
| Objective participation | `player_match_result` `{ participation, possession, grabs, steals, forcedDrops, … , monster }` | Exists |
| Engagement and AFK share | `match_rewards` `{ engagement, timeFactor, participation }` | Exists |
| Quit and reconnect | `match_abandoned` `{ matchType, phase }`; `reconnect_attempt`, `reconnect_result` | Abandon exists; **reconnect defined, wire it** |
| Join-in-progress effect | `match_joined` `{ joinInProgress, partySize }` + optional `liveRemainingSeconds`; joiners' `player_match_result.participation` | Exists + field new (settles C-59: how many joiners end `absent`) |
| Monster balance and Werewolf bias | `loadout_locked`; `player_match_result` by monster (placement, possession, steals, forced drops) | Exists (settles C-13 / D-07 with data) |
| Match length and completion | `match_completed` `{ seconds, completion }` | Exists |
| Settlement health | `match_settlement_routed`; Rewards hold engaged (new boolean on `match_completed`) | Exists + field new |

### 3.4 Economy

| Metric | Built from | Status |
|---|---|---|
| Coin earn by source | `economy_earned` `{ source, amount }` | Exists |
| Coin balance over time | New optional `coins` on `session_exit` (balance at exit) | Field new (the only way to see accumulation with no sink) |
| Spend | `economy_spent`, `attack_unlocked` | Exist; expected zero in CT-1 (no sink) |
| Progression speed | `level_up` `{ level, matches?, playedSeconds? }`, `mastery_level_up` by monster | Exist (+ optional fields) |
| Claims and refusals | `reward_claimed`, `reward_denied` | Exist |
| Rewards lost at rollover | `ux_reward_lost` (S) `{ source, count }` | New, only if "earned is owned" does **not** ship |
| Play patterns for the balance simulator | Sessions per day, matches per session, days per week: derived from `session_exit` and `match_completed` | Derived (input to experiment E-1, [CANONICAL_STATE](CANONICAL_STATE.md) §14a) |

### 3.5 Hub

| Metric | Built from | Status |
|---|---|---|
| Time to PLAY | `hub_entered` → `ux_play_pressed` (S) `{ source (hud / gate / nextUp / postMatch / autoJoin), portalKind, secondsSinceArrival }` | `hub_entered` exists; `ux_play_pressed` new |
| Current Game conversion | Share of Hub visits with `ux_play_pressed` within 60 s | Derived |
| Play again rate | `ux_post_match_choice` (S) `{ matchType, choice, secondsToChoose }` | New |
| First Hub play after graduation | `ux_play_pressed` with `firstAfterGraduation` | Derived from the above |

Starting targets: returning players PLAY within a median 45 s of arrival; first post-graduation arrival within 30 s; ≥ 70% Current Game conversion.

### 3.6 Technical

| Metric | Built from | Status |
|---|---|---|
| Device performance | `client_performance` `{ platform, fps, memoryMb?, place }` sampled once a minute during matches and once in the Hub | **Defined, wire it** (client-reported, breakdown only) |
| Travel failures | `teleport_started`, `teleport_failed` `{ purpose, attempts }` | Exist |
| Errors players actually see | `ux_error_shown` (C) `{ errId, code, screen }` | New, P1 |
| Settings adoption | `ux_settings_changed` (S) `{ key, bucket }` | New, P1 (accessibility usage) |

## 4. What each metric decides

| Decision or open item | Metric |
|---|---|
| Q-01 graduation pace | Matches and minutes to Level 5; quit points by level |
| D-04 lone-player fallback | `ux_beginner_next.alone`, wait seconds |
| C-37 Beginner pacing assumptions | Wait between Beginner matches |
| C-59 join-in-progress cut-off | Joiners ending `absent`; `liveRemainingSeconds` at join |
| C-13 / D-07 forced-drop bias | Per-monster forced drops, placement, possession |
| §14a experiment E-1 | Real play patterns; Coin earn by source; balance at exit |
| Q-09 rollover policy | `ux_reward_lost` (only if the policy is not shipped) |
| FTUE lesson design | Per-stage time, L2+ escalation, attack fallback use by monster |
| Hub layout | Time to PLAY and its source (gate vs HUD) |
| Quality tiers (C-45) | `client_performance` by device |

## 5. Not in the package

Ranked, Battle Pass, Shop, cosmetics, Customs, team modes, Premium and group metrics (no such systems in CT-1); per-frame or positional traces; anything that would need personal data beyond the UserId.

## 6. Acceptance

- Every event in §3 marked Exists or "wire it" arrives at the destination from a dev-experience session, with the environment tag, within the destination's documented latency.
- The new events and fields pass the shared contract validation with headless specs; a malformed client event is refused and counted, never forwarded.
- A Studio session produces no events tagged `devTest`.
- A short CT-1 dashboard (or saved queries) exists for §3.1–§3.5 before the first tester joins.
