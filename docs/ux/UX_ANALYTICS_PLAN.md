# UX analytics plan

The UX and product telemetry we want once Early Access starts: what to measure, the events that would measure it, and the targets. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md).

**This is a specification only. No analytics code is added here.** Everything under §3 is **proposed** and kept separate from the events that already exist (§2). Building the proposed events is FOLLOW-UP F-15 ([IMPLEMENTATION_HANDOFF](IMPLEMENTATION_HANDOFF.md) §3).

## 1. Principles

| Rule | Status |
|---|---|
| Events are defined once in shared code; gameplay never formats analytics strings. | LOCKED ([PLAYER_DATA_AND_PROGRESSION](../architecture/PLAYER_DATA_AND_PROGRESSION.md) §11) |
| Server-emitted from authoritative data; no personal data beyond the UserId. | LOCKED (`Analytics/AnalyticsEvents` header) |
| `platform` is client-reported and used for breakdowns only. | LOCKED ([PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §11) |
| Prefer **server** emission for anything the server knows (claims, joins, stage completions, choices). | SPEC |
| A **client-reported** UX event is allowed only for presentation facts the server cannot observe (a prompt was shown, a menu opened, a sequence was skipped). It carries `source = "client"`, goes through a strict schema and rate limit, is sampled where noisy, and **never** feeds rewards, eligibility or anything competitive. | SPEC |
| Proposed names use the `ux_` prefix so they never collide with the existing contract. | SPEC |

## 2. Existing events (already in the contract)

On this base, `src/shared/Analytics/AnalyticsEvents.luau`; additions from `cloud/economy-and-balance` are marked *econ* ([[ECONOMY]] §14).

| Event | Fields (summary) | UX questions it already answers |
|---|---|---|
| `tutorial_started` | userId, platform? | FTUE starts |
| `tutorial_step` | userId, step | Stage funnel (counts per stage) |
| `tutorial_complete` | userId, seconds | Tutorial completion and duration |
| `beginner_graduated` | userId, level, matches | Matches to graduation |
| `hub_entered` | userId, graduation, platform? | Hub arrivals, first post-graduation arrival |
| `session_exit` | userId, place, seconds | Session length, where people leave |
| `queue_joined` / `queue_matched` / `queue_left` | queue, waitSeconds, reason | Ranked queue time and cancellations |
| `match_joined` | matchType, joinInProgress, partySize?, platform? | Current Game joins, JIP share, party play |
| `match_started` / `match_completed` | mode, map, players, seconds, completion | Mode/map popularity, match length |
| `player_match_result` | monster, attack, placement, score, possession, participation, ratingDelta? | Monster/attack picks, AFK share |
| `loadout_locked` | monster, attack | Loadout choices |
| `match_abandoned` | matchType, phase | Early leaving (including during results) |
| `reconnect_attempt` / `reconnect_result` | matchType, success, reason? | Reconnect UX success |
| `ranked_rating_change` / `rank_changed` | ratingDelta, rank, placements / old, new | Rank movement |
| `reward_claimed` | key, source | Daily/Playtime/Premium/group/challenge/pass claims |
| `challenge_completed` | challengeId, period | Challenge completion |
| `battle_pass_progress` | seasonId, tier | Pass progress |
| `teleport_started` / `teleport_failed` | purpose, attempts | Travel failures |
| `purchase_granted` | productKind | Purchases |
| `custom_created` | mode, map, maxPlayers | Customs usage |
| `client_performance` | platform, qualityTier, fps, memoryMb? | Device performance |
| *econ* `match_rewards`, `economy_earned`, `economy_spent`, `level_up`, `mastery_level_up`, `attack_unlocked`, `reward_denied` | see [[ECONOMY]] §14 | Level timing, unlock timing, claim refusals |

## 3. Proposed UX events (not implemented)

Emitter: **S** = server, **C** = client presentation fact (sampled where noted).

### 3.1 FTUE and Beginner

| Event | Emitter | Trigger | Fields | Measures |
|---|---|---|---|---|
| `ux_ftue_reveal` | C | Camera reveal ends | userId, skipped, secondsWatched | Is the reveal too long? |
| `ux_ftue_monster_picked` | S | First pick saved | userId, monster, secondsToPick, autoPicked | Pick friction, starting-monster distribution |
| `ux_first_action` | S | First server-observed Move / Jump / Dash / Grab / Throw / Attack | userId, action, secondsSinceControl | Time to first meaningful action |
| `ux_tutorial_prompt` | C | A prompt shows or escalates | userId, stage, level (L0–L4) | Which lessons confuse players (hint repeats) |
| `ux_tutorial_stage_time` | S | A stage completes | userId, stage, secondsInStage | Per-lesson duration (proposed alternative: an optional `seconds` field on `tutorial_step`) |
| `ux_tip_shown` | C | A `TIP-*` displays | userId, tipId, matchIndex | Tip frequency; whether tips fire too often |
| `ux_first_possession` | S | First time a player holds the pumpkin in an official match | userId, matchIndex, secondsIntoLive | Time to understand the objective |
| `ux_beginner_next` | S | `beginner.next` or staying | userId, choice, waitSeconds | Beginner loop friction |

Proposed **optional fields on existing events** (additive, compatible): `session_exit.level`, `session_exit.onboardingPhase` (firstLogin/tutorial/beginner/graduationPending/hub), `session_exit.tutorialStage`; `beginner_graduated.playedSeconds`. These answer "where do new players quit?" without new events.

### 3.2 Graduation and Hub

| Event | Emitter | Trigger | Fields | Measures |
|---|---|---|---|---|
| `ux_graduation_sequence` | C | Sequence ends | userId, variant (full/short), skipped, secondsWatched | Is graduation memorable or skipped? |
| `ux_first_hub_play` | S | First `casual.join` after graduation | userId, secondsSinceArrival | Does the graduation CTA work? |
| `ux_play_pressed` | S | `casual.join` | userId, source (hud/gate/nextUp/postMatch), portalKind, secondsSinceArrival | Current Game conversion, which door players use |
| `ux_menu_opened` | C (20% sample) | A Hub menu section opens | userId, section, source (rail/menu/physical/nextUp/dot) | Menu usage and physical-vs-menu split |
| `ux_next_up` | C | Card shown / tapped / dismissed | userId, cardType, action | Next Up usefulness |

### 3.3 Loadout, Locker, Mastery

| Event | Emitter | Trigger | Fields | Measures |
|---|---|---|---|---|
| `ux_loadout_ready` | S | Ready signal or auto-lock | matchId, userId, secondsToReady, autoLocked, changedMonster | Loadout friction; how often the timer decides |
| `ux_quick_loadout` | S | JIP quick loadout resolves | matchId, userId, changed, seconds | JIP flow friction |
| `ux_locker_preview` | C (20% sample) | Preview of an item | userId, category, itemId, owned | Interest in cosmetics |
| `ux_locked_item_viewed` | C (20% sample) | Focus on a not-owned item ≥ 1 s | userId, itemId, sourceKind | Ownership interest by source (pass, mastery, shop) |
| `ux_cosmetic_equipped` | S | `locker.equip` ok | userId, category, itemId | Equip rate after preview |
| `ux_attack_card_viewed` | C (20% sample) | Focus on a locked attack | userId, attackId, masteryMet, coinsMet | Unlock intent vs. barriers |

### 3.4 Rewards

| Event | Emitter | Trigger | Fields | Measures |
|---|---|---|---|---|
| `ux_playtime_milestone_reached` | S | Credit crosses a milestone | userId, milestoneId | Claim rate vs reached |
| `ux_reward_lost` | S | Day roll / period end / season end with reached-but-unclaimed rewards | userId, source (playtime/challenge/pass), count | Size of the D-11 problem (decides Q-09) |
| `ux_challenge_period_summary` | S | Period roll, for players active in the period | userId, period, assigned, completed, claimed, byClass | Completion and abandonment by difficulty |
| `ux_rewards_opened` | C (20% sample) | Rewards / Challenges / Pass opened | userId, section, hadClaimable | Whether dots pull players in |

### 3.5 Ranked and post-match

| Event | Emitter | Trigger | Fields | Measures |
|---|---|---|---|---|
| `ux_ranked_eligible` | S | Eligibility first turns true | userId, level, casualMatches, daysSinceFirstJoin | Unlock timing |
| `ux_ranked_locked_viewed` | C | Ranked panel opened while locked | userId, failed[] | Aspiration before Level 10 |
| `ux_post_match_choice` | S | Choice at `postMatch` or auto-return | matchId, userId, matchType, choice (playAgain/hub/lobby/auto), secondsToChoose | Play Again rate, requeue |
| `ux_results_skipped` | C | Local skip in results | userId, step, mode (full/compact) | Results pacing |

### 3.6 Errors and accessibility

| Event | Emitter | Trigger | Fields | Measures |
|---|---|---|---|---|
| `ux_error_shown` | C | Any `ERR-*` presentation | userId, errId, code, screen | Which failures players actually hit |
| `ux_settings_changed` | S | Settings saved | userId, key, bucket (on/off, low/mid/high) | Accessibility adoption (Reduced Motion, Flash, UI Scale, button size) |

## 4. KPIs and targets (TELEMETRY)

| Area | KPI | Built from | Starting target |
|---|---|---|---|
| FTUE | Control → first move (median) | `ux_first_action` | ≤ 5 s |
| FTUE | Control → first grab (median) | `ux_first_action` | ≤ 60 s |
| FTUE | Yard completion | `tutorial_step` (practice) / `tutorial_started` | ≥ 90% |
| FTUE | Yard duration (median / P90) | `tutorial_complete.seconds` | ≤ 150 s / ≤ 300 s |
| FTUE | Lessons reaching hint L2 | `ux_tutorial_prompt` | ≤ 25% per lesson |
| FTUE | First match completed | `player_match_result` (matchIndex 1) / `tutorial_complete` | ≥ 85% |
| FTUE | Time to understand the objective | `ux_first_possession` in match 1 | median ≤ 90 s into Live |
| Beginner | Matches to Level 5 (median, P90) | `beginner_graduated.matches` | BASELINE estimate 12 (10–14); playtest range 8–16 |
| Beginner | Minutes to Level 5 | `beginner_graduated.playedSeconds` (proposed) | BASELINE estimate 56 (47–69); range 40–80 |
| Beginner | Graduation completion | `beginner_graduated` / players reaching Level 5 | ≥ 98% (the sequence must never strand anyone) |
| Beginner | Early quit points | `session_exit` with level/phase | Watch the Level 1→2 and 3→4 drops |
| Hub | Current Game conversion | `ux_play_pressed` within 60 s of `hub_entered` | ≥ 70% of Hub visits |
| Hub | Time before queueing (median) | `hub_entered` → `ux_play_pressed`/`queue_joined` | ≤ 45 s |
| Rewards | Daily claim rate | `reward_claimed(daily)` / daily actives | Tracked (no target: it's optional) |
| Rewards | Playtime reached-but-lost share | `ux_reward_lost(playtime)` / `ux_playtime_milestone_reached` | ≤ 5%; above → decide Q-09 |
| Challenges | Completion by class | `ux_challenge_period_summary` | Compare with the simulation (casual ~80/45/10%, regular ~90/87/45%, [[BALANCE_REPORT]]) |
| Locker | Preview → equip | `ux_locker_preview` → `ux_cosmetic_equipped` | Tracked |
| Ranked | Unlock → first queue in 7 days | `ux_ranked_eligible` → `queue_joined(ranked)` | ≥ 50% |
| Ranked | Queue cancel rate | `queue_left` (reason cancel) / `queue_joined` | ≤ 20% |
| Ranked | Play Again rate | `ux_post_match_choice` (Ranked, playAgain) | Tracked |
| Post-match | Casual Play Again rate | `ux_post_match_choice` (Casual) | Tracked; low → results too long or Play Again path broken |
| Post-match | Results skip rate | `ux_results_skipped` | High → compact mode sooner |

## 5. Implementation notes (for F-15)

- **Intake:** client presentation facts need one gateway intent (e.g. `ux.event` with a strict per-event schema and its own rate-limit policy). Server facts are emitted where the server already handles the intent. The existing single analytics sink (`Server/Analytics/AnalyticsService`) receives both.
- **Forwarding (FUTURE):** Roblox's built-in analytics (`AnalyticsService` funnel and custom events, e.g. an onboarding funnel step event) could mirror the FTUE funnel; confirm method names and limits in Studio before planning on them.
- **Volume:** server events are per action; sampled client events cap at roughly a few dozen per session. FTUE client events are not sampled (small population, high value).
- **Privacy:** UserId only; no chat, names or free text (the report note never enters analytics).
