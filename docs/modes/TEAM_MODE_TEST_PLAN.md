# Team-mode test plan

Future deterministic test matrices for Capture and Hoard. **Nothing here is implemented yet.** The pure logic and its specs are Phases A, B and E of [[TEAM_MODE_IMPLEMENTATION_HANDOFF]]. Rules under test: [[CAPTURE_DESIGN]], [[HOARD_DESIGN]], [[TEAM_MODE_SHARED_RULES]]. Back to [[TEAM_MODES]].

## 0. Layers

| Layer | Where | How |
|---|---|---|
| **P (pure)** | `tests/*.spec.luau` against pure `src/shared/Modes/*` modules | `node tools/tests/run-luau-tests.mjs`, in CI. Inputs are semantic events plus server time, so every case is exact and repeatable. |
| **H (headless integration)** | `tests/*.spec.luau` driving the pure modules through the existing fakes (`tests/Fakes`) and `MatchResult`/`TeamResult`/`Eligibility` | Same runner; covers the result, settlement and progression seams without the engine |
| **S (Studio)** | Roblox Studio through the MCP, multi-client where needed | Physics, replication, grab contests, presentation and HUD. Results are recorded per [[TESTING]] conventions. Never claimed without a run. |

Conventions:

- Time is server seconds from `Live` start. "Step" means one server simulation step, and **same step** means the same `now`.
- Players are `u1…u16`. Capture teams are T1 and T2. Hoard teams are T1–T4.
- `P_T` is team T's Capture pumpkin. `H_T` is team T's hoard.
- Every P case also asserts the **emitted events**: type, payload and strictly increasing `seq`.

## 1. Shared team-mode tests

| ID | Layer | Setup | Action | Expected |
|---|---|---|---|---|
| SH-01 | P | 16 solo players, 2 × 8 | `TeamAssignment.assign` twice | 8/8 and identical results (existing spec; extend for kit mapping) |
| SH-02 | P | A party of 4 plus 12 solos, 4 × 4 | assign | The party on one team, 4/4/4/4, `splitParties` 0 |
| SH-03 | P | 15 players, 2 × 8 | assign | 8/7 |
| SH-04 | P | 15 players, 4 × 4 | assign | 4/4/4/3 |
| SH-05 | P | Carrier u1 (T1), enemy u9 | u9 light hit at 10.0, light hit at 11.5 | The first `Jostled{count=1}`, then `Fumbled` at 11.5 with stop credit to u9 and stop assist to nobody (same player) |
| SH-06 | P | Carrier u1 | Light hits at 10.0 (u9) and 13.1 (u10) | No fumble: the first Jostle expired at 13.0 |
| SH-07 | P | Carrier u1 picked up at 10.0 (protection to 10.8) | Light hits at 10.2 and 10.9 | No fumble: the first hit landed during protection and doesn't count |
| SH-08 | P | Carrier u1 | Heavy hit at 10.9 after protection | Drop at once (`cause = heavy`) |
| SH-09 | P | Carrier u1 (T1), teammate u2 | u2 light hits u1 twice | No Jostle, no knockback event (friendly fire off) |
| SH-10 | P | Phased Ghost carrier | Light hits during the phase | No Jostle (existing light-hit immunity) |
| SH-11 | P | Loose own-tagged and enemy-tagged pumpkins at equal distance from u1 | u1 grabs | Targets the own-tagged pumpkin (a return) |
| SH-12 | P | A loose pumpkin; owner u1 and enemy u9 both grab in the same step, at distances 3.0 and 2.9 | resolve | u9 wins (closest) and carries; u1 denied (`lost contest`) |
| SH-13 | P | The same at exactly equal distance | resolve with step index k | The winner equals `GrabArbiter.pickWinner` for seed k; identical across reruns |
| SH-14 | P | u5 disconnects at 100 and reconnects at 130 | rejoin | Same team; seat held; `team_assigned{reason=rejoin}` |
| SH-15 | P | u5 leaves at 100 and returns at 175 (hold 60 s), and their team was refilled by join-in-progress | rejoin | Treated as a new joiner on the smallest team |
| SH-16 | P | Join-in-progress with teams 8/7 | join | Goes to the team of 7 |
| SH-17 | P | Join-in-progress with teams 7/7, score T1 2 – T2 1 | join | T2 (fewer captures) |
| SH-18 | P | A party of 3 joining Capture at 7/6 | join | Refused (`noRoomForParty`): no team has 3 seats |
| SH-19 | P | One step with a returning arrival, a carrier entering the Hearth, and the clock reaching 0 | step | Order: arrival, then capture, then clock; the capture counts (§15) |
| SH-20 | P | Duplicate semantic event (same `seq`) delivered twice to a consumer | consume | Applied once |
| SH-21 | P | A stale event (`seq` lower than the last applied) | consume | Ignored; no state change |
| SH-22 | H | Custom match, any team-mode result | settle through `Eligibility`/`ProgressionPolicy` | Zero XP, Coins, Mastery, Battle Pass XP, challenges, stats, leaderboards, RP (extends the existing Custom spec) |
| SH-23 | P | The repetition guard: pumpkin id X moves T1→T2→T1→T2 within 40 s | credit | The third and later moves give no individual credit; team state updates |
| SH-24 | S | 2 clients, one per team | dash each other | Knockback; friendly dash on a teammate does nothing |

