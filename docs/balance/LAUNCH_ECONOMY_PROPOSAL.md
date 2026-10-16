# Launch economy: Coins, monster prices, crates and Coin packs

Status: **LOCKED DECISIONS + PROTOTYPE VALUES.** The rules in section 1 are owner decisions and are not reopened here. Every number that is not one of those rules (the per-round Coin formula, cosmetic price points, Coin pack definitions) is PROPOSED / PROTOTYPE: a playtest starting point, never "balanced". Produced by `node tools/balance/run-balance.mjs --scenario launchEconomy` (deterministic, seed 11, 1,500 simulated Casual rounds and 300 simulated Levels 1-4 journeys per profile) over the **real** production reward modules, `src/shared/Economy/LaunchCatalogPricing.luau`, `src/shared/Economy/CoinPacks.luau` and `src/shared/Meta/MonsterStore.luau` (none wired into live remotes). Synthetic players with guessed skill. Related: [[ECONOMY]] (section 9.6), [BALANCE_REPORT](BALANCE_REPORT.md), [LAUNCH_ROSTER_KIT_MATRIX](../design/LAUNCH_ROSTER_KIT_MATRIX.md), [CRATE_AND_COSMETICS_RULES](../design/CRATE_AND_COSMETICS_RULES.md).

## 1. Locked owner decisions

- Monsters 1-4 (Werewolf, Witch, Ghost, Skeleton) unlock by level and are never priced.
- Monsters 5-10 (Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime) are purchasable only at **Level 5** (the Hub, after graduation), never at Level 4.
- Coins earned in Levels 1-4 carry into the Hub. Graduation never resets them.
- All six cost **600 Coins each**, a flat price. The purchase-order escalating ladder (450 to 840) is removed from code, spec, simulation and docs.
- A crate costs **300 Coins** (was 400). Cosmetics only.
- Direct Coin cosmetic price bands, by production value, desirability and scope (not fake rarity): small profile/simple cosmetics **100-175**; emotes and lighter animations **175-300**; better standard skins and result poses **300-500**.
- Coins are purchasable with Robux. Prototype packs (development definitions only, `productId = 0`, no real product ids): POCKET 450 Coins / R$49, POUCH 1,250 / R$129, STASH 2,750 / R$299, HAUL 5,000 / R$549, VAULT 8,000 / R$799.
- Mastery rewards can never be bought with Coins or Robux and can never come from crates (spec `LaunchCatalogPricing` plus a `CosmeticCatalog.validate` rule: a `mastery` source cannot be combined with `shop` or `premium`).

## 2. Completion floor (changed `MatchRewardConfig`, all PROPOSED)

Per-round Coins now include a **guaranteed ROUND COMPLETE base**: a flat amount for finishing a round as an ACTIVE participant, scaled only by the share of the match played. It does not depend on placement or skill (no rubber-banding) and an idle/AFK player never reaches it: `Match/Eligibility` grants nothing unless `participation == "active"` (`Match/Participation`: at least 35 percent of the match played, and a real objective or impact event), and the engagement-scaled base still has the 0.25 floor, so a single token action is not a full round.

`Coins = ROUND_COMPLETE x time + BASE x time x engagement + placement + WIN_BONUS (1st only) + objective`

| Tunable | Before | After |
|---|---|---|
| `ROUND_COMPLETE_COINS` (new) | none | **12** |
| `BASE_COINS` (x time x engagement) | 20 | **10** |
| `PLACEMENT_COINS` (16 slots) | 25, 18, 14, 11, 9, 7, 5, 4, 3, 2, 1, 0... | **18, 14, 11, 9, 8, 7, 5, 4, 3, 2, 1, 0...** |
| `WIN_BONUS_COINS` (new, 1st place) | none | **6** (1st is 24 on the curve plus win bonus, versus 25 before) |
| `OBJECTIVE_COINS_PER_XP` and the XP terms | unchanged | unchanged |

Intent: the floor is now 12 of a typical 25-31 Coin round for everyone who takes part, instead of a skill-shaped payout, with a modest win bonus on top. XP is untouched. All of these are marked `PROPOSED` in `STATUS` (they were `BASELINE_CANDIDATE`).

## 3. Simulation results

Assumptions that need telemetry: skill (low -1.0, average 0, winner +1.3 standard deviations; Hub opponents N(0,1)); a 60-minute daily session; 348 s per Hub round (10.3 rounds/hour); challenge completion rates from the archetype report. Extras per hour: Playtime milestones, the average Daily claim and daily challenges (weekly challenges, Battle Pass Coins and Premium excluded, so conservative). Yard (Levels 1-4) figures use rounds only plus the First Knock welcome (100 Coins, 100 XP): no Daily/Playtime/challenges, so also conservative.

