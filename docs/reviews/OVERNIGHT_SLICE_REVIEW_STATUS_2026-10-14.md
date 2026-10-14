# Overnight slice review: fix status (2026-10-14)

The status of every finding in the independent review of `feb2b5c`. The review itself is `docs/reviews/OVERNIGHT_SLICE_REVIEW_2026-10-14.md` on the branch `cloud/overnight-slice-review` (commit `4159ddd`, docs only). It is not merged here, because merging it is the developer's call.

Each status was traced through the runtime path, not only through specs. "Studio" means verified in Roblox Studio through the MCP, on a local build or a cloud dev place. **No live client test was run.** Nothing here claims the live Hub → Match → Hub path passed; the morning test is in [MORNING_LIVE_TEST](../testing/MORNING_LIVE_TEST.md).

Legend: **FIXED** · **ALREADY FIXED BEFORE REVIEW** · **PARTIALLY FIXED** · **STILL OPEN**.

## P0

| # | Finding | Status | Runtime trace | Evidence |
|---|---|---|---|---|
| P0-1 | The Hub and the Match server disagree on Casual maps | **FIXED** (`b6b61f2`, `e896009`) | One predicate, `Matchmaking/MatchMapRules.refusal`. The Hub uses it in `CasualMatchRegistry.creationTarget`/`evaluate`, and the Match server's `MatchService` refusal uses it too. The universe's maps are code-side (`PlaceConfig` private-dev `matchMaps = { "crooked_suburb" }` → `PlaceDirectory.matchEnvironment` → `LiveConfig.withEnvironment`), never the live-config DataStore. Production is strict: `crooked_suburb` stays `planned` in `MapCatalog`. A Match server builds its reserved map with the production `Maps/MapLoader` (`GameplaySystem.reservedMap`). | Specs: `Matchmaking` (C-59 contract), `SliceFlow`. `tools/roblox/build-dev-places.mjs` fails if a declared map has no `MapLoader` builder. Studio: `crooked-suburb-test` built the map through `MapLoader`. |
| P0-2 | A Match server that refuses to run becomes a black hole | **FIXED** (`0f01ee3`) | `PlatformRuntime.declineMatch` closes the listing and directory entry, refuses arrivals and sends players home. It is called on every MatchService and GameplaySystem early return after identity, and it is applied late if the decline came before identity. | Spec: `MatchDecline`. Studio, cloud Match place (no reservation): "Match server declined its match: no registered match", with refused arrivals retried. |
| P0-3 | A solo test cannot start a managed match | **FIXED** (`b6b61f2`) | `MatchMapRules.minPlayers` gives `min(devMinPlayers, mode.minPlayers)` only in the `private-dev` environment and never for Ranked. Only PlaceConfig's private-dev entry sets `devMinPlayers = 1`. | Specs: `Matchmaking`, `SliceFlow`. |
| P0-4 | Beginner servers die after one match | **FIXED** (`cc31135`, `7f9bc48`) | `MatchCycle.shouldRestart` (Closed, settled, 20 s gap, never on a platform Match server) → `MatchService.nextRound` (new matchId, cleared roster and settlement, reset rules, re-admits present players). Graduates leave in the gap (`PlayerRouting.duringBeginnerMatch`). | Spec: `BeginnerRounds` (two rounds settle once each under their own ids; a replay pays nothing). Studio, cloud Beginner place: "next round 9253db16… with 1 player(s)", round 2 played and published its own result. |
| P0-5 | No server → client channel for results or rewards | **FIXED** (`cc31135`, `4ab678c`, `da687ed`) | Shared results: the `MatchState` folder carries `Scores` and `Results` JSON plus attributes. Private rewards: `ResultsViews.forPlayer` (saved / relayed / pending / failed / notInMatch) is written to the player's own `PlayerGui.SpkData.Rewards`. That ScreenGui replicates to that player only, and it is a snapshot a late client still reads. | Spec: `PlayerResults`. Studio: Top 3, scoreboard and the Rewards panel shown; a passive player's view said `withheld: insufficient participation`. |

## P1

