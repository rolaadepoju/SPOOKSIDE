# Analytics delivery to Roblox (2026-10-19)

Validated server events are delivered to Roblox's own analytics (Creator Hub > Analytics) through the engine `AnalyticsService`. Code: `src/shared/Analytics/RobloxAnalyticsMap.luau` (pure mapping), `src/server/Analytics/AnalyticsService.luau` (queue, budget, engine calls). Tests: `tests/RobloxAnalyticsMap.spec.luau`.

**Delivery is best-effort and at-most-once. Nothing is retried, deduplicated or guaranteed.** Events are lost when the queue is full, the player left before the event was sent, the engine call errors, the server shuts down faster than the flush, or Roblox rate-limits. Treat the dashboards as a sample of behaviour, not an audit log.

## Pipeline

1. `AnalyticsService.emit(name, payload)` validates against `AnalyticsEvents`. Invalid events are rejected (`rejected_invalid`).
2. `RobloxAnalyticsMap.map` turns the event into at most one descriptor. No descriptor means not delivered (`unmapped`, or `dropped_no_player` when the event has no `userId`).
3. The descriptor goes on a bounded queue (1000). A full queue drops the new event (`dropped_queue_full`).
4. One background loop drains the queue with a token bucket: at most 50% of Roblox's global limit (`120 + 20 x CCU` requests per minute), floor 30 per minute. Each engine call is in `pcall` (`failed` on error). A player who has left is dropped (`dropped_no_player`), because the engine call needs the `Player`.
5. `BindToClose` flushes up to 100 queued events within 3 seconds.
6. Studio never delivers (Roblox accepts these events only from published games); it counts `studio_skipped` and still logs event names.

`emit` never yields or throws.

## Verified API and limits

