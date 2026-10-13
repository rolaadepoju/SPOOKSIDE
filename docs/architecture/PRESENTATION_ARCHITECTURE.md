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
| `TitleCardController` | client | Map name, mode, objective cards. |
| `TopThreeController` | client | Podium presentation. |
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

- `spikes/character/shared/Presentation.luau`: carrier beacon and curl tether, telegraphs, camera punch, release ribbons. It is the seed of the production presentation helpers.
- The per-monster `*Anim` controllers: their shared lifecycle moves into a common base ([[MONSTER_AND_ATTACK_EXPANSION]] §7).
