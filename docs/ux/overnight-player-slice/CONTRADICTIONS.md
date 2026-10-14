# Contradictions and gaps found (player slice, 2026-10-14)

Everything found while auditing docs and runtime for the player slice, at `integration/full-production` `feb2b5c`. This **adds to** the reconciliation register ([CONTRADICTION_REGISTER](../../reconciliation/CONTRADICTION_REGISTER.md), `C-xx`, written at `2bd7ab8`). Rows here use `OPS-xx`. Where a row restates a `C-xx` it is because that row is still true at `feb2b5c` and matters for the slice, or because the runtime moved since.

**Blocker** means the slice's player-facing loop cannot work as specified until it is resolved. Owner lanes: **Local** (the local runtime builder: match, platform, profile, routing), **Gameplay** (`src/shared/Gameplay`), **Design** (Figma), **Docs**.

## A. Blockers

| ID | What contradicts | Docs / brief say | Runtime does (`feb2b5c`) | Resolution in this spec | Owner |
|---|---|---|---|---|---|
| OPS-01 | Tutorial attack objective | Brief: the attack lesson is **"Use your monster attack"** and must work for Ghost. Reconciliation §4: `AttackDemonstrated` per attack, fallback on the second use (= C-11) | `TutorialFlow` stage `attack` completes on `AttackHit` (`TutorialFlow.luau:41`); Phase Glide never hits; nothing calls `TutorialFlow.record` at all | Copy and lesson rules fixed in [SCREENS_1](SCREENS_1_ARRIVAL_FTUE_GRADUATION.md) "The attack lesson". Runtime must rename the event and emit it per attack before the Yard ships. Until then: degraded FTUE (first pick + tips, no lesson lanterns) | Gameplay + Local |
| OPS-03 | Results reach the client | [PRESENTATION_ARCHITECTURE](../../architecture/PRESENTATION_ARCHITECTURE.md) §2/§7: the server publishes the frozen `MatchResult` (`{ phase, phaseEndsAt, result? }`); [POST_MATCH_UX](../POST_MATCH_UX.md) assumes Top 3, scoreboard and reward lines on every client | No remote, push or attribute carries the result, the winner, placements, reward lines, level changes or Mastery changes. `ResultsViews` is only called by a spec | Results publication contract in [COMPONENT_MAP](COMPONENT_MAP.md) §4; every `PM-*` screen has a "no data" state that never fakes numbers | Local |
| OPS-04 | Keep HUD scores | [FIGMA_PRIORITY_SLICE](../../reconciliation/FIGMA_PRIORITY_SLICE.md) P0-4 and [MODES_AND_MATCH_FLOW](../../architecture/MODES_AND_MATCH_FLOW.md): a score bar with own score, leader and target for up to 16 players | No per-player score, possession or leader is replicated (no attributes, no leaderstats, no remote); `KeepThePumpkinRules.state.scores` is server-only | HUD contract in [COMPONENT_MAP](COMPONENT_MAP.md) §4 (score snapshot ≤ 4 Hz); the HUD hides numbers when data is missing | Local |
| OPS-05 | Lit Fuse heat on the pumpkin | LOCKED: strong Lit Fuse feedback, heat shown on the pumpkin only, no numbers | `LitFuse` state is server-only; `Rules.heatFraction()` has no caller; no client heat signal | Replicate a coarse heat stage (e.g. 0–4) on the pumpkin for presentation only; the HUD never shows it as a number | Local + Gameplay |
| OPS-08 | Settings actually apply | [CROSS_PLATFORM_REQUIREMENTS](../../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7 (LOCKED list, honoured by every system); [PLAYER_DATA_AND_PROGRESSION](../../architecture/PLAYER_DATA_AND_PROGRESSION.md) §2: settings persist | The client never loads settings (`PresentationSettings.set` has no caller): everyone runs on defaults, including Reduced Flash. Read path only on the Hub (`query.hub.settings`); write path only on Beginner/Match (`UpdateSettings`), which **replaces** the table. No Ambience key (= C-22, C-23) | [SCREENS_4](SCREENS_4_SETTINGS_AND_ERRORS.md) ST-01: client sends the full table; one Reduced motion toggle maps to `ReducedCameraMotion`; runtime asks: gateway `settings.get/update` on every role with merge, `AmbienceVolume`, a client settings loader | Local |
| OPS-16 | Inputs during menus and cinematics | [RESPONSIVE_INPUT_MATRIX](../RESPONSIVE_INPUT_MATRIX.md) §2.3: **B = back one level, always**; menus own the controller while open; results never require input | Gameplay input is not gated by phase: move, dash, grab and attacks run during Waiting, Loadout, Intro, Countdown and the results phases. **B is also Dash**, Y is the attack, X is Grab. The pumpkin is not sent home at `Loading` or `Live` (`placeAtStart`, `KeepThePumpkinRules.reset`), so a player who grabs it before `Live` starts the match already scoring | Client: while a modal slice screen (`LS-*`, `PM-*`, `ST-01`, `GRAD-01`) has focus, gameplay actions must not fire (verify how `InputContext` enablement behaves under Server Authority in Studio). Server: gate attacks/grab outside `Live` or return the pumpkin home at `Live` (gameplay call, not UX) | Local + Gameplay |
| OPS-30 | PLAY can start a match | [CANONICAL_STATE](../../reconciliation/CANONICAL_STATE.md) §20: Crooked Suburb is the first production map | `MapCatalog.crooked_suburb.status = "planned"` (= C-30): `casual.join` answers `MATCH_UNAVAILABLE` for everyone; a managed Match server refuses non-playable maps | `CG-07` "Matches are resting" is the honest state until the map goes `live` with a production loader | Local |

## B. Contradictions resolved by this spec

| ID | What contradicts | A says | B / runtime says | Resolution |
|---|---|---|---|---|
| OPS-02 | Attack lesson wording | [COPY_DECK](../COPY_DECK.md) `tutorial.attack.*` and [BEGINNER_PRODUCTION_BRIEF](../../reconciliation/BEGINNER_PRODUCTION_BRIEF.md) §5: per-monster prompts ("Pounce a scarecrow", "Gust the scarecrows") | Brief: the objective is "Use your monster attack" for every monster | One universal prompt + the attack name as a caption; the per-monster lines move to the L1 station hint and never say "hit" ([COPY_DECK.md](COPY_DECK.md) §2) |
| OPS-17 | Graduation length | [FTUE_AND_BEGINNER](../FTUE_AND_BEGINNER.md) §7: ≤ 12 s first time, separate interrupted variant | `SequenceRegistry` `generic_graduation` caps at **8 s**; brief: brief, skippable, not a cinematic | ≤ 8 s, skippable after 1 s, one variant for every arrival (so F-18 is no longer needed for the slice) |
| OPS-18 | Current Game states | [HUB_UX](../HUB_UX.md) §7.1 `CG-04` Ending soon, `CG-05` Full, `CG-09` Party doesn't fit; [ERROR_STATES_UX](../ERROR_STATES_UX.md) `ERR-08` auto-retry on `MATCH_FULL`/`MATCH_ENDING` | The portal never selects ending, full or cut-off listings; `casual.join` never returns `MATCH_ENDING`/`MATCH_NOT_JOINABLE`, and `MATCH_FULL` only for a party with no room anywhere | Those states are dropped from the slice ([SCREENS_2](SCREENS_2_HUB_AND_PLAY.md) CG table) |
| OPS-19 | Two refusal vocabularies | [SCREEN_STATE_CONTRACTS](../SCREEN_STATE_CONTRACTS.md): every screen designs for `ErrorCodes` | `RequestLoadout` and `UpdateSettings` answer raw reason strings (`locked`, `notInMatch`, `tooLarge`, …), not `ErrorCodes` | Both vocabularies mapped in [SCREENS_4](SCREENS_4_SETTINGS_AND_ERRORS.md); moving those remotes onto the gateway would unify them (Local, later) |
| OPS-20 | Minimum Hub entries | [HUB_MINIMUM_SLICE](../../reconciliation/HUB_MINIMUM_SLICE.md) §3/§6: "More ways to play" with a Ranked card, Locker, Rewards, Challenges, Profile in the menu | Ranked eligibility can never pass (tutorial never completes); no Hub path saves a loadout; reward flags are off | Hub P0 shows only PLAY, Settings, Help (+ Party when in one). Each other entry appears the day its path works ("no dead buttons") |
| OPS-21 | Winner stamp copy | `pm.wins` "{name} WINS!" | [COPY_DECK](../COPY_DECK.md) §2's own rule: no placeholder at the start of a sentence; display stamps ≤ 22 characters, names up to 20 | "WINNER!" stamp + the name on its own line |
| OPS-22 | `cg.endingSoon` | "Ending soon · next game next" | Unreachable (OPS-18) and unclear | Dropped |
| OPS-26 | Reduced Motion in cinematics | [MIDNIGHT_PAPER_AND_INK](../MIDNIGHT_PAPER_AND_INK.md) §12.4 | Title-card fades, lantern tweens and the objective-light tween ignore Reduced Motion and Reduced Flash; only camera glides honour Reduced Camera Motion | `MT-01` requires them to honour the setting once settings load (OPS-08) |
| OPS-27 | Intro length vs phase | Intro phase 8 s | Crooked Suburb's authored intro is 5.6 s; the camera returns at 5.6 s, leaving ≈ 2.4 s of live camera before Countdown with players able to move (OPS-16) | `MT-01` fills the gap with the objective card |

## C. Gaps and stale text worth fixing (not blockers)

| ID | Item | Detail | Owner |
|---|---|---|---|
| OPS-06 | Hub characters | Since `3614376` the Hub never starts the match runtime: no input contexts, no monster skins; players are **stock Roblox avatars** in the Hub. C-49's wording ("GameplaySystem starts a match on any place with a map") is now stale; the need (a Hub social mode with monster presentation, movement only) stands | Local + Docs |
| OPS-07 | `Beginner.MatchesPlayed` | Never incremented. `beginner_graduated.matches` is always 0; `Onboarding` uses it to detect `firstLogin` | Local |
| OPS-09 | Settlement hold deadline | While Rewards holds for settlement (≤ 30 s), `PhaseEndsAt` is not republished, so clients see a past deadline | Local (republish), UX already copes (`ERR-R2`) |
| OPS-10 | Clock bases | `PhaseEndsAt` is server wall time; character cooldowns (`abCd`, `dCd`) and pumpkin times (`protEnd`, `noGrab`, `burstAt`) use the simulation's `time()`, which the client cannot compare to `GetServerTimeNow()` | UX: start cooldown rings on attribute change with the catalog duration; Local: optional wall-time mirrors |
| OPS-11 | `ResultsViews.rewards` | No level, graduation or Mastery-level fields; adds a `passXp` line from `grants.battlePassXp` though nothing is banked without a pass | Local (when wiring results) |
| OPS-12 | Podium | `SequenceRegistry` generic Top 3 cap 8 s is longer than the 7 s `Podium` phase; no podium presentation exists | Local |
| OPS-13 | Silent arrival refusal | A Match server that refuses an arrival teleports the player back with purpose `results` and no reason the client can show (see OPS-36 for when this actually happens) | Local (purpose or push) |
| OPS-36 | Late PLAY bounces | [HUB_UX](../HUB_UX.md) `CG-02` promises that PLAY during the loadout joins "with the remaining timer". The portal only selects `Waiting`/`Loadout` listings, but its snapshot is up to 10 s old and travel takes seconds, while admission refuses Casual arrivals in `Locked`, `Loading`, `Intro` and `Countdown` (16 s) as `notJoinable` and sends them back to the Hub silently (`MatchAdmission.arrive` → `MatchTypes.acceptsJoiner`). Players who press PLAY late bounce with no explanation | Local (recommended: admit those arrivals as joiners with the existing quick-loadout path, no intro replay); UX mitigation in SCREENS_2 `LD-02` and SCREENS_3 `HUB-11P` |
| OPS-14 | Level 1–4 on the Hub | If a Router → Beginner teleport fails and the player lands on the Hub, the Hub never re-routes them | Local |
| OPS-15 | Read-only pick | A read-only profile's in-lobby pick is not saved and the lock re-resolves it from the profile, so the pick can revert | Local (keep the session pick for read-only profiles) |
| OPS-23 | Current Game is not per-Hub | [PLACE_AND_MATCH_ARCHITECTURE](../../architecture/PLACE_AND_MATCH_ARCHITECTURE.md) §4 table describes a `hubgame/<HubJobId>` pointer; the runtime selects from one Casual registry snapshot per Hub (`HubPortal`, `CasualMatchRegistry.select`) | Docs |
| OPS-24 | `PlatformClient` comment | Its push-topic list omits `staging` and `partyFollow` | Local (trivial) |
| OPS-28 | Beginner staging | [MATCH_STAGING](../../architecture/MATCH_STAGING.md) §1 lists the `beginner` flow and `nextBeginner` option as if published; nothing pushes them (the Beginner place sends no staging at all) | Docs (or Local if it should publish) |
| OPS-29 | Graphify | [CLAUDE.md](../../../CLAUDE.md) requires `graphify query`/`update`; the CLI is not installed in the cloud container and `graphify-out/` is not in the repository | Local (decide whether the graph is committed) |
| OPS-31 | Tutorial gate | Finishing the tutorial does not gate Beginner matches (`BeginnerRuntime.next` has no tutorial check) and every Beginner arrival is rostered into the local match, so a learner can be pulled into a match mid-Yard (F-11 still open) | Local |
| OPS-32 | FOV punch comment | `Effects.luau` comment says "+5°"; `CameraConfig.MAX_FOV_PUNCH = 4` | Local (trivial) |
| OPS-34 | Custom loading screen | No `ReplicatedFirst` mapping in `default.project.json`, so a branded first-frame loading card needs a project change | Local |
| OPS-35 | Router has no UI | The Router spawns no character and shows nothing (players see an empty world for a few seconds) | Local (client `LD-01`) |

## D. Reconciliation rows re-checked at `feb2b5c`

| C-xx | Still true? | Note |
|---|---|---|
| C-11 / C-12 tutorial never fed | Yes | OPS-01 |
| C-19 Casual Play Again | Yes | Spec chooses Play Again → Hub → reopen Current Game ([SCREENS_3](SCREENS_3_MATCH_AND_RESULTS.md) `PM-40`, `HUB-11P`) |
| C-20 Beginner cadence (one match per server) | Yes | `BEG-04` Play again = `beginner.next` |
| C-22 / C-23 audio keys, settings save | Yes, and worse: the client never applies settings | OPS-08 |
| C-24 analytics never leave the server | Yes | All `ux_*` hooks here are proposals |
| C-30 Crooked Suburb `planned` | Yes | OPS-30 |
| C-31 spawn protection | Yes | Never promised in copy |
| C-32 join cues only logged | Yes | Client derives joins from `staging quickLoadout` |
| C-33 ready signal | Yes | READY = "my pick is in" ([SCREENS_2](SCREENS_2_HUB_AND_PLAY.md) `LS-03`) |
| C-49 Hub starts a match | **Changed**: the Hub no longer starts a match; it now has no gameplay at all | OPS-06 |
| C-59 join cut-off below the earning threshold | Yes | Risk #10 in the [README](README.md) |
| `PlaceConfig` all `0` (CANONICAL_STATE §0) | **Changed**: the private dev universe has real Router/Beginner/Hub/Match ids | Routing is live in the dev universe |
