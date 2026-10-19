# Analytics audit (2026-10-14)

What the analytics pipeline really does today, so that no doc, dashboard or test plan assumes delivery that does not exist. Source: `src/server/Analytics/AnalyticsService.luau` and `src/shared/Analytics/AnalyticsEvents.luau` on `integration/full-production`.

> 2026-10-15: [ANALYTICS_EVENTS](ANALYTICS_EVENTS.md) maps the closed-playtest funnel onto these events. It adds two events, `roster_completed` and `hub_play_pressed`, and one field, `match_rewards.beginner`. It also adds the Hub-hosted Casual `match_joined`. `tutorial_started` is emitted by `Tutorial/TutorialSessions`.

> 2026-10-19 UPDATE: delivery now exists. See [ANALYTICS_DELIVERY](ANALYTICS_DELIVERY.md). The text below is the 2026-10-14 baseline and is kept for history.

## Delivery: none (2026-10-14 baseline, superseded)

- **(Superseded 2026-10-19)** Validated events are now mapped to Roblox `AnalyticsService` calls and delivered best-effort from published servers; Studio still delivers nothing. Originally: `AnalyticsService` validated each event and kept it in a bounded 500-entry in-memory buffer, and `drain()` has no runtime caller.
- **(Superseded 2026-10-19)** Roblox `AnalyticsService` custom, economy and onboarding calls exist behind the validated sink (`Shared/Analytics/RobloxAnalyticsMap`); there is still no HTTP sink. Delivery is at-most-once and unverified until seen in the Creator Hub event viewer of a published place.
- **Never blocks gameplay:** `emit` is wrapped in `pcall` and never yields.
- **Logging:**
  - Studio prints `[Analytics] <name>` for every recorded event.
  - Since 2026-10-14 the private dev universe does too (`PlatformSystem` → `AnalyticsService.setLogNames`), so a live test can see which events fired in the F9 server log.
  - Only names are printed. Payloads, which contain UserIds, stay in the buffer.
  - This is logging, not delivery (delivery is separate, see ANALYTICS_DELIVERY).

## Contracts vs runtime

36 events are declared. 31 are emitted by runtime code: 21 by name, and 10 through `Analytics/EconomyAnalytics` (from `PostMatch`, `RewardHandlers`, `ProgressHandlers`) and `Match/PlayerSettlement`. No event is emitted without a contract: an undeclared name is rejected with a warning.

| Group | Events | Emitted from |
|---|---|---|
| Onboarding | `tutorial_step`, `tutorial_complete`, `beginner_graduated` | `Systems/TutorialSystem`, `HubHandlers` (`graduation.complete`) |
| Hub and travel | `hub_entered`, `teleport_started`, `teleport_failed`, `match_joined`, `queue_joined`, `queue_left`, `queue_matched`, `custom_created` | `PlatformRuntime`, `TeleportCoordinator`, `MatchHandlers` |
| Match | `loadout_saved`, `loadout_locked`, `match_started`, `match_completed`, `match_abandoned`, `player_match_result`, `match_settlement_routed` | `LoadoutHandlers`, `MatchService` |
| Economy and progression | `match_rewards`, `economy_earned`, `economy_spent`, `level_up`, `mastery_level_up`, `battle_pass_progress`, `reward_claimed`, `reward_denied`, `attack_unlocked`, `challenge_completed`, `purchase_granted` | `EconomyAnalytics` via `PostMatch`, `RewardHandlers`, `ProgressHandlers`; `PurchaseEntitlements` |
| Ranked | `ranked_rating_change`, `rank_changed` | `PlayerSettlement` |
| **Declared, never emitted** | `session_exit`, `reconnect_attempt`, `reconnect_result`, `client_performance` | none |

Seen in Studio tonight, on a Beginner round: `loadout_locked`, `tutorial_step`, `loadout_saved`, `match_started`, `match_completed`, `match_rewards`, `match_settlement_routed`, `player_match_result`.

## Gaps before a closed test needs data

1. **A real sink.** This is a product decision: Roblox `AnalyticsService` (funnel, economy, custom events, with their field limits), an external HTTP endpoint (needs HttpService, a secret and a privacy review), or both. Until then, keep the buffer.
2. **The five unemitted events:**
   - `session_exit`: on PlayerRemoving, with place and seconds.
   - `tutorial_started`: on the first tutorial observation.
   - `reconnect_attempt` and `reconnect_result`: in `MatchAdmission` reconnect.
   - `client_performance`: needs a client → server report with rate limits. It is untrusted by design.
3. **Flush on shutdown**, once a sink exists. `BindToClose` would drain the buffer.
4. **Per-monster telemetry** that the reconciliation asks for (D-07, C-13): XP/hour, Coins/hour and RP contribution by monster. It is derivable from `player_match_result`, which carries the monster, once events are delivered.
