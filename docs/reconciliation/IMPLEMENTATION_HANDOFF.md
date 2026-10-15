# Implementation handoff: the next playable slice

The phased build order for the [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md), from the real-persistence gate to a closed test (CT-1). Each phase lists the files it will likely touch, the docs, its dependencies, acceptance, tests, Studio requirements and manual asset work. Facts are from `2bd7ab8`; re-read the merged code before starting each phase. Back to [CANONICAL_STATE](CANONICAL_STATE.md).

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md). Casual teleports, the Play again auto-join on arrival and "no match starts in the Hub" below are superseded; PLAY NEXT queues the next same-server round. Ranked and Custom teleports are unchanged.

## 0. Read first

- **Owners.** *Local lane* = the session doing persistence, profile ownership, SettlementRelay and cross-place routing. *Runtime* = MatchService, platform intents, Hub/Beginner runtime. *Gameplay* = `src/shared/Gameplay`, attack behaviours, tutorial events. *Design* = Figma. *Art* = Blender. *Audio*. With one developer these are sessions, not people; the split exists to avoid two sessions editing the same files.
- **Never in a UX or content task:** persistence, SettlementRelay, profile ownership, economy numbers, Ranked math.
- **Figma gate (LOCKED):** no production GUI before its Figma screen is approved. Before approval, client work is limited to pure view models, state machines and data contracts with headless specs ("C-pre", [UX IMPLEMENTATION_HANDOFF](../ux/IMPLEMENTATION_HANDOFF.md) §1).
- **Uploads, publishing, place creation and product creation** need explicit developer approval at the time. Asset ids are never guessed.
- **Every code phase** ends with `stylua --check src tests`, `selene src tests`, `node tools/tests/run-luau-tests.mjs`, `node tools/tests/typecheck.mjs`, `rojo build` of every project, and `graphify update .`; engine behaviour is verified in Studio through the MCP with the client count stated.

### Start now (no runtime overlap with the local lane)

These touch no file the local lane owns and unblock the longest poles:

1. **Design:** Figma P0-1 Foundations, P0-2 font decision, P0-3 Components ([FIGMA_PRIORITY_SLICE](FIGMA_PRIORITY_SLICE.md)).
2. **Art:** the objective pumpkin B-01 in a background Blender build, and the Yard and Hub blockout sketches ([ASSET_PRIORITY_SLICE](ASSET_PRIORITY_SLICE.md)).
3. **Audio:** the audio direction brief.
4. **Developer decisions** that gate Phase 1–2: D-01 (Beginner architecture), D-02 (testing-policy amendment), D-03 (rollover policy), D-04 (lone player), D-05 (first pick), D-06 (Beginner JIP), D-07 (forced-drop challenges) ([CANONICAL_STATE](CANONICAL_STATE.md) §21).

## Phase 0: real persistence gate satisfied

| | |
|---|---|
| **Owner** | Local lane (in progress) |
| **Files** | Owned by the local lane: `src/server/Profile/*`, `src/server/Match/PlayerSettlement.luau`, `src/server/Platform/Roblox/PlaceConfig.luau` (the four dev place ids, typed in, never guessed) |
| **Docs** | [PERSISTENCE_STUDIO_VERIFICATION](../testing/PERSISTENCE_STUDIO_VERIFICATION.md), [PLATFORM_STUDIO_VERIFICATION](../testing/PLATFORM_STUDIO_VERIFICATION.md) (updated by the local lane) |
| **Depends on** | The private RolaWorks dev places (Router, Beginner, Hub, Match) |
| **Acceptance** | Persistence checks 1–10, then 11–13 across Match → Hub; Platform §0–§4 and reconnect; Router → Beginner for a Level 1 profile and → Hub for Level 5+; a Level 5 graduate lands in the Hub with the `graduation` push; Casual and Ranked teleports work between dev places (Casual superseded 2026-10-14: it no longer teleports) |
| **Tests** | Existing persistence, relay and platform specs stay green |
| **Studio** | Private dev experience, *Studio Access to API Services* on, `STUDIO_MODE = "isolated"` locally (never committed) |
| **Manual assets** | None |
| **Exit** | The local lane's report states each check as run or not run; this plan treats anything not run as not passed |

## Phase 1: Beginner environment foundation

