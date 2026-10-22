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
| `MasteryConfig` | the ten candles, Mastery curve, match share, reward plan | `Meta/MonsterMastery`, `Match/MatchRewards` |
| `AttackEconomy` | attack price bands, Mastery floor, trial length | `Meta/AttackUnlocks` |
| `PassConfig` | tiers, XP per tier, Pass XP sources, Free-track Coins | `Seasons/PassBuilder`, `Match/MatchRewards`, `Challenges/ChallengeService` |
| `ChallengeConfig` | difficulty classes and their rewards | `Challenges/ChallengeCatalog` |
| `MetaRewardConfig` | Daily sequence, Playtime milestones, Premium, group, claim ceilings | `Meta/DailyRewards`, `Meta/PlaytimeRewards`, `Entitlements/*` |
| `CosmeticPricing` | Coin price bands per cosmetic kind, price ceiling | `Meta/CoinSpend`, content planning |
| `TutorialRewardConfig` | the one-time First Knock welcome reward (§9.4) | `Tutorial/TutorialSessions` → `Onboarding.completeAndReward` |

Ranked rating math stays in `src/shared/Ranked/` ([[RANKED_SYSTEM]]); it is analysed by the same tooling but is not an "economy" value.

## 3. Currencies

| Currency | Earned from | Spent on | Notes |
|---|---|---|---|
| **Coins** | official matches, Daily, Playtime, challenges, Free-track pass tiers, Premium (modest), group (once), the First Knock welcome (once), milestones, events | attack unlocks (with Mastery), cosmetics | Never bought with Robux while that question is UNRESOLVED ([[PRODUCT_BLUEPRINT]] §11); the Premium pass track therefore pays no Coins. |
| **Account XP** | official matches, Daily, challenges, the First Knock welcome (once) | nothing (levels) | Level 5 graduation, Level 10 Ranked (LOCKED). |
| **Mastery XP** (per monster) | official matches as that monster (share of match XP) | nothing (cumulative, never spent) | Lights the monster's ten candles (§6); gates attack bands; rewards attachment, never stats. Separate from account XP. |
| **Battle Pass XP** (per season) | official matches (share of match XP), challenge claims | nothing (tiers) | Premium ownership never changes the rate. |
| **Ranked rating** | Ranked only | nothing | Separate system, [[RANKED_SYSTEM]]. |

## 4. Account progression (BASELINE CANDIDATE)

XP to the next level: 300, 375, 450, 525 (Beginner, Levels 1–4), then 700, 800, 900, 1,000, 1,100 (to Level 10), then 475 + 75 × (L − 1) capped at 2,500. Total to Level 5: 1,650 XP; to Level 10: 6,150. The account level is effectively unbounded (`MAX_LEVEL` 999, raised from 200 on 2026-10-18: at the 2,500 tail that is years of play); level rewards stop at the authored milestones (§9.7), the level keeps counting. Account level is separate from Monster Mastery and from Ranked RP.

PLAYTEST TARGETS (simulated medians in the report): a new player graduates in **8–16 matches / 40–80 minutes** (enough to meet movement, Dash, Grab/Throw, the Monster Attack, possession, Lit Fuse and a few monsters without a grind); a regular player reaches Level 10 in **40–60 matches**, a casual one within **~5 weeks**. Ranked also needs the tutorial and 10 official Casual matches (LiveConfig, TUNABLE); there is no Robux path.

A player who crosses Level 5 between matches (a Daily or challenge XP claim) still earns from the Beginner match already running; graduated players, and pending players beyond Level 6, earn nothing in Beginner. Claim XP levels the account at claim time (`RewardClaim.grant` → `Progression.applyLevels`, with `level_up` analytics and its own level-board write; 2026-10-13); before, it was banked until the next match that paid XP. The simulated results do not change (the report regenerates identically).

## 5. Match reward formula (BASELINE CANDIDATE)

```
participation = BASE x time x engagement
completion    = ROUND_COMPLETE x time          (flat, skill-blind floor for an ACTIVE round)
  time        = share of the match actually played (join-in-progress, early leavers)
  engagement  = FLOOR + (1 - FLOOR) x min(1, points / FULL)
                points: grabs, steals, forced drops, recoveries, charged throws (each up to 2),
                possession (1 per 5 s, up to 2), hits (at most 1)
XP    = (60 x participation + placement XP + objective XP) x (Ranked ? 1.15 : 1) x live modifier
Coins = 12 x time + 10 x participation + placement Coins + 6 (1st) + objective XP x 0.2   x live modifier
```

