# Session journal

Concise records of autonomous work sessions: what was done, what was verified, what is blocked and the next exact task. Canonical facts live in the linked docs, not here. Back to [[00_HOME]].

## 2026-10-22 — two launch blockers and VR

Branch `integration/full-production`; source `d260b035`, pushed. Prepared candidate `lc-2026-10-22.5`; **NOT DEPLOYED**. Last recorded live build remains `.4` = `894b982b`.

- Casual admission counts the complete historical round roster, preserves leaver contributions and reconnect entries, reserves a valid Capture team before admission, and caps results at 16. Protected result construction retries and releases rotation on a logged terminal failure.
- Pass expiry now normalizes online, on arrival, and before requests. Earned rewards use the existing durable archive/ledger; final state moves to History, with no new season. Delayed Premium receipts recover earned rewards and remain idempotent. Save failures retry.
- Directly related medium fixes: exact UTC pass cutoff and last-known LiveConfig retention after a failed reload. The other three medium findings remain deferred.
- Verification: 4 turnover + 8 expiry regression cases; full suite **2,112 passed, 0 failed / 193 spec files**. Formatting, lint, both type checks (client baseline unchanged), UI/assets, feedback/secret, and balance checks pass. All ten place builds and the production-test build pass.
- Creator Hub: **VR OFF for launch in DEV and production**. Production was already unchecked; DEV was unchecked and saved, then both were reopened. Desktop/Mobile/Tablet/Console remain enabled. Overview readback confirms both experiences **Private**. Nothing purchased; no money or Robux spent. First Night remains unset and the launch promo was not activated.

Automatic approval review rejected opening Roblox Studio because that app was not approved. The owner replied, “ill do it myself iclude it in the summary.” Therefore Studio publishing, deployed-source readback and new Player smoke are explicitly pending owner work. Next: follow [the .5 handoff](../launch/PRIVATE_CANDIDATE_2026-10-22_5.md), DEV first, then production while Private; record evidence and request targeted independent re-audit. No additional polish work.

## 2026-10-12 autonomous session (started 15:52 CDT)

Base: `art/skeleton-production` at `2c93e9d` (clean). `main` untouched, no remote push.

### Phase 1: product and systems blueprint (branch `planning/product-blueprint`)

- Added [[PRODUCT_BLUEPRINT]] and the architecture set: [[PLACE_AND_MATCH_ARCHITECTURE]], [[MODES_AND_MATCH_FLOW]], [[MONSTER_AND_ATTACK_EXPANSION]], [[PLAYER_DATA_AND_PROGRESSION]], [[RANKED_SYSTEM]], [[PRESENTATION_ARCHITECTURE]], [[CROSS_PLATFORM_REQUIREMENTS]], [[FIGMA_UX_MAP]].
- Superseded assumptions recorded in the blueprint's table and flagged inline in `PROJECT_STATE.md` (no Ranked, one fixed ability). The EA date and launch slice were left unchanged and marked as an open scope decision.
- Indexed in [[00_HOME]], [[SYSTEMS]], [[MONSTERS]], [[DECISION_LOG]], `ROADMAP.md`.

### Phase 2: production runtime integration (branch `integration/production-runtime`, from `planning/product-blueprint`)

**Checkpoint A, production foundations (`a0d4213`).** `src/shared/Catalog` (MonsterCatalog with four live monsters and four "Coming Soon" teasers, AttackCatalog with the four proven starters and greybox tunables, SkinCatalog, Loadout, CatalogValidation), `src/shared/Pumpkin` (LitFuse, GrabArbiter, PossessionTracker extracted from the greybox Sim), `src/shared/Modes` (ModeCatalog, KeepThePumpkin tunables), `src/shared/Match` (MatchTypes, RewardRules, MatchResult), `src/shared/Input/InputBindings`, `src/server/Input/InputContexts`, `src/server/Systems/CatalogSystem`. Tooling: headless Luau test runner (`node tools/tests/run-luau-tests.mjs`) and pure-module type check (`node tools/tests/typecheck.mjs`), both in CI; `luau` and `luau-lsp` pinned in `rokit.toml`.

**Checkpoint B, shared monster presentation.** `spikes/character/shared/MonsterAnimBase.luau` now owns the lifecycle the four `*Anim` controllers duplicated; each controller is a profile with hooks for its signature presentation. The spike client chooses controllers through MonsterCatalog `presentation` keys. Both spike Rojo projects mount `src/shared` as `ReplicatedStorage.Shared`. Net −550 lines.

Studio verification (character-spike place, solo play, SkinMode V2import): Studio held exactly the committed runtime (byte counts matched); the changed modules were mirrored in through the MCP and checksum-verified against the repo (no Rojo connect: the plugin click needs a computer-use grant the user was not present to approve). Results:

| Check | Result |
|---|---|
| Catalog dispatch | Player → Werewolf, Dummy → Ghost, MovingDummy → Skeleton; idle/run switching on each |
| Ghost Phase | All 9 markers in order; LookOff 0.615 s (server 0.6 s) |
| Skeleton Rattle | Collapse, scatter markers, Reassembled 0.499 s (server 0.5 s); Rattle while carrying dropped the pumpkin and still reassembled |
| Witch Hex Gust | Skin swap moved the Dummy to the Witch controller; AttackRelease 0.198 s (windup 0.2 s); ServerRelease 0.216 s |
| Werewolf Pounce | AttackRelease −0.001 s from the windup end; Ink Snap contact fired (Impact 0.068 s after release on the victim's ragdoll) |
| Carry | Witch: carry layer on, beacon, tether, SS_HexHold anchor; Skeleton: carry layer on |
| Ragdoll | Every track off, beacon/tether removed, idle back after get-up |
| Console | No errors or warnings |

Not run: 2-client gate (needs the Studio Test UI), phone/performance.

Finding (unchanged behavior, recorded): the Werewolf's Ink Snap contact only sees victims stepped by the Werewolf controller, so a Pounce on a Witch/Ghost/Skeleton plays without the contact snap. Fix later by giving the Werewolf `preStep` every actor model.

**Checkpoint C, catalog-driven gameplay Sim.** `greybox/shared/Sim.luau` no longer branches on monster names: an actor's attack comes from MonsterCatalog + AttackCatalog (optional server-set `atk` attribute, else the starter) and is dispatched on `behavior` (`Pounce`, `HexGust`, `PhaseGlide`, `RattleApart`) with catalog tunables and carrier rules (`variant`, `dropsPumpkin`, `blocked`). The Lit Fuse runs on `Pumpkin/LitFuse`, contested grabs on `Pumpkin/GrabArbiter`. The greybox projects mount `src/shared`. `tests/Greybox.spec.luau` pins the greybox SimConfig mirror to the catalogs and to `Modes/KeepThePumpkin`.

Studio regression (solo, after a Studio relaunch at 19:00 that saved and reopened the local, gitignored spike place, which now holds the repo-identical synced modules):

| Check | Result |
|---|---|
| Harness motion suite | Heavy 49.0 / 38.0 studs with 0.75 s ragdoll and upright recovery; light 36.3 studs, no ragdoll |
| Carried Pounce | Carrier variant: 0.20 s lunge, kept the pumpkin, 7 s cooldown |
| Phase Glide while carrying | Burst at 8.4 s of score: the fuse ran ×2 for the 0.6 s phase (HEAT_MULT 2) |
| Lit Fuse | Fresh fuse on grab; heat saved on forced drop (4.28 s, 3.35 s); self re-grab after 1.62 s restored 3.35 s; burst keeps score |
| Hits on carrier | Light never drops; heavy drops after pickup protection |
| Rattle while carrying | (checkpoint B run) drops the pumpkin, reassembles |
| Hex Gust | Fires through the catalog path; the loose-pumpkin nudge branch was not exercised (target outside the cone) |
| Console | No script errors from SPOOKSIDE code. Pre-existing engine/PlayerModule noise: `RotationAction is not a valid member of InputContext ... CharacterContext` from `PlayerModule.ControlModule` (not touched this session) |

### Phases 3–4: player data, reward and Ranked foundations (pure, headless-tested)

- `src/shared/Profile/`: `ProfileSchema` (version 1, every domain from the blueprint, catalog-keyed maps only), `ProfileMigrations` (stepwise migrate + reconcile; newer-than-known profiles load read-only; the scaffold's `{ version, coins }` shape migrates as version 0), `RewardLedger` (idempotent grant keys with source provenance; no negative rewards), `StatsRecorder` (Career/Casual/Ranked from `RewardRules`, capped match history; Custom records nothing). `Types.PlayerProfile` now re-exports the schema.
- `src/shared/Ranked/RankedMath`: placement curve with lobby-size mapping, capped performance and lobby adjustment, Night Fare by tier, participation clamp, abandon penalty, rank names. `tests/Ranked.spec.luau` enforces the hard rule (at every tier 1st ≥ +30 net, 2nd > 3rd > 0, last negative).
- Not built (needs Studio/cloud services): DataStore session locking, RewardService/remotes, matchmaking, MemoryStore registry.

### Phase 5: validator hardening

- `validate_skin.py` gains `NORMALS_INSIDE_OUT`: every closed (manifold) island must enclose a positive signed volume; open islands are skipped. Self-test `tools/blender/test_inside_out.py` (outward, inverted, open, mixed and offset cubes) PASSES in background Blender.
- Read-only run on the approved default skins (background Blender, nothing saved): **Witch PASS, Skeleton PASS** (the fixed re-import), **Werewolf FAIL: 54 inward closed islands on `SS_Werewolf_Default_Body`** (mostly mirrored ±X pairs of small shells: an ear-height pair at z≈4.8, tuft- and claw-sized shells), **Ghost FAIL: 1 inward island** (centre (−0.92, −1.14, 1.85), 0.6-stud shell). Same signature as the Skeleton's inside-out islands.
- **Not acted on.** Both skins passed visual Studio review, and whether these shells render wrong depends on how the import draws back faces, which could not be read this session. No approved asset was changed. Next: close-up Studio check of those shells; if confirmed, fix winding in the Werewolf/Ghost builders in background Blender and re-import (the Skeleton's outward-normals fix is the template).

### Close-out (≈19:10)

- **Branches:** `planning/product-blueprint` (`3dd1a29`), `integration/production-runtime` (all later commits, built on top of the blueprint). `main` untouched; nothing pushed.
- **Checks at close:** 63 headless specs pass; pure-module type check clean; `stylua --check` and `selene` clean on `src`, `tests`, `greybox`, `spikes/character`; `rojo build` of the production project succeeds.
- **Blockers / needs the developer:** Rojo plugin "Connect" and Studio's multi-client Test UI need an on-screen click (no computer-use grant was available), so Studio code was mirrored through the MCP and checksum-verified, and only solo play was run. The local spike place (`character-spike.rbxlx`, gitignored) was saved at 19:00 during a Studio relaunch and now contains the repo-identical refactored modules.
- **Deferred:** 2-client gate for the refactored presentation/Sim; Werewolf/Ghost inward-island visual check; Werewolf Ink Snap contact only sees Werewolf-controller victims; `spawnFor` uses 8 slots (16 players would share spawn points; production uses the map spawn picker in [[MODES_AND_MATCH_FLOW]] §7); greybox debug monster keys are keyboard-only (test-only); engine `RotationAction` ControlModule noise.
- **Next exact task:** move the catalog-driven `greybox/shared/Sim.luau` into `src/shared/Gameplay/` split into actors, objective, knockback, attack behaviors and Keep the Pumpkin rules (feeding `PossessionTracker` → `MatchResult`), add the production place settings (Server Authority, NextGenerationReplication, Input Action System) to `default.project.json`, and keep the greybox/spike projects as harnesses that mount it. Verify with the spike Harness and a 2-client run.

## 2026-10-12 second session (started 21:49 CDT)

Base: `integration/production-runtime` at `903c966` (clean). `main` untouched, no push.

| Commit | Work |
|---|---|
| `24bb347` | Gameplay simulation moved into `src/shared/Gameplay/` (Context, Actor, Movement, Objective, Knockback, Ragdoll, Combat, Attacks + one module per behavior, ActorRules, ActorTracker, KeepThePumpkinRules, Simulation); greybox `Sim` is a facade; runner gains Vector3 and service stand-ins |
| `36dbc3f` | 16-player SpawnResolver, SpawnMarkers, MapWorld; World.respawnFor; production place settings in `default.project.json`; dormant GameplaySystem/GameplayController |
| `b3efaa1`, `59a51b5` | Werewolf Ink Snap keyed on the confirmed hit by this attacker (`hBy` stamp, `Gameplay/HitEvents`) instead of the victim's controller; short hit memory for replication ordering |
| `3bf1729` | MatchResult contract (completion, Beginner, played seconds, participation, modeStats, validation), Participation, Eligibility (single policy), KeepThePumpkinResult, MatchRewards, MatchSettlement (idempotent ledger keys), Ranked Contribution + lobby adjustment, carrier-hit impacts; RankedMath.tierOf fix |
| `d21a728` | MatchLifecycle (server-time phases, settle-before-presentation, cues never awaited, join cues), CameraConfig, ControlSettings |
| `878ebdd` | Validator classifies inward islands enclosed / partly exposed / exposed |
| `659a104` | Deterministic 16-player stress spec |
| `ce7b1d0` | FeatureFlags and AnalyticsEvents contracts |

**Studio verification (single client; no 2-client run):**

- Freshly built greybox place (Rojo build mounts the real `src/shared`, no manual sync): actors register; Hex Gust nudges an in-cone loose pumpkin (7.7 studs, logged) and leaves one behind the Witch untouched; carried Pounce variant (0.20 s, keeps the pumpkin); heavy hit forces a drop; Rattle Apart drops the pumpkin and reassembles; fuse save/restore (1.85 s restored after 1.40 s); phased-Ghost carrier bursts at exactly the expected score (×2 heat for 0.6 s); Pounce on a carrier: heavy ×1.3, drop attributed to the Werewolf, `hBy` stamped through the new hit hook.
- Built production place + throwaway 16-marker map (unsaved): 16 spawns, 0 duplicates, 23.4-stud minimum separation; GameplaySystem starts the simulation; the player's `GameplayInput` context carries keyboard and gamepad bindings.
- Spike place (imported skins; changed modules mirrored through the MCP and checksum-verified): every confirmed Werewolf Pounce hit on a Witch or Skeleton fired the Ink Snap within one frame of the hit arriving; misses fired nothing. Trial misses were harness geometry (the "MovingDummy" keeps wandering: its `moving` flag is cached at actor build).
- Studio windows left open: the user's spike place (unsaved Edit-mode changes equal to the repo files) and the built greybox test place.

**Checks at close:** 124 headless specs across 16 files pass; pure-module type check clean (9 roots); stylua and selene clean; `rojo build` of production, spike and greybox projects succeeds. Blender self-test for the validator passes.

**Validator conclusion (Werewolf 54 / Ghost 1):** not internal geometry: Werewolf has 53 partly exposed inward islands (ears, fur clumps, claws, toes) and 1 enclosed; Ghost has 1 partly exposed. The imported body has `DoubleSided = false`. A rest-pose Studio close-up shows solid ears, claws and toes; shoulder shingles show dark streaks that may be culled back faces or paint. Inconclusive; no asset changed. Next: art-pass close-ups under production lighting.

**Still pending (needs the developer or a Studio UI click):** 2-client verification of the migrated simulation and presentation; Rojo plugin connect (all Studio syncs were by build or checksum-verified MCP mirroring).

**Next exact task:** step 1 of [[NEXT_IMPLEMENTATION_PLAN]]: move the gameplay template and `prepareActor` into `src/server/Characters/`, then wire MatchService (lifecycle → loadout lock → spawns → result → settlement).

**Continuation (same session): production match runtime.** CharacterService (frozen template, catalog loadout on the body), PumpkinSpawner, ProfileService (migrations, memory adapter behind a storage interface), MatchService (lifecycle, loadout lock, Live-only scoring gate, result, settlement, published `ReplicatedStorage.MatchState`), AnalyticsService, and `production-test.project.json` with a DEV-only greybox map. Studio (built place, solo): template body registered as `werewolf`/`pounce` on a spawn marker; Waiting → … → Closed on server time; settlement place 1, 30.7 score, active, 150 XP, 45 Coins, Career+Casual; analytics `match_completed` and `player_match_result` validated; a warm-up carry burned no fuse and nothing scored after Ending (gate added after the first run showed post-Ending scoring).

**Remote boundaries.** `src/server/Remotes` (server-created RemoteFunctions; handler errors contained), `Shared/Util/RateLimiter`, `Shared/Match/LoadoutRequest`; MatchService handles `RequestLoadout` (rate limit → shape → phase/join-once → catalog, ownership, flags; saved to the profile, applied to the body) and `UpdateSettings` (rate limit, ≤ 32 keys, `ControlSettings.sanitize`); start spawns assigned with `SpawnResolver.assign` when Loading begins. Studio (real client invoking the remotes): valid accepted; foreign attack, teaser monster and malformed payloads rejected with reasons; 6th rapid request rate-limited; settings sanitized; 40-key settings refused; request after the lock refused ("locked"); player placed on its assigned start point.

**Close-out (resumed 2026-10-13 after a usage-limit pause).** The four-hour window had passed, so the session finished its last small unit and stopped: `Shared/Profile/Progression` (level and Mastery curves as tunable config, LOCKED graduation at Level 5 and Ranked target Level 10) wired into `MatchSettlement` (levels after the base XP grant, graduation recorded once, Mastery levelling), with `tests/Progression.spec.luau`. Checks: 136 headless specs across 18 files pass; type check clean (9 roots); stylua and selene clean; production and production-test Rojo builds succeed. Not verified in Studio (pure modules only).

**Next exact task:** the client half of step 1 of [[NEXT_IMPLEMENTATION_PLAN]]: migrate client presentation (skins, monster animation controllers) from `spikes/character/` into `src/client`, then run the 2-client Studio test.

## 2026-10-13 cloud sessions (platform and meta lane)

Branch `cloud/platform-and-meta-foundations`, built on `integration/production-runtime` at `956a95a`. Cloud only: no Studio, nothing published. Parallel to the local gameplay/runtime session; local-owned areas (`src/shared/Gameplay`, pumpkin, combat, spawns, settlement internals, input, presentation runtime, `src/server/{Characters,Match,Objective,Profile}`) were not touched.

- **First pass:** pure domains for routing, Casual registry, Ranked queue/roster, reconnect, parties, Customs, the progression gate, daily/playtime/Premium/group/promo rewards, Mastery, seasons and Battle Pass, challenges, leaderboards, Capture/Hoard contracts, analytics, screen contracts.
- **Second pass (adapter layer):** ports, fakes (retrying transforms, outages, races), error codes and intents, rate limiting, distributed stores (Casual seat holds, Custom codes, Ranked queue with leases and all-or-nothing claims, match directory, reconnect pointers, party travel), teleport coordinator and failure policy, remote gateway and handlers, runtime, Roblox implementations and an inert-by-default `PlatformSystem`, purchases, live-config loading. Then cosmetics and attack unlocks, milestones, profile cards, reports, live events, tutorial flow, results views, ModePlatform, onboarding, stats views, playtime accrual, stress tests, CI build step.
- **Bugs found and fixed:** late `ranked.cancel` after a lobby committed; UpdateAsync transforms not safe to re-run; party snapshot hijack via forged party id; Custom capacity not enforced on arrival; Casual/Custom rejoin auto-routing; state query mutating challenge progress; Custom host limit never freed; one spec pushed red (`007a226`, fixed in `888a52a`).
- **Not verified:** anything engine-side. Checklist: [[PLATFORM_STUDIO_VERIFICATION]].
- **Needs the developer:** real place ids in `PlaceConfig`, the RolaWorks group id, product ids, season dates and cosmetic content; the persistence layer must call `ProfileBridge.provide`.
- **Later in the same session:** Match-server heartbeats (and throttling), dead-ticket cleanup, team-party queue cancellation, slow-loader grace before a Ranked no-show, Casual rejoin preference, party follow into Customs, Custom spectators, season rollovers on arrival, Hub/match-found analytics, a client `PlatformClient` wrapper, and the integration seams for the match service and persistence layer ([[PLATFORM_AND_META_SERVICES]] §16).
- **Checks at close:** 307 headless specs (39 files) pass; type check clean (25 roots); stylua and selene clean; `rojo build` of the production project succeeds. Every commit after `0851cb0` passes on its own except `007a226` (fixed by `888a52a`).
- **Next exact cloud task:** after the local lane commits its MatchService and persistence work, wire `ProfileBridge.provide`, the match phase, `PostMatch.apply` and the excuse/no-show rules into it on an integration branch, then run [[PLATFORM_STUDIO_VERIFICATION]] §0–§3 on the private dev experience.

## 2026-10-13 — Integration of production runtime and platform/meta lanes (`integration/full-production`)

Merge `72c40e3` (local `135c06f` + cloud `a15b76e`) reconciled. Baseline after the merge: 319 specs pass (124 shared base + 183 cloud + 12 local), type check, lint and builds clean; formatting failed on 118 CRLF files written by the Windows checkout (fixed with `.gitattributes`).

Mismatches found and fixed:

- **Mastery** stored two ways: local "XP into level" vs cloud cumulative XP; the post-match `MonsterMastery.sync` would have dropped levels. One representation now (cumulative, `Meta/MonsterMastery.addXp`).
- **Graduation** set by settlement at Level 5 while routing expects *pending* until the Hub sequence; settlement now only reports `reachedGraduation`; `PlayerRouting.completeGraduation` owns the flag.
- **Battle Pass XP** banked with no season (wiped at the first `ensureSeason`); now `BattlePass.addXp` for the running pass only.
- **PostMatch** re-sent every leaderboard write on a retry (spec: 15 duplicate writes); guarded by `match:<id>:boards`.
- **MatchService** made up its own identity, rostered any joiner, ignored the Ranked roster and never wrote `match.phase`; now platform-managed on Match places (identity, admission, start/abort/lock, phase sync, attendance → results → settlement → PostMatch).
- Ranked no-shows had no result entry (escaped the abandon), reconnects reset play time and reopened loadout choice; `Match/Attendance` fixes both from the existing roster/session machines.
- Two analytics sinks and two token buckets; one each now. Playtime on an unidentified Match server no longer counts.
- Production-test map `dev_greybox_yard` was not in `MapCatalog`; registered as dev. Matches refuse unregistered maps and modes without a runtime.

Checks at close: see the final report in this session. Studio: no Studio instance was connected, so no Studio smoke test was run after the integration; MatchService/PlatformSystem/ProfileSystem engine changes are verified by review and builds only.

**Next exact task:** Studio smoke run of `production-test.project.json` (one full local round with settlement; PostMatch is skipped while the platform is inert), then the presentation migration (`spikes/character/` → `src/client/Presentation/`).

## 2026-10-13 — Client presentation migration (`integration/full-production`)

The proven presentation stack moved from `spikes/character/` into `src/client/Presentation/` ([[PRESENTATION_ARCHITECTURE]] §10): MonsterPresentation (dispatcher), PresentationRegistry and ActorBook (pure, specced), MonsterAnimBase (now with release), the four profiles plus a generic fallback, Effects, SkinRig, BodyVisibility, PresentationSettings. The four approved skin templates were extracted unchanged from the harness place into `assets/skins/` (Rojo models; existing asset ids, nothing uploaded). The spike is a harness over the production modules; its duplicate presentation modules were deleted. The server publishes the loadout skin as `skn`.

**Studio, single client (production-test build `production-presentation-test.rbxlx`, platform inert):** Werewolf skin, idle, run (speed-matched), carry (layer, beacon, tether), carried Pounce, heavy-hit ragdoll with drop and carrier cleanup, get-up to idle; loadout change through `RequestLoadout` to Witch (Hex Gust clip, gust on the server release, effects gone within ~1 s); Ghost Phase (ForceField + echo for the server duration, SurfaceAppearance restored); Skeleton Rattle Apart (clip over the collapse ragdoll, back to idle); Werewolf Ink Snap on a confirmed hit against a Witch dummy (grade, rakes, attacker ink and victim highlight together, cleaned ~0.3 s later); a miss produced no snap; respawn and actor removal left exactly one owner/skin/state; an unknown monster id fell back to the generic presentation with one diagnostic and the gameplay body visible; the match lifecycle ran to Closed.

Two bugs found and fixed in Studio: attribute changes on the client's own character do not fire AttributeChanged under Server Authority (presentation now reads `mon`/`skn` per frame), and streamed actors could miss their skin (retried every 10 frames).

**Studio, 2 clients (then a third), Test → Server and Clients:** both clients presented both players with the correct skins and no cross-wiring after a loadout change; carry (holder, carry track, one beacon and tether with the Witch hand anchor) matched on both; a Werewolf Pounce on the carrying Witch showed the Ink Snap on the attacker's and the victim's client and cleared the carrier on both after the forced drop; Ghost Phase, Skeleton Rattle Apart and the Witch Hex Gust (telegraph then gust) were seen by the other client; a respawn rebuilt the presentation; a player leaving left no stale skin, state, effect or tether; a third client's run/idle was seen by the first. Only console error: Roblox's legacy ChatScript in the test clients (`CoreGuiChatConnections`), not SPOOKSIDE code.

Not observed: performance with 16 visible monsters (only up to 3 actors were tested), mobile/console devices, and the camera punch visually (only its triggering conditions).

## 2026-10-13 — Crooked Suburb vertical slice, pass 1 (`integration/full-production`)

Built the first production map foundation for The Crooked Suburb (Keep the Pumpkin): layout data and 16-player rules (`Shared/Maps`), MapCatalog contract fields, lighting profile, map marker checks at load, a DEV blockout builder and test place, the intro/countdown/outro presentation framework (`Presentation/Cinematic`), and Blender kit pass 1 (18 assets, shared painted-gradient atlas, all validated, FBX exported locally, renders in `art/renders/environment/crooked_suburb/`).

Studio (single client, `crooked-suburb-test.rbxlx`): blockout builds (136 proxies, 16 spawns, 22 lanterns, 8 cameras), marker check 0 problems, match runs on `crooked_suburb`; lighting iterated live (moon placed due north at latitude −44 so the intro frames it above the bell tower; plum/teal haze; candle pools; dark far ground); the full intro played as authored (fade, outside-in ignition 0→22, alley → tower → shrine cuts, three cards, landing glide, camera returned at 5.6 s), countdown 3-2-1 on the server deadline and GO at Live; the outro played (shrine flare, lanterns out inside-out, climb, fade, hold) and handed off at Podium with camera and lanterns restored. Bug found: `PhaseEndsAt` was published in `time()`, so clients thought the intro had already ended; now server wall time.

Not done: kit import (uploads need approval; steps in the kit doc), multi-client crowding test, 16-player/device performance, Figma UI, audio.

## 2026-10-13 — Crooked Suburb import and art pass 2 (`integration/full-production`)

Imported the 18 pass-1 kit meshes and the shared atlas for **RolaWorks** (every id ownership-checked) and assembled the map on invisible layout colliders. Studio findings fixed on the way: Roblox colours emissive with `EmissiveTint` (white by default), so the candle glow rendered near-white (warm tint on the shared SurfaceAppearance); Poppercam only occludes on CanCollide parts and casts in the Default group (large meshes now sit in a `MapOccluder` group that collides with Default only); the importer maps Blender (x, y, z) to Roblox (−x, z, y).

The user's art-direction correction ("still reads like a blockout") led to art pass 2: 59 new Blender assets on a second shared atlas (parametric houses, hero upgrades, ground, dressing, woods), imported for RolaWorks (carrier + material-free pack, then a lighter seven-mesh patch), placed through `Layout.luau` (houses, heroes) and the new `Dressing.luau` (visual layer with its own validation). Bugs found in the builder: `bmesh.ops.solidify` without vertex normals made zero-volume roof shells (pass-1 roofs have this too), and salted `hash()` seeds made builds non-deterministic. Studio: Studio caps an unfocused window at 15 fps, which first looked like a performance collapse; focused, the map renders at the 60 fps cap with ≈ 5 ms CPU / 10–11 ms GPU. Four-client local test: clean match, distinct spawns, two chokepoints driven on all four clients.

## 2026-10-13 — Persistence and place foundations (cloud, `cloud/persistence-and-place-foundations`)

Branched from `integration/full-production` at `915dee9`, in parallel with the local Crooked Suburb / presentation session. Not touched: `src/shared/Gameplay`, `src/client/Presentation`, `src/server/Match`, map, art, Blender.

- **Persistence decided and built** ([[PERSISTENCE]]): in-house session lock with ProfileStore's semantics behind the unchanged `ProfileService` API. Only `UpdateAsync`; per-acquisition GUID leases refreshed by a 60 s autosave; quiet retry for teleport hand-offs, then a release request the live owner honours on its next autosave; stale or unanswered leases taken over; every owner write checks its own session, so a replaced server can never overwrite. Newer schemas read-only with no lease; damaged or corrupt records refused and never overwritten; `commit` retries and is true only after a durable write; parallel shutdown release; per-profile inbox (`SettlementRelay`) for match results of players owned elsewhere; match-scoped ledger compaction. Studio and unconfigured places use memory. ProfileStore was not adopted: it would be an unapproved external dependency (Wally, project mappings, CI) and cannot be headless-tested.
- **PlaceConfig** has explicit `0` slots; `PlaceDirectory` refuses ambiguous tables and logs per-flow readiness.
- **Hub** ([[HUB_AND_BEGINNER]]): `query.hub` versioned view model with every Hub section and per-intent action availability; shared Current Game portal snapshot; `graduation.complete`.
- **Beginner**: observes the local match phase only; Level 5 never moved mid-match; graduation teleport after Closed; `beginner.next`; `query.beginner`.
- **Staging** ([[MATCH_STAGING]]): `staging` push for Casual fresh / join-in-progress, Ranked, Custom; Ranked roster counts; post-match choice window then automatic return; ready/timer policy as a seam.
- **Budget** ([[PLATFORM_WRITE_BUDGET]]): idle servers no longer contend for the Ranked lease.
- **Checks at close:** 397 headless specs (49 files) pass, including 29 persistence failure specs and a randomized two-server model check (shown to fail when the session check is disabled); stylua, selene, type check clean; `rojo build` of the production and production-test projects succeeds.
- **Not verified:** anything engine-side. [[PERSISTENCE_STUDIO_VERIFICATION]] and [[HUB_AND_BEGINNER]] §5 list the Studio checks.
- **Open seam for the match lane:** `MatchService.settlePlayer` should relay results for players owned by another server through `SettlementRelay` ([[PERSISTENCE]] §6); until then those rewards and Ranked abandon penalties are dropped safely.

## 2026-10-13 — Economy and balance (cloud, `cloud/economy-and-balance`)

Branched from `cloud/persistence-and-place-foundations` at `d599a20`, in parallel with the local Crooked Suburb / map session. Not touched: `src/shared/Gameplay`, `src/client/Presentation`, map, art, Blender, persistence protocol. Touched outside the economy modules (small, additive): `src/server/Match/MatchService.luau` (passes the settlement summary and reward modifiers), `src/server/Systems/ProfileSystem.luau` and `Profile/SettlementRelay.luau` (same, relay path), `src/server/Systems/PlatformSystem.luau` / `Platform/PlatformRuntime.luau` / `PlatformServer.luau` (presence playtime accrual removed).

- **Economy config** ([[ECONOMY]]): every earning/spending number in `src/shared/Economy/*` with a tuning status; `EconomyConfig` validates and versions it (`econ-1-baseline-candidate`).
- **Simulator** (`tools/balance`, README there): seeded players through the real production modules; archetypes, abuse, population percentiles, Mastery by play style and roster, Daily/Playtime/Premium value, a Ranked season, per-placement rewards, launch content targets; presets; `--report` writes [BALANCE_REPORT](../balance/BALANCE_REPORT.md).
- **Changes the simulations justified:** match rewards scale with time played and engagement (join-in-progress sniping paid ~150% of legitimate XP/hour, minimum-motion farming ~63%; now ~83% and ~32%); playtime counts active official match time credited at settlement (presence/jiggler farming removed); challenge difficulty classes with Pass XP; pass, level, Mastery and attack-band values set as BASELINE CANDIDATES.
- **Fixes:** attack unlocks debited before granting with no rollback in `ProfilePort.update` (now `Meta/CoinSpend`: validate, grant, debit); a player crossing Level 5 through a claim earned nothing from the Beginner match already running; `EventCatalog` bonuses were never applied (now `LiveOps/RewardModifiers`, with bounded live scales).
- **Ranked:** simulated, not changed; locked shape holds, AFK stays at 0, rank follows skill (Spearman ≈ 0.83), volume still matters at average skill (NEEDS TELEMETRY).
- **Analytics:** `match_rewards`, `economy_earned`/`economy_spent`, `level_up`, `mastery_level_up`, `attack_unlocked`, `reward_denied`, all versioned.
- **Checks at close:** see the final report of this session. Nothing engine-side was run; no Studio verification is claimed.
- **Red flag left open:** grinders and one-monster mains accumulate Coins with nothing to buy once attacks run out; cosmetic Coin sinks need content.
## 2026-10-13 — Persistence and economy runtime integration (`integration/full-production`)

On top of the merge `539083d` (local runtime + cloud persistence/economy). Not touched: `main`, Crooked Suburb art/layout/maps, Blender, `PlaceConfig` ids, Ranked RP math.

- **Settlement relay wired** ([[PERSISTENCE]] §6): `Match/PlayerSettlement` settles each entry locally when this server owns the profile (settle → PostMatch → durable commit → release if absent) and otherwise relays it to the owner's inbox; an unconfirmed local commit also relays (idempotent); undeliverable relays retry for 15 min with a shutdown flush. Closes the Ranked-abandon dodge (leaving a losing match for the Hub dropped the penalty). Relay hardening: versioned body, modifiers travel clamped, message-id/user checks, owner waits until its post-match step can run, failed inbox messages retried on later writes, no RP into a closed season.
- **MatchService**: result frozen at Ending without yielding (`Match/ResultRoster`), settlement on its own thread in parallel, Rewards holds ≤ 30 s for unfinished settlement so the 45 s choice window only opens on saved results ([[MATCH_STAGING]] §4); a player whose profile failed to load is never rostered (a storage outage is not an abandon).
- **PostMatch** runs on inert/test places too (no leaderboard writes there); `account_level` is skipped when the level did not move; claim XP levels the account at once (graduation pending / Ranked target from claims, level board written by the claim).
- **Found in Studio:** `StatsRecorder` ignored eligibility, so idle Casual matches counted towards Career/Casual stats and the Ranked unlock's Casual matches; fixed.
- **Checks at close:** 471 headless specs (56 files) pass, including 21 cross-server relay specs (a relay-dropping mutation fails 11) and 4 level/graduation specs; stylua, selene, type check (32 roots, now including `PlayerSettlement`) clean; all five Rojo projects build; balance report regenerates identically.
- **Studio (local `production-test`, unpublished, memory backend):** idle and engaged official matches through the real MatchService (XP, Coins, playtime, Mastery, challenges, analytics, one settlement each), relay consumption through ProfileSystem's handler (queued → duplicate → applied once → re-delivery no-op). Real-DataStore checks (1–13 in [[PERSISTENCE_STUDIO_VERIFICATION]]) not run: they need the published private dev experience.

**Next exact task:** open the private dev experience in Studio with `STUDIO_MODE = "isolated"` (local only, never committed) and run [[PERSISTENCE_STUDIO_VERIFICATION]] 1–10; once `PlaceConfig` has the four place ids, run 11–13 (relay across Match → Hub).

## 2026-10-13 — Private dev universe and real-service persistence verification (`integration/full-production`)

From `2bd7ab8`. Not touched: `main`, maps/art/Blender, economy numbers, Ranked math, UI. Nothing public, no Robux, no products, no new assets.

- **Private dev universe created** (RolaWorks, private, Team Create off): "SPOOKSIDE DEV - Platform Test", universe 10770745836; Router 102083241386412 (start place), Beginner 117252960645693, Hub 79897567833540, Match 131727241603398. The existing greybox experience was not reused: its start place is the greybox test, and the Router must be the start place.
- **PlaceConfig keyed by universe** (GameId): the dev ids only ever apply inside that universe; its live servers keep profiles under scope `dev`. Studio opts in to the real store with a ServerStorage attribute (`SpooksidePersistence = "isolated"`) instead of a source edit, so isolated mode can never be committed.
- **Dev-only inspector** (`Systems/DevInspectorSystem`, Studio + private-dev only): read-only lease/dirty/autosave/inbox snapshot and `/spk` for allow-listed ordinary intents.
- **Real-service checks (Studio, real DataStore/MemoryStore of the dev universe)**: acquisition, autosave cadence, release on stop, rapid rejoin, two-server hand-over with kick of the old owner, stale takeover, old-owner write refused, newer-schema and corrupt records, readiness while loading and during an outage, the API-off outage (kick, nothing written, never rostered), a real cross-process settlement relay from a running two-player match server with exactly-once consumption and replay safety, and a Ranked abandon (synthetic result) charged once (RP 500 → 450).
- **Bugs found and fixed**: idle Hubs exhausted the universe MemoryStore quota (hash-map listing → sorted maps); an absent player's local settlement queued on the per-key write limit (commit + release → one releasing write); `beginner.next` answered the wrong code while loading.
- **Not performed**: anything on a live game server (teleports, live arrival); control of the Roblox Player was not granted. Ranked with real players needs 8 accounts; Current Game needs a `live` map.
- **Checks at close**: 475 specs pass; stylua, selene, type check clean; all five Rojo builds; balance smoke.

**Next exact task:** a live session in the dev universe with a Roblox client (Router → Beginner arrival, then Hub/Match with two accounts) to take the remaining checks to LIVE GAME SERVER level.

## 2026-10-13 (evening, CDT) — First live Roblox Player test: diagnosis and place-role hardening (`integration/full-production`)

The developer's first Roblox Player session in the private dev universe was reported as failed: the player appeared in DEV GREYBOX YARD as the Werewolf in a Keep match, with no Router → Beginner teleport seen.

- **Diagnosis**: the client log shows Router join → `doTeleport` → Beginner join within 3.4 s. Routing worked. The yard was the Beginner place's own local match. The published Router held the right build (no map, no `DevTestMap`). Nothing identified the place, and the Router's empty world made the hand-off easy to miss. Evidence: [[PERSISTENCE_STUDIO_VERIFICATION]] "First live Roblox Player test".
- **Latent defects fixed anyway**: the match runtime now starts by place role only (`PlaceDirectory.runsMatchRuntime`: Router and Hub never, even with map geometry). Router arrivals wait for the profile while the player is present and retry failed teleports with backoff (`PlatformRuntime.arrive`; it used to give up after 30 s). The Router no longer spawns characters. Developers see a "DEV · <role> place <id>" label.
- **Tooling**: `tools/roblox/build-dev-places.mjs` builds each dev place from its project and checks the builds (yard only on Beginner/Match, gate present, `STUDIO_MODE = "memory"`).
- **Republished** all four dev places (owner RolaWorks, still collaborator-only). Each cloud place was re-checked in Studio: with a dummy map, Router and Hub print `no match runtime`; Beginner runs its local match; Match passes the gate.
- **Checks**: 482 specs (57 files, new `RouterArrival.spec`), stylua, selene, type check clean; all Rojo builds.

**Result:** the developer reported the live Router → Beginner retest as passed.

**Next exact task (was):** with the developer's Level 1 account, launch "SPOOKSIDE DEV - Platform Test" from its experience page. Expect a few seconds on an empty Router with no character, the label "DEV · Router place 102083241386412", then a teleport. Then expect "DEV · Beginner place 117252960645693" and the Beginner yard match. Afterwards, check the client log (`%LOCALAPPDATA%\Roblox\logs`, newest `*_Player_*_last.log`) for the Router → Beginner place ids.

## 2026-10-13 (late evening, CDT) — Dev-only Level 5 preparation for the Router → Hub test (`integration/full-production`)

- **`/spk test-level5`** (`Profile/DevTestProfile` via `Systems/DevInspectorSystem`) raises the speaker's own dev profile to Level 5 through the normal ProfileService port (owned session, update, durable commit). It works only on live servers of universe 10770745836, with the `dev` store, for allow-listed UserId 1400765970. Progression only; idempotent; one exact `[DevTest]` log line per run. The Router decision itself is unchanged.
- **Finding**: the published places run legacy chat, so the TextChatService-only `/spk` could not have worked live. `/spk` is now also read from `Player.Chatted`.
- **Checks**: 487 specs (58 files, new `DevTestProfile.spec`), stylua, selene, type check clean; dev builds pass `build-dev-places.mjs`. Studio: the command through real legacy chat is refused in Studio and nothing changes. All four dev places republished; owner RolaWorks; still collaborator-only.

**Next exact task (developer, Roblox Player):**
1. Launch the experience; the Router sends you to Beginner.
2. On Beginner, open chat (`/` key or the chat button) and send `/spk test-level5`.
3. Wait for "test-level5 OK: Level 1 -> 5, saved. Leave the game now and rejoin." above the DEV label. The F9 Developer Console server log shows the `[DevTest]` line.
4. Leave at once (if you stay until the Beginner match closes, the Beginner server moves you to the Hub itself).
5. Rejoin from the experience page. Expect "DEV · Router place …", then "DEV · Hub place 79897567833540". `/spk status` there should show level 5, graduated false.

## 2026-10-14 — TextChatService migration and live-ready `/spk` (`integration/full-production`)

From `5615762`. Not touched: `main`, Router routing, progression/economy values, FTUE, Hub UI, Capture/Hoard. Nothing public, no products, no Robux, no assets.

- **Why `/spk` was silent live**: the inspector answered only rank 254+ in the owning group; the developer's account is rank 1 ("Member") in RolaWorks (public groups API). The places also ran legacy chat (`ChatVersion` unset, so engine default).
- **Migration**: `ChatVersion = TextChatService` in the production, production-test and Crooked Suburb projects; `build-dev-places.mjs` checks it. One command path (server-side TextChatCommand); the legacy `Player.Chatted` hook retired.
- **Commands**: `Dev/DevCommands` (pure): allow-list access (Studio, or UserId 1400765970 in universe 10770745836), one word and no arguments, 1.5 s rate limit, safe `/spk status`. Answers go to the speaker as a chat system message (`Controllers/DevChatController`) and on the DEV line. `test-level5` keeps its guards, with separate refusals for loading, read-only and not-owned profiles, never updates a Level 5+ profile, and says "LEVEL 5 SAVED — LEAVE AND REJOIN" only after the durable commit.
- **Studio**: normal chat works; `/spk status` and help answer in chat; `/spk test-level5` is refused ("not available in Studio") and nothing changes; arguments are refused; spam is limited. On the published Router: no character, no gameplay, legacy chat absent, routing unaffected.
- **Republished** all four dev places from `24eaa12`. Each reads `ChatVersion = TextChatService`; owner RolaWorks; still collaborator-only.
- **Checks**: 496 specs (59 files; new `DevCommands.spec`, extended `DevTestProfile.spec`), type check 33 roots, stylua, selene, all Rojo builds, dev build validation.
- **Fallback button**: not built; TextChatService commands work in Studio, so it waits for the live result.

**Next exact task (developer, Roblox Player):**
1. Launch "SPOOKSIDE DEV - Platform Test". The Router sends you to Beginner, labelled "DEV · Beginner place 117252960645693 · private-dev". If the DEV label is missing, the allow-list did not match; stop and report.
2. Open chat and send `/spk status`. Expect a system line "SPK STATUS: Beginner place 117252960645693 | scope dev | profile ready | owned by this server | Level 1 | graduated false".
3. Send `/spk test-level5` and wait for "LEVEL 5 SAVED — LEAVE AND REJOIN".
4. Leave at once and relaunch from the experience page. Expect Router → Hub, labelled "DEV · Hub place 79897567833540". `/spk status` there shows Level 5 and graduated false.
5. If the commands answer nothing while normal chat works, the fallback (a DEV-only "Set Level 5" button over the same DevTestProfile path) is the next step.

## 2026-10-14 overnight run — the Hub → Match → Hub vertical slice (`integration/full-production`)

From `feb2b5c`, until the 9:40 CDT hard stop. Not touched: `main`, Router routing logic, economy values (except the D-07 challenge pool the brief asked for), persistence and session locking, Keep rules. Nothing public, no products, no Robux, no uploads.

**Built (the slice):**

- **Matches and maps:**
  - one map rule for Hub and Match server (`MatchMapRules`, code-side `PlaceConfig` `matchMaps`, private-dev `devMinPlayers = 1`);
  - Match servers build the reserved Crooked Suburb with the production `MapLoader`, and decline (close and send everyone home) when they can't run;
  - identity retries;
  - the Match-side join cut-off (Hub 99 s, Match floor 84 s);
  - READY;
  - consecutive Beginner rounds;
  - the shutdown close.
- **Results and Play Again:** a private per-player results snapshot; Casual Play Again as a Hub `autoJoin` hint.
- **FTUE:** the tutorial is fed from server-observed play (first pick → `loadout.save`); Level 5+ can skip on the Hub.
- **UI and tools:**
  - the dev Hub plaza with the Gate's PLAY prompt;
  - provisional P0 screens (`src/client/UI`) and the Settings model and panel;
  - `/spk short`.
- **Also:**
  - Werewolf-only forced-drop challenges (D-07);
  - `Beginner.MatchesPlayed`;
  - read-only picks survive the lock;
  - dev-universe diagnostics for refused intents, teleports and Match arrivals, with analytics event names in the log.
- **Art and briefs:** the hero Keep pumpkin modeled in background Blender, with a runtime hook (not imported); the audio brief (proposed); the analytics audit; a perf snapshot.

**Verified:**

- **Headless (final, 08:35 CDT at `6614b77`):** 539 specs pass, the type check, StyLua, Selene, all seven Rojo projects, dev build validation and the CI balance smoke are clean. The balance report was regenerated overnight with no new flags.
- **Studio:**
  - cloud Beginner: first pick → tutorial prompt; two rounds; honest withheld rewards; respawn on a safe marker;
  - cloud Match: decline;
  - cloud Hub: plaza and HUD;
  - local Crooked Suburb: map, READY → Live, `/spk short`, Top 3, scoreboard, rewards;
  - Settings apply;
  - the hero-pumpkin hook with a stand-in.
- **Not verified live:** everything after Router → Beginner.

**Published:** all four private dev places, owner RolaWorks, audience "Only available to you and your collaborators". Each publish was checked after reopening: ids, creator and code markers.

| About (CDT) | Commit | What it added |
|---|---|---|
| 02:30 | `86d7f1f` | First slice publish |
| 03:45 | `b2408f2` | Diagnostics and phone layouts |
| 04:15 | `9750016` | The live-score fix found in self-review |
| 04:55 | `2508eb2` | The join-in-progress HUD |
| 05:40 | `d4d47dd` | Supplemental UX review fixes: pre-Live grab lock, Lit Fuse stages, settings into the presentation, modal input for menus, refusal codes |
| 06:10 | `305d96b` | Copy for every PLAY failure |
| 07:15 and 07:30 | `60ff814`, `8fa145f` | Group post-match return, gamepad focus in menus, the stuck-Lit-Fuse fix, the first-pick fix |
| 08:30 (final) | `7699053` | Loadout highlight follows the body, settings defaults from the start, first pick worn at once |

**Morning, after the review fixes (06:00–08:40):**

- **Review P2-1 fixed:** the post-match return is one group teleport, with per-player retries in group teleports.
- **P2-9 advanced:** menus trap gamepad focus and return it on close.
- **Real-input Studio passes**, the most productive part of the morning:
  - the whole tutorial was played with the keyboard to `tutorial_complete`;
  - the first pick and the loadout were driven with mouse clicks on the published Beginner;
  - Settings DONE and Hub panels and PLAY were tried by click.
- **Five player-facing bugs found and fixed:**
  - the tutorial could stick at the Lit Fuse stage for a whole server session;
  - the match loadout silently used up a new player's first pick, leaving the first-pick screen over Live with gameplay input paused;
  - the stale loadout highlight;
  - sound groups ignoring the settings defaults;
  - the first pick not worn until Live.
- **UX lane:** the trial merge onto `f63ea8b` was still clean (568 specs).

**Next exact task (developer):** [[MORNING_LIVE_TEST]], one account. Status per step: [[VERTICAL_SLICE_STATUS]]. Review mapping: `docs/reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md`.

## 2026-10-14 (afternoon): public Casual in the Hub server, player feedback

**Branch:** `integration/full-production`, from `5e16b3b`. Main untouched.

**What changed:**

- **Public Casual runs inside the Hub server** ([[HUB_HOSTED_CASUAL]]). PLAY enrolls the player in the Hub server's own Keep the Pumpkin round on Crooked Suburb, mounted once at (4096, 0, 0) far from the plaza. Loadout, Ready, "Through the Gate…", Live, results, rewards, then Play next or Back to Hub, all on the same server; the 45 s timeout returns to the plaza. No teleport, reservation or Casual listing for normal PLAY. Custom and Ranked keep reserved Match servers; Beginner is unchanged. Keep rules and win condition unchanged.
- New pieces: `Shared/Platform/CurrentGame` (contract), `Platform/HubCasualSession` (pure states and decisions), `Casual/HubCasualHost` (engine host), `Match/MatchRuntime` (shared place setup), `MatchService` host API (`enroll`, `withdraw`, `roundFacts`), social bodies (`SpkSocialBody`), plaza input gating.
- **Player feedback** ([PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md)): Settings → Feedback (TEMP/WIP panel), `feedback.submit` with server-attached context, 45 s cooldown, 12 per session, mention neutralising, Roblox experience secrets for the relay, and `tools/feedback-relay` (the only holder of the Discord webhook). Discord delivery waits for the manual setup in §7.

**Commits:** `217bc2a`, `35a4263`, `fa894cb`, `2ffbb8d`, `2a9742b`, plus this journal commit.

**Verified:**

- Headless: 611 specs, type check, StyLua, Selene, relay tests (13), all seven Rojo projects, dev build validation, balance smoke.
- Studio, on the real Hub place identity (branch synced, before publishing): hosting log; social plaza body; PLAY → loadout with no teleport; READY → gameplay region; full Keep Live; `/spk short`; results and rewards with one settlement; 45 s auto-return; Play next into a new round; Back to Hub; three consecutive rounds; social bodies never hit or scored; gameplay input off in the plaza. After the feedback work: Settings → Feedback by real clicks, honest "Couldn't send" (`not delivered (relay not configured)`), cooldown on resend, then PLAY → Ghost → READY → Live at x 4188 on the same place.
- **Not verified:** two clients, a physical gamepad or phone, live servers.

**Published:** all four private dev places at about 16:00 CDT from `2a9742b` (Router v36, Beginner v38, Hub v39, Match v34). Each reopened from the cloud and checked: place id, universe 10770745836, RolaWorks group 446344096, `HubCasualHost`, `FeedbackPolicy`, `FeedbackPanel`, HttpEnabled. Manage Audience: "Only available to you and your collaborators".

**Next exact task (developer):** [[MORNING_LIVE_TEST]] (same-server flow; a teleport after PLAY is a FAIL). For Discord feedback: [PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md) §7.

## 2026-10-14 (evening): Midnight Paper & Ink runtime UI

**Branch:** `integration/full-production`, from `e74ac6f`. Main untouched. Cloud session: no Studio MCP and no computer control were available.

**What changed** ([RUNTIME_UI_V1](../ui/runtime-validation/RUNTIME_UI_V1.md)):

- The approved final-pass UI is the runtime UI: V1.1 tokens (`UI/Theme`), the TEMP shape kit and primitives (`UI/Ink`), the hybrid Hub (your corner + Settings seal, the Gate Ticket with Locker · Rewards · Profile · Ranked tabs and night books; the sidebar is gone), monster select (hero, one attack card, paged rail, READY), the Keep HUD (YOU · timer · LEADER from live scores, Lit Fuse pips, tips, real glyphs, right-thumb touch buttons), Top 3 → Scoreboard → Rewards → PLAY NEXT / BACK TO TOWN, the same-server "Through the Gate" card, restyled Settings and Feedback.
- The Current Game carries copy-free action ids (`primary`/`secondary`); the results board carries steals; menus hide the Roblox touch controls while open; the fuse glow never pulses past 3 Hz.
- Rules live in pure `src/shared/UX` view models (GateTicketView, HubViews, SettingsView, UiRoute, UiLayout, KeepHudView, MonsterSelectView, PostmatchView, InputGlyphs, MotionPolicy); `tools/tests/ui-static-checks.mjs` joins CI.

**Verified (headless only):** 652 specs (the 33 required UI specs mapped in RUNTIME_UI_V1 §3), StyLua, Selene, pure type check, a full-Roblox-definitions type check of the client UI (scratch tool, not a repo gate), static UI checks, all seven Rojo projects, dev build validation, balance smoke, 48 layout-rect renders.

**Not verified:** anything in Studio (flow, two clients, phone emulation, controller, HUD readability, fonts, touch bindings). REAL CONTROLLER TEST: NO. No screenshots.

**Not published:** the dev places still run `2a9742b`; republishing waits for the Studio checklist (RUNTIME_UI_V1 §7).

**Next exact task (developer):** run RUNTIME_UI_V1 §7 in Studio on the production test place, then republish the four private dev places (collaborators only).

## 2026-10-14 (night): runtime UI Studio validation and fix pass

**Branch:** `integration/full-production`, from `a9d2d21`. Main untouched.

**Commits:** `5dfb1f2` (Keep is timer-based), `90f0a16` (shape language, typography, rewards and
Top 3, Studio fixes), `b3408a4` (Studio review screenshots, clips and index, in Git LFS), plus this
journal commit.

**Decided (owner):** Keep the Pumpkin is timer-based. The 45-point cap (`SCORE_TARGET`, added in
`a0d4213`) and the HUD "/45" are gone; ties share a rank on screen ([[DECISION_LOG]]).

**Verified in Studio** ([studio-review](../ui/runtime-validation/studio-review/README.md)):

- Solo on the Hub place: PLAY → select → READY → Live (no `ScoreTarget` published) → Lit Fuse 1–3
  → burst; a natural 240 s timer end and `/spk short`; Top 3 → Scoreboard → Rewards; settlement
  once; PLAY NEXT into the next round on the same server; the 45 s auto-return.
- Two clients: isolation (B social with JOIN NOW while A plays), JOIN NOW → JUMP IN, a real 9 = 9
  tie shown as "=1" for both.
- iPhone 17 Pro and iPad emulation.

**Fixed from the captures:**

- Scrims missing the top-bar strip.
- Tied players on "2" and "1" stands, overlapping podium ribbons, and an off-centre 2-player podium.
- The phone ticket covering Jump.
- Phone prizes under the footer buttons.
- Hard-cornered countdown cards and tick boxes; flat halo and candle pool.
- The dev SPK notice covering the results footer.

**Open:**

- Phone typography renders 6.5–9.6 pt for small roles, below the 13 pt token (P1, needs a phone type
  ramp).
- The spawn corner of the gameplay region is very dark (world lighting).
- No physical controller test.
- The JIP server log names the join-time default monster.

**Published:** all four private dev places at about 20:25 CDT from `b3408a4`. Each was reopened from
the cloud and checked: place id, universe 10770745836, RolaWorks group 446344096, and code markers
(full-bleed backdrop, no score cap, tick boxes, HubCasualHost/FeedbackPolicy on the Hub, DevTestMap
on Beginner, MatchService reports no score target). Manage Audience: "Only available to you, your
collaborators, and early testers". Studio showed its Compatibility → Voxel lighting migration
notice on Beginner.

**Next exact task (developer):** review `docs/ui/runtime-validation/studio-review/` and decide the
phone type ramp.

## 2026-10-14 (late night): The First Knock and the shared hero pumpkin

**Branch:** `integration/full-production`, from `fb44230`. Main untouched.

**Commits:** `f5b5f95` (The First Knock), `185ec87` (hero pumpkin v2 and the shared presenter),
`ba54244` (phone slip fix), `70dadd9` (tutorial doc and Studio runtime review), plus this docs
commit.

**What changed:**

- **The First Knock** ([THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md)): a one-time, solo,
  world-led tutorial in a new private `Tutorial` place (78418564011821, universe 10770745836,
  RolaWorks). First-ever players go Router → Tutorial (a reserved server per player) → Beginner;
  returning players route by level as before. It runs the real Keep simulation, observed on the
  server (`FirstKnockService`, `TutorialSessions`).
- **Data:** profile v2 adds `Onboarding`; migration 2 grandfathers every existing profile as
  complete, with no reward. The welcome reward (100 Coins + 150 XP, PLACEHOLDER, pending
  approval) is paid once under `tutorial:v1`; `EconomyConfig.VERSION` is now
  `econ-2-baseline-candidate`. Dev commands: `/spk tutorial-status`, `tutorial-reset`,
  `tutorial-complete`.
- **Hero pumpkin v2** ([hero-pumpkin](../art/objective/hero-pumpkin.md)): remodelled in background
  Blender (4,488 tris, no face, groove emissive mask) after v1 was judged NEEDS REWORK. One shared
  client presenter (`PumpkinPresenter` over the `PumpkinVisual` contract, started by
  `PumpkinController`, which replaced `FuseController`) for Hub Casual, Match servers and The
  First Knock. The server body stays the standardized 2.5-stud ball with nothing welded; its
  orange look is marked TEMP.

**Verified in Studio** (single client, keyboard input, the Tutorial place):

- Every beat for real: the knock, the dash gate (shut on a walk, a dash through, giving up), grab,
  quick and heavy throws, a Lit Fuse burst, the Monster Hall previews, choices of Witch, Ghost
  (Phase Glide, no hit) and Skeleton, the 35 s final test, the reward paid once, the gate and
  crossing it.
- The gate teleport fails in Studio ("Request Context Failure"); the notice and **Try again**
  worked and the completion stayed committed.
- The pumpkin presenter on its TEMP fallback: one Fuse light, the HOT and NEAR POP pulses, the
  burst and reset cues, the out-of-bounds reset. Found and fixed: the predicted objective's
  attribute signals don't fire on the client, so the cues are compared every frame.

**Fixed from the captures:** on a landscape phone (iPhone 17 Pro, device simulator) the tutorial
slip sat across the middle of the view; with no Keep strip or plaque showing it now takes the top
band (`UiLayout.firstKnock().slipHigh`, spec-checked on every device).

**Not verified:** the live Router → Tutorial → Beginner teleports and the live dev commands (they
need the published private places); a physical controller; the hero pumpkin mesh in-engine.

**Not published:** the five dev place builds (`node tools/roblox/build-dev-places.mjs`, all checks ok)
are ready, but Studio's Publish As was not run from this session (its permission guard refused it as
a production deploy), so the private places still run the previous build.

**Open (developer):**

- Publish all five private dev places together (Router, Tutorial, Beginner, Hub, Match): profile
  v2 must reach every place at once, or an older server would open a v2 profile read-only.
- Approve the hero pumpkin upload (two meshes, three images under RolaWorks).
- Approve the welcome reward amounts.
- Rename the Tutorial place on the Creator Hub to "SPOOKSIDE DEV - The First Knock".
- Run the live cross-place teleports once the private places are published.

## 2026-10-15: art imports and the starter/roster flow in Studio

**Branch:** `integration/full-production`. Main untouched, nothing pushed.

**Commits:** `ba469cb` (gameplay bodies never wear the avatar), `7ce8567` (HUD attack label follows
a server re-wear), `84f781f` (UI textures uploaded, ids set), `3c56387` (First Knock, Yard and
Top 3 props imported), `8380d6b` (authored grab/dash HUD icons, bell moved, in-game stills), plus
this docs commit.

**What changed:**

- **Hero pumpkin** uploaded under RolaWorks (template `assets/objective/ObjectiveArt.rbxmx`), shown
  in The First Knock and normal Keep; the orange ball is retired ([hero-pumpkin](../art/objective/hero-pumpkin.md)).
- **Blender props imported under RolaWorks** (mesh ownership checked with `GetProductInfo`):
  `FirstKnockKit` (9 models), `YardKit` (10 + `YARD_HeroBell`), `Top3Kit` (`Top3Stage`), saved as
  `.rbxmx` under `assets/` and mounted in the default, production-test and crooked-suburb projects.
  Assembly: `tools/roblox/assemble-prop-kits.luau` (generated by `gen-assemble-prop-kits.mjs`) and
  `assemble-top3-stage.luau`. The First Knock builds with 1 TEMP piece, the Yard with 4 (was 95).
- **UI art:** the 32 Midnight Paper & Ink textures are uploaded and their ids set. They were
  uploaded through Studio's image upload, so the owner is the developer user account (immaNickuh),
  not the RolaWorks group.
- **Tutorial place** renamed "SPOOKSIDE DEV - The First Knock".

**Verified in Studio (play mode):**

- The First Knock starter flow: CHOOSE → "START WITH GHOST?" → YES → Phase Glide lesson → 35 s
  final test → `tutorial_complete` → "THE TOWN LETS YOU IN"; `/spk status` "roster 1/4 (ghost)",
  Level 1 ([THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md)).
- THE YARD roster: starter sheet → Witch; Level 2 sheet after the round, LATER, Ghost door CHOOSE
  (`monster_unlocked`); Level 3 sheet → Skeleton; Level 4 auto-unlock → 4/4 ([THE_YARD](../architecture/THE_YARD.md) §7).
- Monster Select: hover previews without moving the SELECTED stamp; click selects; the locked
  loadout uses the selection. HUD attack label after a re-wear; bodies without the avatar.
- `/spk test-mastery` → "MASTERY: WITCH 1/10 candles (500 XP)".
- Seen in game: torn-paper slip, attack card, HUD icons, the kit props. Stills: `docs/art/review/ingame/`.

**Not verified:** Level 5 graduation (`/spk test-level5` is refused in Studio by design); the Top 3
stage in a Podium phase; the postmatch Mastery band and the Locker Mastery page; the READY button
path on its own; the Hub Locker equip on a live server; the live Router → Tutorial → Beginner run;
video recordings.

**Open (developer):**

- Republish the five private dev places with this build, then run Router → Tutorial → Beginner and
  graduation live.
- Set Max Players = 1 on the Tutorial place (Creator Hub, needs a logged-in browser; cosmetic).
- Decide whether the UI textures should be re-uploaded under RolaWorks.

## 2026-10-15 (morning): private-test readiness run

Branch `integration/full-production` (main untouched). Started at bc18bc8.

**Shipped:**

- **Art:** FK_GroundSkirt and YARD_DoorInterior (Blender) imported under RolaWorks; The First
  Knock and the Yard now build with **0 TEMP** world pieces (d20f830).
- **Ownership:** the 32 UI textures re-uploaded under RolaWorks and swapped in `Art.luau` /
  `ui_art.json`, each verified (name, Image type, group creator, preload)
  ([UI_TEXTURE_OWNERSHIP_MIGRATION](../ui/UI_TEXTURE_OWNERSHIP_MIGRATION.md)). The 15 display
  lettering images uploaded under RolaWorks (9ec4e2e). The four monster skins' 32 meshes and
  textures moved to RolaWorks (ade099a): all 240 referenced asset ids are now group-owned.
- **Audio plumbing (silent):** Master > Music/SFX/Ambience/UI SoundGroups, one registry, hooks
  wired; every cue id is 0 because nobody has listened to the sounds yet
  ([AUDIO_RUNTIME](../audio/AUDIO_RUNTIME.md), [AUDIO_REVIEW_2026-10-15](../audio/AUDIO_REVIEW_2026-10-15.md)).
- **Playtest readiness:** analytics funnel emits, feedback sanitiser fix, closed-test checklist,
  custom-font feasibility (NO) with the lettering fallback, monetization groundwork (docs only).
- **Fixes from live and device review:** Top 3 figures were posed inside the backdrop (kit
  attachments still in Blender's Z-up frame) → fd54f41; through-walls pumpkin locator for
  back-street spawns → fb76e13; Top 3 ribbons above the footer on short screens → 2d6385d; phone
  rewards row kept its fit scale → cb49068; phone Hub tabs → 68bde7d; Top 3 lighting → 5a2b93d;
  phone rewards put the prizes beside the progress band → 71a6003; Top 3 title on phones →
  ad29e87; the scoreboard sheet sizes to its rows → 204f9ea.
- **Marketing:** TikTok hero (15.0 s) and hook (7.8 s) cuts from real gameplay, with cover and
  copy, in `docs/marketing/tiktok/2026-10-15/` (20ea6d5). Not posted.
- **Late morning:** SPOOKSIDE lettering on the Top 3 title and the Monster Select names
  (16878b0); the Hub Ranked book showed no progress live because the view read `{current, target}`
  as numbers (62a733c, 93b255d: targets from live config, an honest note when Ranked is off);
  Profile "Pumpkin held" in minutes; an aborted round has its own withheld line (5361157). A
  private listening sheet for the 82 REVIEW sounds:
  https://claude.ai/artifact/7HYtGgP2GmwazZmvzaaoMj (verdicts in its store for Claude to apply).
  All five places republished on 0be0978 and checked live (Ranked "you're Level 5 · 8/10",
  Profile "1 min", lettering, two rounds, level-up to 6).

**Verified:** two clients in Studio (per-player doors, unlock UI, Mastery, selection, READY,
cooldowns, Hub social isolation, graduation isolation); four clients (Server + 4, focused client
59.9-60 FPS, server heartbeat 59.6 Hz, client memory 0.9-1.4 GB, 72 lights none casting shadows);
live Roblox Player rounds on the published builds (Router → Hub, Locker persistence, hover ≠
selection, READY, cooldown dials, scored round, rewards once, candle 2 lit and persisted);
iPhone 17 Pro, iPhone 7 and iPad layouts. Screen ratings:
[SCREEN_AUDIT_2026-10-15](../ui/runtime-validation/SCREEN_AUDIT_2026-10-15.md).

**Not done / blocked:** no human has listened to the audio, so no sound is integrated; Tutorial
Max Players = 1 needs a Creator Hub sign-in (Studio has no place settings; Tutorial servers are
already reserved per player); feedback relay needs its deploy and secrets; no physical controller;
eight clients exceed this machine's memory (1.6 GB free with four).

## 2026-10-15 (afternoon): Presentation & Feel V2 (checkpoint 14:50)

Branch `integration/full-production` (main untouched). Started at daf242e.

- **Audio:** the owner's listening-sheet verdicts were recovered exactly (82/82 REVIEW sounds
  approved, one take each; `assets/audio/audio_approval_2026-10-15.json`). All 82 chosen takes
  uploaded to RolaWorks through Creator Hub (type Audio, group 446344096, verified 82/82; ids in
  `assets/audio/audio_uploads_2026-10-15.json`) and wired through SoundRegistry (`--check` in CI).
  Stock Roblox character sounds are muted on monsters. In Studio: all ids preload, cues play in
  their SoundGroups, a 20-hover sweep plays 2 hovers. Not yet listened to in context by a human.
- **Hero art imported under RolaWorks:** Hub Gate v2 (7 meshes, ServerStorage.HubKit), the Candle
  Moon Mastery shrine (16 meshes, ReplicatedStorage.MasteryKit), Rewards V2 prints (coin, XP tag,
  prize board), 12 re-cut lettering words (PLAY, READY, PLAY NEXT, JUMP IN, JOIN NOW, YOU'RE IN,
  stamps, the Crooked Suburb map sign).
- **Screens:** PLAY/READY lettering, map title v2 (TitleCard removed), Profile book v2 (Keeper,
  Record, Candles), Rewards V2 prize board sequence, Mastery 3D shrine in the Locker, postmatch
  band and ignition moment (13 review findings fixed).
- **Live fixes:** the Hub Gate sank into the plaza (pivot) → e3b0105; Top 3 winner light too hot
  for the Skeleton → 870b830. Tutorial Max Players = 1 set in Creator Hub (verified).
- **Live First Knock run (fresh profile):** routing to The First Knock works; findings handed to a
  fix agent: the pumpkin is easy to run past at GRAB, the camera sits behind the dash gate, the
  Lit Fuse burst can throw the player over the yard fence, and arrival shows an unloaded void.
- **Open:** feedback relay (needs the owner's Discord webhook + Cloudflare deploy); real controller.
- **15:30 checkpoint:** First Knock fixes verified live (arrival loaded, outline, camera push-in,
  burst stays in the yard). Store prototype (flag off, no purchase path) and launch-art candidates
  merged. 4-client Studio test: server 59.9 Hz, focused client 60 fps at ≈ 1 GB, results viewports
  torn down on the next round ([PERF_MULTICLIENT_2026-10-15](../testing/PERF_MULTICLIENT_2026-10-15.md));
  8 clients do not fit in RAM. Owner design correction received: the Yard becomes a Hub-like
  social space (no auto-queue); in progress.

## 2026-10-15 (15:45 CDT): usage-limit wrap-up checkpoint

Wrap-up reason: the usage panel showed the 5-hour window at 84% and the weekly window at 81%, with
two background agents still running. Work stopped here so nothing would be cut off mid-change.

- **Integration HEAD:** the journal commit that follows a23a3c6, on `integration/full-production`
  (pushed; main untouched, and the remote has no main branch). All gates pass on a23a3c6: stylua,
  selene, 954/954 headless specs, typecheck, ui-static-checks (including the audio `--check`), the
  ui-art and lettering checks, the default / production-test / crooked-suburb Rojo builds, the dev
  place builds, the balance config run, and the relay tests (13/13).
- **Last published commit (all five private places): 14849e6.** HEAD adds only the Curiosity Shop
  prototype (flag `storePreview` OFF, no purchase path), launch-art candidates and docs. The private
  build is the known-good 14849e6. HEAD is not published, on purpose: no new runtime is visible.
- **Unmerged WIP branches (pushed, NOT in integration):**
  - `worktree-agent-a6457690bfeced4eb` @ e5306cd: **the Yard becomes a Hub-like social space**
    (the owner's design correction). Server: Hub same-server host reused, no auto-enrol, no
    auto-restart, milestone rounds return only to the Yard, Level 5 refuses PLAY. Client: the Hub
    screens are mounted in the Yard. **5 specs fail** (HubBeginner query.hub, two MatchUi, SliceFlow
    PLAY-on-Beginner, Yard zoneFor). These test the old behaviour. Missing: Yard variant of HubScreen
    (hide Ranked, skip the welcome book, first-visit PLAY wake), BeginnerScreens roster-choice trigger
    by player state, new specs, a forbidden-word ("Beginner") static check, docs (THE_YARD §2/5/7,
    HUB_AND_BEGINNER, HUB_HOSTED_CASUAL), then Studio single-client and 2-client validation.
    Audit of the old flow: THE_YARD.md §0 on that branch.
  - `worktree-agent-a0d8644835bc75f1c` @ b638c93: Skeleton carrier glow scaled per monster
    (`MonsterCatalog.carrierGlow`, `PumpkinVisual.carrierLook`, PumpkinPresenter dims the fuse
    light while carried). Gates pass (955/955). Not looked at in Studio. Profile book spacing,
    starter confirm card and tutorial respawn facing were not changed. Respawn: `FirstKnockService.spawnFor`
    already faces -Z; suspect a client camera timing issue (needs a Studio repro).
- **This afternoon:** 4-client Studio snapshot (PERF_MULTICLIENT_2026-10-15), audio repetition and
  gap audit (AUDIO_RUNTIME.md), retention presentation audit (docs/design/RETENTION_PRESENTATION_AUDIT.md).
- **Not done:** TikTok hero V2 / progression cut (today's footage shows the old auto-starting Yard
  and the blown-out Skeleton glow; recapture after both branches land), reduced-motion runtime
  check (spec-covered only), real controller, 8 clients (RAM), feedback relay (owner webhook and
  Cloudflare deploy), human listening of the audio in context.

**Next action:** in the Yard worktree branch, update the 5 failing specs to the new rules, then
finish the HubScreen Yard variant, run all gates, merge into integration, publish all five places,
and validate in Studio (single client, then 2 clients) and live.

## 2026-10-15 (night): launch content lock-in run, Phase 0 (the Yard) done

- **Yard = Hub-like social space, merged (32afe55) and published to all five private places
  (333ebb9).** Studio, Beginner place cloud session: one client arrives social and stays there
  60 s+ with no match; PLAY → Monster Select → READY → Keep → postmatch → social; no requeue
  50 s after. Two clients: P2 (social) cannot grab at the pumpkin, never appears in Scores and has
  no match HUD while P1 grabs and scores; after the round both are social and P2 was never
  enrolled. Yard shell: three tabs (Locker, Rewards, Profile), no Ranked, PLAY ticket. The Hub
  still shows four tabs with Ranked (Studio and live). Level 2/3/4 milestone return and the
  Level 5 PLAY refusal are covered by headless specs (YardSocial), not run in Studio.
- **Live:** Router → Hub works on 333ebb9. The first launch sat on the travel veil (a cold server);
  a relaunch loaded the Hub normally. The owner's live account is Level 5 with 938 Coins after
  the earlier `/spk test-fresh` / test-level dev commands, so the Router sends it to the Hub.
- **Design merged (333ebb9), PROPOSED and not wired:** docs/design/LAUNCH_ROSTER_KIT_MATRIX.md
  (10 kits, matrix, pairwise differentiation), docs/balance/LAUNCH_ECONOMY_PROPOSAL.md
  (average 29 Coins/round, 537/h; monster ladder 450/520/600/680/760/840; crate 400; packs
  50/150/400/800 R$), docs/design/CRATE_AND_COSMETICS_RULES.md, Economy/LaunchCatalogPricing,
  balance scenario `launchEconomy`.
- **Not merged:** Skeleton carrier glow fix (`worktree-agent-a0d8644835bc75f1c` @ b638c93): gates
  pass, not yet looked at in Studio.
- **Gates on 333ebb9:** 972/972 specs, stylua, selene, typecheck, ui-static-checks (new rule 16:
  no Beginner/Rookie/Newbie in player-facing strings), rojo build, dev-place builds, balance.

**Next action:** owner answers the economy open questions (LAUNCH_ECONOMY_PROPOSAL), then
the first new monster through the Blender pipeline (design sheet → blockout → 3/4 render →
critique) before any runtime ability code.

## 2026-10-16 (early): economy approved and published; Vampire in design review

- **Owner decisions:** the gameplay Coin economy is approved for prototype testing: 600-Coin
  monsters at Level 5, pre-graduation Coins carry over, the 12-Coin active-round completion floor,
  a 300-Coin crate and no graduation bonus. About 600 Coins on hand at Level 5 is the intended
  graduation beat. **Coin pack pricing: REQUIRES FINAL ECONOMY / STORE REVIEW.** No Developer
  Products are to be created from the current values (CoinPacks header comment and
  LAUNCH_ECONOMY_PROPOSAL §3.5).
- **Published to all five private places: e8df3d9.** Gates before publishing: 978/978 specs,
  stylua, selene 0/0, typecheck, ui-static-checks, ui-art and lettering, balance config, three
  Rojo builds, dev-place builds. The runtime diff from the previous publish (333ebb9) is the
  economy only. The live Router → Hub check passed. The Yard flow code is unchanged since its
  Studio validation.
- **Selene correction:** after the Yard merge, selene had 1 error (tests/Fakes if_same_then_else)
  that an earlier `tail -1` hid. It was fixed in a separate commit; selene is clean from 2e1ff7d.
- **Vampire:** round 1 rejected (a toy-robot body, cat ears, spiky crowns). Round 2: the face
  passes, but the proportions, collar, hem and materials do not. Round 3 is in progress against
  the owner's pass conditions (family lineup, visual proportion table, thumbnail silhouettes,
  collar vs capelet, painted-gradient materials, at most 6,000 tris, carry check, and an explicit
  "fifth shipped monster?" answer). No final model, rig or animation until round 3 is approved.
- **Merged (not yet published):**
  - Skeleton carrier glow (14ed2f3). Checked in Studio: a Skeleton carrying the lit pumpkin reads as bone, not a white silhouette; beacon outline 0.66.
  - Profile book Roster X/10 and Mastery XX/100 with balanced spreads (7472659). Checked in a Hub Studio session on desktop. The starter confirm card restyle in the same merge has NOT been seen yet; it is only reachable mid-First Knock.
- **Vampire:** round 4 rejected (the silhouette is fixed and no longer reads as the Witch at 64 px, but the face regressed, the ears read as a dog's, and the collar and rim are wire tubes). Round 5 is the final correction round; if it fails, the Vampire art pauses with the issue documented.
- **In progress:** store/catalog/ownership infrastructure worker, everything behind the `launchStore` flag (OFF).

## 2026-10-16 (early, later): Coin products, receipt hardening, Vampire runtime

- **Coin Developer Products created in Creator Hub** (RolaWorks, SPOOKSIDE DEV - Platform Test, Managed Pricing off): POCKET 3718880151 (300/R$49), POUCH 3718880279 (650/R$99), STASH 3718880384 (1,750/R$249), HAUL 3718880495 (3,750/R$499), VAULT 3718880623 (8,000/R$999). Value never drops as packs grow; the cheapest route to 3,600 Coins is one HAUL (R$499). Ids appear only in Economy/CoinPacks and assets/monetization/products.json. No Robux spent. No Game Passes (no implemented content yet).
- **Shop:** the Coins table was rejected by the owner as player-facing. It is now an internal tester (`devStore = false`; it opens only with the Studio attribute `DevStoreEnable`). Shop V2 design sheet in progress.
- **Receipt hardening** (merged c9a43d4): the callback never throws; PurchaseGranted only after commit; push and analytics after the decision; early bind; one structured log line per attempt; 13 failure-case specs.
- **Studio purchase QA** (private-dev Hub cloud session, Studio test purchases, no charge): POCKET ×3, POUCH ×2, STASH, HAUL, VAULT = 8/8 granted, 0 not processed, 15,700 Coins exactly, and the HUD shows 15,700. Every receipt line has saveOk=true. The rejoin persistence check is NOT possible in Studio (memory profile); it is covered by the restart-simulation specs only. The first-session miss (2026-10-16) is not reproduced and not fully explained; the most likely cause is a silent NotProcessedYet, now logged. **launchReceipts stays OFF.**
- **Vampire:**
  - v1 final production merged (7def45d).
  - Studio import: 22 bones, 7 sockets, SurfaceAppearance. Studio created the draft mesh and texture assets under the owner's PERSONAL account although "Upload to Roblox" was unchecked. They are unused; the template lives in assets/skins_draft (unmounted).
  - Runtime integration (test-only gate) checked in production-test: Monster Select, the skin and carry, Bat Burst hop1 12.45 / hop2 6.29 studs with the pumpkin held. The default build has no Vampire.
  - Art polish pass in progress.
- **Cosmetic scope:** UNIVERSAL / MONSTER_SPECIFIC / THEME_SET in LaunchCatalog, with central validate/canEquip/crate pool/scopeLabel.

## 2026-10-16 (morning): Vampire assets under RolaWorks, Shop V2 sheet approved

- **Vampire final art polish** merged (4367f40). Lead shelf review: LOOKS LIKE FIFTH SHIPPED MONSTER: YES. Leg-stretch root cause: the long shoe swung into line with the leg, and the weight ramps were too narrow; fixed in the rig and poses. Max leg-edge ratio 1.63 → 1.33.
- **Vampire assets uploaded fresh under RolaWorks** (Studio 3D Importer, Creator RolaWorks; every id verified with GetProductInfo, CreatorTargetId 446344096):
  - body mesh 121644833062160, eyes mesh 81590994715205;
  - maps 112408389327616, 84425063783060, 89288305984298, 106852226966319;
  - texture packs 122708840858266, 86491107442385;
  - animations: Idle 80084951363343, Run 108406065572403, Carry 74256997032673, BatBurst 92268091369176.
  Manifest: assets/skins_draft/vampire_assets.json. A static check enforces RolaWorks ownership for the template and the clip ids, and forbids the old personal-account draft ids.
- **In-game check (production-test):** the Idle, Run and BatBurst clips play on the Vampire skin (track lengths 2.37 / 0.50 / 0.87 s). Not uploaded yet: Hop2, CarryRun, Select, Ready, TopKeepers, Mastery.
- **Still test-place only:** skins_draft is mounted only by production-test, and the vampireTest gate is closed elsewhere.
- **Shop V2 design sheet** merged and lead-reviewed: PASS as the direction, with 6 corrections (docs/design/SHOP_PRESENTATION_V2.md). In progress: the production Blender shop kit and the runtime Coins page (slices A+B).
- **Receipt persistence (2026-10-16 ~00:45 CDT):** private-dev Hub cloud session, `SpooksidePersistence = "isolated"` (DataStore scope "studio", never live data), DevStoreEnable on. Studio test purchases (no charge): Pocket ×3, Pouch ×2, Stash, Haul, Vault. Running totals 300 / 600 / 900 / 1,550 / 3,300 / 3,950 / 7,700 / 15,700 (Stash landed before the second Pouch); all `decision=granted saveOk=true`. After stop/restart Play the HUD reads **15,700**: persistence passes. Two Pouch prompts sent while a "Purchase completed" dialog was still open were dropped by Roblox and never charged (a test-driving artefact, not a receipt miss). Total across two Studio runs: 16/16 granted, 0 misses. launchReceipts is now eligible to be turned on together with the player-facing Shop V2; still OFF. Test attributes removed from the cloud place.
- **Vampire in-game visual checks** (production-test, RolaWorks skin + clips): Carry verified from the front: the pumpkin sits above the head and is clear of the face, ears and collar, and the Carry clip 74256997032673 plays at weight 1 (evidence Vampire_Carry_Front_InGame.jpg). Bat Burst flight frame (the clip frozen at 0.22 s, side view): legs tucked compactly, no shoe stalks or stretch (Vampire_BatBurst_Flight_Side_InGame.jpg). The sleepy face and collar read in the idle front view.
- **Lead decision: Bat Burst hop 1 is "Dash + immunity"** (12.45 studs measured vs Dash 12.6 studs at 70 studs/s). Redesigning it as a BAT-ARC VAULT: a committed parabolic leap about 12 studs forward with a 6–7 stud apex that passes over bodies (not walls), immunity only while airborne, and a landing settle. Worker in progress.

## 2026-10-16 (~01:45 CDT) overnight checkpoint (context compaction imminent)

HEAD ddddc53 on integration/full-production (pushed). Last PUBLISHED runtime is still e8df3d9 (economy); everything since then is unpublished. All gates green at ddddc53 (1140 specs, selene 0, stylua, typecheck, ui-static-checks, rojo default, balance).

**Merged tonight:**
- Shop V2 Blender kit v1 (`assets/shop/shop_kit.json`, `art/blender/store/shop_kit/export/*.fbx`, 15 FBX, about 26k tris, CS_KitAtlas2).
- Shop V2 runtime slices A+B (`src/client/UI/Screens/Hub/ShopV2.luau`, `ShopPurchase.luau`, `Presentation/Shop/{ShopScenePresenter,ShopTempKit}.luau`, `UX/{ShopKitContract,ShopSceneView}.luau`). The Locker door opens the new shop; the old table is reachable only with the Studio attribute `DevStoreTable=true`. The shop renders a TEMP greybox until `ReplicatedStorage.ShopKit` exists.
- Vampire clips (all RolaWorks, verified): Idle 80084951363343, Run 108406065572403, Carry 74256997032673, BatBurst 92268091369176, Select 128494244710090, Ready 103695435556158, TopKeepers 95212123398831, Mastery 132685516104971, CarryRun 105110733172425 (manifest assets/skins_draft/vampire_assets.json). Hop2 waits for the Bat Burst arc.
- Receipt persistence verified (15,700 after rejoin; 16/16 grants across two Studio runs). launchReceipts still OFF; eligible together with a player-facing Shop V2.
- Vampire Carry and Bat Burst visually verified in-game (evidence in docs/testing/evidence/Vampire_*.jpg).

**Workers still running (pushed branches to review when they report):**
1. Vampire purchase + Hub Studio gate + Locker equip + physical unlock reveal (+ `/spk test-coins`) → then run the full post-grad loop (docs/testing post-grad script).
2. Bat Burst BAT-ARC VAULT redesign (lead decision: hop 1 was Dash+immunity).

**NEXT ACTIONS (in order):**
1. Import the shop kit meshes under RolaWorks:
   - In background Blender, combine art/blender/store/shop_kit/export/*.fbx into one FBX.
   - Import it in Studio with Upload ON and Creator RolaWorks (verify on screen).
   - Assemble `ReplicatedStorage.ShopKit` from shop_kit.json (layoutInRoom positions; per-piece anchors under pieces.<name>.anchors; cameras.CameraMain/CameraPhone as Parts).
   - Save a scratch rbxlx, then run `node tools/roblox/extract-skin-templates.mjs --from ReplicatedStorage/... <file> assets/shop ShopKit`.
   - Mount it in default.project.json as ReplicatedStorage.ShopKit.
   - Add an ownership check like the Vampire one.
2. Studio-review Shop V2 in the Hub cloud session (DevStoreEnable=true): the Coins page, a pack swap, the purchase confirmation, phone emulation, controller focus. Record evidence.
3. Merge the Vampire purchase/reveal branch → post-grad loop test in the Hub cloud session (SS_VampireTest + DevStoreEnable + SpooksidePersistence=isolated): buy at 600, the 599 failure, reveal, Locker equip, play Keep as Vampire, rejoin persistence.
4. Merge the Bat Burst arc → a Studio feel check vs Dash/Ghost → re-time and upload the Hop2/BatBurst clips if needed.
5. Then: the first Vampire cosmetics (Coin, premium, animation), the crate hero prototype, the Mummy stage-1 design only after the loop passes.
6. ~08:30: final gates; publish all five places together ONLY if the runtime candidate is coherent (schema v4 migration is one-way: all places together). Keep the old table internal, receipts OFF unless Shop V2 passes review.
- **~02:15 CDT:** Shop kit: 43 meshes uploaded under RolaWorks (43/43 verified), assembled and mounted as ReplicatedStorage.ShopKit (assets/shop/ShopKit.rbxmx, ownership manifest + static check). Bat-Arc Vault merged and measured in Studio real physics: apex 6.40, airtime 0.45 s, reach 10.9 studs (target 12, tune later), pumpkin held through the vault (sampled every 80 ms). Vampire purchase + unlock reveal branch merged (headless-verified; not yet seen in Studio). NEXT: the post-grad loop test per docs/testing/POST_GRADUATION_LOOP_TEST.md in the Hub cloud session.
- **~01:15 CDT (clock-corrected; the 02:15 entry above was an estimate):** POST-GRADUATION LOOP PASSED in the Hub cloud session (docs/testing/POST_GRADUATION_LOOP_TEST.md, Run 1 results): Level 5 → 599 refused → 600 buy (600→0) → physical unlock reveal → EQUIP → Hub body Vampire → PLAY → Monster Select → READY → Crooked Suburb Keep as the Vampire → Bat-Arc Vault (11.04/6.40, pumpkin held) → carry/throw → scoreboard → +43 Coins, +136 Vampire Mastery → rejoin: owned, equipped, Coins 43, Mastery 136 → re-buy ALREADY_OWNED. Evidence: docs/testing/evidence/Vampire_{UnlockReveal_Owned_InGame,Hub_SocialBody_Equipped,MonsterSelect_Ready,Keep_Carry_Hub,Rewards_Mastery}.jpg. Cloud place cleaned. Open: the Vampire reads magenta under the night grade (art check). Mummy stage 1 is now unblocked.
- **~02:25 CDT:** Shop V2 fixed and reviewed in Studio. The kit was invisible: 1/100 import scale and no atlas. `tools/roblox/normalize-shop-kit.mjs` fixed it, the room now renders, and the Coins tray/Vault swap and a BUY ticket test purchase work. Chat is hidden while the shop is open, the stale slip is fixed, and the Locker no longer shows a gated saved monster. Receipt run 3: 8 test purchases, all granted saveOk, 8,043 → 23,743, persisted after rejoin. Workers merged: cosmetic runtime + Cape Flourish emote (uploaded under RolaWorks 103637463038748, seen playing; the EmoteController now polls because Server Authority does not fire attribute signals on predicted characters), Mummy stage 1 (design/ability/blockout/review only), Vampire skins. Velvet Moth (Coins) and Curtain Call (premium, productId 0) were uploaded under RolaWorks, assembled as templates and worn in the Hub; the Velvet Moth skin also carries into the Keep. `/spk test-vampire-premium` added (Studio memory only). Bat-Arc Vault closed-loop drive: open-ground reach 12.05 / 12.49 (was ~11.05), apex 6.40. Workers running: crate wardrobe-trunk prototype, Shop V2 skins/emotes slices.
- **~03:25 CDT:** Merged: crate wardrobe-trunk reveal and Shop V2 slices D/E (SKINS, EMOTES). Studio review fixed the shop stage. The importer's rotated PrimaryParts stood the dais up as an arch, so `normalize-shop-kit` now clears them. The authored stage stays in place, the monster faces a tuned CameraStage and is grounded by its meshes. Featured Vampire, Velvet Moth, Curtain Call (not for sale) and Cape Flourish are all seen on the stage. The wardrobe trunk was uploaded under RolaWorks and assembled as `ReplicatedStorage.CrateKit`, and the reveal plays on it. An ownership leak was found and fixed: TexturePack 108000362375188 (owner's personal account, auto-created by Studio) had shipped in HUB_Gate; it is replaced and forbidden. Audit: 293/293 shipped asset ids are RolaWorks. Bat Burst: hop-2 clip uploaded; closed-loop drive gives 12.03 / 5.92 studs. Worker running: Shop V2 slice F (CRATES tab).
- **~06:30 CDT (clock-corrected; the earlier "02:26" reading was wrong):** Shop V2 slice F (CRATES) merged and played in Studio. The odds slip was listing PLANNED placeholders, so the crate now rolls finished art only (`Crate.isEligible`; rule in CRATE_AND_COSMETICS_RULES). A real opening worked: 600 → 300 Coins, Cape Flourish owned, the reveal played on the authored trunk. YARD_Door_Vampire was uploaded under RolaWorks and mounted (`ServerStorage.UnlockDoors`); the Vampire's reveal opens its own door. Phone (iPhone 17 Pro emulation) review fixed three things: the shop built only its rail (reversed gradient keypoints), and the OWNED stamp overran the edge on both reveals. Console (PS5) emulation shows the controller prompt bar; shop gamepad navigation itself is not hand-verified. **Pending owner decisions:** (1) turning on Shop V2 + Coin receipts in the private dev universe (`PlaceConfig.devStore = true`) was refused by the permission system as a real-money change, so it stays false; (2) the five-place publish: the dev-place build was refused as a production deploy, so nothing is published from this run.
- **~07:15 CDT — WRAP-UP (owner asked to finish).** The crate reveal now raises the real cosmetic: the Velvet Moth figure was seen in Studio, and the emote track was confirmed playing. Docs were synced. Last change: the CRATES odds slip shrinks to its content (gates green; not seen in Studio because a Windows input panel held focus). The cloud Hub test place was cleaned. Nothing was published. Owner decisions pending: devStore/receipts ON in private-dev, and the five-place publish.

## 2026-10-17: launch monster art sprint (Mummy, Patchwork, Scarecrow, Gargoyle, Slime)

- **Recovered** the interrupted 2026-10-16 sprint (weekly limit): Patchwork blockout, Gargoyle/Slime concepts and the Scarecrow script were checkpointed (88f0bbf) and continued, not rebuilt.
- **Five final mesh-stage sources** (background Blender Python only; no rig/animation, nothing uploaded, no Studio): `art/blender/monsters/<m>/default/SS_<M>_Mesh.blend`, textures in `art/textures/<m>/default/` (Color 1024, Roughness 512, Eyes 256), renders in `docs/art/<m>/review/final/`, logs `docs/art/<m>/<m>-production.md`. Tris: Mummy 6,416, Patchwork 6,186, Scarecrow 6,410, Gargoyle 5,336, Slime 6,272. Every lane had lead Checkpoint A + one correction + Checkpoint B + one polish.
- **Ten-monster shelf:** `docs/art/launch-monsters/shelf/` (night, studio, 64 px). Lead read: all ten are distinguishable at 64 px. The roster skews wide and heavy (Gargoyle and Slime have more mass than the family). Known gaps vs the Vampire: the Mummy body is near-monochrome and the wraps read partly as wood grain; the Slime puddle lobes read as pads; Patchwork's lower body is dark; the Gargoyle speckle is heavy; the Scarecrow front-high carry overlaps the brim in projection. All UVs are smart-project (fragmented), and rig fit is unverified.
- **Reference videos** (`user references (must look)/`, left untracked): breakdown in `docs/art/launch-monsters/REFERENCE_PRESENTATION.md`; applied to each `hero_34.png`.

**Next action:** rig step per monster (contract skeleton, carry and stress poses), then a texture hand-paint pass on the weakest (Mummy, Slime puddle) before any Studio import.

## 2026-10-17 (later): rig pass, five new launch monsters

- **All five rigged and skinned** in background Blender (no Studio, no uploads, no animation sets): `art/blender/monsters/<m>/default/SS_<M>_Default.blend`; validate_skin `passed: true` for all five (`docs/art/<m>/review/rig/validate_skin.json`); stress + real-pose carry sheets in `docs/art/<m>/review/rig/`; RIG sections in each `<m>-production.md`. The accepted Mesh blends are untouched (Gargoyle and Slime have `_Mesh_Rigready.blend` revisions).
- Bones: Patchwork 17 (X_Curl), Scarecrow 17 (X_Crow), Mummy 20 (X_Headcloth_L/R, X_Tail, X_Tail2), Gargoyle 20 (X_Wing_L/R, X_WingFold_L/R), Slime 22 (X_Curl, 3 X_Drip, 2 X_Goo).
- Gargoyle: the decimated triangle soup was rebuilt (quadriflow + shrinkwrap + re-bake), 6,160 tris. Slime: a real left arm chain with a goo shoulder plus a hidden reserve right arm pulled through the flank; the puddle was tightened to pass the bounds (width 6.14), 7,024 tris (over the 6,500 target, under the 8,000 validator limit).
- **Cross-roster finding (OWNER DECISION):** the squat new monsters cannot reach the universal carry socket (0, 5.5, -1.5). The Gargoyle carry needs about 1.8 studs of arm telescoping, the Mummy's arms only gesture (the pumpkin floats about 1.2 above the head, the Vampire convention), and Patchwork needs a strong shoulder shrug. Rig contract §7 allows moving the universal carry slightly; lowering it about 1 stud would fix all of them.
- Mummy texture side pass: marginal (the wraps still read partly as wood grain).

**Next action:** owner decision on the carry socket height, then animation production (Idle/Run/Carry/ability) per monster.

## 2026-10-17 (later): carry reconcile (eb082df) validated in Studio

- **Studio** (a local build of production-test at eb082df, Play mode; Werewolf, Witch, Ghost, Skeleton and Vampire via the `mon`/`skn` attributes): SpikeCarry (0, 5.28, -1.5). The visible hero pumpkin centre is about (0, 5.5, -1.5) root space on the client and the server. No head/torso clip, faces clear, the Vampire's face, fangs, ears and collar are clear, and its Carry clip reads as intentional. No jitter (sampled every 0.12 s for 2.8 s). Beacon outline and tether clean. The build has no nameplate (SS_Nameplate is not implemented). Evidence: `docs/testing/evidence/CarryReconcile_*.jpg` (29).
- **Throw:** starts at root + 0.7×(0, 4.5, 0) + 2 forward, unchanged. The visible pop on release is now about 2.3 studs down (was about 1.5). Burst observed: respawn about root + 4.5 up, unchanged.
- **Open (not carry-point issues):** (E) the default follow camera puts the pumpkin's top/stem under the "You have it" HUD pill; (A-minor/presentation) the release pop could be eased in PumpkinPresenter. Locomotion was exercised only on the Werewolf. The new five are not in Roblox, so they were not testable in Studio; Blender carry_reconcile is their evidence.
- **Decision:** keep the canonical carry point as implemented; per-monster offsets stay empty.

## 2026-10-17 (later): carry presentation fixes (HUD pill, release pop), presentation only

- **HUD:** while the local player carries, the objective plaque and tip line move right of the canvas centre (`UiLayout.hud` carryObjective/carryTip, placed by `KeepHud` on a carry flip, no per-frame work). The shoulder camera frames the carrier left of centre, so the held pumpkin's right edge is always left of centre at any distance or aspect. Spec covers all desktop/phone canvases.
- **Release pop:** `PumpkinPresenter` blends the visual from its last held position onto the body for 0.08 s (0.04 s Reduced Motion) after a throw, burst or forced drop (`PumpkinVisual.releaseWeight`, ease-out; no blend past 8 studs). Visual only; body, throw origin and physics untouched. Studio: visible Y 8.52 to the body in about 3 frames; server release origin identical to before.
- Evidence `docs/testing/evidence/CarryPresentation_*.jpg`. Close/far cameras are not reachable (the shoulder camera has no zoom); iPhone landscape verified by layout spec, not emulated.

- **P3 (logged, not fixed):** in the default follow camera the held pumpkin's stem tip just touches the bottom of the score/timer plate (CarryPresentation_Vampire_Default.jpg). Cosmetic.

## 2026-10-17 (night): five new monsters animated, uploaded under RolaWorks, wired (test-gated), Studio-validated

- **Animations** (background Blender, one critique + one correction each): 9 clips per monster (Idle, Run, Carry, CarryRun, Select, Ready, TopKeepers, Mastery, ability). The Gargoyle got an authorized weight fix (Head weight off the shoulders). Ability clips for Patchwork/Scarecrow/Gargoyle/Slime are **DEV / ANIMATION PREVIEW** (gameplay PROPOSED, needs design lock); the Mummy's Tangle Wrap is real gameplay.
- **Uploads (Computer Use in Studio, owner-approved):** 5 rigs via the 3D Importer + 45 clips via Save to Roblox, Creator **RolaWorks** set on every dialog (once it defaulted to "Me" and was corrected before saving). Every mesh, map, importer texture/texture-pack and clip id verified with GetProductInfo (Group 446344096). Ids are in assets/skins_draft/<m>_assets.json and each Presentation/Monsters/<M>.luau; the ownership static check covers them. Roblox's text filter hashed some Mummy clip *names* to ####; ids and owner are fine.
- **Wiring:** shared `launchMonsterTest` gate (Patchwork/Scarecrow/Gargoyle/Slime) + `mummyTest` (Mummy now `live` + devOnly), production-test only; the default build shows none. Preview attack rows (AnimationPreview) have no gameplay. `/spk test-launch-monsters` grants all five in Studio. Doc: docs/art/launch-monsters/LAUNCH_MONSTER_TEST_WIRING.md.
- **Studio (bbc0d82, production-test, evidence LaunchMonster_*.jpg, 5ab95a5):** all five spawn with the right skin, play Idle/Run/Carry/CarryRun/ability, throw, reach results, and have no animation load or ownership errors. Previews have no server effect, and Tangle Wrap fires. Carry visible centre ≈ (0, 5.5, -1.5); HUD pill clear. Werewolf regression OK. **Not exercised:** the Locker/Monster Select UI (equipped via the ReadyUp remote), the Select/Ready/TopKeepers/Mastery clips in game, Mummy front views.
- **Findings:** (1) PRE-EXISTING, all skins incl. Werewolf: about 0.65 s of zero animation weight during the HOT-pumpkin FallingDown knockdown (possible brief T-pose; not visually captured). (2) Crow Scatter's held wide pose can read like a T-pose in a still. (3) Patchwork's CarryRun heavy arm hangs beside the head. (4) The Slime slide has a hard dark fold edge. (5) The Mummy texture reads as tan linen bands with brown streaks under Roblox light (improved, not hand-painted).

## 2026-10-17 (night): knockdown zero-weight gap investigated, not a T-pose (presentation only, no behaviour change)

- **Result:** the roughly 0.65 s of zero Animator weight during a HOT-burst knockdown is the intended hand-over to physics, not a missing pose. While `ragEnd > 0`, `MonsterAnimBase` stops every clip (0.08 s fade) and `SkinRig.drive` drives the contract bones from the gameplay physics limbs (AnimationConstraint joints off, body hangs arms-down). No T-pose shows on any of the ten skins. No runtime behaviour was changed; the done line "no zero-weight frames" was deliberately not met (below).
- **Studio** (launch-monsters-validation.rbxlx, bbc0d82 code, Play mode, real burst: grab, 9 s fuse, burst; one per monster; a per-frame probe of the skin Animator): 39-41 zero-weight frames and 57-58 frames below weight 1.0 in the ~70-frame knockdown plus recovery window, identical for Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle and Slime. Timeline: hit-stop 0.12 s (clips normal, carry fading), ragdoll 0.75 s, weight 0 from about 0.22 s to the end, recovery fade 0.25 s. Skin arm bone vs torso stays near 20 degrees while airborne (Scarecrow 36-48, its own neutral) and only flops when the limbs land; the first recovery frames settle at about 19 degrees, never near 90. Gargoyle wing bones sit within 0.2 studs of their idle position in the ragdoll.
- **Stills** `docs/testing/evidence/KnockdownPose_*.jpg` (14; each monster mid-knockdown at 0.4 s, Werewolf at 0.15/0.30/0.40/0.68 s and 2 frames after recovery; the camera is a Scriptable chase camera, so the body is seen from behind or above): arms hang, bodies tumble, nothing reads as a T-pose.
- **Why no keep-alive:** the only way to hold weight at 1.0 is to leave a clip playing over the ragdoll, where it stacks on the physics pose. The Gargoyle's idle differs from rest by 56 degrees on a lower leg (the only skin measured), so it needs per-frame bone `Transform` compensation that must also spare the Skeleton's Rattle overlay (`keepDuringRagdoll`) and keeps the entry fade smooth. A no-op clip would only silence the recorder. A recorder should skip frames where `ragEnd > 0`. Documented in PRESENTATION_ARCHITECTURE.md §10 (Rules) and a comment at the ragdoll branch in `MonsterAnimBase`.
- **Visible seam found (P3, not fixed, owner call):** at recovery `Ragdoll.stop` puts the body upright in one step, so the skin goes from lying on its back (0.68 s) to standing and crouched within two frames, with no get-up. A presentation-only ease (hold the last ragdoll pose in root space and blend to idle over about 0.25 s in `SkinRig`) or a per-monster get-up clip would hide it.
- **Method caveats:** `execute_luau` modules do not share state with the running game (a probe cannot read `Context`); the grab was fired with the `Grab` InputAction from the client and the body teleported to the pumpkin from the server; stills were taken by pausing Studio (`RunService:Pause()`) at an offset counted in running frames since the ragdoll began. Two earlier late captures were discarded (the probe camera was inside the arena wall). Gates: stylua, selene, 1288 headless specs, typecheck, static UI checks and the balance smoke all pass.

## 2026-10-18 (night): TikTok Ad #1 "Who are you picking?" exported (not posted)

- **Deliverables** in `marketing/tiktok/ad01/`: `SPOOKSIDE_AD01_WhoAreYouPicking.mp4` (15.000 s, 1080×1920, 60 fps, H.264 + AAC, lettering), `SPOOKSIDE_AD01_Clean.mp4` (same edit, no text), `source_clips/` (17 trimmed takes), and the rebuild kit (`source/`). Notes: `marketing/tiktok/ad01/AD01_NOTES.md`. Nothing was posted, uploaded or published.
- **Capture:** real runtime in Studio Play on a capture-only place (`source/capture.project.json` = `src/` + the real Crooked Suburb map + the Vampire gate; no production code changed). Werewolf, Witch, Ghost, Skeleton and Vampire are server-owned actors from `CharacterService.spawnDummy`, driven only by `Humanoid:Move` and the `tGrab`/`tAbility` hooks (`source/capture/AdDirector.server.luau`), so every hit, knock-loose, Bat Burst and Lit Fuse is the production simulation. They are choreographed, not human players. A capture-only spectator camera (`AdCamera.client.luau`) rolls 90° so OBS window-captures a full-resolution portrait frame; HUD, chat and the top bar are hidden. OBS profile/collection `SPOOKSIDE_AD01` (the owner's `Untitled` is restored).
- **Audio:** only the owner-approved REVIEW takes (checked against `audio_approval_2026-10-15.json`), no music; the mix is measured (peak −1.4, RMS −21 dBFS) but not yet heard by a human.
- **Logged, not fixed:** `rbxassetid://203785492` asset-type error at join; `DevEnableMouseLockOption` permission warning; `Removed invalid attribute 'Source' from instance ShopKit`; the Bat Burst has no sound of its own.
- **Method notes:** Blender 5.2's `sound.mixdown` writes only ~0.04 s in background mode (use Audaspace `aud.Sound(...).data()` to measure a render instead); Blender's default AgX view transform darkens game footage (set Standard); a Studio attribute set to the same value twice does not replicate (the camera uses a counter, `camSnapN`).

## 2026-10-18 (evening): launch run, first pass (lead + lanes A–E)

- **Git:** merged the cloud art (`art/launch/`, through 7d40ac0) into local with normal merges, no force. The local `marketing/tiktok/ad01/` commit kept.
- **Production universe (PRIVATE):** "SPOOKSIDE", universe 10771775715, RolaWorks. Places: SPOOKSIDE (Router, start) 101237011794976, First Knock 104134382392644 (server size 1), The Yard 128043530827058, Hub 138850929679441, Ranked & Custom 88170098465064. PlaceConfig `production` entry (78171da). `build-dev-places --env production`. Crooked Suburb is `live` in MapCatalog. Five production Coin Developer Products (fixed price, Managed Pricing off; ids in docs/LAUNCH_DASHBOARD.md). First private deploy of all five places at runtime 78171da. Live: a fresh account went Router → The First Knock.
- **Ownership audit:** `tools/roblox/collect-asset-ids.mjs` + `audit-asset-ownership.luau`. 472/472 asset ids in the production build and manifests are RolaWorks (GetProductInfo, Studio).
- **Lanes merged:** C Custom (pushed, a82826b); D account level and retention (pushed, 5c319b2); B Ranked (schema renumbered: FirstOfDay v5, Ranked rating v6); A ten monsters. Gates on the merged tree: 1,346 specs, stylua, selene, typecheck, UI static checks, both Rojo builds, balance (the grinder-Coins flag existed before: 53,071 → 56,433).
- **Studio (launch-candidate-test.rbxlx, production-test project):** all ten monsters are `live` and 12 skin templates are mounted. Real ReadyUp picks plus the Ability input, measured on the server: Tangle Wrap 0.25 s / 8 s; Static Slam 0.47 s windup at walk 4.8, rings 7/3, 9 s; Crow Scatter 0.31 s windup, zone 14 studs out after 0.35 s, 2.5 s, 9 s; Stone Drop 0.25 s windup, rise ≈11.9, dive +0.67 s, land at 0.9 s, 8 s from landing; Sludge Slide no windup, 0.5 s, 24.1 studs, 0.3 s wobble at ×0.6, 5 puddles, 7 s. One client only: hits on others are not tested.
- **Studio (private-dev Hub session, Rojo-synced, nothing published):** the Custom panel opens and the stepper works; the Ranked tab shows UNRANKED, 0/5, the season and the lock checklist; Rewards shows Level/XP, the first-of-day rows, 3 daily and 3 weekly challenges with correct reset countdowns, and the daily CLAIM credited 50 Coins.
- **Live private-dev (Hub + Match published at a82826b):** Hub social → PLAY → Monster Select → READY → Keep → Top Keepers → "No haul" for an idle round → back to town, no auto-requeue.
- **Fixed:** the Roblox chat window intercepted the first click on the Hub corner seals on PC (Custom, Settings). Chat docks bottom-left on keyboard devices (`ChatLayoutController`); touch is unchanged.
- **Blocked by the permission system (owner approval needed):** (1) pushing commits that turn feature flags on (challenges, dailyRewards, playtimeRewards, firstOfDayBonus); every later commit is local only; (2) merging Lane E, which turns on Coin receipts. Nothing with these changes was published.
- **P3 logged:** player-facing copy still says "First Haunt" and "Spookside" (Ranked checklist); the Ranked badge art (cloud, `art/launch/ranked/v2`) describes Master/Nightmare/Spookside Legend, not the owner's Haunted/Crowned ladder.

## 2026-10-18 (night): owner approval, private deploys, live Custom and Ranked

- **Owner approved** pushing the flag-on retention build, deploying it to both private universes, and merging Lane E with Coin receipts ON in the private experiences. Pushed; Lane E merged (f131466). Production: all five places at fb80479 (schema v6). Live DEV log: "ProcessReceipt live (5 Coin packs)". No real-Robux purchase made.
- **Custom, live DEV (one account):** CREATE → reserved Match → lobby → START → Monster Select → Keep (4:00) → results → auto-return; Coins unchanged. Fixed live: lobby cursor locked by the shoulder camera (lobby is a Kit modal now), docked chat taking the CREATE click (books hide chat), results slip stuck on "Saving your rewards…" (Customs resolve at once).
- **Ranked, live DEV (one account, DEV-only `devRankedMinPlayers = 1` + `/spk test-ranked-ready`):** first QUEUE answered SERVICE_UNAVAILABLE. Root cause measured in Studio: MemoryStore `SetAsync` returns false when it CREATES a key (true when it overwrites); the adapter read false as failure. Fixed (a set succeeds when it does not error). Then: QUEUE → "In queue" → solo lobby → teleport → Monster Select → Keep → results "UNRANKED ±0, Not rated: fewer than 4 players" → Hub, placements still 0/5. Evidence: docs/testing/evidence/production/DEV_Ranked_Solo_Results_NotRated.jpg. Rated play (4+ players) is untested.
- **Shop:** monsters 5–10 had NO client purchase path (nothing sent `store.buyMonster`). The new MONSTERS shelf lists them live, but its BUY ticket does not respond (sent back). The player list swallowed the shop close seal (hidden while open). Level milestones paid 205 Coins live after the level jump (as designed).
- **Open:** after returning from Ranked via BACK TO SPOOKSIDE the Hub character rendered as a plain black humanoid (fresh join fine) — under investigation. Production First Knock smoke on fb80479: knock, dash, grab, toss work on a fresh profile.
- **Later (evening):** black rig after Ranked → BACK TO SPOOKSIDE fixed (a body spawned before its profile loaded never got its skin attributes on the client; it is now respawned once) and verified live once. Shop BUY: works in Studio at desktop and HD 1080 (monster confirm → 600 Coins → reveal; Robux test purchase granted 1,750); live automated clicks never reached it (root cause unconfirmed; one human click test needed). Lesson: publishing a Rojo-synced Team Create session ships the old scripts (drafts), so two diagnostics never went live; publish from the built file. Production redeployed at 8dd9013 (all five places), smoke passes.

## 2026-10-18 (late night): live monster BUY proven, chat over the Locker fixed

- **Dead live BUY, root cause:** a topmost layered window of the Claude desktop app (process `claude`, Chrome_WidgetWin_1, physical x 1100–1632, y 20–746) sat over the shop's right column; `WindowFromPoint` at the BUY seal returned it, and the relayed `[Shop] press` probe never saw those clicks. Not a game bug. With the Roblox window narrowed clear of it (1090 px wide), the first press opened the confirm card: Patchwork 600 → BUY → unlock reveal → OWNED, Coins 1,143 → 543 (live private DEV, Coins only).
- **Chat over the Locker after the shop:** Books' back path opened the Locker while the shop was still animating out, so the Locker saw chat already off and held nothing; the shop's late `Destroying` then turned chat on over the Locker. Two owners toggled one property. `UI/ChatShade` now counts holds and restores the window only on the last release, and only if it turned it off. Verified in Studio Play against the real ChatWindowConfiguration (shop hold → Locker hold → late shop release ×2 → still hidden → Locker release → shown; a foreign "off" is never turned on). The docked chat overlapping Locker buttons was the same re-show. Not yet re-checked by hand in the live client.
- **Deploy:** Hub published from the built files at 99977eb to private DEV and production. Closing a just-published Team Create session can hang on "Applying script changes" and keeps the place locked for publishing for a few minutes.

## 2026-10-18 (late night): final launch run, wave 1 (lead + four workers)

- **Merged and pushed** (through a262d17): inactive-input contract and Hub nav (ghost PLAY; LOCKER · SHOP · MASTERY · PROFILE tabs, PLAY mode card, Rewards seal); Monster Select V2 and the Locker book (all ten on one roster, 3D hero); Shop launch shelves, confirm modal, EQUIP NOW, Curtain Call R$149 (premium path specced); canonical rank ladder Bronze III … Spookside Legend (schema v7 rename), First Night, retention/anti-farm specs. Gates green: 1455 specs, typecheck, UI static checks, stylua, selene, Rojo, balance smoke.
- **Studio (production-test build):** ability hit probe for all ten (see dashboard); Monster Select V2 hover/select/READY verified, and a relayout crash that hid the roster fixed (e16553e). DEV-only `DevMatchType = "Ranked"` lets a Studio test place rate a local round.
- **Creator Hub:** production game icon uploaded (in moderation); thumbnail uploads did not take. Curtain Call Developer Products created (DEV 3719781743, production 3719782134); wiring them into ProductIds was refused by the permission system as a real-money change (reverted, needs the owner).
- **Blocked on the owner:** desktop control of Studio was declined, so no private deploy (Publish As), no 4-client Ranked test and no device emulation this run.
- **Later (same night):** owner approved desktop control of Studio and the Curtain Call products (wired, c8b753c). DEV deployed twice from built files (latest 139b03f). Studio Play on the published DEV Hub found and fixed: unpressable shop confirm (nested modal made inert), Locker roster below the fold, dead tabs beside books (nav layer), Locker hover moving focus, phone Monster Select roster/ability card pushed off screen (entrance tween vs late canvas), gamepad focus after switching input. Verified: ghost PLAY gone (timed probe), Hub Casual loop, Vampire BUY → EQUIP NOW → Locker, iPhone 17 Pro emulation of Hub/Locker/Shop/Select. **Rated Ranked with 4 Studio clients:** 1st +32, 4th −32, placements 1/5. Client UI now type-checked in CI (typecheck-client, f4c823b).
- **Production deployed (owner-approved):** all five production places published from the built files (2c7a8c6 code), still PRIVATE. Live smoke: start place → The Yard (persisted Level 1 / 150 Coins), new Hub nav, PLAY enrolls ("Waiting for players 1/2": the mode minimum is 2, so a solo player waits — owner decision), LEAVE QUEUE, SHOP tab opens with the production Coin packs. No Robux spent; no live Robux BUY pressed.
- **Solo practice rounds (owner decision, d7de6f9):** lone Casual players start after 20 s; uncontested rounds (fewer than 2 active finishers) are practice and grant nothing; Yard onboarding exception grants Account XP only, capped at Level 5 (milestone Coins deferred to the next rewarded settlement/claim). DEV deployed (all five) and a solo Yard round verified in Studio on the published DEV Beginner place: Practice round, +200 Account XP, 0 Coins, no Mastery/stats. Production does not have it yet.
- **Production republished (owner-approved) with solo rounds (d7de6f9);** live smoke: solo countdown, solo start, Monster Select V2, Keep, passive result "No haul", back to the Yard, Coins unchanged. P3 fixed in source: the solo ticket copy was clipped by the Leave chip (now "Starts solo in 0:17"; ships next deploy).
- **rich30005 to Level 5 in production (owner request):** existing tooling could not do it (`/spk test-level5` is own-profile and DEV-universe only). A TEMPORARY command (`/spkadmin setlevel rich30005 5`, 212ffe0) was published to the production Yard only. It was locked to the production universe and store, to speaker 1400765970, to target 241837650 and to Level 5, and it ran once from immaNickuh. Result, durable: Level 1 → 5 (XP 0, LifetimeXP 0 → 1650). The tutorial flag was set complete without its reward, because the Router sends an incomplete First Knock there before the Hub. Graduated stays false, so the Hub's welcome completes graduation. Coins 0 → 0; nothing else was touched. The command was removed and the Yard republished from a clean build (0678a2a, which also ships the shorter solo ticket copy); a scan of the live place found no trace of it. Evidence: docs/testing/evidence/production/PROD_rich30005_Level5_Command.jpg. Still to check: rich30005 rejoins → Hub → Custom (owner's account). Milestone Coins for L2–L5 and First Night come from the normal game catch-up on the next rewarded round or claim; the command did not grant them.
- **immaNickuh to Level 5 in production (owner request, for Custom testing):** the same guarded one-off, retargeted to 1400765970 (add and remove commits, after 4255e00), published to the production Yard only and run once by immaNickuh on their own profile. Result, durable: Level 1 → 5, XP 100 → 0, LifetimeXP 100 → 1650. The tutorial was already complete, so its flag was unchanged; Coins stayed at 150 and nothing else was touched. Rejoin: the Router sent them to the Hub with the welcome card ("First Haunt complete"). LET'S GO marked graduation done (flag and timestamp only). The HUD shows Level 5 and 150 Coins, PLAY opens the mode card (Casual; Ranked locked "Opens at Lv 10"; Custom), and Custom opens the Custom Game panel (join with a code, create). Nothing was created or claimed; the Rewards dot (Level milestones) is unclaimed. The command was removed and the Yard republished clean, and a scan of the live place finds no trace of it. Evidence: docs/testing/evidence/production/PROD_immaNickuh_Level5_Command.jpg, PROD_immaNickuh_Hub_Custom.jpg.

## 2026-10-19 (overnight): launch-candidate run (mobile P1s, music, audits)

- **Mobile movement P1 (live Custom report):** reproduced in Studio phone emulation. Kit modals set `GuiService.TouchControlsEnabled = false`; a server respawn while it was off (Match late-dress respawn under the Custom lobby, Hub/Yard lock respawn under Monster Select) left the DynamicThumbstick shown but dead (MoveDirection 0, its ThumbstickAction disabled, binding gone; not recoverable by toggling or respawning). Fix 6c7b33d hides only the TouchGui layer. Verified on DEV Hub (two Casual rounds) and the production Yard.
- **Phone starter pick P1 (found tonight):** the Yard's Choose-your-monster sheet's Confirm sat below the phone screen (entrance tween restored a stale pose). Fix dc5b37a (`Kit.layout` settles running entrances). Verified on the production Yard. A phone sweep of every Hub screen found only P2s.
- **Deploys:** DEV all five at 5a53dbc then 85ee28e; production all five at 5a53dbc then 2fcd988 (PRIVATE). Router name stays "SPOOKSIDE" (start place shares the experience name).
- **Music:** brief `docs/audio/MUSIC_DESIGN.md` (motif "The Curl"); 16 original masters rendered by `tools/music` (pure Node synthesis), measured and committed (LFS); MusicDirector + MusicState (one owner, crossfades, Normal→Hot keeps time, stings once per match); stings wired into silent hooks (graduation gate, unlock door, First Knock title, rank-up). Verified in Studio with the real masters through a Studio-only local path. **Upload under RolaWorks was refused by the permission system (real-world transaction category)**; music stays silent until the owner uploads (dashboard owner action 1).
- **Audits:** config/env ids clean (no P0/P1); persistence and receipts (8 new specs, commit-before-ack for reward claims, 797d570); vault/history (24 stale docs corrected, 100ab75); architecture review (no duplicate owners for chat, music, receipts, camera, input; P3 leftovers only); ten-monster ability probe re-run on the current build.
- **Smaller fixes:** client no longer writes `DevEnableMouseLock` (permission warning gone). `203785492` asset-type warnings are not from this repo.
- **Not possible tonight:** controller (no hardware; MCP pad codes arrive as keyboard), a physical phone, two-account Custom JOIN, four-account live Ranked, Robux test purchase, thumbnail and music uploads.
- **Later (02:00–02:30):** merged the Featured Shop daily rotation (6bd1dc1) and the use-your-ability quests (72bf409); every Motion entrance now yields to a re-layout (3fe5da5, covers The First Knock's "START WITH …?" card on phones); "First Haunt" player copy retired (4c1f481). Gates: 1504 specs, stylua, selene, typecheck, typecheck-client, UI static checks, Rojo build, balance report (1 flag). **Launch candidate `lc-2026-10-19` = 4c1f481** published to all five production and all five DEV places; final phone smoke on the published production Hub passes.
- **Later (02:10–02:45):** independent code review of tonight's changes (no P0/P1); hardening d49d281 (TouchGui restore only of what a menu hid, Motion.enter settle, claim analytics after save, results sting waits for the board, wardrobe tag reveal on change). Seven original ability one-shots synthesized by `tools/music/sfx.mjs` and wired silent with a Vampire fallback (9518bae, ffe5a63). Re-verified on the phone: respawn under Select then move (test place), and a production Hub Casual round. **Launch candidate `lc-2026-10-19.2` = 438af84**, published to all ten places (both universes, PRIVATE).

## 2026-10-19 (morning): final private launch-candidate continuation (uploads)

- **Audio uploaded (owner-authorized, no Robux):** the 16 music masters and 7 ability sounds imported under RolaWorks through Studio's Asset Manager; moderation masked the `SS_` names, so ids were matched by name length and loaded length. All 23 checked with GetProductInfo (Audio, group 446344096) and applied with `tools/audio/apply-uploads.mjs` (94f794d, map `assets/audio/audio_uploads_2026-10-19.json`).
- **Launch art uploaded:** 44 images (18 rank badges, 6 progression icons, 5 retention cards, 5 Coin-pack icons, cards and renders), all verified Image + RolaWorks + file name (map `art/launch/uploads_2026-10-19.json`), wired into `RankedView.BADGES`, `RetentionView.ART/CARDS` and `ShopArt` (292954f). Thumbnails were not uploaded: the Creator Hub file input did not accept a scripted file, so they stay an owner step.
- **Music preload bug (found by playing the uploads):** `ContentProvider:PreloadAsync` fetched bare id strings as images ("Asset type does not match requested type"). Fix d750d68 preloads Sound instances. Verified on the published production Hub: Music_Hub loaded and playing, no music warnings.
- **Deploy:** d750d68 published to all five production and all five DEV places (PRIVATE). **Launch candidate `lc-2026-10-19.3` = d750d68.**
- **Owner corrections recorded:** Custom create/join by code between two real accounts already passed (it found the mobile bug); the start place stays "SPOOKSIDE"; Ranked unlock and the 39-match pace stay.
- **Left as P2:** Werewolf/Witch/Ghost/Skeleton have no Select/Ready/Top Keepers/Mastery clips (needs Blender animation; idle fallback works). Controller: no hardware; a 5-minute pad checklist is in the owner checklist.

## 2026-10-19 (evening): launch-directive deploy (lc-2026-10-19.4)

- **Capture, 4 real clients (Studio Server & Clients + Add Clients mid-round, Last Train):** steal, fumble, interception credit, Candle, idle return, capture/rearm, tie -> overtime -> draw, Last Stand -> equaliser -> overtime win, team placement, next round all pass (`docs/testing/evidence/capture/STUDIO_MULTICLIENT_2026-10-19.md`).
- **Bug found by the run (fixed, a82a0e57):** join-in-progress bodies had no `team` attribute (friendly fire and the own-stand rule did not apply) and spawned on Keep points. Bodies now wear their team and `MapWorld` takes a per-actor spawn rule. The Capture Ending stamp now names the team instead of "Time!".
- **Capture stays off for players:** Last Train, its only map, is TEMP greybox until the kit is uploaded (DECISION_LOG).
- **Deploy:** a82a0e57 published from built files to all five DEV and all five production places (PRIVATE). Published copies reopened and checked; Studio Play on both published Hubs is clean. **Launch candidate `lc-2026-10-19.4` = a82a0e57.** Live Roblox Player smoke/rejoin not run (Player control declined).

## 2026-10-21 — connected private launch candidate (lead: Opus)

Branch `integration/full-production`. Deployed privately (all ten places, both universes Private): **`lc-2026-10-21.1` = `1dac7c10`**, then **`lc-2026-10-21.2` = `f80196ab`** (`docs/testing/evidence/deploy/DEPLOY_2026-10-21.md`). No Robux spent, no purchases.

- Custom: mode/map selection (Keep: Crooked Suburb, Last Train; Capture: Last Train only), all-or-nothing in-lobby changes (`Match/CustomRounds` builds the new map), persistent session (results PLAY AGAIN / CHANGE MODE / CHANGE MAP / BACK, results timeout back to the lobby, idle closeout), zero progression. Live on DEV with one account: three rounds on one code, map and mode changes, Capture round, Coins/Level unchanged.
- Profile: placements/rank/season peak/history (DEV Player: Unranked line seen).
- Shop: locked Night-Gold goals (Studio Play: Gargoyle goal, MASTERY seal opens the Mastery shrine), six Emote Wheel+ slots (spec), honest Wardrobe+ copy, WEAR toast for another monster's outfit.
- Analytics: preview kinds for pumpkin skins and VFX; earn/spend events carry the wallet.
- Proof specs: `MasteryProof` (110 rewards), `PassProof` (30 tiers), `CratePools` (pool sizes; Monster Trunk 2 per monster, closed by design).
- Open / owner: badges 6-8 need a Roblox sign-in in Creator Hub (free window open); Monster Trunk content is a product decision (~5 items per monster); a production Player smoke of either candidate was not run (Player control declined); two-account Custom, phone, controller, four-account Ranked/Capture.
- Lesson: the Publish As dialog reorders/relayouts between opens; read the selected experience and place before Overwrite (memory updated).

## 2026-10-21 (overnight) — prove, polish, finish the Monster Trunk (lead: Opus)

- **Production Roblox Player (owner-authorized control):** .3 walked end to end on a fresh production Hub (exact build pinned through the running BadgeIds); found and fixed the Shop close seal that stepped back instead of closing after a keyboard press, and the MASTERY seal overflow.
- **Monster Trunk (owner: ships at launch, content not rules):** 30 Monster Collection clips (social idle / READY / result pose per monster) authored in background Blender by two Sonnet workers from a lead brief (concept names per monster, distinct from Mastery and pass clips), reviewed on the sheets (Skeleton READY re-keyed), uploaded under RolaWorks through Studio Save to Roblox (ids read back from itemconfiguration; Werewolf names masked by the text filter), wired through `Catalog/CollectionArt` (static rule 25). Five pieces per monster; minimum, odds, snapshots and price unchanged. Crate reveal and shop stage play the real clip.
- **DEV Midnight Mail QA window:** `/spk test-pass*` (worker), private-dev only, in memory; verified in the real Player.
- **lc-2026-10-21.4 = b53d863a** published to all ten places (Private); DEV Player: three real Werewolf trunk opens, depleted state, rejoin persistence, the full pass state matrix; production Player: fresh Hub v35, trunk view, close fix.
- **Upload lesson:** Studio Save to Roblox dialogs change position between opens and the context menu sometimes fails to open after a programmatic selection; reset focus by clicking the viewport, confirm the menu on screen, and read the creator before every Save. The Claude desktop window swallows clicks on the right of the screen: resize the Roblox Player to ≤1090 px.
- **Open:** two/four-account checks (no extra accounts), physical phone and controller, a production trunk open (the production account has 210 Coins), live badge award, live purchase.

## 2026-10-21 (overnight, continued) — candidates .5 to .10 (lead: Opus)

- **Published privately (all ten places unless noted):** .5 copy and crate analytics, .6 controller back-step guard, .7 bundle place cards and showcase names, .8 automatic Mastery claims, .9 (DEV only), .10 shrine next reward and wardrobe plates. Every dialog and the universe API read Private; no Robux, no purchases (`docs/testing/evidence/deploy/DEPLOY_2026-10-21.md`).
- **P1 found and fixed: Mastery rewards were never granted.** No screen sent `store.claimMastery`, so lit candles never put rewards in the inventory (DEV: Witch at three candles had no title). The server now claims lit candles in settlement and before `store.catalog`; DEV Player: Ghost candles 1-9 claimed, equipped, READY / result pose / emote played, Select READY played live. An audit of every intent found no other live route without a client caller.
- **Verified live without spending:** real badge awards in both universes (awarded-dates API), analytics receipt in Creator Hub View Events, all four Game Pass benefits on production (Roblox gives a pass's creator that pass), every Shop shelf on production, the bundle card fix. Studio: all twenty Coin finish / premium templates render; all 25 presentation clips load and drive their rigs.
- **Regression caught before production:** .9's `TextBounds` plate fit read scaled pixels and shrank every wardrobe plate; .9 went to DEV only and .10 replaced it.
- **Lessons:** Studio can lose its graphics device under low memory (DXGI 887a0005); a stalled "Applying script changes" close can be ended safely after the publishes land (memory updated). `TextBounds` is in scaled pixels: size Ink plates in canvas units. Keyboard-only steering under computer use cannot play a Keep round, so podium pose and first-of-day bonus stay unseen live.
- **Open:** two/four-account checks, phone and controller hardware, a real purchase prompt, membership bonus proofs, the podium result pose and plaza social idle live, the overhead identity plate live; the candle-moment "Unlocked" line (`383e79f8`) ships with the next candidate.

## 2026-10-21 — run stopped by the owner

- .11 on production (all five) and DEV (four); the DEV Hub has `2c8f2026` (.12) from a publish that completed just before the stop; the rest of .12 was not published.
- Since the last entry: .11 (candle-moment Unlocked line, claim at monster purchase after a review with no critical/high findings), Next goal strip tap (`39ad707e`), ShopKit reserved attribute rename (`2c8f2026`), DEV daily-claim cycle and Mastery title catch-up seen live, stale docs corrected.
- Both universes Private; no Robux, no purchases; untracked `msgA.txt` and `user references (must look)/` left untouched.

## 2026-10-21 — final release-candidate pass

- Published .12 (`bf3e9a42`) to all ten places; the production Player smoke passed except the server start line, which still stripped `KitSource`. Dropped the attribute (`b0060152`), rebuilt, republished all ten as **.13**; a fresh production Hub log is clean.
- Production Player smoke PASS (routing, Hub, Profile, Shop, Rewards, Mastery, Custom create, leave/rejoin; Next goal opens Rewards). Battle Pass door hidden in production because no season runs.
- Both universes Private; no Robux, no purchases; dates and seasons untouched. Multiplayer/hardware items stay NOT VERIFIED / OWNER-ACCEPTED LAUNCH RISK.
- **Lesson:** renaming an attribute Roblox strips does not prove the cause; check the live log before calling a log fix done.

## 2026-10-22 — Season 1 live, Discord feedback, What's New

- Midnight Mail runs in production from 2026-10-21T23:40:00Z to 2026-12-01T16:00:00Z (1 Dec 10:00 CST); countdown from the server end time in the Pass Book, the Rewards door and What's New. First Night unchanged (waits for Public). 25 Days of Christmas recorded for the 1 Dec handoff, not built.
- Feedback posts straight to each universe's `SPOOKSIDEWEBHOOK`; one labelled test per universe delivered (DEV `SPK-FB-NWDMGE`, production `SPK-FB-AMN9WY`).
- What's New (versioned, Yard + Hub, Settings reopen) verified on the Hub; Yard, phone and controller are spec-only.
- Candidate `lc-2026-10-22.3` = `2f8861f1` on all ten places, both Private; no Robux, no purchases.
- **Lesson:** a header card sized by fixed rows clipped the new countdown only when the next-reward line was present (production, not the DEV account at tier 30); check new UI on an account in the common state.

## 2026-10-22 — final polish, Creator Hub audit, launch promo code

- `MIDNIGHTMAIL` (300 Coins, one per account, public launch → 1 Dec 10:00 CST) behind a server-only campaign list and a Rewards → Codes panel; DEV redeems once, production answers "Not active yet" (the owner's redemption not burned).
- Polish from the production Player: Codes door icon and empty row; crate odds clip; the Roblox chat took clicks under the shop's crate tabs and the centred Settings sheet, so `UI/ChatShade` now hides the window and the input bar under the shop, books, Settings, Feedback and Codes.
- Creator Hub audited in both universes, nothing changed; nine owner findings recorded (VR ticked, cross-server chat, Quick Words draft, thumbnails, genre lock, under-16 gate, questionnaire view, the Public control, `launchAt` at launch).
- Candidate `lc-2026-10-22.4` = `894b982b` on all ten places, both Private; production smoke PASS; no Robux, no purchases, Public not pressed.
- **Lesson:** hiding the chat window is not hiding chat: the input bar has its own configuration and fades in on hover. And a docked chat window overlaps centred sheets only in smaller windows, so test clicks on the left of any sheet in a small Player window.
