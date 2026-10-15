# Economy

Currencies, reward sources, sinks, Mastery, attacks, Battle Pass, challenges, anti-farm policy, live tuning and the balance tooling. Back to [[00_HOME]]. Product rules: [[PRODUCT_BLUEPRINT]] §6, §10–11. Data and ledger: [[PLAYER_DATA_AND_PROGRESSION]]. Claims: [[PLATFORM_AND_META_SERVICES]] §8. Simulated results: [BALANCE_REPORT](../balance/BALANCE_REPORT.md).

Tags: **LOCKED** (product rule, change needs a [[DECISION_LOG]] entry) / **BASELINE CANDIDATE** (chosen from the simulations, the playtest starting point) / **TUNABLE** / **PLACEHOLDER** / **EXPERIMENTAL** / **UNRESOLVED**. No number here is "proven balanced": synthetic players prepare playtests, real players decide.

## 1. Philosophy (LOCKED)

- No pay-to-win. Attacks are sidegrades, starters stay viable, no Robux-only or Premium-only attack, no Premium RP multiplier or Ranked advantage, no stat or cooldown from anything paid.
- Custom games grant no official progression of any kind.
- Level 5 graduates from Beginner; Level 10 is the Ranked target.
- Playing genuinely is what pays: participation, then placement, then objective. Presence, token actions, private games and replays pay nothing extra.
- Every grant is idempotent with provenance (one ledger key per real-world event).
- The server decides every amount; clients name what they want, never what it is worth.

## 2. Where the numbers live

One production economy, split by domain in `src/shared/Economy/`. Each module is a frozen data table plus a `STATUS` map giving every value a tag; `EconomyConfig` lists the domains, validates cross-domain invariants and names the revision (`VERSION`, carried by every economy analytics event; bump it whenever earning or spending rates change). Current: `econ-3-baseline-candidate` (2026-10-15: the First Knock welcome XP drops to 100, §9.4, and `RosterUnlockConfig` records that the launch roster unlocks by level at no cost, §9.5). Before: `econ-2-baseline-candidate` (2026-10-14, adds the First Knock welcome reward).

| Module | Holds | Read by |
|---|---|---|
| `AccountProgression` | level curve (table for 1–9, formula after), LOCKED 5/10 | `Profile/Progression`, `Match/Eligibility`, Routing, LiveConfig |
| `MatchRewardConfig` | match XP/Coins formula | `Match/MatchRewards` |
| `MasteryConfig` | Mastery curve, match share, reward plan | `Meta/MonsterMastery`, `Match/MatchRewards` |
| `AttackEconomy` | attack price bands, Mastery floor, trial length | `Meta/AttackUnlocks` |
| `PassConfig` | tiers, XP per tier, Pass XP sources, Free-track Coins | `Seasons/PassBuilder`, `Match/MatchRewards`, `Challenges/ChallengeService` |
| `ChallengeConfig` | difficulty classes and their rewards | `Challenges/ChallengeCatalog` |
| `MetaRewardConfig` | Daily sequence, Playtime milestones, Premium, group, claim ceilings | `Meta/DailyRewards`, `Meta/PlaytimeRewards`, `Entitlements/*` |
| `CosmeticPricing` | Coin price bands per cosmetic kind, price ceiling | `Meta/CoinSpend`, content planning |
| `TutorialRewardConfig` | the one-time First Knock welcome reward (§9.4) | `Tutorial/TutorialSessions` → `Onboarding.completeAndReward` |

Ranked RP math stays in `src/shared/Ranked/` ([[RANKED_SYSTEM]]); it is analysed by the same tooling but is not an "economy" value.

## 3. Currencies