Checked 2026-10-19 against the Creator docs: [AnalyticsService](https://create.roblox.com/docs/reference/engine/classes/AnalyticsService), [event types and limits](https://create.roblox.com/docs/production/analytics/event-types), [custom events](https://create.roblox.com/docs/production/analytics/custom-events), [custom fields](https://create.roblox.com/docs/production/analytics/custom-fields), [economy events](https://create.roblox.com/docs/production/analytics/economy-events), [funnel events](https://create.roblox.com/docs/production/analytics/funnel-events).

- `LogCustomEvent(player, eventName, value = 1, customFields)`
- `LogEconomyEvent(player, flowType: Enum.AnalyticsEconomyFlowType, currencyType, amount, endingBalance, transactionType, itemSku, customFields)`
- `LogFunnelStepEvent(player, funnelName, funnelSessionId, step = 1, stepName, customFields)`
- `LogOnboardingFunnelStepEvent(player, step, stepName, customFields)`
- Custom field keys are `Enum.AnalyticsCustomFieldKeys.CustomField01..03` (use `.Name`); values must be strings; any other key is ignored.
- Limits: 3 custom fields per event; 8,000 combined field values then "Other"; 10 economy currencies; 20 economy transaction types then "Other"; 100 economy SKUs then "Other"; 10 funnels; 100 steps per funnel; 100 custom event names; global rate `120 + 20 x CCU` per minute.
- Server only, published games only. Amounts are positive (sinks included).
- Not documented by Roblox: name, field and SKU length. The project caps names and field values at 40 characters (`MAX_NAME_LENGTH`, `MAX_FIELD_LENGTH`) and restricts them to `[A-Za-z0-9_-.:]`.
- The API reference page states no limits itself and does not say the methods are server-only; the server-only and published-only statements come from the custom and economy event pages.

## Fields

- CustomField01 and CustomField02: event-specific, low-cardinality (see table).
- CustomField03 on every event: `Env - PRODUCTION`, `Env - DEV` or `Env - UNKNOWN`, from `ReplicatedStorage` attribute `SS_Environment`, which `PlatformSystem` sets from `game.GameId` (private dev universe vs production universe). Filter the dashboards on it. Private-dev traffic must never be read as production.
- Never in a field: UserId, match id, chat, free text, display names, secrets. The `Player` argument is the user association.

## Mapping

| Internal event | Roblox call | Notes |
|---|---|---|
| `tutorial_step` with `firstKnock:<STAGE>` | `LogOnboardingFunnelStepEvent` | Steps 1-13: ARRIVAL, KNOCK, DASH, GRAB, THROW_QUICK, THROW_HEAVY, LIT_FUSE, MONSTER_CHOICE, MONSTER_ATTACK, FINAL_TEST, REWARD, GATE_OPEN, COMPLETE |
| `tutorial_complete` | `LogOnboardingFunnelStepEvent` | Step 14 `TUTORIAL_COMPLETE` |
| `economy_earned` (coins > 0) | `LogEconomyEvent` Source, `Coins` | SKU = reward source. transactionType: match, challenge, mastery, unlock, milestone, battlePass, rankedSeason, group, premium, code, creator, event, anniversary = Gameplay; dailyReward, playtime = TimedReward; tutorial = Onboarding; purchase = IAP; shop = Shop |
| `store_purchase` | `LogEconomyEvent` Sink, `Coins` | Shop. SKU = `<kind>:<catalog id>` |
| `economy_spent` | `LogEconomyEvent` Sink, `Coins` | Shop. SKU = `<sink>:<item id>` (currently attack unlocks) |
| Custom allowlist (below) | `LogCustomEvent` | Event name = internal name; value 1 unless noted |
| `match_started`, `match_completed`, `teleport_started` | none | No player to associate; per-player events cover them |
| `match_settlement_routed` | none | Operational relay health, free-text detail; stays in server logs |

Custom allowlist (field1, field2, value): `tutorial_started` (platform), legacy `tutorial_step` (step id), `beginner_graduated` (level), `session_exit` (place; value seconds), `queue_joined` (queue), `queue_matched` (queue; value wait seconds), `queue_left` (queue, reason; value wait seconds), `match_joined` (matchType, mode), `match_abandoned` (matchType, phase), `player_match_result` (monster, participation), `match_rewards` (matchType, participation; value xp), `reconnect_attempt` (matchType), `reconnect_result` (success, reason), `loadout_saved` and `loadout_locked` (monster, attack), `monster_unlocked` (monster, source), `roster_completed`, `store_mastery_claimed` (monster), `ranked_rating_change` (rank), `rank_changed` (new rank), `reward_claimed` (source), `reward_denied` (source, reason), `challenge_completed` (period, challenge id), `battle_pass_progress` (season; value tier), `hub_entered` (graduation, platform), `hub_play_pressed` (outcome, ok), `teleport_failed` (purpose), `purchase_granted` (product kind), `custom_created` (mode, map), `level_up` (value new level), `mastery_level_up` (monster; value new level), `attack_unlocked` (monster, attack id), `client_performance` (platform, quality tier; value fps).

That is 33 custom names plus the economy and onboarding events, inside the 100-name cap.

## Counters

`AnalyticsService.stats()` returns `delivered`, `dropped_queue_full`, `dropped_no_player`, `unmapped`, `failed`, `rejected_invalid`, `studio_skipped` and `queued`. `delivered` means the engine call did not error; it does not prove Roblox accepted or kept the event. Print `stats()` from the server console of a published test server to sanity-check.

## Known limitations

- **`endingBalance` is 0 unless the emitter supplies it.** Roblox's average-wallet chart will be wrong until `store_purchase`, `economy_spent` and `economy_earned` carry the optional `balance` (Coins after the transaction; the contracts accept it now). Source and sink totals are unaffected.
- **No store funnel yet.** There are no visit, preview or prompt events, so only the final purchase is observable (`store_purchase` economy Sink, `purchase_granted`). A visit, preview, prompt, granted funnel needs client impression events, which would need a rate-limited client-to-server report remote; this was not built.
- **Mode and map per player.** `match_joined` accepts an optional `mode`; until the emitter sets it, mode shows as `none`. Map is only on `custom_created`. `match_started` and `match_completed` carry mode and map but have no player, so they are not delivered.
- **Match settlement relay failures** are not delivered; use the server log.
- The `Players` lookup means events for a player who already left are dropped.
- Charts take about 24 hours; the View Events tool is faster.

## Verifying in the Creator Hub

Only a published place can confirm delivery. Studio and the headless specs cannot.

1. Publish a test build (needs the owner; see the release rules). Join the private dev experience (universe 10770745836) and play: finish a First Knock step, a match, a store purchase.
2. Creator Hub > Analytics: open Funnel (Onboarding), Economy (Coins sources and sinks) and Custom events, then use **View Events** on each page.
3. Filter or break down by custom field 3 and confirm the events say `Env - DEV`. Do the same for production after release, expecting `Env - PRODUCTION`.
4. Compare to the server `stats()` output: `delivered` should roughly match, within the limitations above.
5. If nothing appears: confirm the server is published (not Studio), `SS_Environment` is set, `failed` is 0, and the daily limits above were not hit.

## Delivery observed (2026-10-21)

Creator Hub > Analytics > View Events, read-only, owner's test account:

| Universe | Type | Seen |
|---|---|---|
| Production 10771775715 | Custom | `hub_entered` and `gamepass_owned` (one per pass the account owns) at 02:46 and 06:20 UTC, `custom_field_3 = Env - PRODUCTION` |
| Production | Economy, Funnel | none: that account earned or spent no Coins and is past onboarding in the window, so none were expected |
| DEV 10770745836 | Economy | the three Monster Trunk opens as Sinks of 350 Coins (transaction Shop, SKU `crate:<revealed item>`), the daily reward and Midnight Mail Coin tiers as Sources, `ending_balance` filled (1,150 after the last pass tier, matching the Player) |

Not yet seen: an onboarding funnel step from a fresh account, and a production Coin event. The aggregate charts were still empty for production (they lag about a day).

## Weekly review checklist

Do not draw conclusions from a tiny or private sample. Dozens of testers, one cohort, or a single day can show nothing but noise; wait for enough distinct players per comparison, and never compare dev traffic with production.

- First-session drop-off: the onboarding funnel, step by step, from ARRIVAL to TUTORIAL_COMPLETE.
- Replay and return: `queue_joined` and `match_joined` per player across days, `session_exit` seconds.
- Mode and map: `match_joined` by matchType and mode, `custom_created` by mode and map.
- Monster participation: `player_match_result` by monster and participation (active, passive, absent), `loadout_saved` by monster.
- Coins in and out: the Coins economy dashboard, sources against sinks (balance chart only once `balance` is supplied).
- Preview to purchase: not measurable yet (no preview events); track `store_purchase` volume by SKU.
- Purchase to equip: `store_purchase` against later `loadout_saved` and cosmetic equips for the same SKU (equips are not a separate event yet).
- Pass pace: `battle_pass_progress` by tier over the season.
- Unpopular content: monsters, maps, modes and SKUs with a low share after enough exposure.
- Device failures: `client_performance` by platform and qualityTier, `teleport_failed`, `reconnect_result` failures, and the `failed` counter.