| | |
|---|---|
| **Owner** | Gameplay (spike), Runtime (loader), Art |
| **Files** | Spike: `src/shared/Gameplay/` (World and objectives: N pumpkin instances with an owner; a practice context isolated from the live match), `src/shared/Gameplay/MapWorld.luau`. Loader: new `src/server/Maps/MapLoader.luau` (builds a production map from `Shared/Maps/<content>/Layout` + `Dressing` + the kit, replacing the DEV assembler in `dev/crooked-suburb/` for production places), `src/server/Maps/MapMarkers.luau` (new markers `YardSpawn`, `YardStation`, `YardTarget`, `BroomLane`, `RingBounds`, `MatchGate`), `src/shared/Catalog/MapCatalog.luau` (`crooked_suburb` → `live`), new `src/shared/Maps/FirstHaunt/` (Yard layout data). Pumpkin: `src/server/Objective/PumpkinSpawner.luau` keeps the invisible gameplay ball (collision, carry); a client presentation module renders the Blender pumpkin on it (so viewer-local pumpkin skins work later) |
| **Docs** | [BEGINNER_PRODUCTION_BRIEF](BEGINNER_PRODUCTION_BRIEF.md); record the spike verdict and D-01 in [DECISION_LOG](../decisions/DECISION_LOG.md); P-33 when Crooked Suburb goes `live` |
| **Depends on** | Phase 0 for anything that needs real places; the spike and the loader can start on a branch that does not touch local-lane files |
| **Acceptance** | Spike: with one learner in a practice context and a Keep match live in the same place, neither can grab, hit or score in the other's context (headless spec + 2-client Studio run). Loader: a production place builds Crooked Suburb with 0 marker problems and every 16-player layout rule passing, without `dev/`. Pumpkin: B-01 reads loose and carried at phone size, heat states visible, carry clearance against all four monsters. Yard blockout: the walk-through in the brief §13 |
| **Tests** | Isolation spec; loader spec over the layout data (same rules as `MapLayout`); marker spec for the new tags |
| **Studio** | Solo and 2-client runs; Crooked Suburb intro/outro replayed on the loader-built map |
| **Manual assets** | B-01 objective pumpkin; Yard blockout then B-02…B-12; far-bank backdrop. Upload approvals for each import |

If the spike fails, switch D-01 to the reserved-server Beginner option: the Yard place runs practice only, and Beginner matches run on reserved Match servers through a Level 1–4-only Current Game. Phases 2–9 stay in the same order.

## Phase 2: FTUE runtime integration

