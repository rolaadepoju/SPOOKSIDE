# Team-mode implementation handoff

How a future session builds Capture the Pumpkin and Pumpkin Hoard from this spec, in phases A–H. Specs: [[TEAM_MODE_SHARED_RULES]], [[CAPTURE_DESIGN]], [[HOARD_DESIGN]], [[TEAM_MODE_MAP_REQUIREMENTS]], [[TEAM_MODE_HUD_REQUIREMENTS]], [[TEAM_MODE_ANALYTICS]], [[TEAM_MODE_TEST_PLAN]], [[TEAM_MODE_TUNING]], [[TEAM_MODE_DECISION_LOG]]. Back to [[TEAM_MODES]].

**This lane made no runtime edits.** Everything below is the plan.

## 0. Preconditions and boundaries

**Before Phase A:**

- **Wait for the local integration lane to land.** That lane covers MatchService, persistence and profiles, PlatformSystem, the economy, Beginner and Hub runtime, playtime rewards and post-match routing. Rebase onto the integrated branch, re-read `src/server/Match/MatchService.luau` and the platform docs, and check this plan against what actually landed.
- **Get the baselines approved.** The developer approves or edits the BASELINE CANDIDATE rules (at least D-01, D-03, D-05, D-06, D-15, D-18). Approved rules move into [[MODES_AND_MATCH_FLOW]] §4/§5 and [[DECISION_LOG]].

**Never, in any phase:**

- Change Keep the Pumpkin's behaviour or numbers. `tests/Stress16`, `Gameplay`, `Pumpkin` and `Match` specs must stay green and unchanged in meaning.
- Change any attack's global tunables for a team mode. Use the mode-modifier hook ([[TEAM_MODE_SHARED_RULES]] §7.1), and only with telemetry.
- Add health, death, elimination, a sixth input, or premium or Robux gameplay power.
- Grant Custom progression. Everything goes through `Meta/ProgressionPolicy` and `Match/Eligibility`.
- Add random join-in-progress to Ranked.
- Build final UI before Figma approval. Dev overlays are clearly marked DEV.
- Use code-built geometry for production-visible map art. Greybox is fine in `dev/`.

**Every phase finishes with:**

- `stylua --check src tests`
- `selene src tests`
- `node tools/tests/run-luau-tests.mjs`
- `node tools/tests/typecheck.mjs`
- `node tools/mode-design/check.mjs`, when a rule that the models mirror changed
- `graphify update .`
- A docs sync

## 1. What exists today (verified on this branch)

| Piece | File | State |
|---|---|---|
| Capture tunables | `src/shared/Modes/CaptureThePumpkin.luau` | Contract only. 2×8, 600 s, 3 caps, home rule, `"touch"` return, 20 s auto-return, radius 8, Lit Fuse off, overtime 120 s. |
| Capture objective | `src/shared/Modes/CaptureObjective.luau` | Pure: `home`, `carried`, `dropped`; grab, drop, reachBase, autoReturn, timeUp (winner, overtime or draw), leader; stats keys `steals`, `returns`, `carrierStops`, `captures`. No returning state, rearm, Candle, Last Stand, overtime home-lift, event seq or credit gates. |
| Hoard tunables | `src/shared/Modes/PumpkinHoard.luau` | 4×4, 480 s, score target 40, 6 active, 8 s refill, steal 1, radius 8, points 1/2/1 |
| Hoard ledger | `src/shared/Modes/HoardLedger.luau` | Abstract counters: banks, carried flags, a `loose` count, sources. `raid` credits at steal time. Anyone can `recover` any loose pumpkin. No ids, tags, floor, interval, waves, standings or overtime. |
| Team assignment | `src/shared/Modes/TeamAssignment.luau` | Deterministic, parties together, `forJoiner` picks the smallest team (lowest id on ties) |
| Team result | `src/shared/Modes/TeamResult.luau` | Team order by score (lower id on ties), in-team order by score, possession, userId. No shared placement. |
| Map objectives | `src/shared/Modes/MapObjectives.luau` + `ModePlatform.markers` | Capture: 8 spawns per team, base, homePumpkin. Hoard: 4 spawns per team, hoardBank, ≥ 6 pumpkinSpawn. |
| Mode catalog | `src/shared/Modes/ModeCatalog.luau` | Capture and Hoard `planned`, `minPlayers = 4`, join-in-progress allowed; Capture Ranked-eligible with parties |
| Gameplay runtime | `src/shared/Gameplay/*` | **One objective** (`Context.objective`); hits and drops assume it; no teams in hit resolution |
| Match service | `src/server/Match/MatchService.luau` (local lane) | `RUNTIME_MODES = { keep_the_pumpkin = true }`; refuses other modes; builds `KeepThePumpkinResult` |
| Specs | `tests/TeamModes.spec.luau`, `tests/ModePlatform.spec.luau` | Cover the contracts above |
| Planning models | `tools/mode-design/` | Planning only; mirror the rules in this spec |