## 2. Capture tests

| ID | Layer | Setup | Action | Expected |
|---|---|---|---|---|
| CA-01 | P | Both home | u9 (T2) grabs `P_1` at 5.0 | `P_1` CARRIED by u9; Candle ends at 65.0; `PumpkinStolen` |
| CA-02 | P | `P_1` home, rearming until 8.0 | u9 grabs at 7.0 | Denied (`rearming`) |
| CA-03 | P | Both home | u1 (T1) grabs `P_1` | No-op, no event |
| CA-04 | P | **Simultaneous pickups:** `P_2` loose; u1 (T1, 4.0 studs) and u3 (T1, 4.0 studs) grab in one step | resolve | One winner by the seeded tie; the other is denied |
| CA-05 | P | **Simultaneous pickups of different pumpkins:** `P_1` and `P_2` loose; u1 grabs `P_2` and u9 grabs `P_1` in one step | resolve | Both succeed independently |
| CA-06 | P | **Own pumpkin missing:** u1 carries `P_2`; `P_1` carried by u9 | u1 enters the T1 Hearth | No capture; `CapturePending{T1,u1}`; score unchanged |
| CA-07 | P | CA-06 continues: u2 fumbles u9, u3 grabs `P_1` (return) at 40.0 | step to 41.25 (arrival) | At the arrival step `P_1` is home (rearming) and u1 is still in the Hearth: `Captured{T1}`; score 1–0; `P_2` RETURNING{scored} |
| CA-08 | P | CA-06, but u1 left the Hearth before `P_1` landed | arrival | No capture; the pending state ended silently; capture happens when u1 re-enters |
| CA-09 | P | **Simultaneous captures:** both pumpkins carried, both carriers in their Hearths (regulation) | step | Neither captures (proof: both own pumpkins away) |
| CA-10 | P | **Simultaneous captures in Sudden Death** (home rule lifted) | both carriers enter their Hearths in one step | Both +1; still tied; both pumpkins RETURNING{scored}; Sudden Death continues; same clock |
| CA-11 | P | **Dropped objective:** u9 carrying `P_1` fumbles at 20.0; nobody grabs | step to 32.0 | RETURNING{idle} at 32.0 (`LOOSE_RETURN` 12) |
| CA-12 | P | Dropped `P_1`; T2 u10 re-grabs at 25.0 and drops at 30.0 | step | Idle timer restarts at 30.0; the Candle still ends at 65.0 (never resets) |
| CA-13 | P | `P_1` stolen at 5.0 and passed or dropped repeatedly | reach 65.0 | RETURNING{candle} at 65.0, whatever the state |
| CA-14 | P | `P_1` loose 22 studs from its stand | u1 grabs | Returned with return credit (≥ 15 studs) |
| CA-15 | P | `P_1` loose 6 studs from its stand | u1 grabs | Returned, **no** return credit |
| CA-16 | P | `P_1` thrown by u9 (in flight) | u1 grabs in flight | Returned plus interception bonus |
| CA-17 | P | **Disconnect carrier:** u9 carrying `P_1` disconnects at 30.0 at a valid position | step | `P_1` LOOSE at the last position with zero velocity; `PumpkinDropped{disconnect}`; no credit |
| CA-18 | P | u9 disconnects while carrying, at an invalid position (inside geometry or out of bounds) | step | RETURNING{correction} |
| CA-19 | P/S | **Reconnect carrier:** u9 rejoins at 60.0 | rejoin | T2 again; not carrying (the pumpkin dropped at disconnect); join spawn and protection; personal stats kept |
| CA-20 | P | **Out-of-bounds objective:** `P_2` loose falls below kill height | step | RETURNING{outOfBounds} at once; rearm 3 s |
| CA-21 | P | `P_2` comes to rest on `NoRest` at 50.0 | step | RETURNING{noRest} at 53.0 |
| CA-22 | P | Carrier u1 (with `P_2`) falls out of bounds | step | `P_2` RETURNING{outOfBounds}; u1 repositions to a T1 spawn |
| CA-23 | P | A capture at 100.0 | step | Score +1; `P_2` lands at 101.25 rearming until 107.25 |
| CA-24 | P | T1 reaches 3 at 300.0 | step | Match ends (`target`); no further transitions accepted |
| CA-25 | P | **Score at exact clock end:** u1 captures in the step where the clock hits 480.0, making 2–2 | step | The capture counts (objectives before clock), then tied, so Sudden Death |
| CA-26 | P | At 480.0: 2–1 to T1, `P_1` home | clock | T1 wins (`timer`) |
| CA-27 | P | At 480.0: 2–1 to T1, `P_1` carried by T2 | clock | **Last Stand** to at most 510.0 |
| CA-28 | P | Last Stand; `P_1` returned at 495.0 | step | T1 wins (`lastStand`) at the RETURNING start, not the arrival |
| CA-29 | P | Last Stand; T2 captures at 500.0 | step | 2–2, so Sudden Death at once (max to 620.0) |
| CA-30 | P | Last Stand; nothing happens | 510.0 | T1 wins |
| CA-31 | P | At 480.0: 2–1 to T1, `P_1` loose near T2's Hearth | clock | Last Stand (loose counts as away) |
| CA-32 | P | At 480.0: 3–1 impossible (would have ended); 2–0 with `P_1` away | clock | T1 wins (a 2-point gap means no Last Stand) |
| CA-33 | P | **Overtime:** tied at 480; no capture | 600.0 | Draw (`completion = draw`) |
| CA-34 | P | Sudden Death; u1 carries `P_2` while `P_1` is away; u1 enters the T1 Hearth | step | Captures (home rule lifted); T1 wins |
| CA-35 | P | Any reachable sequence | run to the end | Match ends ≤ 630.0 (property test, §4) |
| CA-36 | P | **Duplicate event:** the same `Captured` (`seq` n) arrives twice at stats or presentation | consume | One capture counted |
| CA-37 | P | **Stale server event:** a drop for `P_1` with a `seq` older than the current CARRIED-by-u10 state | apply | Ignored; `P_1` stays carried by u10 |
| CA-38 | P | Disconnect during Sudden Death (the carrier leaves) | step | Normal drop rule; Sudden Death continues |
| CA-39 | P | T2 has 0 connected players from 200.0 | step to 230.0 | Forfeit; T1 wins (`forfeit`); join-in-progress could refill until 230.0 |
| CA-40 | P | Join-in-progress at 395.0 (cut-off 390.0 = 480 − 90) | admit | Refused (`cutoff`) |
| CA-41 | H | **Full 16:** 8v8 assignment, a scripted match (steals, passes, fumbles, 3 captures) | settle | Placement via `TeamResult.place`, winners first; `modeStats` counters match the event log; reward eligibility is Casual |
| CA-42 | H | **Odd team count:** 8v7, a scripted match | settle | Results valid; no team-size assumption breaks |
| CA-43 | H | **Custom progression zero:** a Custom Capture result | settle | Nothing granted, nothing persisted |
| CA-44 | P | Steal and immediate return inside 20 studs, repeated 5 times | credit | No steal credit (T1a never fires), no return credit |
| CA-45 | P | A capture with a relay of u1 (stealer, 25 studs), u2 (3 s), u3 (capture) | credit | Capture to u3; assists to u1 and u2 |
| CA-46 | S | 2–4 clients | Steal, pass, catch, interception, fumble by two dashes, grab-return, capture | Replicated states and HUD match the server events; no desync after a forced client disconnect |
| CA-47 | S | 16 clients (or the maximum the machine allows, recorded) | A full match on a greybox Capture map | No server errors; frame-time capture recorded (device performance is a separate later test) |

