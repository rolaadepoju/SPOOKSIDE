# Ranked system

Ranks, the rating formula, placements, matchmaking, protections and results presentation. Back to [[00_HOME]]. Flow: [[PLACE_AND_MATCH_ARCHITECTURE]] §6. Data: [[PLAYER_DATA_AND_PROGRESSION]].

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**. Every number on this page is TUNABLE unless marked otherwise. The launch spec (ladder, rating model, placements, matchmaking sizes) was owner-locked on 2026-10-18 and replaced the earlier RP / Night Fare model (profile schema v5).

Code: `src/shared/Ranked/RankedMath.luau` (rating, ladder), `Ranked/RankedSummary.luau` (what a player sees of their standing), `Profile/MatchSettlement.luau` (applies it), `Seasons/RankedSeasonRollover.luau`, `Matchmaking/RankedQueue.luau` + `server/Platform/RankedStore.luau` (queue), UI `client/UI/Screens/Hub/RankedPanel.luau` + `shared/UX/RankedView.luau`. Specs: `tests/Ranked.spec.luau`, `Matchmaking.spec.luau`, `PlatformRanked.spec.luau`.

## 1. Access (LOCKED rules, TUNABLE thresholds)

- Unlock: **Level 10**, tutorial complete (the Beginner flag or The First Knock, including grandfathered profiles) and **10** official Casual matches (LiveConfig `ranked.*`).
- No Robux shortcut, ever.
- Ranked Keep the Pumpkin is **solo queue** (parties are refused). Team Ranked modes (Capture, FUTURE) may allow parties.
- No random join-in-progress. The original player may reconnect within the window.
- Ranked never uses the Hub's public Casual round: it always travels to a reserved Match server.

## 2. Ladder (LOCKED names and order)

```
UNRANKED (until 5 placement matches are done)
BRONZE III · BRONZE II · BRONZE I
SILVER III · SILVER II · SILVER I
GOLD III · GOLD II · GOLD I
PLATINUM III · PLATINUM II · PLATINUM I
DIAMOND III · DIAMOND II · DIAMOND I
MASTER
NIGHTMARE
SPOOKSIDE LEGEND
```

Lowest to highest. **III is a tier's entry division and I its top one** (owner decision, 2026-10-18; the old Wick/Ember/Lantern/Haunted/Crowned ladder and the interim "I is lowest" numbering are superseded). The visible rank is derived from the hidden rating with fixed thresholds (50 points per division; the start rating 1000 is Gold III):

| Rank | Rating | Rank | Rating |
|---|---|---|---|
| Bronze III | < 750 | Platinum III | 1150 |
| Bronze II | 750 | Platinum II | 1200 |
| Bronze I | 800 | Platinum I | 1250 |
| Silver III | 850 | Diamond III | 1300 |
| Silver II | 900 | Diamond II | 1350 |
| Silver I | 950 | Diamond I | 1400 |
| Gold III | 1000 | Master | 1450–1549 |
| Gold II | 1050 | Nightmare | 1550–1699 |
| Gold I | 1100 | Spookside Legend | 1700+ |

Why 50-point divisions: a converged season spreads ratings over roughly ±200 around the start (balance sim: P10 ≈ 790, median ≈ 1000, P90 ≈ 1220, top ≈ 1570), so 100-point divisions left Diamond and above empty. Spookside Legend opens at 1700, 130 above the best simulated rating and +700 over the start: with K 32 and a ±30 per-match clamp it needs a long run of top finishes against strong lobbies, so it is reached by a handful of players a season and never by volume (the season rollover also pulls every rating 25% back toward 1000). It is a rating band, not a top-N gate. NEEDS TELEMETRY. Thresholds are config in `RankedMath.CONFIG`; the visible rank is always recomputed from the rating, so retuning moves everyone on their next result (the Hub view recomputes it at once).

Stored names: `Ranked.Rank`, `Ranked.PeakRank` and each `History` record's `PeakRank` hold display names, so profile schema **version 7** renames them rung for rung (the v6 "Bronze I" is now "Bronze III", Haunted → Master, Crowned → Nightmare; a Crowned rating at or above 1700 is shown as Spookside Legend). The rating itself never moves. `ProfileMigrations` carries the v6 ladder as frozen history so a v5 profile never renames twice.

