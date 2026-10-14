# Morning handoff for the local builder

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


From the overnight cloud UX lane, 2026-10-14. Branch `cloud/overnight-player-slice-ux`, based on `integration/full-production` at `feb2b5c`. **Not merged anywhere.** `main` and `integration/full-production` were not touched.

## Read in this order (10 minutes)

1. [README.md](README.md) "Verdicts": readiness, blockers, risks, first components.
2. [IMPLEMENTATION_ORDER.md](IMPLEMENTATION_ORDER.md) Step 0: the runtime data your loop needs before its screens can show anything real.
3. [CONTRADICTIONS.md](CONTRADICTIONS.md) §A: the seven blockers.
4. Then only the screen file for what you are building next ([SCREENS_2](SCREENS_2_HUB_AND_PLAY.md) for Hub → select → loading, [SCREENS_3](SCREENS_3_MATCH_AND_RESULTS.md) for HUD → results → Play Again).

## What is on the branch

| Commit content | Files |
|---|---|
| Pure UX modules + specs | `src/shared/UX/{Countdown,FocusGraph,MatchScreens,SliceFocusMaps}.luau`, `tests/PlayerSlice{UX,Screens}.spec.luau` |
| This spec | `docs/ux/overnight-player-slice/*` |
| Lane report | `docs/journal/CLOUD_LANE_OVERNIGHT_PLAYER_SLICE.md` |

No existing file changed. Merging is conflict-free. Not added on purpose (to avoid collisions with you): a link from `docs/00_HOME.md` and `docs/ux/UX_SPEC_INDEX.md`; add one line in each when you merge.

## Use these directly

- `MatchScreens.screen(facts)` gives you the screen for any phase on a Match or Beginner place; it reuses `Staging.matchStage`, so client and server never disagree. Use the phase (instant) over staging (2 s tick).
- `MatchScreens.decision(facts)` gives `PM-40`/`BEG-04` buttons exactly as the runtime allows. As aligned at integration: Casual Play Again = `casual.playAgain`; Beginner asks nothing (the next round starts by itself); parties do not travel into matches, so no one waits for a leader. See the README's runtime alignment section.
- `SliceFocusMaps.get(id)` gives each interactive screen's initial focus, links and Back; `FocusGraph.problems` fails a bad contract in CI.
- `Countdown.secondsLeft(MatchState.PhaseEndsAt, workspace:GetServerTimeNow())` for every timer.

## Runtime asks, in priority order (all yours; none were touched here)

1. Crooked Suburb production loader + `live` (PLAY is dead without it). Then admit Casual arrivals that land in `Locked`…`Countdown` as joiners: today they bounce back to the Hub silently (OPS-36).
2. Results publication at `Ending` + per-player rewards after settlement ([COMPONENT_MAP](COMPONENT_MAP.md) §4.3).
3. Score snapshot during `Live` (§4.1).
4. Gameplay input under modal screens: either a client-side suspension that works under Server Authority (verify) or server gating outside `Live`; and send the pumpkin home at `Live`.
5. Settings: gateway `settings.get`/`settings.update` (merge) on every role, `AmbienceVolume`, a client loader that calls `PresentationSettings.set`.
6. Pumpkin heat stage attribute.
7. `PhaseEndsAt` republish during the Rewards hold; `loadout.save`; tutorial stage events with `AttackDemonstrated`.
8. Keep parties together through a match (OPS-40); make `RequestLoadout` report a refused save (OPS-43); back off the graduation re-send loop after repeated failures (OPS-41).

## Calls I made that you may want to overrule

| Call | Why | Where |
|---|---|---|
| Hub P0 shows only PLAY, Settings, Help (+ Party) | Ranked can never unlock (tutorial never completes), the Hub cannot save a loadout, reward flags are off: those entries would be dead buttons | SCREENS_2 `HUB-01`, OPS-20 |
| READY = "my pick is in", no ready count | No ready signal exists; a count would be fake | SCREENS_2 `LS-03` |
| Graduation is one ≤ 8 s sequence for every arrival | Runtime caps the sequence at 8 s; the brief wants it brief; removes the need for an arrival-purpose flag | SCREENS_1, OPS-17 |
| Play Again "reopen" carried client-side, then a normal `casual.join` with a 3 s Cancel | No server change needed; the server still validates the join | SCREENS_3 `PM-40`, `HUB-11P` |
| One "Reduced motion" toggle → `ReducedCameraMotion`, also used for UI motion | No new key; simpler for 9–15 | SCREENS_4 `ST-01` |
| In First Haunt, console PLAY is via the View menu, not Y | Y is the monster attack where `GameplayInput` exists | SCREENS_1 `BEG-01` |
| Removed `CG-04`, `CG-05`, `CG-09` and their copy | The client can never receive them | OPS-18 |
| A few strings shortened to their budgets ("Back to Yard", party toasts) | Button ≤ 14, toast ≤ 48 | COPY_DECK |
| `GRAD-00` has no retry button | The server re-sends the graduation teleport every 2 s; a client retry would collide, and Beginner PLAY cannot do it | SCREENS_1, OPS-41 |
| The Hub follows `query.hub` and disables PLAY for read-only profiles | The view model says so, even though `casual.join` would accept them; decide which is intended | SCREENS_2, OPS-37 |

## Verify in Studio before relying on them (APIs I did not invent, but did not run)

- A `ReplicatedFirst` loading script for `LD-01` (needs a project mapping) and `TeleportService`'s teleport GUI for travel cards.
- A client-side teleport setting that survives teleports in one game session (candidate `TeleportService:SetTeleportSetting` / `GetTeleportSetting`) for the Play Again marker.
- `ScreenGui.ScreenInsets` / top-bar inset behaviour on phones and consoles.
- `TeleportService:GetLocalPlayerTeleportData()` for the arrival `purpose` the server already sends (OPS-45).
- Whether the client can suspend the server-created `GameplayInput` context under Server Authority.
- `GuiService` selection with automatic selection disabled, and the View button for the menu, on a real controller.

## Watch out for

- If the Hub later gets a social mode that binds the monster attack, **Y = PLAY** in the Hub collides with it. Keep the attack unbound in the plaza (the minimum-Hub spec already says it does nothing there) or move the PLAY shortcut.
- `RequestLoadout` and `UpdateSettings` answer raw reason strings, not `ErrorCodes`; the UI maps both (SCREENS_4).
- `UpdateSettings` replaces the whole table: always send the full table.
- `abCd`/`dCd` and the pumpkin's times are in the simulation's `time()`, not server wall time; start cooldown rings on attribute change instead of subtracting.

## Not done overnight (and why)

- **No Figma frames.** The file is reachable read-only and still blank; drawing unreviewed frames into the source of truth would look approved when it is not. This pack is the brief for them.
- **No Studio or device verification.** The cloud container has no Studio. Every engine behaviour above is marked "verify".
- **No core changes** (profile, teleport, match, settlement, routing, economy), as instructed.
- **`graphify update .` not run**: the CLI is not installed in the container and `graphify-out/` is not in the repo (OPS-29).
- **Selene** ran against a local stand-in for its Roblox standard library (the real one could not be downloaded through the proxy): 0 errors, 0 warnings. CI runs the real one.

## Open developer decisions that touch the slice

D-01 Beginner architecture · D-04 lone new player · D-06 Beginner join in progress · D-14 graduation reward (the spec ships without one) · D-03 "earned is owned" if any reward flag turns on for testers ([CANONICAL_STATE](../../reconciliation/CANONICAL_STATE.md) §21).