| Currency | Earned from | Spent on | Notes |
|---|---|---|---|
| **Coins** | official matches, Daily, Playtime, challenges, Free-track pass tiers, Premium (modest), group (once), the First Knock welcome (once), milestones, events | attack unlocks (with Mastery), cosmetics | Never bought with Robux while that question is UNRESOLVED ([[PRODUCT_BLUEPRINT]] §11); the Premium pass track therefore pays no Coins. |
| **Account XP** | official matches, Daily, challenges, the First Knock welcome (once) | nothing (levels) | Level 5 graduation, Level 10 Ranked (LOCKED). |
| **Mastery XP** (per monster) | official matches as that monster (share of match XP) | nothing (cumulative, never spent) | Gates attack bands; rewards attachment, never stats. |
| **Battle Pass XP** (per season) | official matches (share of match XP), challenge claims | nothing (tiers) | Premium ownership never changes the rate. |
| **RP** | Ranked only | nothing | Separate system, [[RANKED_SYSTEM]]. |

## 4. Account progression (BASELINE CANDIDATE)

XP to the next level: 300, 375, 450, 525 (Beginner, Levels 1–4), then 700, 800, 900, 1,000, 1,100 (to Level 10), then 475 + 75 × (L − 1) capped at 2,500. Total to Level 5: 1,650 XP; to Level 10: 6,150.

PLAYTEST TARGETS (simulated medians in the report): a new player graduates in **8–16 matches / 40–80 minutes** (enough to meet movement, Dash, Grab/Throw, the Monster Attack, possession, Lit Fuse and a few monsters without a grind); a regular player reaches Level 10 in **40–60 matches**, a casual one within **~5 weeks**. Ranked also needs the tutorial and 10 official Casual matches (LiveConfig, TUNABLE); there is no Robux path.

A player who crosses Level 5 between matches (a Daily or challenge XP claim) still earns from the Beginner match already running; graduated players, and pending players beyond Level 6, earn nothing in Beginner. Claim XP levels the account at claim time (`RewardClaim.grant` → `Progression.applyLevels`, with `level_up` analytics and its own level-board write; 2026-10-13); before, it was banked until the next match that paid XP. The simulated results do not change (the report regenerates identically).

## 5. Match reward formula (BASELINE CANDIDATE)

```
participation = BASE x time x engagement
  time        = share of the match actually played (join-in-progress, early leavers)
  engagement  = FLOOR + (1 - FLOOR) x min(1, points / FULL)
                points: grabs, steals, forced drops, recoveries, charged throws (each up to 2),
                possession (1 per 5 s, up to 2), hits (at most 1)
XP    = (60 x participation + placement XP + objective XP) x (Ranked ? 1.15 : 1) x live modifier
Coins = 20 x participation + placement Coins + objective XP x 0.2              x live modifier
```

- Placement on a 16-slot curve (XP 60, 45, 36, 29, 23, 18, 14, 11, 8, 6, 4, 2, 0…; Coins 25, 18, 14, …), smaller lobbies mapped by relative position as in Ranked.
- Objective: 1 XP per possession second, 6 per steal, 3 per recovery, 4 per forced drop, capped at 80.
- Mastery XP = match XP × 1.0 for the monster played; Pass XP = match XP × 0.6.
- Raw attack counts are never an input. A winner earns ~3× a genuine last place (bounded 1.5–4× by spec), never 10×.
- Only Eligibility decides whether anything is paid (Custom, aborted, abandoned and passive/absent entries get nothing).

## 6. Monster Mastery (BASELINE CANDIDATE)

Cumulative Mastery XP for levels 2–10: 500, 1,250, 2,250, 3,500, 5,000, 7,500, 10,500, 14,500, 20,000. Early levels arrive quickly so a favourite monster's first alternative attack is reachable within a week of regular play; late levels are a long-term goal (a one-monster main reaches 10 in about two months at a regular pace). The reward plan (PLACEHOLDER content) puts attack **eligibility** at 4, 6 and 8 and cosmetics, titles, banners, badges and skins elsewhere; Mastery never grants stats. Any monster id gets a track on first XP, so new monsters need no migration.

## 7. Attack unlocks (BASELINE CANDIDATE bands, LOCKED pattern)

| Band | Mastery | Coins | Meant for |
|---|---|---|---|
| early | 4 | 2,000 | first alternative while still learning a monster |
| mid | 6 | 4,000 | players who keep playing it |
| specialist | 8 | 7,000 | dedicated players |