- Placement on a 16-slot curve (XP 60, 45, 36, 29, 23, 18, 14, 11, 8, 6, 4, 2, 0…; Coins 18, 14, 11, 9, 8, 7, 5, 4, 3, 2, 1, 0… plus a 6 Coin win bonus for 1st), smaller lobbies mapped by relative position as in Ranked.
- Completion floor (`ROUND_COMPLETE_COINS` 12, PROPOSED, added with the launch economy): a guaranteed amount for finishing a round as an ACTIVE participant, time-scaled only, never a function of skill. Idle/AFK players never reach it (Eligibility pays only `participation == "active"`). `BASE_COINS` fell from 20 to 10, the Coin placement curve from 25… to 18…, and `WIN_BONUS_COINS` 6 is new; all PROPOSED. Result: about 25 / 31 / 44 Coins per Hub round for low / average / winner, and 80 / 65 / 50 minutes to a 600-Coin monster from zero ([LAUNCH_ECONOMY_PROPOSAL](../balance/LAUNCH_ECONOMY_PROPOSAL.md)).
- Objective: 1 XP per possession second, 6 per steal, 3 per recovery, 4 per forced drop, capped at 80.
- Mastery XP = match XP × 1.0 for the monster played; Pass XP = match XP × 0.6.
- Raw attack counts are never an input. A winner earns ~3× a genuine last place (bounded 1.5–4× by spec), never 10×.
- Only Eligibility decides whether anything is paid (Custom, aborted, abandoned and passive/absent entries get nothing).

## 6. Monster Mastery: ten candles (LOCKED model, BASELINE CANDIDATE curve)

**Every monster has 10 Mastery candles** (LOCKED, 2026-10-15; `MasteryConfig.CANDLES`). Candle *n* lights when that monster's cumulative Mastery XP reaches `LEVEL_XP[n]`, so **candles lit = thresholds passed (0–10)**. Players only ever see candles: no rarity tiers, no "Level N" bars, no Coins from Mastery, no stats, nothing pay-to-win. The internal Mastery *level* kept for stored data, ledger keys (`mastery:<monster>:<level>`) and the attack bands is **candles lit + 1** (1–11); `Meta/MonsterMastery` owns the one conversion (`candlesFor`, `thresholdFor`, `candleForLevel`, `levelForCandles`). `EconomyConfig.validate` keeps exactly one increasing threshold per candle.

| Candle | Cumulative Mastery XP | Level | Notes |
|---|---|---|---|
| 1 | 500 | 2 | |
| 2 | 1,250 | 3 | |
| 3 | 2,250 | 4 | early attack band eligible |
| 4 | 3,500 | 5 | |
| 5 | 5,000 | 6 | milestone (authored candle); mid attack band eligible |
| 6 | 7,500 | 7 | |
| 7 | 10,500 | 8 | specialist attack band eligible |
| 8 | 14,500 | 9 | |
| 9 | 20,000 | 10 | |
| 10 | **36,000** | 11 | milestone, capstone: all ten lit = **Mastered** (added 2026-10-15) |

Status: `CANDLES` LOCKED; `LEVEL_XP` and `MATCH_SHARE` BASELINE CANDIDATE; `REWARD_PLAN` PLACEHOLDER. Candles 1–9 keep the earlier curve (levels 2–10) unchanged, so no earning rate and no attack gate moved; the tenth is new. Simulated regular player (`--scenario mastery`, 56-day season): a one-monster main lights the 9th candle around week 5 and the 10th around week 8 (median); a player spreading play over the four launch monsters lights 9 on their favourite within the season and 10 after it; a rotator reaches 6–7. The 10th was set at 36,000 rather than 28,000 because at 28,000 every simulated main was mastered by week 6, which is not a long-term goal.

**XP sources.** Only official matches (Casual, Ranked, Beginner while eligible): Mastery XP = the match's account XP × `MATCH_SHARE` (1.0) × the live Mastery modifier, written by `Profile/MatchSettlement` under the match's `match:<MatchId>:progress` ledger key to **the monster that entry played** (locked for the round), never the saved loadout. Nothing else adds Mastery XP (no claim, purchase, Premium, pass or promo path); the dev tools below are dev-universe/Studio only.