Badge art: one mapping table `RankedView.BADGES` (badge key → image id, 0 = the ink/text badge), keys `rank_<tier>_<1|2|3>` (the digit is the division numeral: `rank_gold_3` is Gold III) and `rank_master`, `rank_nightmare`, `rank_spookside_legend`. Source files: `art/launch/ranked/v2/badges/128/rank_<key>_128.png`. Real art replaces the 0s; nothing else changes.

## 3. Rating (LOCKED structure)

One hidden continuous rating per player (`Ranked.MMR`, start **1000**). After each **rated** Ranked match, a pairwise Elo-style free-for-all update over the final placements:

```
for each opponent j:   actual_j   = 1 if I finished above j, 0.5 if tied, 0 if below
                       expected_j = 1 / (1 + 10 ^ ((R_j − R_me) / 400))
delta = clamp( round( K · Σ (actual_j − expected_j) / (N − 1) ), ±MAX )
```

| Setting | Value |
|---|---|
| K | **64** during the 5 placement matches, **32** after |
| Per-match clamp | ±60 during placements, ±30 after |
| Minimum rated lobby | **4** players (fewer: unrated, no change, no placement progress) |
| Rating floor | 0 |

- **Placement only.** Raw Pumpkin score, possession or any other stat is not an input; only finishing order is.
- **Lobby-size normalization.** Dividing by N − 1 makes a match worth the same in a 4- or 16-player lobby: winning an even lobby is +K/2 (+16) either way, last is −16.
- **Symmetric.** In a lobby at equal K the deltas sum to zero up to rounding; every seat is judged against the same rating snapshot read when the match settles (`RankedContext.mmrByUser`).
- **Abandon / disconnect / no-show = last place**: below every finisher, tied (0.5) with other leavers. A failed teleport is *excused*: no entry, no result.
- **AFK guard:** a player who did not take part (`participated = false`) can lose but never gain.
- **Placements:** UNRANKED until 5 rated matches, then the rank is the rating's rung (results show "placed"). A new season restarts placements (§5).

Even-lobby delta by placement after placements: 16 players `+16 +14 +12 +10 +7 +5 +3 +1 −1 −3 −5 −7 −10 −12 −14 −16`; 8 players `+16 +11 +7 +2 −2 −7 −11 −16`; 4 players `+16 +5 −5 −16`.

### 3.1 Exactly once

`MatchSettlement.settle` applies the rating under the ledger key `ranked:<MatchId>:rp` (the key name predates the rating model) in the same profile write as everything else, so a retried save, a duplicated relay or a crash between the Match server and the owning server can never apply a result twice ([[PERSISTENCE]] §6). A result from a season the profile has already closed is recorded but moves nothing.

### 3.2 What is saved (profile schema v5)

`Ranked = { SeasonId, MMR (the rating), Rank, PlacementsPlayed (0..5), Matches, Wins, TopFinishes (this season's rated matches), PeakRank, History = { SeasonId, PeakRank, FinalRating } }`. Lifetime totals stay in `RankedStats`. Match history carries `RatingDelta`. Migration 5 (one-way): RP removed, MMR kept as the rating, rank and peak re-derived (old PlacementsPlayed capped at 5), season counters seeded from `RankedStats`, history keeps season and peak with the current rating as `FinalRating`, old `RPDelta` dropped.

The raw rating never leaves the server in a view: the Hub gets `RankedSummary` (rank, placements, points into the current division, next rank, season counters).

## 4. Matchmaking (LOCKED shape, TUNABLE numbers)

Cross-Hub MemoryStore queue (`RankedStore`, [[PLACE_AND_MATCH_ARCHITECTURE]] §6):