Every earned attack sits on a band (spec-enforced) with a Mastery floor of 2, so no attack can ever be bought outright, even if Coins later become purchasable. Starters are free and owned by everyone. Premium, group, promo, purchases and the Battle Pass cannot grant attacks (`RewardClaim`, `BattlePass.validate`). Attack Trials (lend an unowned attack for a few matches, `TRIAL_MATCHES`, EXPERIMENTAL) are the relief valve for broad rosters: with 12 monsters a player rotating everything would wait ~5 weeks for a first alternative.

## 8. Battle Pass (BASELINE CANDIDATE)

50 tiers × 1,800 Pass XP (flat), built per season by `Seasons/PassBuilder`. Sources: match XP × 0.6; challenge claims (easy 300, normal 500, hard 700, weekly 1,500). Free track: 100 Coins every 5th tier plus season cosmetics; Premium track: cosmetics only. PLAYTEST TARGETS for an 8-week season: a regular player finishes around weeks 6–7, an engaged one around week 4, a grinder no sooner than ~10 days; a casual player (~1.5 h/week) reaches roughly a third. A catch-up mechanic (for example a weekly bonus pool) is UNRESOLVED: it needs profile fields and a product decision.

## 9. Non-match rewards

### 9.1 Daily (LOCKED claim-next, BASELINE values)

One claim per UTC day pays the next entry of a 7-step sequence (50, 60 Coins; 100 XP; 80, 90 Coins; 150 XP; 150 Coins); missing a day only delays the sequence. A week of claims is worth about 15 mid-pack matches of Coins. Daily is a login reward by design, so it is the one thing an AFK or Custom-only player can collect.

### 9.2 Playtime (BASELINE CANDIDATE, changed 2026-10-13)

Milestones of **active official match time** per UTC day: 10 min → 45 Coins, 25 → 40, 45 → 40, 90 → 50, then nothing. Time is credited at settlement (`PlaytimeRewards.creditMatch`, from `Platform/PostMatch`, once per match under `match:<MatchId>:playtime`), only for entries that earned match rewards, scaled by the same engagement factor and capped at 600 s per match. Hub presence, AFK time (with or without an anti-AFK jiggler), passive matches and Customs add nothing. The old presence-tick accrual and its `playtime.afkSeconds` setting were removed. A relayed settlement (player owned by another server) credits playtime on the owning server under the same key; test places (platform inert) credit it too, so local Studio matches show it.

### 9.3 Premium, group, milestones, events (PLACEHOLDER values)

Premium: 150 Coins a month and a 100 Coins welcome, membership read fresh by the server; about 1% of a regular player's monthly Coins (the simulated Premium regular unlocks attacks and finishes the pass on the same days as a non-Premium one): a perk, not a requirement. Whether it should be a little more visible is a product call; the cosmetic perks matter more than the Coins. Group: a one-time 250 Coins founding reward, not a recurring faucet. Milestones: one-time rewards on server-written stats (content empty). Events: windowed bonuses through the live modifiers (§15).

### 9.4 First Knock welcome reward (PLACEHOLDER, added 2026-10-14)

`TutorialRewardConfig.WELCOME`: **100 Coins + 100 XP** (100 XP since 2026-10-15; it was 150), PLACEHOLDER and pending the developer's approval. It is paid **exactly once**, on completing The First Knock ([THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md)), through `Entitlements/RewardClaim` under the ledger key `tutorial:v1` (source `tutorial`); a replay, reconnect or failed transfer pays nothing. **Never Battle Pass XP or season currency:** the reward shape has no field for them, and `EconomyConfig.validate` allows only Coins and XP, Coins within the per-claim ceiling and XP below one level (100 is a third of Level 1 → 2, so the welcome alone never reaches Level 2 and its monster choice; the Level 2 choice is earned in Beginner play). Profiles grandfathered by migration 2 never receive it ([[PLAYER_DATA_AND_PROGRESSION]] §4). No title is granted: the cosmetic catalog has no title content yet. The balance report (`econ-3-baseline-candidate`) lists it with its PLACEHOLDER status.