**Anti-farming (spec: `tests/Mastery.spec.luau`).** One grant per round (replays, retries and relays find the ledger key); switching monsters between rounds never mixes XP; nothing for Custom, aborted matches, abandons, passive (AFK idling: present, no objective or impact action) or absent (late join, early leave) entries (`Match/Eligibility` over `Match/Participation`), graduated players in Beginner, Hub social players (never on the roster) or anyone who never locked a monster in (left out of the result by `Match/ResultRoster`); a result naming no catalog monster creates no track (`MonsterMastery.hasTrack`). Mastery is stored in the profile (`MonsterMastery[monster] = { XP, Level, Claimed }`), so it survives leave and rejoin, and it never moves account XP or levels (nor do they move it).

**Rewards.** None is implemented at launch, so none is shown: the view model's `nextReward` is always nil and `REWARD_PLAN` stays planning data (attack eligibility at levels 4, 6, 8 = candles 3, 5, 7; cosmetics elsewhere; the tenth candle has no planned content yet). **Future attack hook:** `MonsterMastery.eligibilityCandle(band)` names the candle that makes a sidegrade attack of an `AttackEconomy` band eligible (early 3, mid 5, specialist 7); launch has one attack per monster, so nothing offers an attack choice. Any monster id gets a track on its first official match, so new monsters need no migration.

**Presentation.** `UX/MasteryView` (pure) turns XP into candles: unlit, the glowing current candle with its progress, lit, the milestone candles 5 and 10, mastered at 10. The Locker shows the full Mastery page (`Screens/Hub/MasteryPanel`), Monster Select a subtle candles-lit row (`Screens/Match/MasterySelectPips`), the postmatch the monster played's candles beside account progress (`Screens/Match/ProgressBand`, from the settled before/after in `SpkData.Rewards`), the Profile the candles lit per monster and in all; never the live Keep HUD (`ui-static-checks` rule 11). The server publishes the player's own snapshot (`SpkData.Mastery`) on load and after every settlement it applies.

**Dev tools (`Profile/DevMasteryProfile`).** `/spk test-mastery` lights the next candle of the speaker's saved monster (XP set to exactly the next threshold), `/spk test-mastery-near` sets it 1 XP short so the next official match plays the candle-lit moment, `/spk test-mastery-reset` sets it to 0. Speaker's own profile only, no arguments, Mastery only; live servers of the private dev universe in the `dev` store for allow-listed developers, or Studio with session-memory profiles; committed before success is reported.

## 7. Attack unlocks (BASELINE CANDIDATE bands, LOCKED pattern)

| Band | Mastery level | Candle lit | Coins | Meant for |
|---|---|---|---|---|
| early | 4 | 3 | 2,000 | first alternative while still learning a monster |
| mid | 6 | 5 | 4,000 | players who keep playing it |
| specialist | 8 | 7 | 7,000 | dedicated players |

Every earned attack sits on a band (spec-enforced) with a Mastery floor of level 2 (the first candle), so no attack can ever be bought outright, even if Coins later become purchasable. Starters are free and owned by everyone. Premium, group, promo, purchases and the Battle Pass cannot grant attacks (`RewardClaim`, `BattlePass.validate`). Attack Trials (lend an unowned attack for a few matches, `TRIAL_MATCHES`, EXPERIMENTAL) are the relief valve for broad rosters: with 12 monsters a player rotating everything would wait ~5 weeks for a first alternative.

## 8. Battle Pass (BASELINE CANDIDATE)

50 tiers × 1,800 Pass XP (flat), built per season by `Seasons/PassBuilder`. Sources: match XP × 0.6; challenge claims (easy 300, normal 500, hard 700, weekly 1,500). Free track: 100 Coins every 5th tier plus season cosmetics; Premium track: cosmetics only. PLAYTEST TARGETS for an 8-week season: a regular player finishes around weeks 6–7, an engaged one around week 4, a grinder no sooner than ~10 days; a casual player (~1.5 h/week) reaches roughly a third. A catch-up mechanic (for example a weekly bonus pool) is UNRESOLVED: it needs profile fields and a product decision.

## 9. Non-match rewards

### 9.1 Daily (LOCKED claim-next, BASELINE values)

One claim per UTC day pays the next entry of a 7-step sequence (50, 60 Coins; 100 XP; 80, 90 Coins; 150 XP; 150 Coins); missing a day only delays the sequence. A week of claims is worth about 15 mid-pack matches of Coins. Daily is a login reward by design, so it is the one thing an AFK or Custom-only player can collect.

