# Content analytics plan

What Early Access should measure about content and Coins, the signals that mean something is wrong, and how the data feeds back into the plan. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Existing event contract: `src/shared/Analytics/AnalyticsEvents.luau`; the economy events (`economy_earned`, `economy_spent`, `attack_unlocked`…) arrive with the economy integration ([[ECONOMY]] §14, [[PLATFORM_AND_META_SERVICES]] §11).

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED. Every threshold here is PLACEHOLDER: a starting tripwire, tuned after the first weeks. Nothing is implemented in this lane.

## 1. Principles

- Measure from **authoritative server data** (grants, spends, equips the server accepted), never client claims.
- **Reuse existing events** first: `economy_earned`, `economy_spent`, `reward_claimed`, `mastery_level_up`, `attack_unlocked`, `battle_pass_progress`, `rank_changed`, `match_rewards`, all tagged with `EconomyConfig.VERSION`.
- UserId only, aggregated for analysis. No personal data.
- **Never use telemetry to personalise prices or target offers** at individual players or "big spenders". Prices are the same for everyone; this audience is 9–15.
- Every cosmetic carries a `releaseTag` so a drop can be analysed as a unit ([[COSMETIC_SYSTEM_PLAN]] §11).

## 2. Proposed additional events (future contract, documented only)