### 9.5 Launch roster unlocks (LOCKED, added 2026-10-15)

The four launch monsters are earned by playing and are never sold: `RosterUnlockConfig` (LOCKED) has `COINS = 0` and `ROBUX = 0`, and `EconomyConfig.validate` refuses any other value. A new player owns the one starter picked in The First Knock, chooses one of the remaining three at Level 2 and one of the remaining two at Level 3, gets the last one automatically at Level 4 and owns all four by Level 5 (graduation). Rules: `Meta/MonsterRoster`; profile data and the legacy grandfathering: [[PLAYER_DATA_AND_PROGRESSION]] §2.1. Nothing on that path touches the Wallet.

## 10. Challenges (BASELINE CANDIDATE)

Each day a player gets one **easy**, one **normal** and one **hard** daily; each week three **weeklies**. Rewards and Pass XP come from the class (easy 25 Coins/40 XP, normal 40/60, hard 60/90, weekly 150/250). Objectives are semantic match events only (complete matches, Top 3, possession seconds, steals, recoveries, forced drops, team-mode captures/banks): never Robux, Premium, paid cosmetics, losing on purpose or raw attack counts. WinMatch is excluded (a win in a 16-player lobby is out of reach for many genuine players on a given day). Monster-specific challenges appear only in the easy slot at a quarter weight (about one day in four). In Keep the Pumpkin forced-drop challenges are Werewolf-tagged (`d_e_werewolf_drop_2`, because only an uncarried Pounce forces a drop there); universal slots use steal, recovery and possession goals, with recovery targets at half the old forced-drop targets (0.7 recoveries against 1.4 forced drops per simulated match); team modes may use carrier-stop goals. `ChallengeCatalog.validate` rejects an untagged forced-drop challenge (decision D-07). Simulated completion: casual ~80% easy / ~45% normal / ~10% hard; regular ~90 / ~87 / ~45; weeklies are reachable for a regular player and occasionally for a casual one.

## 11. Sinks

### 11.1 What Coins buy

Attack unlocks (§7) and cosmetics. Cosmetic Coin price bands (PLACEHOLDER, `CosmeticPricing`): titles and badges 500–1,000, banners 750–1,500, emotes 1,500–2,500, pumpkin skins 2,000–3,500, victory poses 2,500–4,000, podium effects and attack VFX 3,000–5,000, skin recolors 2,000–3,000, standard skins 4,000–6,000, premium-looking earnable skins 8,000–12,000. Robux storefront pricing is a separate, undecided model. The simulations show grinders and one-monster mains accumulating Coins they cannot spend once attacks run out: cosmetic Coin sinks must exist before that matters (flagged in the report).

### 11.2 One spend transaction

`Meta/CoinSpend.spend` validates the price (non-negative integer ≤ `MAX_COIN_PRICE`), the reward shape (no attacks except attack unlocks), ownership (ledger key) and balance before writing anything, then grants and debits last. `ProfilePort.update` has no rollback, so the only step that can refuse runs first: there is no "Coins gone, item missing" or "item granted, nothing charged" state, a replay is `alreadyOwned`, and the balance never goes negative. `AttackUnlocks.unlock` uses it.

## 12. Duplicate protection

Every source is keyed (table in [[PLATFORM_AND_META_SERVICES]] §8 plus `match:<MatchId>:playtime`, `unlock:attack:<id>`, `shop:<id>`, `tutorial:v1`). `tests/EconomyIdempotency.spec.luau` replays every path (settlement Casual/Ranked, PostMatch, SettlementRelay twice and after a local settle, Daily, Playtime, Premium, group, promo, pass tier, Mastery milestone, challenge, purchase receipts) and compares everything of value. Two servers writing one profile are prevented by the session lock ([[PERSISTENCE]], `tests/PersistenceModel.spec.luau`).

## 13. Invariants (`tests/Economy.spec.luau`)