## 2. Contract deltas (spec vs existing contracts)

The Phase column says when each change lands. Every change ships with its specs.

| Module | Change | Phase |
|---|---|---|
| `CaptureThePumpkin` | `MATCH_DURATION` 600 → 480 | B |
| | `DROPPED_AUTO_RETURN` 20 → `LOOSE_RETURN` 12 | B |
| | New keys: `CANDLE_TIME` 60, `CANDLE_WARNING` 10, `HOME_REARM` 3, `CAPTURE_REARM` 6, `RETURN_TRAVEL` 1.25, `LAST_STAND = { enabled, max = 30 }`, `OVERTIME.relaxesHome = true`, `STEAL_CREDIT_DISTANCE` 20, `RETURN_CREDIT_DISTANCE` 15, `JIP_CUTOFF` 90, points and caps | B |
| | `RETURN_RULE` keeps `"touch"` (meaning grab-return); rename optional | B |
| `CaptureObjective` | Add `returning` (with reason) and rearm | B |
| | Add the away-run with the Candle, stealer and carriers | B |
| | `reachBase` evaluated **every step** while in the circle (pending capture); add `CapturePending` and `CaptureReleased` | B |
| | `timeUp` gains Last Stand; overtime lifts the home rule; draw at overtime max | B |
| | Credit gates (steal distance, return distance, interception, assists, escorts) | B |
| | Event log with `seq`; idle timer resets on an enemy pickup, the Candle never resets | B |
| `PumpkinHoard` | `SCORE_TARGET` 40 → `nil` (official off) | E |
| | `PUMPKINS_ACTIVE` 6 → `MAX_LOOSE` 12 | E |
| | `RESPAWN_TIME` (trickle) → the wave schedule (`OPENING`, `WAVE_INTERVAL`, `WAVE_SIZE`, `WAVE_TELEGRAPH`, `WITCHING = { at = 60, size = 6 }`) | E |
| | New keys: `SAFE_FLOOR` 3, `BANK_STEAL_INTERVAL` 1, `OWNER_IDLE_RETURN` 8, `NEUTRAL_IDLE_RESEED` 25, `OVERTIME = { max = 60, sprouts = 2 }`, `LOB_DEPOSIT`, credit distances, caps | E |
| `HoardLedger` | Pumpkin **ids**, tags and states (SPROUTING, LOOSE, CARRIED, BANKED, RETURNING, WILTED) | E |
| | Raids respect the floor and interval | E |
| | **Raid credit on completion**, not at the steal | E |
| | Recovery only for own-tagged pumpkins; an idle owner-return | E |
| | Hoard count (pile + own-tagged out); standings; Sudden Harvest; tie-break chain | E |
| | Conservation and integrity checks | E |
| `TeamAssignment` | `forJoiner` tie-break by score (team state passed in) | A |
| | Party fit for join-in-progress | A |
| | Seat holds | A |
| | Kit mapping (or a separate `TeamIdentity`) | A |
| `TeamResult` | A shared-placement flag | A |
| | A Hoard tie-break chain input (deposits, raids against) | A |
| `ModeCatalog` | `minPlayers` → Capture 6, Hoard 8 (Casual start); Custom minimums separate | A |
| `ModePlatform` | Capture `custom.roundTime.default` 600 → 480 | A |
| | Hoard `scoreTarget` becomes optional (default off) | A |
| | Counters gain `assists`, `interceptions`, `escorts`, `raidsCompleted`, `lobDeposits` | A |
| | Hoard markers: `pumpkinSpawn` per patch (centre ≥ 4, each border ≥ 2) | A |
| `MapObjectives` | `base` co-located with `homePumpkin` (Capture) | A |
| | `Patch` attribute validation | A |
| | `NoRest`, `OutOfBounds`, `RouteZone` kinds | A |
| `AnalyticsEvents` | Additive contracts ([[TEAM_MODE_ANALYTICS]] §2) | A |
| `Gameplay/*` | N objectives, a team hit filter, the Jostle hook, per-pumpkin grab contests | C |
| `MatchService` | Mode dispatch for team modes (`resultKind = "teamScore"` → `TeamResult.place`) | C, coordinated with the local lane's owner |