| # | Finding | Status | Runtime trace | Evidence |
|---|---|---|---|---|
| P1-1 | The join cut-off (30 s) is far below the reward floor (84 s) | **FIXED** (`eb03899`, `0f01ee3`) | Hub: `CasualMatchRegistry.joinCutoffSeconds` = `Participation.thresholdSeconds(240)` (84 s) + a 15 s travel margin = 99 s. Match: `MatchAdmission.arrive` refuses a Casual Live joiner with less than the threshold left (`joinCutoff`). Reconnects are checked first and keep their seat. | Specs: `Matchmaking`, `MatchDecline`. |
| P1-2 | Match identity is read once | **FIXED** (`0f01ee3`) | `PlatformSystem` identifies asynchronously: 6 attempts with a 3 s backoff. Arrivals wait up to 30 s for identity, and a decline requested before identity is applied once it resolves. | Code trace; spec `MatchDecline` covers the late decline. |
| P1-3 | Refused arrivals can be stranded | **FIXED** (`0f01ee3`) | `PlatformRuntime.refuse` records `server.refused`. Each tick re-sends them home until they leave, and `playerRemoving` clears the record. | Spec: `MatchDecline` (a failed teleport is retried on the next tick). |
| P1-4 | The tutorial is never invoked | **FIXED** (`789f432`, `e1d480e`) | `TutorialSystem` (Beginner and unconfigured places) feeds server-observed play through `TutorialObserver` (pure) into `TutorialFlow`. The first pick counts as IntroSeen. Progress is written through `ProfileService.port().update` and published to `SpkData.Tutorial`. A Level 5+ player can skip on the Hub (`tutorial.skip`). | Specs: `TutorialObserver`, `TutorialUX`. Studio, cloud Beginner: first-pick screen → `loadout.save` → "Jump! First Haunt 2 / 9". A full nine-stage playthrough was not run in Studio. |
| P1-5 | Pushes are lost before the client listens | **FIXED** (`e1d480e`) | Screens rebuild from snapshots (`query.hub`, `MatchState`, `SpkData`), not from pushes. `PlatformClient.request` waits up to 8 s for the remotes, and `on` connects whenever they appear. | Studio: Hub HUD and Beginner screens populated after a cold start. |
| P1-6 | "Ready" does not exist on the server | **FIXED** (`cc31135`) | `ReadyUp` remote → `member.ready`. `Staging.loadoutDeadline` can only shorten the loadout timer, to a 3 s grace once everyone is ready. The `Ready` and `Present` attributes are published. | Studio: Ready → Locked. |
| P1-7 | Casual "Play Again" and kept disconnect rewards | **FIXED** as the review recommended (`5133b5d`) | The Match intent `casual.playAgain` is accepted only on a Casual match in `Closed`. It returns the player to the Hub with an `autoJoin` hint. The Hub treats teleport data as a hint only: after the arrival decides "stay", it runs `casual.join` server-side. Leavers keep history only: the S11 copy in `NEXT_PLAYABLE_SLICE.md` now says so. | Spec: `SliceFlow`. Not live-verified (needs real teleports). |
| P1-8 | No safe spawn for join-in-progress and respawn | **ALREADY FIXED BEFORE REVIEW** | The gameplay sim places every newly registered character (a joiner or a respawn): `ActorTracker` computes `spawnCFrame` from `MapWorld.spawnFor` = `SpawnResolver.pickSafe` against live actors and the pumpkin, and `ActorRules.step` applies it on that actor's first server step. The review's `grep SpawnLocation` missed that maps author `SpawnPoint`-tagged markers (`MapLoader` tags them; the dev yard has 16). | Studio tonight, cloud Beginner place: a reset during Live respawned exactly on marker Spawn03, 55 studs from the pumpkin (protect radius 18). |

## P2

