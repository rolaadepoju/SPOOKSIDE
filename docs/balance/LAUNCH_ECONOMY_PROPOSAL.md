# Launch economy proposal: Coins, monster prices, crates and Coin packs

PROPOSAL, not a decision. Produced by `node tools/balance/run-balance.mjs --scenario launchEconomy` (deterministic, seed 11, 1,500 simulated Casual rounds per profile) over the **real** production reward modules, and by the PROPOSED numbers in `src/shared/Economy/LaunchCatalogPricing.luau` (not wired into gameplay; tuning status PROPOSED). Synthetic players with guessed skill: a result inside its target means "worth playtesting", never "balanced". Related: [[ECONOMY]], [BALANCE_REPORT](BALANCE_REPORT.md), [LAUNCH_ROSTER_KIT_MATRIX](../design/LAUNCH_ROSTER_KIT_MATRIX.md), [CRATE_AND_COSMETICS_RULES](../design/CRATE_AND_COSMETICS_RULES.md).

Scope: monsters 1-4 unlock by level and are never priced. Monsters 5-10 (Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime) are bought with Coins. Coins are earned in play and (later) bought with Robux. Coins also buy standard skins, animation cosmetics, emotes, result poses, profile cosmetics and cosmetic crates. Mastery rewards are earned only. Losing players still progress; AFK pays nothing (existing anti-farm rules, unchanged).

## 1. Verdict on the earn model

**The current per-round Coin earn already hits the targets, so no new earn model is proposed.** `MatchRewardConfig`, `MetaRewardConfig` and `ChallengeConfig` are unchanged. The only new numbers are prices, in the PROPOSED module. Prices were fitted to the measured earn rate, not the other way round.

What the simulation uses, all real configs: `MatchRewards.compute` over synthetic lobbies of 10-16 players; Playtime milestones (45, 40, 40, 50 Coins at 10, 25, 45, 90 minutes of active match time per UTC day); the average Daily claim (61.4 Coins per claimed day); easy, normal and hard daily challenges (25, 40, 60 Coins) at completion rates taken from the existing archetype results; the one-time First Knock welcome of 100 Coins. **Left out on purpose** (so the figures are conservative): weekly challenges (150 Coins each), Battle Pass Free-track Coins (100 every 5th tier), Premium and group rewards.

Assumptions that need telemetry: player skill (low -1.0, average 0, winner +1.3 standard deviations; opponents N(0,1)); a 60-minute daily session; a round takes 348 s wall clock (240 s live + lifecycle phases + 45 s between matches), so **10.3 rounds per hour**; challenge completion (low 75/41/7 percent, average 93/91/47, winner 83/100/89 for easy/normal/hard).

## 2. Coins per round and per hour

| Profile | Mean placement (fraction of lobby, 0 = first) | Coins/round (mean, P10-P90) | Match Coins/hour | Extras/hour (Playtime + Daily + challenges) | **Total Coins/hour** |
|---|---|---|---|---|---|
| Low-skill | 0.75 | **23.0** (17-29) | 238 | 186 | **423** |
| Average | 0.53 | **29.3** (21-43) | 303 | 234 | **537** |
| Winner | 0.27 | **43.1** (26-61) | 446 | 261 | **707** |

Winner ÷ low-skill is 1.7x per hour (1.9x per round): inside the existing 1.5-4x rule, and a genuine low-skill player is never starved. The extras are a fixed daily pool, so they dilute with longer sessions. Sensitivity of the average player (Coins/hour, first Coin monster, all six): 30-minute daily sessions 691/h, 30 min, 5.4 h; 60-minute sessions 537/h, 39 min, 7.0 h; 120-minute sessions 440/h, 48 min, 8.5 h.

## 3. Proposed monster prices and time to unlock

Prices are by **purchase number**, not by monster: the n-th Coin monster a player buys costs the n-th rung, whichever monster it is. This keeps all six interchangeable (price is collection, not power), avoids an "expensive" monster, and lets a player collect in any order.