### 9.2 Playtime (BASELINE CANDIDATE, changed 2026-10-13)

Milestones of **active official match time** per UTC day: 10 min → 45 Coins, 25 → 40, 45 → 40, 90 → 50, then nothing. Time is credited at settlement (`PlaytimeRewards.creditMatch`, from `Platform/PostMatch`, once per match under `match:<MatchId>:playtime`), only for entries that earned match rewards, scaled by the same engagement factor and capped at 600 s per match. Hub presence, AFK time (with or without an anti-AFK jiggler), passive matches and Customs add nothing. The old presence-tick accrual and its `playtime.afkSeconds` setting were removed. A relayed settlement (player owned by another server) credits playtime on the owning server under the same key; test places (platform inert) credit it too, so local Studio matches show it.

### 9.3 Premium, group, milestones, events (PLACEHOLDER values)

Premium: 150 Coins a month and a 100 Coins welcome, membership read fresh by the server; about 1% of a regular player's monthly Coins (the simulated Premium regular unlocks attacks and finishes the pass on the same days as a non-Premium one): a perk, not a requirement. Whether it should be a little more visible is a product call; the cosmetic perks matter more than the Coins. Group: a one-time 250 Coins founding reward, not a recurring faucet. Milestones: one-time rewards on server-written stats; the content is the account-level ladder (§9.7). Events: windowed bonuses through the live modifiers (§15).

### 9.4 First Knock welcome reward (PLACEHOLDER, added 2026-10-14)

`TutorialRewardConfig.WELCOME`: **100 Coins + 100 XP** (100 XP since 2026-10-15; it was 150), PLACEHOLDER and pending the developer's approval. It is paid **exactly once**, on completing The First Knock ([THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md)), through `Entitlements/RewardClaim` under the ledger key `tutorial:v1` (source `tutorial`); a replay, reconnect or failed transfer pays nothing. **Never Battle Pass XP or season currency:** the reward shape has no field for them, and `EconomyConfig.validate` allows only Coins and XP, Coins within the per-claim ceiling and XP below one level (100 is a third of Level 1 → 2, so the welcome alone never reaches Level 2 and its monster choice; the Level 2 choice is earned in Beginner play). Profiles grandfathered by migration 2 never receive it ([[PLAYER_DATA_AND_PROGRESSION]] §4). No title is granted: the cosmetic catalog has no title content yet. The balance report (`econ-3-baseline-candidate`) lists it with its PLACEHOLDER status.

### 9.5 Launch roster unlocks (LOCKED, added 2026-10-15)

The four launch monsters are earned by playing and are never sold: `RosterUnlockConfig` (LOCKED) has `COINS = 0` and `ROBUX = 0`, and `EconomyConfig.validate` refuses any other value. A new player owns the one starter picked in The First Knock, chooses one of the remaining three at Level 2 and one of the remaining two at Level 3, gets the last one automatically at Level 4 and owns all four by Level 5 (graduation). Rules: `Meta/MonsterRoster`; profile data and the legacy grandfathering: [[PLAYER_DATA_AND_PROGRESSION]] §2.1. Nothing on that path touches the Wallet.

### 9.6 Launch store rules (LOCKED decisions, PROTOTYPE values, added 2026-10-15)

Owner-locked: monsters 5-10 (Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime) are bought with Coins at one flat **600 Coins** each (no purchase-order ladder) and only from **Level 5** (the Hub, after graduation), never at Level 4; the original four are never sold. Coins earned in Levels 1-4 carry into the Hub and graduation never resets them. Crates are a lineup of cosmetics only, each with its own price in `Economy/LaunchCatalogPricing.CRATE_PRICES` (status LOCKED, owner decision 2026-10-20): **Curio Trunk 300**, **Monster Trunk 350**, **Paper & Ink Parcel 200** Coins; the Seasonal Parcel is not for sale and the Wardrobe Trunk is retired. The Monster Trunk opens only while the chosen monster has at least `CRATE_MONSTER_MIN_POOL` = 3 unowned eligible cosmetics (TUNABLE). At the average earn rate one opening is 32.8 / 38.2 / 21.8 minutes of play (`node tools/balance/run-balance.mjs --scenario launchEconomy`, `profiles.<id>.crates`); two Curio Trunks still cost one monster. `CRATE_COINS` (300) remains the Curio Trunk's price for older callers. Direct Coin cosmetics: 100-175 (small profile/simple), 175-300 (emotes, lighter animations), 300-500 (better standard skins, result poses). Mastery rewards can never be bought with Coins or Robux and never come from crates. Coins are purchasable with Robux through the prototype packs in `Economy/CoinPacks` (POCKET 450/R$49, POUCH 1,250/R$129, STASH 2,750/R$299, HAUL 5,000/R$549, VAULT 8,000/R$799; `productId = 0` placeholders, PROPOSED).