**Watch:** ModePlatform and ModeCatalog changes ripple into Customs validation (`CustomGameConfig`) and the Casual registry. Run `tests/CustomGames`, `Matchmaking`, `PlatformCasualCustom` and `ModePlatform` after Phase A.

## 3. Phases

### Phase A: shared team-mode contracts (pure)

- **Goal:** the shared rules ([[TEAM_MODE_SHARED_RULES]]) as pure, engine-free modules.
- **Files:**
  - New: `src/shared/Modes/TeamModeRules.luau`, containing:
    - the Jostle tracker (`addJostle`, `expire`, `shouldFumble`)
    - the grab resolver ([[TEAM_MODE_SHARED_RULES]] §4.2 table, plus target precedence)
    - credit gates and the repetition guard
    - the event sequencer
  - New: `src/shared/Modes/TeamIdentity.luau` (kits as data).
  - Edits: `TeamAssignment`, `TeamResult`, `ModeCatalog`, `ModePlatform`, `MapObjectives`, `Analytics/AnalyticsEvents` (deltas above).
  - Types: `src/shared/Types.luau` only if a payload crosses the network.
- **Depends on:** nothing at runtime. Coordinate the `ModePlatform`/`ModeCatalog` edits with whoever owns the platform code at that time.
- **Tests:** `tests/TeamModeShared.spec.luau` (SH-01…SH-23), with `tests/TeamModes.spec.luau` and `tests/ModePlatform.spec.luau` updated for the new values. Existing platform specs stay green.
- **Accept when:**
  - All SH P-cases pass.
  - The type check covers the new modules.
  - No engine globals are used.
  - Keep specs are unchanged.
- **Studio:** none.

### Phase B: Capture pure logic

- **Goal:** the full Capture state machine ([[CAPTURE_DESIGN]] §4–6, §11) with no engine.
- **Files:** `src/shared/Modes/CaptureObjective.luau` (v2; keep the existing API where possible, or add `CaptureMatch.luau` that owns the clock and phases and uses `CaptureObjective` for the pumpkins); `CaptureThePumpkin.luau` (tunables).
- **Depends on:** A.
- **Tests:**
  - `tests/Capture.spec.luau`: CA-01…CA-45 (P and H).
  - Property tests PR-01…PR-05 and PR-10 with seeded generators (reuse the pattern in `tests/Stress16.spec.luau`).
- **Accept when:**
  - Every P/H case passes.
  - The property tests run ≥ 2,000 seeds in CI within the existing time budget.
  - The 630 s bound and the Candle bound are asserted.
  - `TeamResult` placement and `modeStats` match the event log.
  - Custom settles to zero.
- **Studio:** none.

### Phase C: Capture runtime