| Event | When | Key fields |
|---|---|---|
| `shop_viewed` | Shop or a category opened | category, featured shelf id |
| `cosmetic_previewed` | An item's preview opened for at least a moment | item id, category, source, price band, can afford (bool), owned (bool) |
| `cosmetic_purchased` | Coin purchase committed (or `economy_spent` with these fields) | item id, category, price, balance before, `releaseTag` |
| `cosmetic_refunded` | 24-hour undo used | item id |
| `cosmetic_equipped` | Server accepted an equip | item id, slot, monster |
| `cosmetic_used_in_match` | Once per match per equipped slot (from the frozen result's loadout) | item ids by slot |
| `wishlist_changed` (post-EA) | Wishlist add or remove | item id |
| `reward_content_pending` | A Mastery or event reward shown as "Arrives in update" | reward key |

## 3. Metrics

| Metric | Definition | Source |
|---|---|---|
| Coin earn rate | Coins per hour of active official play, per cohort | `economy_earned`, session data |
| Coin spend rate | Coins spent per week, split attacks vs cosmetics | `economy_spent` |
| Balances by cohort | P50 / P75 / P90 wallet at day 7, 14, 28, 56 | profile snapshots |
| Unspent balance vs earning | Balance ÷ the player's own weekly earning ("weeks of savings") | derived |
| Purchase conversion by item | Buyers ÷ players who previewed it while able to afford it | preview + purchase |
| Preview-to-purchase | Same, per category and price band | preview + purchase |
| Time to first cosmetic purchase | Days from first session | purchase |
| Skin equip rate | Share of matches played in a non-default skin, per monster | `cosmetic_used_in_match` |
| Cosmetic diversity | Share of the top item in each slot; share of players still fully default at day 30 | `cosmetic_used_in_match` |
| Mastery reward claim | Days from reaching a level to claiming its reward; share of reached levels whose content is still pending | `mastery_level_up`, `reward_claimed`, `reward_content_pending` |
| Pass reward claim | Tier reached vs claimed per track; Free headline reach (tiers 12, 16, 30) | `battle_pass_progress`, `reward_claimed` |
| Ranked reward equip | Share of eligible players equipping the season pumpkin, frame, title, Nightmare eyelight | equip events |
| Attack unlock vs cosmetic spend | Among players eligible for an attack for 14+ days: bought cosmetics but not the attack | `attack_unlocked`, purchases |
| Catalog saturation | Share of the Coin catalog a player owns (for their monsters and account-wide) | inventory snapshots |
| Refunds | Undo rate per item | `cosmetic_refunded` |
| Cosmetic fairness | Win rate and placement by equipped skin / pumpkin skin / eyelight, controlled for MMR | `player_match_result` + loadout |

**Cohorts** come from behaviour, not labels: hours per week (casual < 2 h, regular 3–6 h, engaged 7–12 h, grinder > 20 h: PLACEHOLDER cut points matching the simulation archetypes), monster spread (one monster > 80% of matches = main), Ranked share, Premium, founder, platform.

## 4. Signals and thresholds (PLACEHOLDER)

| Signal | Tripwire | Likely meaning | First response |
|---|---|---|---|
| **Too few sinks** | ≥ 25% of regulars hold ≥ 2 weeks of their own earning *and* own ≥ 70% of the Coin catalog relevant to them | They have nothing left to want | Move the next drop's account-wide Medium items forward; add Finishes for popular skins |
| **Prices too high** | ≥ 60% of an item's previews come from players who can't afford it, *and* players who later can afford it convert at ≥ 30% | Desire is there, wallets aren't | Lower that item toward the bottom of its band (economy lane) |
| **Content not desirable** | Affordable preview-to-purchase < 5% over 14 days, or < 40% of buyers still equip it a week later | The item misses | Stop making that kind; never discount to clear it |
| **Grinders saturated** | The grinder cohort owns ≥ 85% of the Coin catalog with a balance above one season drop's value | Expected (CONTENT_ECONOMY_SCENARIOS §8) | Watch only; prestige item each season; gifting later. Not a reason for taxes |
| **Casuals can't participate** | < 40% of casuals buy any cosmetic by day 21, or < 50% reach Free tier 12 by season end | Prices or pacing exclude them | More Low items; check the catch-up Route ([[BATTLE_PASS_CONTENT_PLAN]] §7) |
| **Attack vs cosmetic tension** | ≥ 50% of attack-eligible players (14+ days) bought cosmetics but not the attack | Attacks under-valued or not understood | Check Attack Select clarity and trials before touching prices |
| **Mastery content behind** | Any level shows "Arrives in update" to ≥ 10% of players who reached it, after week 4 | Production behind the curve | Reprioritise the backlog (Mastery before shop) |
| **Default fatigue** | ≥ 80% of matches still in default skins at day 30 | Skins not desirable or not affordable | Compare with preview data before acting |
| **Single-item dominance** | One item ≥ 40% of equips in its slot | Too good, too cheap, or no alternatives | More options in that slot; check readability |
| **Readability problem** | Player reports tagged "can't see / confusing" mention an item, or QA repro | A cosmetic hurts reads | Pull it behind its feature flag; fix or retire |
| **Cosmetic advantage** | Any cosmetic correlates with a significant win-rate or placement change after controlling for MMR | A hidden gameplay effect (e.g. harder to see) | Investigate immediately; disable by flag until cleared |
| **Nightmare dogpiling** | Nightmare players who equip the eyelight place noticeably worse than those who don't | Visible rank invites targeting | Make it profile/results-only ([[RANKED_REWARD_PLAN]] §3) |

## 5. Review cadence (BASELINE CANDIDATE)

- **Weekly during EA:** balances by cohort, purchases by item, Mastery claims vs pending content, the tripwires above.
- **Seven days after every drop:** that `releaseTag`'s previews, conversion, equips, refunds.
- **End of each season:** pass reach by cohort, Ranked equip rates, season balances vs the scenario model; update `tools/content-economy/inputs/scenarios.json` (want and appeal) and effort numbers, rerun `--write`, and record the changes in [[CONTENT_DECISION_LOG]].

## 6. What telemetry should settle first

1. Want and appeal per category (replaces the model's guesses).
2. Real producer-days of the calibration items ([[ASSET_PRODUCTION_BACKLOG]] §7).
3. Whether one-monster mains really spend on account-wide items.
4. Pass pace by cohort against the simulation (regular finishing about day 47, casual about tier 18).
5. The real Mastery pace of mains (the model says Mastery 10 around day 27).