Code: `Economy/LaunchCatalogPricing` (flat price, store level, cosmetic points, crate), `Economy/CoinPacks`, and the pure `Meta/MonsterStore.canBuyMonster(facts, monsterId) -> ok, reason` with reasons `NOT_FOR_SALE`, `LOCKED_UNTIL_GRADUATION`, `OWNED`, `INSUFFICIENT_COINS`. None is wired into a live remote or `EconomyConfig.DOMAINS` yet; the server will own the purchase (`Meta/CoinSpend`, ledger key `unlock:monster:<id>`). Simulation: [LAUNCH_ECONOMY_PROPOSAL](../balance/LAUNCH_ECONOMY_PROPOSAL.md).

### 9.7 Retention: level milestones and first-of-the-day bonuses (PROPOSED, added 2026-10-18)

Values: `Economy/RetentionRewardConfig` (domain of `EconomyConfig`, version `econ-4-retention`).

**Level milestones** (`Meta/Milestones.DEFAULT`, ids `level_<n>`, ledger `milestone:level_<n>`, once each): Level 2: 10 Coins · 3: 10 · 4: 15 · 5: 20 + title *Yard Graduate* · 7: 50 · 10: 100 + *Lamplighter* · 15: 125 · 20: 150 + *Night Warden* · 25: 175 · 30: 200 + *Pumpkin Keeper* · 40: 250 + *Hollow Lantern* · 50: 300 + *Midnight Legend*. Titles are text-only `LaunchCatalog` items with the new acquisition `LEVEL` (earned only: no price, no crate, universal profile kind; `validate` enforces it) and are equipped through the store's profile `title` slot. Granted after every settled official match (`Platform/PostMatch`) and immediately after a claim that levelled the account (`RewardHandlers.claim`). `EconomyConfig.validate` caps milestone Coins up to graduation at 100 (`MAX_MILESTONE_COINS_TO_GRADUATION`).

**First Night** (founder identity, `Meta/FirstNight`, `RetentionRewardConfig.FIRST_NIGHT`): NOT FOR SALE. Reaching Level 2 at any time before `launchAt` + 60 days earns a permanent title and badge (pre-launch private testers count; the window has no start). `launchAt` is the owner's public-launch moment (placeholder 2026-10-24T00:00:00Z, so the window closes 2026-12-23). Granted once by the server from the same hook that pays level milestones (`Milestones.grantReached`: after a settled official match and after a claim that levelled the account), kept as `Entitlements["founder:first_night"]` (the ledger entry is its own idempotency guard, no schema change). A Level 2 first seen after the window still counts when its `milestone:level_2` entry was paid inside it. It pays no Coins and confers no power; it shows as a founder tag on the profile card and a Founder row in the Rewards list. No store item, crate, promo or code grants it (`tests/FirstNight.spec.luau`).

**First of the day** (`Meta/FirstOfDay`, flag `firstOfDayBonus`, ON): first Keep of the UTC day 15 Coins + 50 XP; first top finish of the day (top 3, or the top half of a lobby under 6) 10 Coins + 30 XP. Paid inside settlement's base grant (`match:<MatchId>:base`, so once per match on any server or relay), with the profile recording the day and the earning match (`FirstOfDay`, schema v5); the day is the match's `endedAt`, and a late result for a day the profile has already left pays nothing. Only entries Eligibility pays (official, finished, active) earn it: Customs, aborts, abandons and AFK never do. Ledger provenance `match:<MatchId>:first_keep|first_top` (compactable). The postmatch adds it to the XP/Coins tiles and names it in a note.