- **Goal:** play Capture in a greybox test place under Server Authority.
- **Files (likely):**
  - `src/shared/Gameplay/Context.luau`, `Objective.luau`, `Knockback.luau`, `Combat.luau`, `Simulation.luau`:
    - generalise the single `Context.objective` to a list of pumpkin objects (one carried per actor);
    - per-pumpkin grab contests through `GrabArbiter`;
    - the team filter (friendly fire off) in hit resolution;
    - Jostle bookkeeping on light hits;
    - the drop path shared by heavy hits and fumbles.
  - Keep the Pumpkin keeps a list of one, and its behaviour must not change: every existing spec passes unmodified.
  - New: `src/server/Modes/CaptureRuntime.luau` (or a `Systems/` module): an adapter that reads map markers (`MapObjectives`), owns the `CaptureMatch` instance, feeds it semantic events from the simulation hooks, applies resets (RETURNING flights, rearm locks) to the pumpkin parts, and replicates state.
  - `src/server/Systems/GameplaySystem.luau`: mode dispatch.
  - `src/server/Match/MatchService.luau`: add `capture_the_pumpkin` to `RUNTIME_MODES` and build the result via `TeamResult`. **Coordinate with that file's owner.**
  - Spawns: `SpawnResolver.pickSafe` with team groups.
  - Dev only: `dev/capture-test/` greybox map and `capture-test.project.json`, following the `production-test.project.json` pattern.
  - Client: a DEV-only text overlay for pumpkin states (no final HUD).
- **Depends on:** A, B, and the local lane's MatchService merged.
- **Tests:**
  - Headless: the Keep regressions (`Gameplay`, `Pumpkin`, `Stress16`, `HitEvents`) stay green.
  - New headless specs for the multi-objective tracker where engine-free.
  - A map-marker validation spec for the greybox Capture map.
- **Accept when:**
  - Keep the Pumpkin's production test place plays identically.
  - The Capture greybox runs a full match to every completion type (target, timer, Last Stand, Sudden Death, draw, forfeit).
  - No server errors.
- **Studio:** Phase D.

### Phase D: Capture Studio verification

Through the Roblox Studio MCP, recorded under `docs/testing/`. Nothing is claimed without a run.

- **2 clients:**
  - steal, carry, pass, catch, in-flight interception;
  - fumble by two dashes, heavy drop by Pounce, Phase Glide ignoring Jostles, Rattle self-drop;
  - grab-return; Candle return; idle return;
  - out-of-bounds and `NoRest` returns.
- **2–4 clients:**
  - pending capture, then the release when the pumpkin returns;
  - a double steal resolved by the Candle;
  - Last Stand in all three endings; Sudden Death; draw.
- **Disconnect and rejoin** while carrying; join in progress (team choice, protection, overlay cues); team lock.
- **16 clients, or the machine's recorded maximum:** a full match; server errors; frame times recorded. Device performance is a later, separate test.
- **Accept when:** every CA-S case passes and is recorded, and any deviations are filed as issues.

### Phase E: Hoard pure logic

- **Goal:** the full Hoard economy ([[HOARD_DESIGN]] §4–10) with no engine.
- **Files:** `src/shared/Modes/HoardLedger.luau` (v2 with ids, or a new `HoardMatch.luau` that owns waves, phases and overtime); `PumpkinHoard.luau` (tunables).
- **Depends on:** A. Independent of B, C and D, so it can run in parallel with them.
- **Tests:**
  - `tests/Hoard.spec.luau`: HO-01…HO-36 (P and H).
  - Property tests PR-06…PR-10, with conservation asserted every step.
- **Accept when:**
  - Every case passes.
  - Conservation and integrity hold over ≥ 2,000 seeds.
  - Exactly 50 pumpkins over a full schedule.
  - Tie-break determinism.
  - Custom settles to zero.
- **Studio:** none.

### Phase F: Hoard runtime

