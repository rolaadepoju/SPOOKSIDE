# Capture the Pumpkin: first Studio run (2026-10-19)

| Field | Value |
|---|---|
| Build | `fbe9285` + local fix (team pumpkin attributes reset per round), place `production-test.rbxlx` |
| Environment | Roblox Studio Play (solo), unconfigured place (platform inert), DEV greybox `dev_greybox_yard` with DEV-only `CaptureHome` markers and `teamA/teamB` spawns, workspace `DevMode = capture_the_pumpkin` |
| Device / input | Desktop; inputs driven through `GameplayInput.Grab:Fire` (client) and server teleports via the Studio MCP |
| Real clients | 1 |

## Scenarios

| Scenario | Expected | Observed | Result |
|---|---|---|---|
| Staging | Two team pumpkins on their stands, shared pumpkin absent | `Pumpkin_Team1` at (-60,0,0), `Pumpkin_Team2` at (60,0,0), locked until Live | PASS |
| Teams and spawns | Player gets a team; spawns in the team's group | team 1 (`team`, `SS_Team`), spawned at a teamA marker (-72, -21) | PASS |
| Steal | Grab at the enemy stand carries it | holder = player, `capStatus` CARRIED | PASS |
| Capture | Carry into own Hearth with own pumpkin home scores | score 1-0; scored pumpkin back on its stand, HOME_REARMING | PASS |
| Win at target | Third capture ends the round with a team win | outcome win team 1 (target), completion `scoreTarget`, Outro | PASS |
| Results | Team banner names the rules' winner; counters | "MOON WINS · MOON 3 – 0 BONE", "Your team won", caps 3, steals 2 (one steal withheld by the anti-farm gate), score 19 | PASS (row text very faint in the capture: likely mid-entrance; recheck) |
| HUD | Team plates, clock, pumpkin cards | `Studio_Capture_HUD_after_first_capture.jpg` | PASS (visual) |
| Next round | Clean restart, same mode | new match, Loadout, pumpkins home and locked; FOUND stale `capStatus`/`capHome` on the scored pumpkin until Live, fixed (`CaptureStage.resetObjectives`) | FIXED, NOT RE-VERIFIED |
| Keep regression | Keep unchanged on the generalized objective code | one shared pumpkin (owner 0), grab, possession score 9, Lit Fuse burst | PASS |

## Not verified here

Two or more real clients (fumbles, friendly fire, interceptions, team balance, join-in-progress), the Candle, Last Stand / overtime / draw in real time, phone layout, controller, published places, Last Train.