| # | Status | Notes |
|---|---|---|
| P2-1 Serial return teleports | **FIXED** | The post-match auto-return sends everyone leaving in one tick as one `results` teleport per group of up to 16 (`StagingPublisher`), so they land on the same Hub server. A group refused before it starts (someone just left) falls back to one teleport each. `TeleportCoordinator.failed` gives a retried player their own record, so in any group teleport one player's retries never use up the others' attempts or restart their timeout. Specs: `MatchStaging`, `PlatformGateway`. Not run with a live group. |
| P2-2 The lock drops a read-only profile's in-match pick | **FIXED** (narrowed) | `lockLoadouts` keeps the member's validated pick only for a **read-only** profile. A writable profile still re-resolves from the saved loadout, because the Beginner first pick arrives through the platform's `loadout.save` and would otherwise be lost (the review's suggested fix would have dropped it). |
| P2-3 A shutdown leaves the directory entry open | **FIXED** | `PlatformRuntime.closeForShutdown` (Match `BindToClose`, wrapped in `pcall`) marks the entry closed and removes the listing. `match.closing` stops MatchService's phase sync from reopening it. A restart under the same reserved id fails `identify`, so the same matchId is never played twice. Spec: `MatchDecline`. The engine's soft-shutdown behaviour itself is not verified. |
| P2-4 Release write failure on lease hand-off | **STILL OPEN** (accepted) | Worst case is a 90 s wait for the stale takeover. |
| P2-5 `Beginner.MatchesPlayed` never written | **FIXED** | `MatchSettlement.settle` counts finished Beginner matches behind the base grant (once per matchId). Spec: `BeginnerRounds`. |
| P2-6 Lone lobbies at low population | **STILL OPEN** | Needs a product decision (memo below). Irrelevant to a one-player morning test. |
| P2-7 An unconfigured universe runs memory profiles | **STILL OPEN** | On the [pre-launch checklist](../testing/PRE_LAUNCH_CHECKLIST.md): the production universe needs its PlaceConfig entry before publishing. |
| P2-8 `/spk` in Studio Team Test | No change needed | Studio only. `test-level5` refuses in Studio. |
| P2-9 No gamepad or touch menu navigation | **PARTIALLY FIXED** | `Kit.focus` sets `GuiService.SelectedObject` on each slice screen's primary button, and buttons are at least 44 px tall. Menus capture input: the gameplay InputContext is off while one is open, and B is Back (`Kit.openModal`). Each menu's root is a selection group that stops at its edges, so focus cannot wander to buttons behind it, and closing a menu returns focus to where it was. A PC player whose last input was a gamepad also gets the starting focus. Engine-checked in Studio, but not with a physical gamepad. Phone canvases use compact layouts. Full focus maps (the cloud lane's `FocusGraph`/`SliceFocusMaps`), a physical-gamepad pass and console certification are not done. |
| P2-10 The dev Beginner place runs 1-player, short rounds | Documented | Do not use dev-place timings for pacing. Production Beginner keeps 2 players and 240 s. |
| P2-11 2 s Beginner phase observation | No change needed | — |

## Found in self-review (not in the review)

| Finding | Status |
|---|---|
| Live scores froze at the start of Live: `publishScores(math.huge)` stored `math.huge` as the last publish time, so the throttle refused every later update. The Keep HUD score bar, the Top keepers board and the "You've got the pumpkin!" banner stayed still; scoring itself was unaffected | **FIXED** (`9750016`). Studio: a held pumpkin's score climbed 1 → 2.7 → 4.4 on the cloud Beginner, and the client HUD showed "9.0 / 45 · 1st" on a local build. Republished at about 04:15 CDT |
| A join-in-progress player lost the Keep HUD after "Jump in" (the quick loadout cleared the layer and nothing rebuilt it) | **FIXED** (`2508eb2`): the update loop rebuilds the Live screen whenever none is up. Studio: a destroyed HUD came back within 0.6 s |
| A handler crash and teleport failure reasons left nothing in the server log | **FIXED** (`8f14d51`, `442ad6d`, `32737cf`): crashes are always warned; refused intents and Match arrivals are printed on the dev universe |
| The tutorial could stick at the Lit Fuse stage for the rest of a server session. Found in a full Studio FTUE run with real keyboard input. The observer reported a condition (Lit Fuse seen, moved 12 studs) only once. One long hold reaches heat 0.5 (~4.5 s) before 5 s of possession, so the Lit Fuse was seen during the possession stage, dropped by `TutorialFlow.record`, and never reported again | **FIXED** (`TutorialObserver.events(memory, observation, wanted)`): conditions are reported only while their stage is current; actions are unchanged. Specs reproduce it (they failed before the fix). Studio, production test place: all 10 stages with keyboard input over three rounds; possession → Lit Fuse in one hold; `tutorial_complete`; 0 errors. Design note: FTUE_AND_BEGINNER §9 asks for the burst; the code credits heat ≥ 0.5 while holding (unchanged) |
| A new player's first pick was used up without their choice, and the first-pick screen then blocked play. Found on the published Beginner place in Studio. Opening the match loadout re-sent the body's spawn monster (`mon` = werewolf) as `RequestLoadout`, which saves it as the player's preference. The tutorial saw a monster and moved on, but the first-pick screen only closed on its own click: it stayed over the match through Live with gameplay input paused (no dash, grab or attack) | **FIXED**: the loadout screen only highlights the current monster and never sends a pick for the player. The first pick closes whenever the server says the monster is chosen. Studio (production test place): the pick stays pending through Loadout. A real click on Witch closes it and applies it, with gameplay input on at Live. A pick saved through the remote closes the screen by itself |
| Three smaller client issues found while rehearsing the morning test with real clicks in Studio:

1. After a first pick, the match loadout still highlighted the spawn monster.
2. A new player's sound groups started at 100% while Settings showed Music and Ambience at 80%.
3. On a platform place, the first pick was saved to the profile only, so the body stayed Werewolf until the lock. | **FIXED** (`ee211b3`, `f63ea8b`, `7699053`):

1. The loadout highlight follows the body.
2. Settings go through `ControlSettings.sanitize`.
3. The first pick is also sent to the match, which validates it.

Studio on the published Beginner: Skeleton picked by click during Loadout is worn at once and highlighted. Music 0.80 and Ambience 0.80 with nothing saved |
| Phone canvases (~550 px) overflowed the Hub menu, the first pick, the loadout and the scoreboard; Settings was taller than the screen | **FIXED** (`ec73377`, `b2408f2`): compact layouts that follow the canvas, and a scrolling Settings panel |

## Doc contradictions (review §"Doc contradictions")

| # | Status |
|---|---|
| 1 Beginner post-match push | Updated: Beginner servers run consecutive rounds on the same server, and graduates leave in the gap. No `nextBeginner` push exists. |
| 2 Casual Play Again | Implemented as the Hub `autoJoin` hint (P1-7). |
| 3 Disconnect rewards | `NEXT_PLAYABLE_SLICE` S11 now says leavers keep history only. |
| 4 Join-in-progress window | `HUB_UX` cut-off line updated to the 99 s Hub cut-off and the Match-side refusal. |
| 5 Beginner minimum | Production 2 is unchanged. The dev place's 1 is a dev override (P2-10). |
| 6 "GameplaySystem starts whenever `workspace.Map` exists" | `CLAUDE.md` orientation updated: the place role decides. |
| 7 PlaceConfig all zero | Stale lines in `CANONICAL_STATE` and `NEXT_PLAYABLE_SLICE` marked with the four dev ids. |
| 8 Beginner JIP | Recorded. Beginner has no cut-off; the Casual cut-off does not apply there. |
| 9 Read-only beginners | Recorded. They are routed to the Hub. |
| 10 `Beginner.MatchesPlayed` | Now written (P2-5). |
| 11 Tutorial skip | A runtime exists (P1-4). |
| 12 Verification status | Consolidated in [PLATFORM_STUDIO_VERIFICATION](../testing/PLATFORM_STUDIO_VERIFICATION.md). |

## Decision memo: P2-6, lone lobbies at low population

**Today.** Current Game refuses a match in Locked…Countdown or in results. So when two players press PLAY a few seconds apart, the second can be put into a new one-player lobby. That lobby waits, because production needs 2 players to start.

**Options:**

1. **Keep it** and rely on population. This is the simplest option, but it is bad for a closed test with few players.
2. **Casual servers run consecutive rounds** (as Beginner now does with `MatchCycle`). A player who arrives during Locked, Countdown or results joins that server and waits for the next round on it. Play Again could also stay on the server.
   - Costs: Casual roster carry-over, a matchId per round (already the pattern) and admission of "next round" arrivals.
3. **Merge lone lobbies:** move the player in a one-player Waiting lobby into another lobby that is waiting. This needs cross-server coordination and an extra teleport. It is complex.

**Recommendation:** option 2. It reuses tonight's Beginner round cycle and the per-round settlement keys, and it also shortens Play Again. It changes Casual flow, so it waits for the developer's decision.


## Supplemental UX review (cloud/overnight-player-slice-ux, 2026-10-14)

The second cloud lane's ten runtime findings, audited against this branch. Each fix was checked in Studio as noted, and all four dev places were republished from `d4d47dd` at about 05:40 CDT.

| # | Finding | Status | Where / evidence |
|---|---|---|---|
| 1 | Tutorial attack stage needs a hit (Ghost's Phase Glide can't) | **ALREADY FIXED** (`789f432`) | The stage event is `AttackDemonstrated`: `Attacks.activate` stamps `abAt` for every attack, including Phase Glide, and `TutorialObserver` records it (never a hit). Progress persists through `ProfileService.port().update` |
| 2 | No per-player post-match data | **ALREADY FIXED** (P0-5) | `SpkData.Rewards` (placement, score, XP, Coins, Mastery, level from/to, graduation, withheld) plus `MatchState.Results` (Top 3, scoreboard). Settlement never depends on the UI |
| 3 | No replicated scores | **ALREADY FIXED**, plus a freeze **FIXED** tonight | `MatchState.Scores`, `Carrier`, `PhaseEndsAt`. Live updates had frozen after the first publish: fixed in `9750016` and Studio-verified |
| 4 | Lit Fuse invisible | **FIXED** (`d4d47dd`) | A discrete stage 0–3 on the objective (`LitFuse.stage`); the raw heat stays on the server. The client glow and the carrier's line follow it; no number. Studio: 1 → 2 → 3 → burst → 0 |
| 5 | Settings don't reach the client / inconsistent by place | **FIXED** (`e7630da`) | `PresentationSettings` was never fed (camera motion, shake and flash had no effect). Now fed by `Session.applySettings`, and the snapshot is republished after every save on both paths. All P0 settings are present: Master, Music, SFX, Ambience, Menu sounds, Reduced motion, Reduced camera motion, Camera shake, Reduced flash, Interface size |
| 6 | B = Back vs B = Dash; gameplay input under menus | **FIXED** (`e7630da`) | `Kit` modal stack: the gameplay InputContext is off while a blocking menu is open, and B closes the top menu. Studio: Settings open → disabled and Back bound; DONE → restored. A physical gamepad press is not verified |
| 7 | Pumpkin grabbable before Live | **FIXED** (`20bbce8`) | The replicated `locked` attribute and the `GrabArbiter` "match not live" denial (server and prediction). The pumpkin is home and unheld at match start and each round. Studio: a grab in Loadout is refused; a grab in Live works |
| 8 | PLAY failures bounce silently | **FIXED** (`634341e`) | Hub refusals already returned codes. Match-side refusals now travel home as stable codes (`MATCH_DECLINED`, `MATCH_ENDING`, `MATCH_NOT_JOINABLE`, `NOT_AVAILABLE_HERE`) and the Hub shows them. Spec: `MatchDecline` |
| 9 | Beginner dead server | **ALREADY FIXED** (P0-4) | `MatchCycle` consecutive rounds, Studio-verified on the cloud Beginner |
| 10 | Parties don't carry into matches | **Not claimed anywhere** (no change) | The slice and the morning test are solo. No doc here says parties persist into matches |

**Is `cloud/overnight-player-slice-ux` still safe to merge? YES.**

- A trial merge onto `d4d47dd` in a throwaway worktree had no conflicts (all of its files are new): 561 specs pass (532 + its 29), the type check is clean, StyLua and Selene are clean, and the production build succeeds.
- **Two cautions:**
  - its `src/shared/UX/MatchScreens.luau` (pure screen router) has the same name as the client's `src/client/UI/Screens/MatchScreens.luau`, which is confusing but harmless;
  - its CONTRADICTIONS and HANDOFF docs describe `feb2b5c`, so items 1–9 above are now stale there.
- Not merged here: the overnight run stays on its branch.