- **Goal:** play Hoard in a greybox test place.
- **Files (likely):**
  - The multi-objective runtime from Phase C, extended to up to 12 loose pumpkins plus carried ones (pool parts; never 50 live parts).
  - Wave sprout points from `pumpkinSpawn` markers with a `Patch`.
  - Hoard maw zones; lob-in detection (the `thrownBy` attribute plus the maw volume).
  - Raid pops spawn the physical pumpkin.
  - New: `src/server/Modes/HoardRuntime.luau`.
  - `MatchService` dispatch for `pumpkin_hoard` (coordinate with the owner).
  - Dev only: `dev/hoard-test/` greybox map with four territories.
  - Client: DEV overlay for standings; pile tiers as greybox stacks (art later).
- **Depends on:** C (multi-objective runtime) and E.
- **Tests:** the headless regressions as in C; marker validation for the Hoard greybox.
- **Accept when:** a full match runs to every completion type (timer, Sudden Harvest, tie-break, shared win, forfeit), there are no server errors, and Keep and Capture are unaffected.

### Phase G: Hoard Studio verification

Through the MCP, recorded.

- **4 clients (one per team):**
  - waves (telegraph, then loose);
  - deposits, including two in one step;
  - lob-in;
  - a raid pop with the floor and interval refusals;
  - a fumble, a recovery, the idle owner-return, a third-team bank;
  - Sudden Harvest and the tie-break.
- Disconnect while carrying; team elimination; join in progress.
- 16 clients or the recorded maximum.
- **Accept when:** every HO-S case passes and is recorded.

### Phase H: presentation and HUD integration

- **Goal:** the authored experience from [[TEAM_MODE_HUD_REQUIREMENTS]] and the mode docs' presentation sections.
- **Prerequisites:**
  - Figma screens approved: Capture HUD, Hoard HUD, Team Huddle, join overlay, state plates, glyph sheets, kits (add them to [[FIGMA_UX_MAP]]).
  - Per-map intros and outros authored ([[PRESENTATION_ARCHITECTURE]]).
  - The audio pass.
- **Files (likely):**
  - `src/client/Controllers/` (a team-mode HUD controller reading replicated state and semantic events).
  - `src/client/Presentation/` (team-mode beats: capture, recovery, Candle, lead change, Crown Lantern, pile tiers). **The presentation lane owns this folder**, so coordinate.
  - Map `Presentation` sequence data.
  - Analytics emission wiring in `src/server/Analytics/AnalyticsService.luau`.
- **Depends on:** C/D for Capture and F/G for Hoard, plus Figma approval.
- **Accept when:**
  - The HUD answers every question in [[TEAM_MODE_HUD_REQUIREMENTS]] §3–4 on desktop, mobile and console.
  - No information is carried by hue or sound alone.
  - Reduced Camera Motion, Reduced Flash and Subtitles are honoured.
  - The quality tiers never remove team or objective indicators.
  - The analytics events validate against their contracts.
- **Studio:** HUD captures on all three layouts, accessibility toggles, a 3 Hz flash check on the Candle gutter, the lead-change glow and overtime pulses (measured, as the Lit Fuse fix was).

## 4. Risks to watch

| Risk | Where | Mitigation |
|---|---|---|
| Generalising `Context.objective` regresses Keep | Phase C | Keep the list-of-one path; the full Keep spec suite plus `Stress16` plus the production-test place before merging |
| Fumble feels arbitrary | Phase D | The Jostle crack and sound must ship together with the rule, never the rule alone |
| Grab ambiguity with several pumpkins nearby (Hoard) | F | The precedence table ([[TEAM_MODE_SHARED_RULES]] §4.2) plus a prompt naming the target |
| Pile visuals desync from logical counts | F, H | Visuals are derived only from replicated counts; never simulate banked pumpkins |
| Merge conflicts with platform or Match owners | A, C, F | Small, separate commits for the shared modules; coordinate before editing `MatchService`, `ModePlatform`, `ModeCatalog` |
| Spec drift | all | When a baseline changes, update [[TEAM_MODE_TUNING]], the mode doc, the models in `tools/mode-design`, and re-run `check.mjs` and `run.mjs` |