Graduation beat (`--scenario launchEconomy`, rounds + milestones to Level 5 + one day's first-of-day bonuses): Coins on hand at Level 5 average 654 (worst of 300: 618; was 599 / 561), in 11.3 Yard rounds (was 11.9), so the first 600-Coin monster is affordable at graduation for every simulated journey. Season effect (archetypes): regular +4.7% Coins (28,204 → 29,536), first-of-day 3% and level milestones 3% of a regular player's Coins.

### 9.8 Promo codes (LOCKED by the owner, added 2026-10-22)

`MIDNIGHTMAIL` pays **300 Coins once per account** (ledger key `promo:midnight_mail_launch`) from the public launch (`firstNight.launchAt`) to the end of Season 1 (2026-12-01T16:00:00Z). The value lives in the server-only `src/server/Platform/PromoCampaigns.luau`, not in `src/shared/Economy/`, on purpose: a shared module replicates to clients, and no code, reward or date may leak. It is a one-time source (about half a 600-Coin monster), so it does not move the simulated season curves; raising it needs owner approval. Details: [PROMO_CODES](../platform/PROMO_CODES.md).

## 10. Challenges (BASELINE CANDIDATE)

Each day a player gets one **easy**, one **normal** and one **hard** daily; each week three **weeklies**. Rewards and Pass XP come from the class (easy 25 Coins/40 XP, normal 40/60, hard 60/90, weekly 150/250). Objectives are semantic match events only (complete matches, Top 3, possession seconds, steals, recoveries, forced drops, team-mode captures/banks): never Robux, Premium, paid cosmetics, losing on purpose or raw attack counts. WinMatch is excluded (a win in a 16-player lobby is out of reach for many genuine players on a given day). Monster-specific challenges appear only in the easy slot at a quarter weight (about one day in four). In Keep the Pumpkin forced-drop challenges are Werewolf-tagged (`d_e_werewolf_drop_2`, because only an uncarried Pounce forces a drop there); universal slots use steal, recovery and possession goals, with recovery targets at half the old forced-drop targets (0.7 recoveries against 1.4 forced drops per simulated match); team modes may use carrier-stop goals. `ChallengeCatalog.validate` rejects an untagged forced-drop challenge (decision D-07). Launch (2026-10-18, flag `challenges` ON): the pool adds grab goals (carry the pumpkin: 6 / 15 / 30, weekly 36), charged-throw goals (1 / 3 / 5, weekly 8) and a weekly "finish Keeps as 3 different monsters" (`DistinctMonster`, one count per monster per week, any owned monster); monster-tagged goals only ever name the four free launch monsters. Daily periods reset at 00:00 UTC, weekly at Monday 00:00 UTC; no rerolls. Ranked matches progress challenges like Casual; Customs never do. Claims are `reward.challenge` from the Rewards book (`Screens/Hub/RetentionPanel` over `UX/RetentionView`). Simulated completion: casual ~80% easy / ~45% normal / ~10% hard; regular ~90 / ~87 / ~45; weeklies are reachable for a regular player and occasionally for a casual one.

## 11. Sinks

### 11.1 What Coins buy

Attack unlocks (§7) and cosmetics. Cosmetic Coin price bands (owner-locked direct-Coin bands, `CosmeticPricing`): titles, badges and banners 100–175; emotes and lighter animations 175–300; better standard skins, pumpkin skins, result poses, podium effects, attack VFX and recolors 300–500; priced by production value, desirability and scope, never fake rarity. Premium-looking earnable (Mastery) looks are never sold. Monsters 5-10: 600 flat (§9.6). Crates: Curio 300, Monster 350, Parcel 200 (§9.6). Robux storefront pricing is a separate, undecided model. The simulations show grinders and one-monster mains accumulating Coins they cannot spend once attacks run out: cosmetic Coin sinks must exist before that matters (flagged in the report).

### 11.2 One spend transaction

`Meta/CoinSpend.spend` validates the price (non-negative integer ≤ `MAX_COIN_PRICE`), the reward shape (no attacks except attack unlocks), ownership (ledger key) and balance before writing anything, then grants and debits last. `ProfilePort.update` has no rollback, so the only step that can refuse runs first: there is no "Coins gone, item missing" or "item granted, nothing charged" state, a replay is `alreadyOwned`, and the balance never goes negative. `AttackUnlocks.unlock` uses it.

## 12. Duplicate protection

Every source is keyed (table in [[PLATFORM_AND_META_SERVICES]] §8 plus `match:<MatchId>:playtime`, `unlock:attack:<id>`, `shop:<id>`, `tutorial:v1`). `tests/EconomyIdempotency.spec.luau` replays every path (settlement Casual/Ranked, PostMatch, SettlementRelay twice and after a local settle, Daily, Playtime, Premium, group, promo, pass tier, Mastery milestone, challenge, purchase receipts) and compares everything of value. Two servers writing one profile are prevented by the session lock ([[PERSISTENCE]], `tests/PersistenceModel.spec.luau`).

## 13. Invariants (`tests/Economy.spec.luau`)

Shapes and ranges, never a single tuned number: LOCKED 5/10; Level 5/10 inside playtest ranges; Custom pays nothing; AFK pays nothing and a token action stays near the engagement floor; late joiners earn in proportion; match rewards bounded and non-negative; winner/last ratio 1.5–4×; Premium and pass ownership change neither rewards nor RP; no paid, Premium, group, promo or pass path to an attack or stat; the Premium track pays no Coins; starters free, earned attacks banded and gated; unlocks never double-charge or go negative; challenge pool rules; Daily and Playtime modest and diminishing; one key pays once.

## 14. Analytics

`match_rewards` (breakdown, engagement, time factor, participation as the AFK classification, applied modifiers), `economy_earned` / `economy_spent` (by source/sink), `level_up`, `mastery_level_up` (levels, plus `candles` lit after the grant), `attack_unlocked`, `reward_denied` (with reason), plus the existing `reward_claimed`, `challenge_completed`, `battle_pass_progress` and Ranked events. Built by `Analytics/EconomyAnalytics` from authoritative data, UserId only, emitted once per match (never on a replay), tagged with `EconomyConfig.VERSION`.

## 15. Live tuning

`LiveConfig` `economy.xpScale` and `economy.coinScale` (0.5–1.5) and `economy.passXpScale` (0.5–2) multiply official match rewards; `LiveOps/RewardModifiers` combines them with running event bonuses and clamps to 0.5–2. Invalid, negative or unknown values are refused and the default applies; the inputs are server config and the clock only, never anything about the player, so live config can pace the economy but cannot create a paid or competitive edge; RP never reads them; Customs get none. Everything else is code config: deliberately not remote, to keep live config small and safe.

## 16. Anti-farm policy

| Behaviour | Defence | Simulated (vs a legitimate player, same volume) |
|---|---|---|
| AFK in matches | passive → no match rewards, no Mastery, no playtime, no Career/Casual stats (so no progress towards the Ranked unlock's Casual matches; fixed 2026-10-13) | Daily only |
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

## 17a. Game Passes (LOCKED decisions, PLACEHOLDER prices, added 2026-10-19)

Game Passes are permanent Roblox entitlements, kept apart from Developer Products (consumable Coin packs, premium cosmetics, bundles, the Battle Pass premium track). A pass is **status or convenience only**: nothing may touch attacks, cooldowns, movement, grabbing, Capture, Ranked, monster access, crate odds or Mastery. The pass list is pure data in `src/shared/Catalog/GamePassCatalog.luau` (id, name, description, benefits, suggested Robux price, productKey), validated by `GamePassCatalog.validate` (allowlisted `effects` keys only, no power or odds wording, unique ids and keys, whole-Robux price band 49-999).

| Pass | Suggested price | Benefit | Base for everyone |
|---|---|---|---|
| **Night Patron** | R$249 | "Night Patron" title, nameplate, profile banner and Patron seal badge (earned-only identity items, acquisition `GAMEPASS`; the small Patron mark shows on the profile card) | none |
| **Wardrobe+** | R$99 | 8 saved outfits (presets) | 3 |
| **Emote Wheel+** | R$99 | 6 equipped emote slots per monster (`emote5`, `emote6`) | 4 |
| **Showcase+** | R$149 | 6 profile showcase slots | 3 |

- **Night Patron and the Candlelight Collection never sell the same value twice (reconciled 2026-10-20).** Night Patron (pass, R$249) is the permanent account/status pieces: the "Night Patron" title, nameplate, frame and Patron Mark, the only items that say "Patron". The bundle (id `candlelight_patron`, product `bundle_candlelight_patron_v1`, R$149) is renamed **Candlelight Collection** and is a fixed hearth-themed cosmetic collection: Hearthkeeper title, Hearth Lantern nameplate, Lit Windows banner, Hearth Seal and Hearth Stamp badges, all `BUNDLE`-only, none worded as a supporter mark. The item ids keep their saved `candlelight_patron` spelling (ids are never renamed), so the contents changed **in place within the same product**: nothing was bought yet, so v1 stays v1; the Creator Hub product name "Candlelight Patron Bundle" should be renamed to "Candlelight Collection" (display only, no id change). Once a bundle has sold, a content change is a new version and a new product. `BundleCatalog.validate` now refuses any `GAMEPASS` piece in a bundle (spec: `BundleCatalog.spec`). Vampire Spotlight (R$199) gained its bundle-only Curtain Call frame and seal, same product. Its four items are never sold for Coins, never in a crate, bundle or the Battle Pass (`LaunchCatalog.validate` enforces one `GAMEPASS` source, no price, UNIVERSAL profile kind). They are granted into `Inventory.Cosmetics` once per piece (ledger key `gamepass:<pass>:<item>`, source `gamepass`) while the server sees the pass owned, then equip through the ordinary rules.
- **Ownership is the server's.** `Platform/GamePassService` asks `MarketplaceService:UserOwnsGamePassAsync` through a port (`Ports.GamePassPort`, faked in the specs), caches per player for the session, refreshes that player on `PromptGamePassPurchaseFinished` (the prompt's `wasPurchased` is never trusted), fails closed on a failed lookup (retry after 30 s) and forgets the player on leave. A client only ever names a slot or an entry; limits come from the server (`Entitlements/GamePassEntitlements.limits`).
- **Ids are per universe** in `Economy/ProductIds` under `gamePasses` (all 0 today: 0 means not for sale, hidden, no prompt, no lookup). The client opens `MarketplaceService:PromptGamePassPurchase` only in `Screens/Hub/PassPurchase`, only with the id the server put in the Hub view (`passes` section, `GamePassView.promptId`), never a number typed in the client. The book prints no Robux number: Roblox's own prompt shows the real price, so the suggested prices here can never disagree with Creator Hub.
- **Slots.** Presets (`Meta/LoadoutPresets`, `preset.save` / `preset.apply`, saved in `Store.Presets`) keep one monster's skin and emote slots plus the profile pieces and never change the worn monster, attack or base skin; applying re-validates each piece through `LaunchStore.equip`. Emote slots 5-6 are refused (`SLOT_LOCKED` -> `PASS_REQUIRED`) without Emote Wheel+, and an emote in them does not play without it. The showcase (`Meta/ProfileShowcase`, `showcase.set`, saved in `Store.Showcase`) holds owned cosmetics and mastered monsters. Both profile fields are additive (reconciled on load; no schema version bump).
- **No pay-to-win, checked statically:** `tools/tests/ui-static-checks.mjs` (check 19) fails if Gameplay, Ranked, Matchmaking, Match, Pumpkin, Spawning, Leaderboards, MonsterMastery or the server Match/Objective/Casual/Input folders name any Game Pass, preset or showcase module; check 15 allows a Game Pass prompt in one client file only.
- **Analytics** (pass key only): `gamepass_view` and `gamepass_prompt` (client UX reports, allowlisted) and `gamepass_owned` (server, once per player and pass per session). The Battle Pass keeps `pass_view`.
- **Creator Hub:** create each pass in each universe (private dev, then production), paste the id into `ProductIds.UNIVERSES[...].gamePasses` and `assets/monetization/products.json`. Ids are never guessed.

## 17b. Curio Shop identity collection (Coins, PROPOSED tiers, added 2026-10-20)

Thirty-eight titles, nameplates, banners (profile frames and backgrounds) and badges (stamps and seals) are sold for Coins alone: a direct purchase, never rolled in the crate, never Robux. Every one is a finished Paper & Ink recipe (`Catalog/IdentityStyles`, drawn by `UI/Ink/Identity`, five new banner patterns and five new marks), original and themed (porch, hedge, belfry, cellar, ticket, rain), and none names a rank, a tier, Mastery or a supporter. Prices sit on four production tiers inside the locked 100-175 bands (`LaunchCatalogPricing.IDENTITY_TIERS`: text 100, plain 125, ornate 150, showpiece 175; tuning status PROPOSED): a title is its words, a plate or stamp one device, a seal or patterned frame more drawn work. Counts and rules are held by `tests/CurioCollection.spec.luau`.

## 18. Open product decisions (UNRESOLVED)

- Can Coins ever be bought with Robux? (Until decided: no Coin products, no Coins on the Premium pass track, every attack Mastery-gated.)
- Robux prices for cosmetics and the Premium pass track.
- A Battle Pass catch-up mechanic for low-frequency players.
- Ranked season rewards (cosmetics by peak rank; whether any Coins).
- Premium and group reward contents beyond Coins (needs the cosmetic catalog).
- Whether join-in-progress should get a small "joined to help" bonus once real join timing is measured.
- Real event rates and session patterns to replace the simulation assumptions.