### 3.1 Earn rates and time to a monster

| Profile | Coins/round (mean, P10-P90) | **Coins/hour** | **Minutes to 600 from zero** | **Hours for all six (3,600)** |
|---|---|---|---|---|
| Low-skill | 25.3 (22-31) | **447** | **80.5** | **8.0** |
| Average | 31.0 (23-42) | **555** | **64.9** | **6.5** |
| Winner | 43.7 (28-62) | **713** | **50.5** | **5.1** |

Targets: average 60-70 minutes (**64.9, met**); low-performing but participating 80-100 (**80.5, met**); high performer faster but not dramatically (**50.5, 1.3x the average**). For reference, before the floor change the same simulation gave 67 / 85 / 51 minutes; the floor flattens the per-round spread (winner over low: 1.73x, was 1.88x) rather than raising the totals. Winner over low per hour is 1.6x: inside the existing 1.5-4x rule.

### 3.2 Levels 1-4 journey and graduation

Real level curve (300 + 375 + 450 + 525 = 1,650 XP to Level 5), Yard lobbies of 6-12 new players, real `MatchRewards`.

| Profile | Yard rounds to Level 5 | Minutes in the Yard | **Coins on hand at Level 5** (mean, worst of 300) | Minutes after graduation until a 600 monster is affordable |
|---|---|---|---|---|
| Low-skill | 16.1 | 86.6 | **608** (571) | **0** (already affordable) |
| Average | 11.9 | 64.2 | **599** (561) | **0.1** (about a fraction of one Hub round) |
| Winner | 9.1 | 49.1 | 604 (557) | 0 |

Coins on hand include the 100 Coin welcome. Hours for all six counted from graduation: low-skill 6.7, average 5.4, winner 4.2 (the first monster is effectively free of waiting).

### 3.3 Graduation bonus verdict: NONE proposed

Normal earnings already bring the average player to about 599 Coins at graduation, and the low-skill player to about 608: **0 Hub rounds short** on average, and the worst simulated journey (557-571 Coins) is at most one Hub round short. The criterion was "more than about 2-3 Hub rounds short", so no one-time graduation Coin reward is proposed and none was simulated (the scenario takes `--graduationBonus <coins>` if the owner wants to see one). Caveat: this relies on the Yard paying more per round than the Hub (about 40 Coins per Yard round for the average player versus 31 in the Hub, because the weak Yard lobby places better); if Yard rewards are cut or the Yard lobby is skill-matched differently, rerun the scenario.

### 3.4 Crate (300) versus monster (600): the save decision

A crate is half a monster. At the average rate one crate is **32.5 minutes** of play (low-skill 40.2, winner 25.3), so opening one crate first delays the first monster by that long. Two crates cost exactly one monster. Greedy average-player policies (expected values, 100 Coin welcome):

| Hours played | Collector (monsters first, rest to crates) | Stylist (cheap cosmetics, rest to crates) | Gambler (crates only) |
|---|---|---|---|
| 2 | 2 monsters | 5 cosmetics + 1 crate | 4 crates |
| 5 | 4 monsters + 1 crate | 5 cosmetics + 6 crates | 9 crates |
| 10 | all 6 + 6 crates | 5 cosmetics + 16 crates | 18 crates |
| 20 | all 6 + 25 crates | 5 cosmetics + 34 crates | 37 crates |

The choice stays real: until the roster is complete (about 6.5 hours) every crate or cosmetic is a Coin not spent on a monster, and with a flat price the player picks monsters by want, not by price. Real telemetry (what players buy first) is the test.

### 3.5 Coin pack value

**CURRENT LADDER (2026-10-16, created as Developer Products in Creator Hub, owner RolaWorks, Managed Pricing off; ids in `assets/monetization/products.json` and `src/shared/Economy/CoinPacks.luau`).** This replaces the earlier prototype values below, which failed the value check.

| Pack | Coins | Robux | Coins per Robux | Product id |
|---|---|---|---|---|
| POCKET | 300 | 49 | 6.12 | 3718880151 |
| POUCH | 650 | 99 | 6.57 | 3718880279 |
| STASH | 1,750 | 249 | 7.03 | 3718880384 |
| HAUL | 3,750 | 499 | 7.52 | 3718880495 |
| VAULT | 8,000 | 999 | 8.01 | 3718880623 |

