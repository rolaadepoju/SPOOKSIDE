# Presentation architecture

Cinematics, intros, outros, podium and results. Presentation is a core product pillar. Back to [[00_HOME]]. Existing locked presentation rules: [PROJECT_STATE.md](../../PROJECT_STATE.md) "Presentation quality", [rig-contract.md](../art/rig-contract.md) §17–18, [[RUNTIME_ARCHITECTURE]].

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**.

## 1. Principles (LOCKED)

- Presentation **never decides gameplay**. The server owns state and timing; presentation plays around authoritative events (the existing "gameplay never waits on markers" rule).
- Every sequence is **cancellable** and restores the gameplay camera and input cleanly.
- Sequences are data-referenced: a map's intro is a sequence id in its `MapDefinition`, not code inside the map.
- Mobile and console keep the composition and readability cues; quality tiers drop decoration, never meaning.
- Accessibility settings (Reduced Camera Motion, Camera Shake, Reduced Flash) are honored by every sequence.

## 2. Components (names TUNABLE)

| Component | Side | Role |
|---|---|---|
| `PresentationService` | server | Publishes the match phase, phase deadlines and the frozen `MatchResult` to clients. Decides **when**; never animates. |
| `PresentationController` | client | Runs the sequence for the current phase; owns cancellation and camera/input restore. |
| `CinematicCameraController` | client | Authored camera paths (CFrame keys, FOV, impulse, framing). Respects Reduced Camera Motion. |
| `LoadingTransitionController` | client | Loading cover in and out (fresh match, join-in-progress, teleports). |
| `MapIntroController` | client | Per-map intro sequence. |
| `MapOutroController` | client | Per-map end-of-match event. |
| `TitleCardController` | client | Map sign, mode and objective lines, countdown (`Presentation/Cinematic/MapTitle`). |
| `TopThreeController` | client | Podium presentation. Implemented as `Presentation/Cinematic/Top3StagePresenter` (§5b). |
| `ResultsPresentationController` | client | Scoreboard, reward breakdown, level up, mastery, RP and promotion/demotion. |
| `TutorialSequenceController` | client | Beginner beats. |

## 3. Match intro (LOCKED flow)

```
Loading → environment reveal/build → map name → mode → objective
       → player/spawn presentation → countdown → GO
```

- Each map has a **unique** premium intro: the environment assembles, buildings reveal, lights switch on, signs descend, landmarks animate, moon reveal, camera lands near the players. Not a generic pan.
- Every client plays the intro from the same server phase deadline, so countdown and GO line up.
- **Mid-game join:** no cinematic. Short personal transition only, optional "MATCH IN PROGRESS" overlay.

## 4. Match outro (LOCKED flow)

```
Ending (frozen) → unique map end event → Top 3 → full scoreboard → rewards → Closed
```

Map end events: blackout, bell tower, moon reaction, pumpkin burst, environment transformation, authored end camera.

## 5. Top 3 (LOCKED content)

- Shows monster, skin, title, banner, victory pose, cosmetic effects, score and notable stats.
- 1st is strongest; 2nd and 3rd are still meaningful.
- Never 16 separate hero animations. Then the full scoreboard (up to 16 rows).

## 5b. Top 3 stage (implemented 2026-10-15, not verified in Studio)

The Podium phase builds a 3D stage on each client that watches the round: `Presentation/Cinematic/Top3StagePresenter`, started from `MapPresentation.onHandoff` and cleared by `onHandoffEnd`. The Top 3 screen calls the same idempotent `ensure()`, so the build order doesn't matter.

- **Pure rules** live in `Shared/UX/Top3StageView` (headless specs in `tests/Top3Stage.spec.luau`):
  - The cast comes from the server's frozen `Results.top`. The plinth is the server's placement, and the shared rank drives the winner light, reveal beat and printed rank.
  - Empty plinths are left empty for fewer than three players. Contested entries stand nowhere.
  - The module also holds the kit contract and the camera framing.
- **Art** is the Blender stage `ReplicatedStorage.Top3Kit.Top3Stage` ([top3-stage](../art/top3/top3-stage.md)), imported under RolaWorks on 2026-10-15 (`assets/top3/Top3Kit.rbxmx`) but not yet seen in a Podium phase. Without the kit the presenter builds a TEMP stand-in with the same names, marked `TempArt`.
- **Figures** are skin-template clones, anchored on `Place1`–`Place3`. They play the profile's `victory` clip if it exists, else `idle`. No victory clips exist yet, so this is CUSTOM_RESULT_ANIMATION_REQUIRED.
- **The UI** (`UI/Screens/Match/Postmatch.top3`) prints the ribbons and ranks on each plinth's medallion, projected through the cinematic camera. It falls back to its 2D TEMP plinths when no stage could be built.
- **Accessibility:** Reduced Motion cuts the rise and glide and holds the pose. Reduced Flash drops the winner-light flare.
- **Authority:** nothing here decides placement or rewards.

## 6. Rewards presentation (LOCKED order, TUNABLE pacing)