- **Duplicate protection:** every member's `u:` key is claimed atomically before a ticket exists (two tabs, two Hubs, Play Again racing a Hub). The home server refreshes the ticket and its `u:` keys every 10 s.
- **Stale cleanup:** a queued ticket not refreshed for 35 s (home server crashed) is never put in a lobby; the matchmaker sweeps it and frees its `u:` keys.
- **Rating window:** a ticket accepts opponents within 150 rating, widening 5 per second waited, up to 600; both tickets' windows must accept the gap.
- **Lobby sizes (launch population, never require 8):** 16 forms at once; ≥ 8 once the oldest ticket waited 20 s; ≥ 4 after 50 s. A reserved match starts with at least `min(4, lobby)` loaded players.
- **Cancel:** any time before a match claims the ticket (then `BUSY`). Leaving the Hub cancels.
- **Assignment:** one leased matchmaker per mode commits a lobby only if every ticket flips queued → matched atomically (rolled back otherwise), reserves a Match server, registers the expected roster and writes assignments that the home servers poll and teleport.
- **Teleport failure:** after the coordinator's retries give up, the Match server is told (`f:<MatchId>:<UserId>`) and excuses the player; the ticket and `u:` key are cleared and the client gets `queue {state = "idle", reason = "teleportFailed"}` plus `teleportFailed`. They can queue again at once.

## 5. Seasons

`SeasonCatalog.SEASONS` holds the launch season **S1 "Haunted Harvest"**, 2026-10-18 → 2026-12-13 (56 days), Ranked season id `S1`. A server reads its Ranked season at start (`PlatformServer.defaultEnvironment(now)`); matches are queued and settled under it. Rollover (`RankedSeasonRollover`, once per profile on arrival): the finished season goes to `History` (peak rank, final rating), the rating compresses toward 1000 keeping 75% of the distance, rank and peak return to UNRANKED with 5 new placements, season counters reset. Season rewards (FUTURE) go through the reward ledger keyed `rankedSeason:<SeasonId>:<UserId>`, gated on `RankedMath.rankOrder(PeakRank)`.

## 6. Flow and presentation

Hub → Ranked tab → **QUEUE** → searching (elapsed time, **CANCEL**) → match found → travel card → reserved Match server → staging → Keep the Pumpkin → results → back to the Hub (or Play Again straight into the queue).

- Hub Ranked tab: current rank (or UNRANKED with placements n/5), progress through the division ("12 / 50 to Gold III"), season name, this season's matches / wins / top 3, QUEUE or CANCEL, and the eligibility checklist while locked.
- Results: a rank slip on the rewards sheet with the rating delta (+16) and the rank, stamped PROMOTED / DEMOTED / PLACED on a change; placements show "Placement 3 / 5"; an unrated small lobby says so.

## 6a. DEV ONLY: one-account live test (private dev universe)

The owner tests Ranked end to end with one developer account. Two dev-only pieces make that possible; neither can act in production:

- `devRankedMinPlayers = 1` on the private-dev entry of `Roblox/PlaceConfig`. `PlaceDirectory.matchEnvironment` passes it on only when the environment is `private-dev`, and `RankedQueue.lobbyMin` checks the name again: there, a Ranked lobby of one forms after `RankedQueue.DEV_FILL_SECONDS` (10 s) and its reserved Match server starts with one (`minPlayersToStart`). `tools/roblox/build-dev-places.mjs --env production` refuses a production entry that carries it.
- `/spk test-ranked-ready` (`Profile/DevRankedProfile`, guarded like the tutorial tools: an allow-listed developer on a live private-dev server with `dev`-scope profiles, or Studio with session-memory profiles) raises the speaker's own level to the unlock level, marks the tutorial done and raises official Casual matches to the minimum. The rating and placements are untouched.

A match under the rated minimum (4) settles normally (XP, Coins, stats, history, exactly once) but is **UNRATED**: no rating change, no placement used, rank unchanged; the results slip is stamped NOT RATED with "Not rated: fewer than 4 players. Rank unchanged." Specs: `tests/DevRanked.spec.luau`.

## 7. Anti-collusion (LOCKED intent)

- FFA Ranked is solo queue.
- Repeated co-queueing of the same small group is flagged (FUTURE analytics).

## 8. Known limits (launch)

- A Hub that crashes after its players were matched leaves them as no-shows (charged last place); the 35 s stale window only protects tickets not yet matched.
- A long-lived server keeps the season it started with; S1 ends 2026-12-13, by which time servers have been replaced.
- Cross-server flows (two Hubs, reserved Match server, teleports) are covered by headless specs with fakes; they need a live private-universe test.