| | |
|---|---|
| **Owner** | Gameplay + Runtime |
| **Files** | `src/shared/Tutorial/TutorialFlow.luau` (stage `attack` event `AttackHit` → `AttackDemonstrated`), `src/shared/Gameplay/AttackBehaviors/{Pounce,HexGust,PhaseGlide,RattleApart}.luau` (emit the demonstrate facts the server already has), new `src/server/Tutorial/TutorialService.luau` (maps server-observed events to `TutorialFlow.record` through `ProfileBridge` update; Yard station geometry checks; the `IntroSeen` intent that can only complete `intro`, F-10), `src/shared/Catalog/AttackCatalog.luau` (`tutorialDemo` data per attack), `src/server/Match/MatchService.luau` (**consecutive matches on Beginner servers**: reset to `Waiting` after `Closed` and the choice window; learners in the Yard never rostered), `src/server/Platform/BeginnerRuntime.luau`, `src/shared/Platform/Intents.luau` + `src/server/Platform/Handlers/*` (`loadout.save`, F-07), Yard runtime for personal objects and no Yard knockback (F-11), `src/shared/Matchmaking/CasualMatchRegistry.luau` + `src/shared/Flags/LiveConfig.luau` (join cut-off derived from `Participation.MIN_PLAY_FRACTION`, C-59), tutorial analytics emission (`tutorial_started`, `tutorial_step`, `tutorial_complete`) into the existing sink |
| **Docs** | P-15, P-16 (Wave 1), P-16b (Wave 4); [FTUE_AND_BEGINNER](../ux/FTUE_AND_BEGINNER.md) follow-ups F-01, F-07, F-10, F-11, F-19 marked done |
| **Depends on** | Phase 0 (MatchService and platform handlers are only edited after the local lane's changes are merged); Phase 1 spike and Yard markers; decisions D-01, D-04, D-05, D-06 |
| **Acceptance** | A fresh profile completes the Yard as each monster; the Ghost never needs a hit; a second completed use always completes `attack`; a client cannot complete any stage by sending a message; a Beginner server runs a second match after the first closes; a learner mid-Yard is never rostered; `Tutorial.Completed` becomes true and Ranked eligibility can now pass its tutorial line; the first pick is saved and used at the next lock; a joiner is never admitted with less time left than the participation threshold |
| **Tests** | Specs for each demonstrate condition (inside/outside radius or cone, completed vs interrupted glide), the fallback, spoofed events refused, consecutive lifecycle reset, Yard rostering rule, `loadout.save` validation and fallback, the derived cut-off |
| **Studio** | Solo per monster; 4 clients (two learners in the Yard while two play the match); disconnect and rejoin at each stage |
| **Manual assets** | Yard assets from Phase 1; Yard audio P0 set |

## Phase 3: minimum Hub

| | |
|---|---|
| **Owner** | Runtime + Art |
| **Files** | `src/server/Systems/GameplaySystem.luau` (role-aware start: the Hub runs a **social mode**, characters from the saved loadout, movement only, no objective, no match, no hits), `src/server/Platform/PlatformRuntime.luau` (auto-join on arrival for Play again; the arrival purpose on the `graduation` push, F-18), `src/shared/Platform/Intents.luau` + handlers (`settings.update` through the gateway, F-16), `src/server/Platform/HubState.luau` (rejoin target and time left, F-21), new `src/shared/Maps/Hub/` (plaza layout and markers: spawn crescent, Gate trigger) |
| **Docs** | [HUB_MINIMUM_SLICE](HUB_MINIMUM_SLICE.md); P-20 (Wave 1) |
| **Depends on** | Phase 0 (the Hub place exists and routing works); the Hub blockout |
| **Acceptance** | [HUB_MINIMUM_SLICE](HUB_MINIMUM_SLICE.md) §8 except the UI items (those land in Phase 5); no match starts in the Hub; no player can move another in the plaza; a settings change through the gateway persists; an auto-join arrival runs `casual.join` before anything else |
| **Tests** | Social-mode spec (no hits or objective), `settings.update` validation and size cap (the merge must not wipe unknown future keys such as `Controls`), auto-join flow over the platform fakes, `graduation` push purpose |
| **Studio** | Hub with 1, 4, then 16 clients (16 on live dev servers where practical) |
| **Manual assets** | H-01 Gate; plaza dressing from the kit; Hub ambience |

> **Stale (2026-10-14):** the Hub now hosts its own public Casual round by role in a gameplay region far from the plaza, so "no match starts in the Hub" holds for the plaza only, and the Play again auto-join on arrival is no longer needed (PLAY NEXT stays on the same server). See [HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md).

## Phase 4: Figma P0 screens

| | |
|---|---|
| **Owner** | Design (plus C-pre client logic) |
| **Files** | Figma file `SPOOKSIDE-UI` pages per [FIGMA_PRIORITY_SLICE](FIGMA_PRIORITY_SLICE.md) §3. C-pre in code: `src/shared/UX/` pure modules with specs: platform class (screen size + ten-foot flag), last-input mode, server-deadline countdown formatting, staging stage → screen id router, focus-graph validator (every screen declares initial focus and back target), Next Up picker (priorities 1, 2, 4, 5, 7; never Shop, Premium or Pass), prompt fallback-ladder state machine |
| **Docs** | Approvals recorded on the Figma 00 Cover index; P-14 copy once the Coins note is designed |
| **Depends on** | Nothing for P0-1…P0-3 (start now); the D-02 decision for the font plan |
| **Acceptance** | [FIGMA_PRIORITY_SLICE](FIGMA_PRIORITY_SLICE.md) §8; C-pre specs cover every branch |
| **Tests** | C-pre headless specs; type check includes the new `src/shared/UX` roots |
| **Studio** | None (design) |
| **Manual assets** | 2D exports from approved frames: design-system kit, monster portraits × 4, map and mode cards, loading and travel art, title/countdown cards, icon set |

Phase 4 runs in parallel with Phases 1–3; Phases 5–7 consume its approvals in the order the screens are needed.

## Phase 5: Current Game + loadout

| | |
|---|---|
| **Owner** | Runtime + client |
| **Files** | New `src/client/Controllers/{Hud,Staging,Loadout,Settings}Controller.luau` and a `src/client/UI/` component layer built from the approved Figma components; `src/client/Platform/PlatformClient.luau` (now required); `src/server/Match/MatchService.luau` (ready remote and `Staging.loadoutDeadline`, F-06; spawn protection window for joiners; consuming nothing new from the client except intents); `src/shared/Input/ControlSettings.luau` (new keys: `UiVolume`, `AmbienceVolume`, `ReducedMotion`, `Tips`, `CompactResults`, F-04) |
| **Docs** | [HUB_UX](../ux/HUB_UX.md) §3, §7; [LOCKER_AND_MASTERY_UX](../ux/LOCKER_AND_MASTERY_UX.md) §2; P-22 (Wave 2, needs approval of the LOCKED audio list), P-31b and P-32 (Wave 4) |
| **Depends on** | Phases 2–3; Figma P0-3, P0-5, P0-9, P0-10, P0-12 approved |
| **Acceptance** | PLAY → travel → select → Ready → lock → intro on all three input types (since 2026-10-14 there is no travel for Casual: PLAY → loadout on the same Hub server); Ready shortens and never extends the timer; join-in-progress: quick selection, safe spawn with protection, the personal overlay, no intro replay for anyone; settings screen changes and persists from the Hub, First Haunt and matches; Locker saves the monster |
| **Tests** | Ready-signal spec; spawn-protection spec (ends on attack, dash or grab); settings sanitize specs for the new keys; client state machines from Phase 4 |
| **Studio** | 2-client fresh match; 2 + 2 join-in-progress; settings on each place role |
| **Manual assets** | UI and icon exports; UI audio set |

## Phase 6: Crooked Suburb full loop

| | |
|---|---|
| **Owner** | Client presentation + Art + Audio |
| **Files** | New `src/client/Controllers/MatchHudController.luau` (Keep HUD: score bar with no target, carrying, loose marker, OOB, last 30 s, `TIME!` (Keep is timer-based since 2026-10-14), `TIP-*` slots); `src/client/Presentation/Cinematic/TitleCard.luau` (replace TEMP cards with approved ones); `src/client/Presentation/Effects.luau` (Lit Fuse heat and burst on the new pumpkin visual); match audio wiring into the existing sequence sound beats; `src/shared/Maps/CrookedSuburb/Dressing.luau` (tint fixes only: decor pumpkins and hay mound saturation, the bell-tower stair readability; no layout change) |
| **Docs** | [CANONICAL_STATE](CANONICAL_STATE.md) §20 items closed; `crooked-suburb-kit.md` known gaps updated (P-24, P-33) |
| **Depends on** | Phases 1, 5; Figma P0-4 approved; B-01 imported; P0 audio sets |
| **Acceptance** | A full Current Game match on Crooked Suburb with production HUD, title cards, countdown, the Blender pumpkin, Lit Fuse heat and burst audio-visuals and P0 audio; 8 clients clean; 16 where practical; device performance captured per [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) §3 |
| **Tests** | HUD view-model specs (score ordering, last-30-s trigger from the server deadline); no new gameplay rules |
| **Studio** | 4, 8 and 16 clients as available; Reduced Flash and Reduced Camera Motion on and off |
| **Manual assets** | Pumpkin heat VFX, loose marker, match and ambience audio, drifting-leaf sprite (P1) |

## Phase 7: results, rewards and return

| | |
|---|---|
| **Owner** | Runtime + client |
| **Files** | `src/server/Match/MatchService.luau` (publish `UX/ResultsViews.topThree/scoreboard/rewards` and resolve `UX/SequenceRegistry`; the seam marked "Not yet" in [PLATFORM_AND_META_SERVICES](../architecture/PLATFORM_AND_META_SERVICES.md) §16.1); new `src/client/Controllers/ResultsController.luau` (Top 3 podium with the generic pose fallback, scoreboard, full and compact rewards, withheld, aborted, `PM-40`); Play again auto-join (server half in Phase 3; superseded 2026-10-14 by same-server PLAY NEXT); `BEG-04`; graduation client sequence `GRAD-00…05` and `LD-GRAD`; Rewards panel client (Daily, Playtime, Challenges); rollover **"earned is owned"** in `src/shared/Meta/PlaytimeRewards.luau`, `src/shared/Challenges/ChallengeService.luau` and `src/shared/Seasons/BattlePass.luau` (if D-03); Mastery rewards granted at settlement and `allowAttacks` removed from `MonsterMastery.claimMilestone` (F-08, C-06); forced-drop challenge pool change (economy lane, if D-07) |
| **Docs** | P-12 (Wave 2), P-20b (Wave 4); [POST_MATCH_UX](../ux/POST_MATCH_UX.md), [REWARDS_UX](../ux/REWARDS_UX.md) |
| **Depends on** | Phases 5–6; Figma P0-6, P0-8, P0-13 approved; decisions D-03, D-07, D-14 |
| **Acceptance** | Results never wait on a client and never lose anything when skipped or left; Play again lands in the next Current Game loadout with the party; a Beginner Level 5 crossing shows `PM-30g`, then `GRAD-00`, then the Hub sequence once; reached rewards are never lost at a rollover (if D-03); no Mastery path grants an attack |
| **Tests** | ResultsViews publication spec; rollover auto-grant specs (granted once under the normal key, no grant for progress made while a flag was off, replay is a no-op); Mastery settlement grant spec; idempotency suite rerun (`tests/EconomyIdempotency.spec.luau`) |
| **Studio** | Full loop solo and with 4 clients; leave during each results step; force a slow store to engage the 30 s hold |
| **Manual assets** | Podium scene dressing from the kit; graduation art; results and reward audio |

## Phase 8: mobile and controller

| | |
|---|---|
| **Owner** | Client + Design review |
| **Files** | `src/client/UI/` focus system and platform layouts; touch HUD at Small/Default/Large; `src/shared/Input/InputBindings.luau` (touch slots already exist for every action); progressive button reveal in the Yard; optional `src/client/Controllers/QualityController.luau` (two-step decoration tier, only if devices miss targets) |
| **Docs** | [RESPONSIVE_INPUT_MATRIX](../ux/RESPONSIVE_INPUT_MATRIX.md); [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) §2, §4, §7 |
| **Depends on** | Phases 5–7; Figma P0-14 reviews |
| **Acceptance** | [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) §2 and §7 on a real phone and a real console (or the stated substitute); the View/Back menu binding verified on a device |
| **Tests** | Focus-graph validator over every screen module; glyph swap spec |
| **Studio** | Device emulation for layout only; real devices for acceptance |
| **Manual assets** | Glyph sets for Xbox and PlayStation if the engine's own images are insufficient |

## Phase 9: closed-test telemetry and readiness

| | |
|---|---|
| **Owner** | Runtime |
| **Files** | `src/server/Analytics/AnalyticsService.luau` (forward drained, validated events to the chosen destination; environment tag), `src/shared/Analytics/AnalyticsEvents.luau` (new `ux_` events and optional fields from [CLOSED_TEST_TELEMETRY](CLOSED_TEST_TELEMETRY.md) §3), emitters for `session_exit`, `reconnect_attempt`/`result`, `client_performance` (client-reported, breakdown only, through a schema-checked intent) |
| **Docs** | P-23, P-23b; the CT-1 dashboard or saved queries |
| **Depends on** | Phases 2–8 emitting their events into the sink; the destination API confirmed in the current Roblox documentation and in Studio before building |
| **Acceptance** | [CLOSED_TEST_TELEMETRY](CLOSED_TEST_TELEMETRY.md) §6; then the CT-1 exit review against [CLOSED_TEST_QA_PLAN](CLOSED_TEST_QA_PLAN.md) §11 |
| **Tests** | Contract specs for every new event and field; malformed client events refused and counted |
| **Studio** | A dev-experience session whose events arrive at the destination; a Studio session that produces none tagged `devTest` |
| **Manual assets** | None |

## Critical path and parallel tracks

```
Decisions D-01…D-07 ─┐
Local lane: Phase 0 ─┴─▶ Phase 2 FTUE runtime ─▶ Phase 3 Hub ─▶ Phase 5 Current Game ─▶ Phase 6 full loop ─▶ Phase 7 results ─▶ Phase 8 devices ─▶ Phase 9 telemetry ─▶ CT-1
Phase 1 spike + loader ──────▲
Design: Phase 4 Figma P0 ─────────────────────────────────────▲ (approvals feed 5, 6, 7)
Art: B-01 pumpkin, Yard, Hub Gate ────────────────────────────────────────▲
Audio: direction brief → P0 sets ────────────────────────────────────────────▲
```

The longest poles are Figma (blank today), the objective pumpkin and audio (nothing exists), and the Yard isolation spike. Start those now; code phases follow Phase 0.

## What waits until after CT-1

Everything in [CANONICAL_STATE](CANONICAL_STATE.md) §22, plus: pre-credit (F-02), persisted tip counts (F-03 can start session-scoped), Mastery and Profile screens beyond the P1 minimum, direct Match-to-Match Play again (moot for public Casual since 2026-10-14), the lone-player Casual fallback (required before EA-1), the "First Haunt dusk" grade, default victory poses, quality tiers beyond the two-step fallback.