| Purchase | Price (Coins) | Low-skill: alone / cumulative | **Average: alone / cumulative** | Winner: alone / cumulative |
|---|---|---|---|---|
| 1st | **450** | 64 / **50** min | **50 / 39 min** | 38 / 30 min |
| 2nd | 520 | 74 / 123 | **58** / 97 | 44 / 74 |
| 3rd | 600 | 85 / 208 | **67** / 164 | 51 / 125 |
| 4th | 680 | 96 / 305 | **76** / 240 | 58 / 183 |
| 5th | 760 | 108 / 412 | **85** / 325 | 65 / 247 |
| 6th | 840 | 119 / 531 | **94** / 419 | 71 / 318 |
| **Total** | **3,850** | 8.9 h | **7.0 h** | 5.3 h |

"Alone" = minutes of play to earn that price from an empty wallet. "Cumulative" = minutes to own the first n, counting the 100 Coin welcome in the opening wallet.

Targets: the first Coin monster in about 30-45 minutes of normal play (average **39 min**, winner 30, low-skill 50: **met**); later monsters 45-90 minutes each (average **58-94 min**; the sixth sits at the upper edge; low-skill players run to about 2 hours per late monster, winners stay at about 40-70 min). A flat price (for example 600) was rejected: it would put the first monster at 56 minutes (over the 45-minute target) and every later one at 67, with no pull to buy early. The gentle ladder (450 to 840, +80 per rung) keeps every unlock inside the 45-90 minute window for an average player while rewarding the early commitment.

Escalation is deliberately mild: a steeper ladder would push late monsters past 90 minutes for the average player, which the targets forbid.

## 4. Cosmetic affordability at proposed prices (average player)

Minutes of play from an empty wallet (low-skill and winner scale by 1.27x and 0.76x; full table in the scenario output).

| Item | Price | Average minutes | Low-skill | Winner |
|---|---|---|---|---|
| Crate (one opening) | **400** | 45 | 57 | 34 |
| Title | 600 | 67 | 85 | 51 |
| Profile badge | 700 | 78 | 99 | 59 |
| Banner | 900 | 101 | 128 | 76 |
| Emote | 1,600 | 179 | 227 | 136 |
| Animation cosmetic (READY / Select / idle pack) | 2,000 | 224 | 283 | 170 |
| Skin recolor | 2,200 | 246 | 312 | 187 |
| Pumpkin skin | 2,400 | 268 | 340 | 204 |
| Victory / result pose | 2,800 | 313 | 397 | 238 |
| Ability VFX | 3,500 | 391 | 496 | 297 |
| Standard monster skin | 4,500 | 503 | 638 | 382 |

Each price is a point inside the existing `CosmeticPricing` bands (planning bands, PLACEHOLDER), so no band was widened. Mastery-only items (the Mastered skin, pose, shrine, stamps) have no price.

## 5. Crate price and frequency

Proposed crate: **400 Coins** (PROPOSED). At the average earn rate that is **one crate per 45 minutes** of play if every Coin goes to crates (1.3 crates per hour); 57 minutes for low-skill, 34 for winners. Deliberately a little below the first monster (450) and below a title (600): a crate is the cheap, low-commitment option, while a monster or a direct cosmetic is a deliberate purchase. Eligibility, duplicate protection, odds and policy gating are in [CRATE_AND_COSMETICS_RULES](../design/CRATE_AND_COSMETICS_RULES.md).

## 6. SAVE FOR MONSTER vs BUY COSMETIC vs OPEN CRATE is a real choice

All three sinks are priced inside the same 40-110 minute window for an average player, so a single wallet has competing uses: monster 1 is 450, a crate 400, a title 600, a badge 700, a banner 900. Greedy policies played by the average player (deterministic, expected earn, 100 Coin welcome):

| Hours played | Collector (monsters first, rest to crates) | Stylist (cheap cosmetics first, rest to crates) | Gambler (crates only) |
|---|---|---|---|
| 2 | 2 monsters | 1 cosmetic + 1 crate | 2 crates |
| 5 | 4 monsters + 1 crate | 3 cosmetics + 1 crate | 6 crates |
| 10 | all 6 monsters + 4 crates | 4 cosmetics + 4 crates | 13 crates |
| 20 | all 6 + 17 crates | 5 cosmetics + 12 crates | 27 crates |

What this shows: before about 7 hours a Coin spent on one sink is a Coin not spent on the others (monster 1 costs 1.1 crates or 0.75 titles); the Collector has the roster at 7 hours, the Stylist a different style, the Gambler none of it. After the roster is complete Coins flow to cosmetics and crates, which fixes the "grinders pile up Coins with nothing to buy" red flag in the current report (the 50,000 unspent Coin grinder). The numbers are expected values, not a model of real human choices; real telemetry (what players buy first) is the real test.