XP → Coins → placement/objective bonuses → Monster Mastery → Battle Pass XP → Challenges → Personal Best → Level Up → Unlocks. Ranked adds RP breakdown ([[RANKED_SYSTEM]] §5), rank progress and promotion/demotion.

Rewards are **already committed** on the server when shown. Skipping the presentation never loses anything.

## 6b. Cue contract (implemented)

`src/shared/Match/MatchLifecycle.luau` publishes one cue per phase entry: `LoadoutSelect`, `LoadingTransition`, `MapIntro`, `Countdown`, `MatchStart`, `MatchEnding`, `MapOutro`, `TopThree`, `Scoreboard`, `Rewards`, `ReturnOrRequeue`. Mid-match Casual joiners get `JoinTransition` and `JoinInProgressOverlay` instead (never `MapIntro`). No cue is acknowledged: a client that fails to present cannot hold the match.

## 7. Sync model (LOCKED)

- Server sends `{ phase, phaseEndsAt (server time), result? }` once per transition.
- Clients compute local offsets from `workspace:GetServerTimeNow()`.
- A client that loads late jumps into the current phase at the right offset.

## 8. Impact language in presentation (LOCKED)

Ink Snap: dark plum separation, directional impact graphics, restrained FOV punch, no repeated white flashes, no strobing above 3 Hz.

## 9. Existing pieces to reuse

- Migrated 2026-10-13 into the production client (§10): the spike's `Presentation.luau` is `Presentation/Effects`, and the `*Anim` controllers are `Presentation/Monsters/*` on `Presentation/MonsterAnimBase`.

## 9b. Map intro, countdown and outro (implemented 2026-10-13)

Sequences are data (`Shared/Maps/MapSequences`: camera, lanterns, objective, title, fade, sound beats against the map's camera markers), registered in `UX/SequenceRegistry` with a hard cap, and played by `src/client/Presentation/Cinematic/`: `SequencePlayer` (capped, cancellable, restores lanterns, lights, overlays and camera on finish, cancel or error), `CinematicCamera` (cuts instead of glides under Reduced Camera Motion), `MapTitle` (the map-intro title language: the map's drawn paper sign from `Shared/UX/Lettering` hung in the upper band, mode and objective ink lines, inked 3-2-1-GO numerals, the full-screen fade; decisions in `Shared/UX/MapTitleView`; the generic TEMP cards are gone), `MapPresentation` (Intro → authored intro joined part-way by late clients; Countdown → 3-2-1 against the server deadline; Live → GO; Outro → authored outro held until Podium; Podium → `onHandoff` builds the Top 3 stage, leaving Podium → `onHandoffEnd` clears it (§5b)), `Ambient` (sign sway, lantern flicker, an occasional window gutter on `WindowFlicker` houses; tag-tracked, culled, capped). Crooked Suburb intro (5.6 s of the 8 s Intro): moon and tower over the woods → lanterns ignite outside-in → down a lantern alley → bell tower → the shrine's pumpkin light → map sign, mode and objective lines → pull-back to the players. Outro (4.2 s of 5 s): shrine flare, bell toll, lanterns gutter out inside-out (each lamp's own SurfaceAppearance glow dims with its light), camera climbs to the tower and the moon, fade, hold. Audio cues are empty slots until sounds are approved. `PhaseEndsAt` is published in server wall time (`workspace:GetServerTimeNow()`). Verified in Studio (single client).

## 10. Production client presentation (implemented 2026-10-13)

`src/client/Presentation/`, started by `src/client/Controllers/PresentationController`:

| Module | Owns |
|---|---|
| `MonsterPresentation` | Actor tracking (gameplay actor tag added/removed; the replicated `mon`/`skn` values are read per tracked actor each frame), resolution, one owner per actor, skin build/release, the per-frame step (PreRender), `stop()` and live counters |
| `PresentationRegistry` (pure) | Catalog key → controller (MonsterCatalog `presentation.animationSet`; greybox sim keys too), SkinCatalog skin → template (a skin of another monster or an unknown skin falls back to the monster's default), the `generic` fallback with a one-time diagnostic |
| `ActorBook` (pure) | One owner entry per actor; an actor that changes monster or skin, respawns or leaves is released before it is reassigned |
| `MonsterAnimBase` | The shared lifecycle (Animator attach, clip loading once per actor, markers, ragdoll fade and recovery, speed-matched locomotion read against the facing through `Stride`, carry layer, carrier beacon/tether) and `release` (tracks destroyed, marker connections disconnected, carrier and profile looks cleared) |
| `Stride` (pure) | Over the shoulder the body faces the camera: a backward run plays the run clip reversed (a backpedal, never a moonwalk) and strafes/diagonals turn the skin's hips toward the movement (limited, eased, off while a signature owns the legs) |
| `Monsters/Werewolf`, `Witch`, `Ghost`, `Skeleton`, `Generic` | Profiles: clip ids (the only production copy), priorities, run reference, signature hooks. Attack timings come from the AttackCatalog tunables of the actor's equipped attack; body meshes from MonsterCatalog `presentation.skinBody` |
| `Effects` | Carrier beacon/tether, Ink Snap, Hex Gust telegraph and ribbons, camera punch (`CameraConfig.MAX_FOV_PUNCH`, scaled by CameraShake, off under ReducedCameraMotion; grade and light pulse off under ReducedFlash; overlapping punches return to the resting FOV) |
| `SkinRig` | The imported-skin driver (clone the template, sanitize, drive contract bones from the gameplay joints, presentation mode while clips own the pose, the `Stride` hip yaw on the skin's root bone in presentation mode only) |
| `BodyVisibility` | Hides the gameplay body locally (LocalTransparencyModifier) while a skin presents it, re-asserted by property signal, restored on release |
| `PresentationSettings` (pure) | The local copy of `Shared/Input/ControlSettings` the effects read (not a second settings system) |

Rules:

- Presentation never decides hits, possession, drops, scores, results or progression. Signature presentation starts from authoritative replicated attributes (`pwStart`, `gsAt`/`gsFired`, `phEnd`, `collEnd`, `hBy`/`hitImmEnd`, pumpkin `holder`), and gameplay never waits on a track or marker.
- **Pose ownership in a knockdown (verified in Studio 2026-10-17, all ten skins):** while the replicated `ragEnd` is above 0, `MonsterAnimBase` stops every clip (0.08 s fade) and `SkinRig` drives the contract bones from the gameplay physics limbs (AnimationConstraint joints off; the body hangs arms-down), so the Animator reports zero weight for about 0.63 s (39-41 frames at 60 fps, a 0.75 s ragdoll) by design. The skin is never left at its rest or T pose: the arm bones sit near 20 degrees from the torso's down axis while the body is airborne (Scarecrow 36-48, its own neutral) and only flop once the limbs land; the Gargoyle's secondary wing bones sit within 0.2 studs of their idle position. A recorder that flags zero Animator weight must skip frames where `ragEnd > 0`. Do not keep a clip playing over the ragdoll: it stacks on the physics pose, and idle differs from rest by 56 degrees on the Gargoyle's lower leg (the only skin measured), so it would need the bone `Transform` compensated, sparing the Skeleton's Rattle overlay (`keepDuringRagdoll`). The one visible seam is the stand-up: `Ragdoll.stop` puts the body upright in one step, so the skin goes from lying to standing in about two frames with no get-up ease. Evidence: `docs/testing/evidence/KnockdownPose_*.jpg`; session notes in the journal.
- **Server Authority (verified in Studio):** the client's own character receives attribute values without firing `AttributeChanged`, so presentation reads attributes instead of waiting for change signals.
- **StreamingEnabled:** an actor's parts can arrive after its tag, and distant bodies stream out; missing skins are rebuilt every 10 frames.
- **Assets:** the approved Blender-authored skins are Rojo model files in `assets/skins/` (ReplicatedStorage.MonsterSkins), extracted unchanged from the character harness place by `tools/roblox/extract-skin-templates.mjs` (existing RolaWorks asset ids; nothing uploaded). Code never builds visible monster geometry.
- **16 actors:** no per-frame Workspace scans; tag events, two attribute reads per actor, a cached pumpkin lookup, one Animation object per clip per controller, bounded marker logs, reused per-frame tables.
- The character spike (`spikes/character/`) is now a harness over these modules (mounted at `ReplicatedStorage.Presentation`); only its skin-variant experiments and probes remain spike-only.

## 10b. Objective pumpkin presentation (implemented 2026-10-14)

One visual system for the Keep the Pumpkin objective in every place that runs Keep (Hub Casual, dedicated Match servers, The First Knock). Canonical: [hero-pumpkin](../art/objective/hero-pumpkin.md).

| Piece | Side | Owns |
|---|---|---|
| Gameplay body (`src/server/Objective/PumpkinSpawner`) | server | The standardized 2.5-stud ball: position, collision, queries, pickup, throws, scoring, Lit Fuse state. **No visual is welded or attached.** Its own orange look is a TEMP placeholder (`TempArt`). |
| `Shared/Pumpkin/PumpkinVisual` (pure) | shared | The contract: art source and finality (`chooseSource`, `isFinal`), the Lit Fuse looks, burst and respawn motion, the visual-only pose |
| `Presentation/Objective/PumpkinPresenter` | client | The only client code that builds the pumpkin's look or its Fuse light; started by `Controllers/PumpkinController` (which replaced `FuseController`). The First Knock reveals it through `PumpkinPresenter.reveal()`. It also owns the through-walls locator (one AlwaysOnTop outline per pumpkin, shown while Live to players in the round and never to the carrier: `PumpkinVisual.locatorVisible`) |

- The visual follows the body with anchored parts that have collision, query and touch off, so it can never change gameplay. The ball is hidden only locally while a real model stands in for it.
- It reads only the body's replicated state (`holder`, `fuse`, `burstAt`, `resetAt`) and compares the cues every frame: Studio showed that the predicted objective's attribute signals don't fire on the client.
- CI enforces one presenter and no server visual (`tools/tests/ui-static-checks.mjs` rule 10).
- The v2 Blender hero model is **uploaded under RolaWorks** (template `assets/objective/ObjectiveArt.rbxmx`) and shown in The First Knock and normal Keep; the TEMP orange ball is retired.
