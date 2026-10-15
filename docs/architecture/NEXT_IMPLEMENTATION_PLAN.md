# Next implementation plan: match service, characters, Hub and routing

The ordered build plan that follows the 2026-10-12 production foundations. Each step names what exists, what to build, and how it is verified. Back to [[00_HOME]]. Architecture: [[PLACE_AND_MATCH_ARCHITECTURE]], [[MODES_AND_MATCH_FLOW]], [[PLAYER_DATA_AND_PROGRESSION]].

## Already in `src/` (pure unless noted, specs in `tests/`)

Gameplay simulation (`Gameplay/`, engine), spawn resolver and map World, catalogs and loadout, Keep the Pumpkin rules and result builder, match lifecycle with presentation cues, eligibility, rewards, settlement (stats, history, ledger, RP/MMR), Ranked math and contribution, profile schema and migrations, feature flags, analytics contracts, input bindings, camera and control settings.

## 1. Production character bodies (engine, Studio-verified) — server half DONE 2026-10-12

Done: `src/server/Characters/CharacterService` (frozen template as StarterCharacter, `prepare` with catalog `mon`/`atk`, `spawnDummy`), `src/server/Objective/PumpkinSpawner` (`PumpkinHome` marker). Client half DONE 2026-10-13: `src/client/Presentation/` ([[PRESENTATION_ARCHITECTURE]] §10), verified in Studio with one client and with three local clients.


Move the frozen gameplay template and `prepareActor` from `spikes/character/server/init.server.luau` into `src/server/Characters/`: build the template once, clone it per player, tag `SpikeActor` (rename the tag to a production name in the same change, updating `Gameplay/Context`), add the carry attachment, set `mon` (catalog id) and `atk` from the locked loadout. Skins stay client-side; move `SkinImported`, `SkinV2`, `MonsterAnimBase`, the four profiles and `Presentation` to `src/client/Presentation/` in a second change. Verify: the spike Harness suite and a 2-client run on a built production place with a test map.

## 2. MatchService (server, engine glue around pure modules) — first cut DONE 2026-10-12, platform seams wired 2026-10-13

Done: `src/server/Match/MatchService` drives the lifecycle, locks loadouts (profile + flags), opens Keep the Pumpkin scoring only while Live, freezes the result, settles every profile through `src/server/Profile/ProfileService` (memory adapter) and emits validated analytics (`src/server/Analytics/AnalyticsService`). Verified on `production-test.project.json`. Start spawns now use `SpawnResolver.assign` when Loading begins. Remaining: presentation controllers on clients, multi-player runs.

2026-10-13 (integration with the platform lane): on platform Match places MatchService takes its identity from the directory entry, rosters only admitted players, lets `RankedRoster` decide start/abort/lock, writes the phase to `server.match`, builds results through `Match/Attendance` and runs `PostMatch.apply` after settlement. Seams table and status: [[PLATFORM_AND_META_SERVICES]] §16.1. Not yet Studio-verified after the integration.


`src/server/Systems/MatchService.luau` owns one match per Match server:

- holds the `MatchLifecycle` state and calls `advance` on Heartbeat with facts from the roster (Keep always reports `scoreTargetReached = false`: it is timer-based since 2026-10-14 and `KeepThePumpkinRules` no longer marks a winner);
- on `Locked`: resolves every loadout (`Loadout.resolve` with ownership from the profile and `FeatureFlags.disabledSet`), writes `mon`/`atk`, assigns start spawns (`SpawnResolver.assign`);
- on `Live`: enables input; on transitions publishes `{phase, phaseEndsAt, cue}` to clients;
- on the settle transition: `KeepThePumpkinResult.build` → `MatchSettlement.settle` for every profile → save → analytics `match_completed` and `player_match_result`;
- join-in-progress: `MatchTypes.acceptsJoiner`, `SpawnResolver.pickSafe`, `MatchLifecycle.joinCues`.

Verify: lifecycle and settlement specs already cover the rules; add a Studio test that runs a short (30 s) match on the test map and checks one settlement per player and the published cue order.

## 3. Profile storage (server, engine)

Lifecycle done (2026-10-13): `ProfileService` owns loaded profiles behind an adapter, `Systems/ProfileSystem` loads/releases/saves on close and provides `ProfileBridge`. Remaining: the persistent, session-locked adapter; its requirements are listed in [[PLAYER_DATA_AND_PROGRESSION]] §3.1.