Shapes and ranges, never a single tuned number: LOCKED 5/10; Level 5/10 inside playtest ranges; Custom pays nothing; AFK pays nothing and a token action stays near the engagement floor; late joiners earn in proportion; match rewards bounded and non-negative; winner/last ratio 1.5–4×; Premium and pass ownership change neither rewards nor RP; no paid, Premium, group, promo or pass path to an attack or stat; the Premium track pays no Coins; starters free, earned attacks banded and gated; unlocks never double-charge or go negative; challenge pool rules; Daily and Playtime modest and diminishing; one key pays once.

## 14. Analytics

`match_rewards` (breakdown, engagement, time factor, participation as the AFK classification, applied modifiers), `economy_earned` / `economy_spent` (by source/sink), `level_up`, `mastery_level_up`, `attack_unlocked`, `reward_denied` (with reason), plus the existing `reward_claimed`, `challenge_completed`, `battle_pass_progress` and Ranked events. Built by `Analytics/EconomyAnalytics` from authoritative data, UserId only, emitted once per match (never on a replay), tagged with `EconomyConfig.VERSION`.

## 15. Live tuning

`LiveConfig` `economy.xpScale` and `economy.coinScale` (0.5–1.5) and `economy.passXpScale` (0.5–2) multiply official match rewards; `LiveOps/RewardModifiers` combines them with running event bonuses and clamps to 0.5–2. Invalid, negative or unknown values are refused and the default applies; the inputs are server config and the clock only, never anything about the player, so live config can pace the economy but cannot create a paid or competitive edge; RP never reads them; Customs get none. Everything else is code config: deliberately not remote, to keep live config small and safe.

## 16. Anti-farm policy

| Behaviour | Defence | Simulated (vs a legitimate player, same volume) |
|---|---|---|
| AFK in matches | passive → no match rewards, no playtime, no Career/Casual stats (so no progress towards the Ranked unlock's Casual matches; fixed 2026-10-13) | Daily only |
| Leaving a losing Ranked match for the Hub | the abandon result is relayed to the server that owns the profile and applied once ([[PERSISTENCE]] §6) | not modelled |
| Minimum motion (one token action) | engagement floor | ~1/3 of legitimate XP per hour |
| Objective avoider (fights only) | hits count once in engagement; no objective XP | ~1/2 |
| Join-in-progress sniping | time factor | below legitimate (was ~150% before) |
| Leave / rejoin / retried settlement | one ledger key per match; abandon pays nothing | no duplicate payouts |
| Custom farming | Custom grants nothing anywhere | Daily only |
| Playtime idling (Hub, jiggler) | playtime counts active official match time only | nothing |
| Claim spam | keyed claims; gateway rate limits | every replay refused |
| Collusion in Ranked | solo queue, capped contribution, lobby-normalised stats ([[RANKED_SYSTEM]] §6) | not modelled |

## 17. Tooling

- Tests: `node tools/tests/run-luau-tests.mjs` (all specs), `node tools/tests/run-luau-tests.mjs Economy` (economy specs).
- Simulations: `node tools/balance/run-balance.mjs [--scenario <name>] [--preset <name>] [--players N] [--days D] [--seed S]`; output in `tools/balance/output/` (gitignored).
- Report: `node tools/balance/run-balance.mjs --report` regenerates [BALANCE_REPORT](../balance/BALANCE_REPORT.md) (about three minutes). Guide: `tools/balance/README.md`.

## 18. Open product decisions (UNRESOLVED)

- Can Coins ever be bought with Robux? (Until decided: no Coin products, no Coins on the Premium pass track, every attack Mastery-gated.)
- Robux prices for cosmetics and the Premium pass track.
- A Battle Pass catch-up mechanic for low-frequency players.
- Ranked season rewards (cosmetics by peak rank; whether any Coins).
- Premium and group reward contents beyond Coins (needs the cosmetic catalog).
- Whether join-in-progress should get a small "joined to help" bonus once real join timing is measured.
- Real event rates and session patterns to replace the simulation assumptions.
