# Implementation order (player slice)

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


Part of the [overnight player-slice spec](README.md). Written for the local runtime builder, who is building **Hub → Current Game → Monster/Attack → Ready → Match → Keep → Results → Rewards → Hub** now. The order follows that loop first, then FTUE and graduation, because the loop is what every player repeats and what the closed test measures. It refines, and does not replace, the phase plan in [reconciliation IMPLEMENTATION_HANDOFF](../../reconciliation/IMPLEMENTATION_HANDOFF.md).

**Gates that apply to every step:**

- **Figma gate (LOCKED):** production GUI waits for its approved Figma frame. Until then, screens are built as **TEMP** (labelled in code and on screen) using this spec's hierarchy, copy keys and focus contracts, so swapping in the approved visuals later is a skin change, not a rewrite.
- Every code step ends with `stylua --check src tests`, `selene src tests`, `node tools/tests/run-luau-tests.mjs`, `node tools/tests/typecheck.mjs`, the Rojo builds, and a Studio check through the MCP with the client count stated.
- Nothing here changes economy numbers, Ranked math, persistence or settlement.

## Step 0: unblock the data (local lane, runtime)

Without these, the loop's screens can only show placeholders. In order of how much of the loop each unblocks:

| # | Runtime work | Unblocks | Contract | Acceptance |
|---|---|---|---|---|
| 0.1 | Crooked Suburb production loader + `MapCatalog` status `live` | PLAY (`casual.join` answers `MATCH_UNAVAILABLE` today) | [CANONICAL_STATE](../../reconciliation/CANONICAL_STATE.md) §20 | `casual.join` from the dev Hub lands on a Match server running Crooked Suburb |
| 0.1b | Admit Casual arrivals in `Locked`…`Countdown` as joiners (quick loadout, no intro replay) | PLAY late in a loadout (today: silent bounce to the Hub) | [CONTRADICTIONS](CONTRADICTIONS.md) OPS-36 | A player who presses PLAY in the last seconds of a loadout plays that match |
| 0.2 | Results publication at `Ending` + per-player rewards after settlement | `PM-01`, `PM-05`, `PM-10`, `PM-20`, `PM-30`, `PM-30g` | [COMPONENT_MAP](COMPONENT_MAP.md) §4.3 | Every rostered client receives Top 3, scoreboard (with names), completion, winner, and its own reward lines, level and Mastery changes; nothing for spectators; no `passXp` line without a pass |
| 0.3 | Score snapshot during `Live` (≤ 4 Hz) | `HUD-K` score strip | §4.1 | Leader and own score readable on every client (no target: Keep is timer-based since 2026-10-14); ordering matches `MatchResult.place` |
| 0.4 | Modal input suspension (client) or action gating outside `Live` (server) + pumpkin home at `Live` | Controller Back on every modal screen; fair starts | [CONTRADICTIONS](CONTRADICTIONS.md) OPS-16 | B on `LS-01`/`PM-40` never dashes; nobody starts `Live` holding the pumpkin |
| 0.5 | Settings: `settings.get`/`settings.update` (merge) on every role, `AmbienceVolume`, client loader calling `PresentationSettings.set` | `ST-01`; every Reduced X check | §4.4 | A setting changed in the Hub persists and applies in the next match; Reduced Flash removes the Ink Snap grade in a match |
| 0.6 | Pumpkin heat stage attribute | Lit Fuse heat on the pumpkin | §4.2 | Heat stages visible on every client; never shown as a number |
| 0.7 | Republish `PhaseEndsAt` when the Rewards hold extends | `PM-30` timer honesty | OPS-09 | No past deadline on screen during a slow save |
| 0.8 | `loadout.save` on every role | `FTUE-02`, a later Hub Locker | F-07 | First pick saved before any match and used at the first lock |
| 0.9 | Tutorial stage events incl. `AttackDemonstrated` per attack | `FTUE-L` | OPS-01 | Each monster completes the attack lesson; the second completed use always counts |
| 0.10 | Parties survive a match | playing together; the `PM-40` party variant | OPS-40 | A party of 3 plays a Casual match and is still a party back in the Hub; members see "Waiting for your party leader…" |

## Step 1: client foundations (allowed now; pure parts already on this branch)