- Value never drops as packs grow. A spec enforces this.
- **The cheapest Robux route to 3,600 Coins (all six post-graduation monsters) is one HAUL, R$499.** A spec enforces this too. That is intentional: about 6.5 hours of average play, worth about R$77 an hour.
- One 600-Coin monster is about R$98 (two POCKETs).
- Receipts grant only while `launchReceipts` is on. It is OFF.

**COIN PACK PRICING: REQUIRES FINAL ECONOMY / STORE REVIEW** (owner, 2026-10-16). The pack values below are not approved. The middle packs give worse value than POUCH, and the whole six-monster roster can be shortcut for about R$387, which undervalues about 6.5 hours of average progression. Keep the packs data-driven, create no Developer Products from them, and finalize after the real monsters and the Shop exist. The gameplay Coin economy (600-Coin monsters at Level 5, carry-over, the 12-Coin completion floor, the 300-Coin crate, no graduation bonus) **is approved for prototype testing**, and about 600 Coins on hand at Level 5 is the intended graduation beat.

| Pack | Robux | Coins | Coins per Robux | Worth (minutes of average play) | **Robux per 600-Coin monster** | Robux for all six with this pack repeated |
|---|---|---|---|---|---|---|
| POCKET | 49 | 450 | 9.18 | 49 | 65.3 | 392 |
| POUCH | 129 | 1,250 | 9.69 | 135 | 61.9 | 387 |
| STASH | 299 | 2,750 | 9.20 | 298 | 65.2 | 598 |
| HAUL | 549 | 5,000 | 9.11 | 541 | 65.9 | 549 |
| VAULT | 799 | 8,000 | 10.01 | 865 | **59.9** | 799 |

Best spend to cover all six (3,600 Coins): **R$387 (three POUCH = 3,750 Coins)**, cheaper than the VAULT's R$799 (8,000 Coins, 4,400 left over). Best per-Robux rate is the VAULT (10.01 Coins per Robux), but the curve is not monotonic: the POUCH beats STASH and HAUL (9.69 vs 9.20 and 9.11). That is a prototype value issue, not a code issue: **the owner should look at the HAUL and STASH rates** (a bigger pack that gives fewer Coins per Robux than a smaller one is a poor value signal). One hour of average play is worth about R$55-57 at the POUCH/VAULT rates.

## 4. Cosmetic affordability (average player, minutes from an empty wallet)

Price points sit inside the locked bands (PROPOSED points): Title 100 (11), Profile badge 125 (14), Banner 150 (16), Emote 200 (22), Animation cosmetic 250 (27), Skin recolor 300 (33), Pumpkin skin 400 (43), Victory/result pose 400 (43), Ability VFX 450 (49), Standard monster skin 500 (54). Low-skill players take 1.24x as long, winners 0.78x. Mastery-only kinds have no price and are not crate eligible. Crate: 300 Coins, 32.5 minutes of average play.

## 5. What is NOT done

- No graduation Coin bonus (section 3.3).
- No wiring: `LaunchCatalogPricing`, `CoinPacks` and `MonsterStore` are required only by specs and the simulation; they are not in `EconomyConfig.DOMAINS`, no remote calls them, and no Developer Product exists.
- No store UI, no crate content.

## 6. Open questions for the owner

1. May Coins be sold, and may crates be paid random items? `MONETIZATION_GROUNDWORK` section 2 currently forbids both; ECONOMY section 18 leaves "Can Coins ever be bought with Robux?" UNRESOLVED. The locked direction above needs both answered yes, with PolicyService gating (CRATE_AND_COSMETICS_RULES section 3).
2. The HAUL and STASH Coins-per-Robux values (section 3.5).
3. Is it acceptable that monsters 5-10 are effectively purchasable with Robux (about R$387 for all six), given every one is also earnable in about 6.5 hours and all ten are sidegrades?
4. Weekly challenges and Battle Pass Free-track Coins are excluded from the unlock targets; counting them would shorten every figure by roughly 10-15 percent.
5. Ledger: a Coin-monster purchase should reuse `Meta/CoinSpend` (ledger key `unlock:monster:<id>`) with `MonsterStore.canBuyMonster` on the server.

## 7. Reproduce

```
node tools/balance/run-balance.mjs --scenario launchEconomy
node tools/balance/run-balance.mjs --scenario launchEconomy --sessionMinutes 30
node tools/balance/run-balance.mjs --scenario launchEconomy --graduationBonus 150
node tools/tests/run-luau-tests.mjs LaunchCatalogPricing
```

Output: `tools/balance/output/production/launchEconomy.json` (gitignored).
