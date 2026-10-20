# Capture the Pumpkin: multi-client Studio run (2026-10-19)

| Field | Value |
|---|---|
| Build | working tree after `a7cf4c18` plus the join-in-progress and Ending fixes below, place `last-train-test-v2.rbxlx` (`last-train.project.json`, workspace `DevMode = capture_the_pumpkin`) |
| Environment | Roblox Studio "Server & Clients": 1 server + 2 clients, then Test → Add Clients (+2) during Live = 4 real clients (2v2) |
| Map | Last Train, TEMP greybox (kit not imported) |
| Input | Each client's own `GameplayInput` actions (Grab, Dash) fired in its own client DataModel; teleports from the server DataModel to stage positions |
| Observation | Server event recorder on `MatchState.CaptureEvents`, pumpkin attributes, server console |

A first run on the earlier build (`last-train-test.rbxlx`, 2 clients then +2) found the join-in-progress bug below; the second run verifies the fix and repeats every check.

## Results

| Scenario | Expected | Observed | Result |
|---|---|---|---|
| Team draw at the lock | 1v1, opposite pods | Player1 team 2 at (159, -73), Player2 team 1 at (-159, -91) | PASS |
| Steal (enemy stand) | CARRIED, steal credit after 20 studs | `PumpkinStolen`, `Credit steals` | PASS |
| Own pumpkin on its stand | refused | own-team grab on HOME: holder stays 0 | PASS |
| Fumble (2 enemy light hits in 3 s) | carrier drops | two `dash … LIGHT [carrier x1.3]` 1.45 s apart, `Jostled` 1 and 2, `PumpkinDropped cause=fumble`, `Credit carrierStops` | PASS (both runs; second run by a join-in-progress player) |
| Interception | enemy throw caught in flight by the owners returns it | `PumpkinThrown`, `PumpkinReturned interception=true reason=recovered`, `Credit returns` and `Credit interceptions` | PASS |
| Loose idle return | home after 12 s | LOOSE → HOME without input | PASS |
| Candle | home 60 s after the steal, warning at 10 s | `CandleWarning secondsLeft=10` at 450.8, `PumpkinReturned reason=candle` at 460.8 (steal 400.8) | PASS |
| Capture and rearm | score, 6 s rearm | `Captured scores=[0,1]`, HOME_REARMING → HOME | PASS |
| Tie at regulation | straight to overtime, 120 s, draw | 1-1 at 526.9 → OVERTIME → `draw` at 647.0; results `teamOutcome.kind = draw` | PASS (first run) |
| Last Stand | leader by 1 with its pumpkin away → 30 s Last Stand | 0-1 with Bone's pumpkin carried at 524.2 → `PhaseChanged LAST_STAND endsAt=554.2` | PASS |
| Equaliser in Last Stand | → overtime | Moon capture at 530.0 (1-1) → `PhaseChanged OVERTIME endsAt=650.0` | PASS |
| Overtime capture | wins | Bone capture at 545.0 → `MatchEnded outcome win team 2 reason overtime` | PASS |
| Team-outcome placement | the winners place first whatever their score | Bone players placed 1 and 2 (11, 9) above Moon's 13 | PASS |
| Join in progress (2 clients added during Live) | team with a free seat, body tagged, spawns in its team's area | first run: `SS_Team` set but body untagged and spawned on the shared Keep points (BUG); after the fix: Player3 team 1 at (-159, 91), Player4 team 2 at (159, 91), bodies tagged | FIXED, PASS |
| Joiners in the result | included | both joiners on the board; Player4 placed first | PASS |
| Friendly fire | a teammate's dash never knocks | 10 teammate dashes, 0 knocks (victim's `hitImmEnd` unchanged); the same player's dashes on an enemy in the same procedure knocked 2 of 2 | PASS (outcome). The server rejected the teammate contacts at the facing gate ("not in front"), so this run did not isolate the Knockback friendly filter itself |
| Next round | the loop continues | Rewards → Closed → monster select with all 4 players | PASS |
| Console | no script errors | none (engine asset-type warning for an id not in this repo) | PASS |

## Bugs found and fixed

1. **Join-in-progress team tag and spawn (real bug).**
   - Symptom: a player who joined during Live got `SS_Team`, but the body spawned after the team draw had no `team` attribute. Without it, friendly fire applies to them and the own-stand rule does not, and they spawned on the shared Keep points.
   - Fix: `MatchService` re-applies the team to every body born while Capture is staged (`CharacterAdded`). `MapWorld.fromMap` takes a per-actor spawn rule (`MatchService.spawnRule`), so joiners, respawns and out-of-bounds resets in Capture start in their own team's spawn group.
2. **Capture Ending stamp.**
   - Symptom: the Ending stamp read Keep scores, so every Capture round ended on "Time!".
   - Fix: it now names the winning team or a draw (`CaptureTeamView.endingText`, spec in `tests/CaptureHud.spec.luau`).
   - The stamp was not seen on screen in this run.

## Not verified

- The `MatchState.Completion` attribute stays `scoreTarget` for every Capture end. The rules' own completion (`draw`, `overtime`, `lastStand`, `target`) is in `CaptureEvents`, and the Ending stamp no longer reads the attribute.
- Not covered here:
  - a phone or a gamepad;
  - more than 4 clients;
  - party grouping (no Hub parties in an unconfigured place);
  - the art kit;
  - the Hub rotation.

Screenshot: `multiclient_stolen_hud.jpg` (a Moon client while its pumpkin is carried: STOLEN card, the toast, the timer).

## Ending stamp on screen (2026-10-20)

Last Train test place (`last-train.project.json`, `DevMode = capture_the_pumpkin`), solo Studio Play, round ended 0-0 with `/spk short`. The Ending phase lasts 1 s, so a client watcher cloned the live ScreenGuis 0.6 s into Ending; the frozen copy shows the real stamp **"DRAW!"** over the next round's monster select (`Studio_Capture_Ending_Draw_2026-10-20.jpg`; the texts read at that moment: `NEW MONSTER | DRAW!`). The winning variant ("Moon wins!") is the same label fed by `CaptureTeamView` (spec-covered); it was not put on screen in this run.
