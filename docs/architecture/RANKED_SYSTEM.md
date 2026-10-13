# Ranked system

Ranks, RP math, entry tax, protections and results presentation. Back to [[00_HOME]]. Flow: [[PLACE_AND_MATCH_ARCHITECTURE]] §6. Data: [[PLAYER_DATA_AND_PROGRESSION]].

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**. Every number on this page is TUNABLE unless marked otherwise.

## 1. Access (LOCKED rules, TUNABLE thresholds)

- Unlock target **Level 10**, plus tutorial complete and a minimum number of official Casual matches (TUNABLE, e.g. 10).
- No Robux shortcut, ever.
- Ranked Keep the Pumpkin is **solo queue** to reduce collusion. Team Ranked modes (Capture, FUTURE) may allow parties.
- No random join-in-progress. The original player may reconnect within the window.

## 2. Ranks (LOCKED ladder shape, names and thresholds TUNABLE)

```
Bronze III · Bronze II · Bronze I
Silver III · Silver II · Silver I
Gold III · Gold II · Gold I
Platinum III · Platinum II · Platinum I
Diamond III · Diamond II · Diamond I
Master
Nightmare
Spookside Legend
```

- Divisions are RP bands (working value: 100 RP per division up to Diamond I).
- Master and Nightmare are open RP bands above Diamond.
- **Spookside Legend** (UNRESOLVED direction): top N of the season leaderboard among players at or above a minimum RP.

## 3. RP formula (LOCKED structure)

```
Final RP = Placement + Objective Contribution + Personal Impact + Lobby Adjustment
           − Rank Entry Tax (Night Fare) − Penalties
```

- **Placement is the strongest component** (LOCKED).
- Two players with the same placement can receive different RP (LOCKED).
- Performance (Objective + Impact) is **capped** (LOCKED); working cap ±15 combined.

### 3.1 Placement (gross shape, TUNABLE)

For a full 16-player lobby:

| Place | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| RP | +70 | +58 | +50 | +42 | +34 | +28 | +22 | +16 | +10 | +5 | 0 | −6 | −12 | −18 | −24 | −30 |

Smaller lobbies map each placement onto the 16-slot curve by relative position (1st stays 1st, last stays 16th, interpolated between), so a 10-player lobby is not more generous or harsher than a full one.

### 3.2 Objective Contribution and Personal Impact (Keep the Pumpkin)

Counted: score actually produced, meaningful possession, possession efficiency, successful steals, forced drops, meaningful charged throws (that hit or lead to a steal), objective recoveries, impactful attack events (a hit that causes a drop or a steal within the contribution window), activity.

**Not** counted: raw attack spam, useless pickups, distance walked, intentional stat farming (repeated low-value events are diminishing).

Each counter is normalized against the lobby (the player's value against the lobby average, capped at 3×), so it scales with lobby size and match length. Objective is capped at ±10 and Impact at ±5. The exact coefficients stay server-side and are never shown. Code: `src/shared/Ranked/Contribution.luau` (also the MMR lobby adjustment); scenarios A–F in `tests/Ranked.spec.luau`.

### 3.3 Lobby adjustment

Hidden MMR per player. Beating a stronger lobby than your MMR expects earns a little more; a weaker lobby a little less. Working cap ±10. MMR moves separately from RP (Elo-style expected placement).

### 3.4 Rank Entry Tax: the **Night Fare** (working name)

Each match costs RP up front, rising with rank:

| Tier | Bronze | Silver | Gold | Platinum | Diamond | Master | Nightmare | Legend |
|---|---|---|---|---|---|---|---|---|
| Night Fare | 0 | 4 | 8 | 12 | 16 | 20 | 24 | 28 |

**HARD RULE (LOCKED):** no rank may be a system where winning barely breaks even. With the working numbers at Nightmare (fare 24):

| Place | Net from placement |
|---|---|
| 1st | +46 (strong) |
| 2nd | +34 (clear) |
| 3rd | +26 (meaningful) |
| 4th–6th | +18, +10, +4 (may gain) |
| 7th–11th | −2 to −24 (mid-pack dangerous) |
| 12th–16th | −30 to −54 (painful) |

A headless test enforces this shape against the config (`src/shared/Ranked/RankedMath.luau`, `tests/Ranked.spec.luau`): at every tier 1st ≥ +30 net, 2nd > 3rd > 0, and the bottom place is negative.

### 3.5 Penalties

- **Abandon:** leaving without reconnecting before the window ends: the worst placement result plus an abandon penalty (working −20), no performance bonus.
- **AFK / carry protection (LOCKED intent):** insufficient participation (no meaningful objective or impact events across the match, server-measured activity below threshold) blocks positive RP: the result is clamped to `min(result, 0)`. The Night Fare still applies. Players cannot climb by existing in a match.
- **Demotion protection (TUNABLE):** a short grace at a division floor; never at Master and above.

### 3.6 Placement matches (TUNABLE)

New season / new player: N placement matches seed MMR with wider swings; rank shows after placements.

## 4. Seasons (FUTURE)

`SeasonId` on the profile. Season reset compresses MMR toward the middle and places RP by a soft reset table. Season rewards (title, banner, cosmetic by peak rank) go through the reward ledger with key `rankedSeason:<SeasonId>:<UserId>`.

## 5. Results presentation (LOCKED content)

Player-facing breakdown shows the high-level math only:

```
Placement            +58
Objective Performance +6
Impact                +3
Lobby Adjustment      +2
Night Fare           −24
────────────────────────
Total RP             +45
```

Never show micro-coefficients. Promotion and demotion get a strong dedicated presentation ([[PRESENTATION_ARCHITECTURE]], ResultsPresentation).

## 6. Anti-collusion (LOCKED intent)

- FFA Ranked is solo queue.
- Repeated co-queueing of the same small group is flagged (FUTURE analytics).
- Contribution counters ignore events between the same two players repeated in a short window (feeding detection, FUTURE).

## 7. Simulation findings (2026-10-13, BASELINE)

The balance simulator ran a 960-player season through the real `MatchSettlement` ([[ECONOMY]] §17, [BALANCE_REPORT](../balance/BALANCE_REPORT.md)). With the working numbers: the locked placement shape holds at every tier (Nightmare 1st +46, 2nd +34, 3rd +26, 9th −14, 16th −54 net before performance); repeated 8th/9th at Master and above loses RP; an AFK player stays at 0 RP; rank follows hidden skill (Spearman ≈ 0.83). Average-skill players still climb with volume (≈ +500 RP across a season from three times the matches) because the Night Fare overtakes average placement points only around Diamond: an expected property of a fare ladder, not changed, marked NEEDS TELEMETRY. No RP number was changed.

