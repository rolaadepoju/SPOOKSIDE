# Last Train: repeated Capture rounds and movement sweep (Studio, 2026-10-21)

Place: `last-train.project.json` built to `last-train-test.rbxlx` (the Last Train layout and kit, unconfigured Studio place), workspace `DevMode = capture_the_pumpkin`, map `DevMinPlayers = 1`. One player (the owner's Studio session). Server-side monitors read `MatchState` attributes and the `MatchState.Capture` JSON every 0.5 s; abilities were fired through the client's real `GameplayInput.Ability` and monsters swapped with the body's `mon` attribute (starter attack).

## Repeated Capture rounds — STUDIO VERIFIED (solo)

| Round | Result | Reset into the next round |
|---|---|---|
| 1 (`716ecf22`) | `/spk short` brought regulation forward (the overnight fix, live); 0-0 → OVERTIME → ENDED draw (`overtime`); Outro, Podium, Scoreboard, Rewards, Closed | new round id, 0-0, both pumpkins HOME, REGULATION, team re-assigned |
| 2 (`0c9e80d8`) | steal (enemy pumpkin CARRIED by the player) → carried home → **1-0**, the stolen pumpkin RETURNING → HOME_REARMING → HOME; ENDED **win team 1 (`timer`)** (lead 1, leader's pumpkin home: no Last Stand, by the rules) | new round id, 0-0, both HOME, no holder, full 8:00 regulation, team 1, no Lit Fuse |
| 3 (`cef9dadc`) | played to time | round 4 (`bc08714b`) started clean the same way |

Four consecutive rounds on one server with no stale score, holder, team or objective state. Not covered solo: Last Stand / opposing-team win / interception / Jostle (need two teams of players; spec-covered in `CaptureObjective.spec`, earlier 4-client run 2026-10-19).

## Movement sweep — STUDIO, partial

High collidable surfaces that are not NoRest (tops): boxcars 12.3, coal wagons 11.1, coal hills 11.0 / 12.2, pump houses 12.2, gantry deck 12.0 (ramped, intended), engine 14.0, tender 14.5, freight sheds 14.4, engine sheds / ticket yard 14.8, ticket offices 16.3, annexes 16.0, depots 28.4-28.6, water towers 30.6. Hall walls and lintels (18) are NoRest; the boundary walls are 40 high.

| Pass | Shots | Result |
|---|---|---|
| 1: each monster's ability from standing, beside each of 8 high surfaces (boxcar, freight shed, ticket office, engine shed, depot, water tower, coal hill, pump house), facing it | 80 (10 monsters × 8) | **no roof landing**; peak height: Vampire Bat Burst 10.6, Werewolf Pounce 6.7, all others ≤ 4.4 (lowest roof 11.0) |
| 2: jump + ability at the apex + a second press, 5 lowest roofs | 50 | **no roof landing**; the client jump does not lift a server-authoritative body, so mostly ground shots; **Gargoyle Stone Drop rose to 15.0** (above the boxcar roof) and landed on the floor beyond |
| 3: Gargoyle / Vampire / Werewolf at 3-16 studs from a boxcar, two axes | 30 | INVALID: the test harness stopped delivering ability presses in round 4 (presses did not register; cooldown had expired) |
| 4 (fresh server, round 1): Gargoyle Stone Drop aimed at a boxcar (top 12.3) and the engine (top 14.0) from 2, 5, 8, 11, 14 studs | 10 valid (alternate shots fell inside the cooldown) | **no roof landing**: apex 15.0-16.3, landing on the floor, the turntable deck or the hub dais every time |

Conclusion: no roof camping or map escape was reachable with any ability in 140 valid shots; the Gargoyle Stone Drop clears the boxcar and engine roofs at its apex but always lands beyond them; nothing rises near the 40-stud bounds. No change made. Not covered: combinations with a teammate, physics edge cases at other angles, camera clipping and trim brightness (visual review). Carrier reach is covered by `tests/LastTrainRoofReach.spec`.