DONE 2026-10-13 (cloud): in-house session-locked DataStore persistence behind the same `ProfileService` API ([[PERSISTENCE]]): lease, release request and hand-over, stale takeover, autosave, parallel shutdown release, commit retries, read-only newer schemas, damaged/corrupt records refused, cross-server inbox, ledger compaction. 28 failure specs. The MatchService relay for players settled while on another server is wired (2026-10-13, `Match/PlayerSettlement`, [[PERSISTENCE]] §6). Remaining: the real-DataStore Studio checklist ([[PERSISTENCE_STUDIO_VERIFICATION]]) on the private dev experience.

## 4. Remotes and security boundaries — first two DONE 2026-10-12

`RequestLoadout` and `UpdateSettings` are live in `src/server/Match/MatchService.luau` through `src/server/Remotes.luau` (specs: `tests/Remotes.spec.luau`). The others below remain.


One `Remotes` module creating the server's RemoteEvents/Functions; every handler validates shape first (`Loadout.parse`-style), then rate-limits, then checks state.

| Remote | Client sends | Server validates |
|---|---|---|
| `RequestLoadout` | `{monster, attack, skin}` | phase is Loadout, `Loadout.check` against the profile's ownership and flags |
| `UpdateSettings` | settings table | `ControlSettings.sanitize`, size cap, rate limit |
| `JoinCurrentGame` / `JoinByCode` / `QueueRanked` | intent, code text | eligibility (level, tutorial, Ranked unlock), party rules, capacity; teleports server-side only (code and Ranked; since 2026-10-14 the Current Game is the Hub's own round and never teleports, [[HUB_HOSTED_CASUAL]]) |
| gameplay | nothing new | Move, Jump, Dash, Grab/Throw and Monster Attack stay InputActions read by the simulation; hits, scores and results are server-only |

Clients never send scores, possession, XP, Coins, RP, placements, wins or stat totals; no remote accepts them.

## 5. Router, Hub and Current Game (engine, cloud)

Router place (profile load → Beginner / Hub / Ranked reconnect), Hub Current Game portal reserving a Casual Match server (`TeleportService:ReserveServer`) and a MemoryStore match registry with heartbeats, Customs by join code, then the Ranked queue. Follow [[PLACE_AND_MATCH_ARCHITECTURE]] §2–9. The policy for all of it (routing, Casual registry, Ranked queue and roster, parties, Customs, reconnect) is already in `src/shared` ([[PLATFORM_AND_META_SERVICES]]); this step builds the engine adapters listed there in §13. Verify with the private dev experience only; publishing anything else needs the developer's approval.

> **Superseded 2026-10-14:** the Hub no longer reserves a Casual Match server or reads a Casual registry. Public Casual runs inside the Hub server; see [[HUB_HOSTED_CASUAL]]. Reserved Match servers remain for Customs and Ranked.

## 6. Crooked Suburb vertical slice — blockout, presentation and kit pass 1 DONE 2026-10-13

Done: production layout + rules, lighting profile, intro/outro/countdown presentation, blockout test place (`crooked-suburb.project.json`), Blender kit pass 1 (18 assets, all validated). Next: (1) developer-approved Studio import of the kit and assembly of the real map model over the blockout ([crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md)); (2) kit pass 2 (house variants, sculpted foliage, AO bakes); (3) Figma title/countdown cards; (4) audio cues; (5) a multi-client route-crowding test and real-device performance capture.

## 7. Crooked Suburb import + art pass 2 DONE 2026-10-13

Done: the pass-1 kit imported for RolaWorks and assembled on invisible colliders (camera occluders via `MapVisuals`); art pass 2 (59 Blender assets, `CS_Kit2` atlas): 10 house variants, hero upgrades, authored ground and paths, district dressing, layered woods, chimney smoke, fireflies, window flicker; layout still passes every 16-player rule; Studio review of intro/outro, lighting, performance (desktop) and a 4-client match with driven chokepoints. Next: (1) leaf sprite + drifting leaves, audio cues, Figma title/countdown cards; (2) device performance capture and a 16-client test; (3) a production map loader (the assembler is still DEV in `dev/crooked-suburb/`); (4) art pass 3 items in [crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md#known-gaps-next-art-pass).

## Open items carried forward

- 2-client verification of the migrated simulation and presentation (needs the Studio multi-client Test UI).
- Werewolf/Ghost inward-facing islands: visual decision (see the production docs).
- Throw aim assist strength per input method (UNRESOLVED, PROJECT_STATE Decision 2).
- Launch slice and EA date (UNRESOLVED, [[PRODUCT_BLUEPRINT]] §16).