## 7. Robux -> Coins packs (PROPOSED, never final, not live)

Base rate 10 Coins per Robux; bonus rises with pack size.

| Pack | Robux | Base Coins | Bonus | **Total Coins** | Coins per Robux | Worth (minutes of average play) | Robux to buy all six monsters with this pack size |
|---|---|---|---|---|---|---|---|
| SMALL | 50 | 500 | +0% | 500 | 10.0 | 56 | 400 (8 packs) |
| MEDIUM | 150 | 1,500 | +10% | 1,650 | 11.0 | 184 | 450 (3 packs) |
| LARGE | 400 | 4,000 | +20% | 4,800 | 12.0 | 536 | **400** (1 pack, 950 Coins left) |
| HUGE | 800 | 8,000 | +30% | 10,400 | 13.0 | 1,162 | 800 (1 pack, 6,550 left) |

One hour of average play is worth about 54 Robux at the SMALL rate and 45 at the LARGE rate. The whole Coin-monster set costs about R$400 (LARGE) against about 7 hours of play; the curve is a mild volume discount (up to 30 percent) rather than a steep one. Whether a large pack should exist at all in a game with a 9-15 audience, and the actual Robux price points, are owner decisions.

## 8. What is NOT proposed

- No change to `MatchRewardConfig`, `MetaRewardConfig`, `ChallengeConfig`, `MasteryConfig` or `CosmeticPricing`. `EconomyConfig.VERSION` is not bumped, because nothing earns or spends differently in production.
- No wiring: `LaunchCatalogPricing` is required only by its spec and the simulation; it is not in `EconomyConfig.DOMAINS`.
- No Developer Products, no store UI, no crate content.

## 9. Open questions for the owner

1. **May Coins be sold, and may crates be paid random items?** `MONETIZATION_GROUNDWORK` §2 currently forbids both, and ECONOMY §18 leaves "Can Coins ever be bought with Robux?" UNRESOLVED. This proposal needs both answered yes, with PolicyService gating (see CRATE_AND_COSMETICS_RULES §9).
2. **When can a player first buy a Coin monster?** A new player owns all four launch monsters only at Level 5 (about 50 minutes for a regular, 69 for a new player in the existing report). If purchases open at Level 5, the first purchase is effectively at 50-70 minutes, not 39. Options: open the shop for monsters at Level 4, keep the Level 5 gate and accept it, or lower rung 1 (for example 350).
3. **Is it acceptable that monsters 5-10 are effectively purchasable with Robux** (about R$400 for all six), given every one is also earnable in about seven hours of play and all ten are sidegrades?
4. **The three price points to confirm:** monster ladder 450 to 840, crate 400, and the four pack sizes and bonuses. The sim says they hit the 30-45 / 45-90 minute targets for an average player; the owner picks the trade-off between a fast and a slow roster.
5. **Do crates open with Coins only,** or may a crate be sold directly for Robux? (Robux crates are the same policy case and are not designed here.)
6. **Direct-purchase price of a crate item** relative to the crate: at least a duplicate-protected set's expected cost, or a flat multiple?
7. **Weekly challenges and Battle Pass Free-track Coins** were excluded; adding them would shorten every unlock by roughly 10-15 percent. Keep them out of the unlock targets, or count them?
8. **Does a losing player still reach the monsters in a reasonable time?** At 2 hours per late monster for low-skill players, is the 9-hour full-roster path acceptable, or should a catch-up (for example a small guaranteed Coin floor per round) be added? It is not in this proposal.
9. **Ledger and idempotency:** a Coin-monster purchase should reuse `Meta/CoinSpend` (one transaction, ledger key `unlock:monster:<id>`) and a per-count price lookup on the server; confirm before implementation.

## 10. Reproduce

```
node tools/balance/run-balance.mjs --scenario launchEconomy
node tools/balance/run-balance.mjs --scenario launchEconomy --sessionMinutes 30
node tools/tests/run-luau-tests.mjs LaunchCatalogPricing
```

Output: `tools/balance/output/production/launchEconomy.json` (gitignored). Not part of `--report`'s generated BALANCE_REPORT.