| # | Piece | Uses | Acceptance |
|---|---|---|---|
| 1.1 | `UiRoot`: ScreenGui layers, safe-area insets, `UIScale` from settings | §1 of [COMPONENT_MAP](COMPONENT_MAP.md) | No UI under Roblox's top bar or a phone notch at 640 × 360 and 932 × 430 |
| 1.2 | `InputMode`: last input type → glyph set + focus visuals | `InputBindings` | Glyphs swap on the first input of another type, layout never changes |
| 1.3 | `Focus`: applies `SliceFocusMaps` contracts, owns Back, ignores held inputs, suspends gameplay actions under modal screens | `FocusGraph`, `SliceFocusMaps` | Every contract in the specs drives real `NextSelection*`; Back matches the contract |
| 1.4 | `SettingsController`: load → apply (needs 0.5) | `ControlSettings`, `PresentationSettings` | Reduced motion/flash take effect on every place |
| 1.5 | `PlatformController`: requires `PlatformClient`, one `PlatformPush` listener, topic routing (`staging`, `graduation`, `teleportFailed`, `party`) | `PlatformClient` | Pushes reach the right controller; missing remotes fail softly (`SERVICE_UNAVAILABLE`) |
| 1.6 | `MatchFlowController`: watches `MatchState`, runs `MatchScreens.screen`, shows/hides screens | `MatchScreens`, `Countdown` | Walks every phase on a 2-client Studio match in the right order; a late client lands on the right screen |
| 1.7 | `LoadingController`: `LD-01`, `LD-02`, `LD-04` cards + teleport GUI (verify the API) | `Countdown` | No blank frame between places |

## Step 2: the loop, in the order a player meets it

| # | Screens | Needs | Acceptance (Studio, state the client count) |
|---|---|---|---|
| 2.1 | `HUB-01` minimum + PLAY status line + `CG-10` | 0.1, 1.x | PLAY → travel on keyboard, touch (emulated) and gamepad; `CG-07` shows when no map is live |
| 2.2 | `LS-01`/`LS-02`/`LS-03`/`LS-05` | 0.4, 1.x | Two clients pick, ready, lock; the server timer drives the screen; a fallback lock shows "We picked for you" |
| 2.3 | `MT-01` Loading cover + objective card in the intro gap | existing `MapPresentation` | No visible spawn teleport; a late client lands on the objective card |
| 2.4 | `HUD-K` (timer, carrier, loose marker, cooldown rings, touch cluster) | 0.3, 0.6 | 4 clients: everyone sees the same leader and carrier; centre 60 % clear on phone |
| 2.5 | `PM-01` → `PM-30` | 0.2 | Skipping never loses anything; a client that skips waits on Rewards; a slow save shows "Saving your rewards…" |
| 2.6 | `PM-40` + `HUB-11P` Play Again via the Hub | 1.5, marker API verified | Play again → Hub → next match with no extra press; Back to Hub and the 45 s auto-return land on a normal Hub |
| 2.7 | `ST-01` | 0.5 | Change in the Hub, rejoin, setting kept; same from a match overlay |
| 2.8 | Slice error catalogue | all above | Every code the slice's calls can return has its presentation ([SCREENS_4](SCREENS_4_SETTINGS_AND_ERRORS.md)) |

## Step 3: First Haunt and graduation

| # | Screens | Needs | Acceptance |
|---|---|---|---|
| 3.1 | `FTUE-02` first pick | 0.8 | New profile picks before any lesson; the pick is used at the first lock |
| 3.2 | `BEG-01`, `BEG-04` | consecutive Beginner matches (C-20) or `beginner.next` | Play again always leads to a match |
| 3.3 | `PM-30g`, `GRAD-00`, `GRAD-01` | 0.2 | Level 4 → 5 in a match: nothing mid-match, beat in Rewards, Hub sequence ≤ 8 s, `graduation.complete` sent once |
| 3.4 | `FTUE-L` lessons | 0.9, Yard runtime and art | Every monster finishes the Yard; Ghost never needs a hit |

## Step 4: devices

Real phone (lower-end Android + a modern iPhone), a console or a gamepad on PC (state which), a 1366 × 768 laptop. Checklist: [ACCESSIBILITY_CHECKLIST](ACCESSIBILITY_CHECKLIST.md) §2 for every screen built.

## First 10 UI components to implement

In build order; each is used by several slice screens.

1. **UiRoot** (layers, safe areas, UI scale): every screen.
2. **Focus + InputMode** (contracts, Back, glyph swap, held-input guard, modal input suspension): every interactive screen.
3. **Btn/Primary + Btn/Secondary + Btn/HUDPlay** with glyph slots and the loading/disabled-with-reason states: PLAY, READY, PICK, Continue, Play again.
4. **Countdown label** (server-deadline text bound to `Countdown`): status line, loadout timer, HUD clock, post-match return.
5. **Loading card** (`LD-01`/`LD-02`/`LD-04`, carved-eyes mark, flavour line, teleport GUI): every place change.
6. **Card/Monster rail + hero stage**: `FTUE-02`, `LS-01`.
7. **Card/Attack** (equipped, teaser): `LS-02`.
8. **Keep HUD strip** (leader, own score, clock, carrier state; no target since 2026-10-14) + **touch cluster**: `HUD-K`.
9. **Results stack** (`Row/Score`, stamps, reward lines with count-up and Reduced-motion variant): `PM-01…30`, `PM-30g`.
10. **Toast/Banner/Inline error presenter** (one queue, max 3, per-platform positions): every error state.

The Settings panel (`Slider/Ink`, `Toggle`, `Stepper`) is next, as soon as the settings runtime (0.5) exists.