## 3. Hoard tests

| ID | Layer | Setup | Action | Expected |
|---|---|---|---|---|
| HO-01 | P | Opening at 0 | step | 8 SPROUTING (4 centre, 1 per border) → LOOSE at 5.0; ids 1–8 |
| HO-02 | P | 11 loose; the next wave of 4 | wave | 1 sprouts now; 3 wait and sprout as slots open (total supply unchanged) |
| HO-03 | P | Neutral pumpkin untouched from 10.0 | step to 35.0 | WILTED, then SPROUTING at a seeded centre or border point, then LOOSE at 40.0; same id |
| HO-04 | P | **Simultaneous deposits:** u1 and u2 (T1) both enter the T1 maw carrying, in one step | step | `H_1` +2; two `Deposited` events ordered by `userId` |
| HO-05 | P | **Simultaneous steals:** u5 (T2) and u9 (T3) grab at the `H_1` maw (pile 6) in one step | step | Closest wins, pile 5; the other gets "sealed for a moment"; after 1.0 s a retry can succeed |
| HO-06 | P | `H_1` pile 3 (the floor) | u5 grabs | Denied (`sealed`); pile stays 3 |
| HO-07 | P | `H_1` pile 4 | u5 steals | Pile 3; **Hoard count of T1 stays 4** (the stolen pumpkin is still theirs) |
| HO-08 | P | HO-07, then u5 banks at `H_2` | deposit | T1 count 3, T2 +1; `raidsCompleted` +1 for u5 |
| HO-09 | P | HO-07, then u5 fumbled; u1 (T1) grabs 20 studs from the maw | grab | RETURNING → `H_1` pile 4; recovery credit for u1 |
| HO-10 | P | HO-07, then u5 fumbled; nobody touches it for 8 s | step | Flies back to `H_1` |
| HO-11 | P | HO-07, then u5 fumbled; u9 (T3) grabs and banks at `H_3` | deposit | T3 +1, T1 −1; raid credit to nobody on T2; deposit credit to u9 (tag T1 → T3) |
| HO-12 | P | u1 (T1) at its own maw, pile 8 | grab | No-op (no withdrawal) |
| HO-13 | P | A T1-tagged pumpkin loose; u1 (T1) grabs it | grab | Always a return, never CARRIED. No CARRIED state ever has the carrier's team equal to the tag (also PR-01). |
| HO-14 | P | u1 (T1) throws a neutral pumpkin that enters the T1 maw in flight | step | `LobDeposited` to u1 |
| HO-15 | P | u5 (T2) throws a neutral pumpkin into the T1 maw | step | Nothing; it lands loose |
| HO-16 | P | **Disconnect carrier:** u5 carrying a T1-tagged pumpkin disconnects | step | LOOSE (tag T1) at the last position; 8 s owner return applies |
| HO-17 | P | **Loose objective reset:** a tagged pumpkin falls out of bounds | step | RETURNING to its hoard at once |
| HO-18 | P | A neutral carrier goes out of bounds | step | WILTED, then re-sprouts |
| HO-19 | P | **4-team tie at the bell:** counts 9/9/9/9 | bell | Sudden Harvest; 2 centre sprouts; join-in-progress closed |
| HO-20 | P | Sudden Harvest; T3 deposits at 495.0 | step | T3 strictly ahead, so T3 wins (`overtime`) |
| HO-21 | P | Sudden Harvest with counts T1 9, T2 9, T3 9, T4 8; T4 completes a raid on T1 | step | T1 8, T4 9: tied set {T2, T3, T4}, nobody strictly ahead; continues |
| HO-22 | P | Sudden Harvest runs out at 540 still tied | end | Tie-break: deposits, then raids against, then shared placement; deterministic |
| HO-23 | P | Counts 12/9/9/4 at the bell | bell | T1 wins; T2 vs T3 decided by the tie-break chain (no overtime) |
| HO-24 | P | At the bell, u5 carries a T1-tagged pumpkin | bell | It counts for T1 |
| HO-25 | P | At the bell, u5 carries a neutral pumpkin | bell | Counts for nobody |
| HO-26 | P | A deposit on the final step | step | Counts (objectives before clock) |
| HO-27 | P | **Team elimination through disconnects:** all of T4 leaves at 200 | step | `H_4` remains; raidable above the floor; T4's count stands; join-in-progress prefers T4 |
| HO-28 | P | Only T1 connected from 300.0 | step to 330.0 | Match ends on standings (`forfeit`) |
| HO-29 | P | **Objective duplication:** inject the same pumpkin id as both BANKED and CARRIED | invariant check | Detected; corrected (tagged pumpkin returns to its hoard); error event; total supply unchanged |
| HO-30 | P | **Bank integrity:** a raid request against a pile of 0, or a deposit of an id already banked | apply | Refused; pile never negative; no id banked twice |
| HO-31 | P | Wave schedule over 480 s | run | Exactly 50 pumpkins created; waves at 0, 45 … 405, Witching at 420 |
| HO-32 | P | Join-in-progress at 425.0 (Witching Hour) | admit | Refused (`cutoff`) |
| HO-33 | H | **Full 16:** 4 × 4, scripted match | settle | `TeamResult` order by count; co-placement flag when the chain ends in a share; counters match events |
| HO-34 | H | 15 players (4/4/4/3), scripted match | settle | Valid result |
| HO-35 | H | **Custom progression zero:** a Custom Hoard result | settle | Nothing granted, nothing persisted |
| HO-36 | P | The repetition guard on raids between T1 and T2 with the same id | credit | No individual credit after the 2nd move in 60 s |
| HO-37 | S | 4 clients (one per team) | Wave pickups, deposits, a raid pop, a fumble, a recovery, a lob-in, Sudden Harvest | Replicated pile tiers, counts and HUD match the server |
| HO-38 | S | 16 clients (or the recorded maximum) | A full match on a greybox Hoard map | No server errors; recorded frame times |

## 4. Property (seeded random) tests: P layer

Random event sequences from a seeded generator, thousands of seeds per CI run. These mirror what `tools/mode-design/check.mjs` already asserts on the planning models, but against the production pure modules.

| ID | Mode | Invariant |
|---|---|---|
| PR-01 | Capture | Each pumpkin is in exactly one state; no carrier is on its own pumpkin's team |
| PR-02 | Capture | No capture in regulation while the capturing team's pumpkin isn't HOME (rearming included) |
| PR-03 | Capture | Every away-run ends ≤ `CANDLE_TIME` after its steal |
| PR-04 | Capture | The match ends ≤ regulation + Last Stand max + overtime max (630 s) |
| PR-05 | Capture | Scores never decrease and never exceed captures to win in regulation |
| PR-06 | Hoard | Conservation: created = banked + loose + carried + returning + sprouting + wilted, at every step |
| PR-07 | Hoard | No pile below 0; no raid takes a pile below the floor; no id in two places |
| PR-08 | Hoard | Hoard count = pile + own-tagged pumpkins out; standings derived only from that |
| PR-09 | Hoard | The match ends ≤ regulation + overtime max (540 s) |
| PR-10 | both | Same seed gives an identical event log (determinism) |
