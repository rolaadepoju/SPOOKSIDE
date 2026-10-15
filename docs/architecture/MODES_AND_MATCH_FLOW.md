# Modes and match flow

The shared mode framework, each mode's rules, the match lifecycle and the map contract. Back to [[00_HOME]]. Product summary: [[PRODUCT_BLUEPRINT]] §7.

Tags: **LOCKED** / **TUNABLE** / **FUTURE** / **UNRESOLVED**.

## 1. Mode framework (LOCKED shape)

```
MatchService (lifecycle, roster, results)
 └ ModeService (registry of mode definitions)
     ├ KeepThePumpkin
     ├ CaptureThePumpkin
     ├ PumpkinHoard
     └ future modes
Shared mechanics used by every mode:
  movement · Dash · monsters · attacks · Grab/Throw · pumpkin objects · hit tiers · ragdoll
  · OOB/reposition · scoring primitives · objectives · results · Server Authority
```

- A mode is a **definition plus rules module**: it declares team layout, objectives, scoring rule, win condition and tunables. It never reimplements movement, hits, ragdoll, carry or throw.
- Mechanics are separate from tunables. Every number lives in a mode config table (`src/shared/Modes/*`), not in the rules code.
- Modes register in a catalog keyed by `ModeId`. Feature flags can disable a mode without code changes.

## 2. Match lifecycle (LOCKED states)

```
Waiting → Loadout → Locked → Loading → Intro → Countdown → Live → Ending → Outro
        → Podium → Scoreboard → Rewards → Closed
```

| State | Notes |
|---|---|
| `Waiting` | Casual/Custom: players gather. Ranked: expected roster loads (load timeout TUNABLE). |
| `Loadout` | Monster + Attack + cosmetics. Timer TUNABLE. |
| `Locked` | Server freezes each loadout (last valid or safe default). |
| `Loading` / `Intro` / `Countdown` | Map intro presentation ([[PRESENTATION_ARCHITECTURE]]). Gameplay input disabled. |
| `Live` | Mode rules run. Join-in-progress allowed only here and only if the join policy allows. |
| `Ending` | Win condition met or timer expired. Gameplay frozen; the result is computed **once** on the server. |
| `Outro` → `Podium` → `Scoreboard` → `Rewards` | Presentation of the frozen result. Rewards are already committed. |
| `Closed` | Ranked: PLAY AGAIN / RETURN TO HUB. Casual: back to Current Game or Hub. |

- Code: `src/shared/Match/MatchLifecycle.luau` (pure, server-time driven; specs in `tests/Lifecycle.spec.luau`). Phases advance on server time alone; presentation cues are published but never awaited, and the result is frozen and settled on entering `Ending`, before any outro or reward screen.
- **LOCKED:** state transitions happen only on the server. Clients receive the state and a server timestamp for the phase deadline.
- **LOCKED:** the match result is a frozen `MatchResult` value ([[PLAYER_DATA_AND_PROGRESSION]] §8). Presentation, rewards, stats and RP all read the same frozen value.

## 3. Keep the Pumpkin (flagship)

Up to 16-player FFA. Source of the proven mechanics: `greybox/shared/Sim.luau` and [monster-abilities.md](../greybox/monster-abilities.md).

**LOCKED rules (proven in the greybox):**

- One shared pumpkin. Contextual Grab/Throw; never picked up by touch.
- Score accrues while carrying.
- Heavy hits cause a drop (after a short pickup-protection window); light hits never do.
- Quick throw is light; a charged throw is heavy.
- No health, no elimination.
- The carrier keeps normal movement and can use their attack (with per-attack carrier variants).
- Out of bounds is a short reposition penalty.
- **Lit Fuse:** heat rises while held; at max the pumpkin bursts away and launches the carrier; earned score stays; the same player re-grabbing quickly restores their saved heat; a different player starts fresh. Strong visual/audio feedback, no numeric heat UI.
- Contested grabs: closest wins; exact ties are a deterministic seeded coin flip.

**Win condition (LOCKED, owner decision 2026-10-14): timer-based.** Hold the pumpkin to earn points. When time runs out, the player with the highest score wins. There is **no score cap**: no score ends the round (the old `SCORE_TARGET = 45` was removed from `src/shared/Modes/KeepThePumpkin.luau`). A round ends only when the configured timer expires (240 s Live), when `/spk short` ends a private-dev test round, or for administrative/shutdown reasons. Results rank by final score at the timer; equal final scores share a rank ("=1"). The server's deterministic tie order (finishers, score, possession, forced drops, lower userId; `MatchResult.place`) is settlement and Ranked ordering only, not a gameplay victory rule. `MatchLifecycle` keeps a generic `scoreTarget` completion for possible future modes; Keep never uses it.

**TUNABLE (old 6–8 player values are starting points only):** match timer, fuse time, fuse persistence, burst launch, throw speeds and charge, pickup protection, re-grab lockout, carrier knockback multiplier, OOB penalty, loose-pumpkin respawn time.

**UNRESOLVED at 16 players:** whether one pumpkin is enough (the mode stays "one shared pumpkin" until testing says otherwise). (Whether a score target scales with player count is moot: Keep has no score target since 2026-10-14.)

## 4. Capture the Pumpkin (FUTURE)

8v8.

- **LOCKED direction:** two opposing bases, each with a home pumpkin. Steal the enemy pumpkin and carry it to your objective. Offense, defense, escort, interception, returns, large team fights.
- **TUNABLE / UNRESOLVED:** whether your own pumpkin must be home to score (likely yes), return rules (touch-to-return vs carry-back), round length, captures to win.
- Soft monster roles emerge naturally. No forced composition.
- Reuses: carry, throw, drop, hit tiers, OOB, pumpkin object (with a team tint), Lit Fuse (UNRESOLVED whether it applies).
- **Detailed specification (2026-10-13, BASELINE CANDIDATE, not locked):** [[CAPTURE_DESIGN]] (index: [[TEAM_MODES]]).

## 5. Pumpkin Hoard (FUTURE)

16 players. Working format: 4 teams of 4 (UNRESOLVED).

- Multiple pumpkins spawn. Collect, bank at your team's hoard, steal from other hoards, defend, raid.
- Must feel different from Keep (single possession) and Capture (two flags): the decision is *bank now or carry more*, and raids on banked stock.
- Reuses the pumpkin object with N instances; the carry system already supports one carried pumpkin per actor.
- **Detailed specification (2026-10-13, BASELINE CANDIDATE, not locked):** [[HOARD_DESIGN]] (index: [[TEAM_MODES]]).

## 6. Teams (LOCKED shape)

A mode declares `teamCount` and `teamSize` (FFA = `teamCount` 0). Team assignment is server-side; parties stay together where the mode allows. Team indicators must be readable without color alone ([[CROSS_PLATFORM_REQUIREMENTS]] §6).

## 7. Spawning (LOCKED rules)

Code: `src/shared/Spawning/SpawnResolver.luau` (pure: `assign` for match start, `pickSafe` for joiners and respawns, `coverage` for layout checks; specs in `tests/Spawn.spec.luau`), `SpawnMarkers.luau` (reads markers), `src/shared/Gameplay/MapWorld.luau` (builds the simulation World from a map).

- Spawn points are map data: BaseParts or Attachments tagged `SpawnPoint` under `workspace.Map`, with `SpawnGroup` (`ffa`, `teamA`, `teamB`, `any`) and optional `SpawnModes` (comma-separated mode ids). Each map authors at least 16 FFA points and 8 per team group.
- Up to 16 unique assignments; spread placement for small lobbies; deterministic regardless of join order. With too few points, points are reused with a ring offset (never stacked); with none, a ring around the map centre.
- The server picks a spawn that is away from the pumpkin and from nearby attackers (proven rule from the greybox OOB criteria), and outside current fights.
- Join-in-progress uses the same safe-spawn picker plus brief spawn protection (TUNABLE).

## 8. Map contract (LOCKED shape, FUTURE content)

A map is authored geometry plus a `MapDefinition` data entry:

| Field | Meaning |
|---|---|
| `id`, `displayName` | Stable id and display text |
| `supportedModes` | Mode ids plus the area/configuration each uses |
| `maxPlayers` | Always designed for 16 |
| `spawns` | Tagged spawn sets per mode/team |
| `objectives` | Pumpkin home(s), bases, hoards per mode |
| `bounds` | Kill height: `FloorY` and `OutOfBoundsDepth` attributes on `workspace.Map` |
| `presentation` | Intro and outro sequence ids ([[PRESENTATION_ARCHITECTURE]]) |
| `lightingProfile` | Per-map lighting preset |
| `featureFlag` | Optional flag to disable the map |

16-player layout rules (LOCKED): center conflict, loops, alternate routes, side paths, verticality, landmarks, escape routes, spawn-protection geometry, sightline breaks, group-fight space. No giant empty fields.

First environment: **The Crooked Suburb at the Edge of the Woods**, exposing different areas per mode.

**Implemented (2026-10-13), blockout stage.** Identity stays in `Catalog/MapCatalog` (now with `stage`, `content`, `presentation` sequence ids and `lightingProfile`); runtime content lives in `Shared/Maps/<content>/` (`Layout`, `Environment`, `Presentation`, `Audio`, generated `Kit`), found through the catalog entry by `Maps/MapContent` (no second registry). `Maps/MapLayout` holds the layout shape and the 16-player rules (16 FFA spawns ≥ 18 apart and ≥ 45 from the objective, each hidden from it behind solid geometry; lanes ≥ 10 wide; ≥ 3 route loops; ≤ 32 lanterns; required camera markers); `Server/Maps/MapMarkers` checks a built map's markers with the same rules at load, and `Server/Maps/MapEnvironment` applies the lighting profile. Marker conventions: `SpawnPoint` (SpawnGroup, District, Wing, SpawnModes), `PumpkinHome`, `CameraMarker` (MarkerId, Fov), `MapLantern` (IgniteOrder), `ObjectiveLight`.

Crooked Suburb layout: Lantern Plaza with the Pumpkin Shrine at the centre, a 16-wide ring street, the Bell Tower terrace (N, +5, two ramps), the Leaning Row with two 16-wide lantern alleys (W), the Graveyard Edge with gates, gravestone cover and a crypt (E), the Pumpkin Patch with hedges and a hay mound (S), corner houses, a woods boundary. Six loops (plaza ring, back lanes, Leaning Row, tower terrace, graveyard, pumpkin patch). Spawns: four per compass district on the back lanes (future Hoard 4×4), eight per west/east wing (future Capture), all hidden from the shrine. Blockout built by `dev/crooked-suburb/` (`crooked-suburb.project.json`); kit in [crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md). **Art pass 2 (2026-10-13):** stage `artImport`; the map is assembled from the RolaWorks-imported Blender kit (pass 1 + pass 2) on invisible layout colliders, with visual set dressing, ground art and the woods in `Shared/Maps/CrookedSuburb/Dressing` (validated against lanes, spawns and the shrine). Pass-2 house colliders come from Blender through `Kit.luau`. Assembly is still the DEV builder; a production map loader is a later step.

## 9. Beginner experience (LOCKED rules)

- Levels 1–4 play in the Beginner place: a "First Haunt" neighborhood, a real SPOOKSIDE space.
- It teaches movement, Dash, Grab/Throw, attacks, pumpkin mechanics, monsters and progression through play, not text walls.
- Beginner matches are official Casual matches for rewards (XP, Coins, Mastery) with beginner-friendly tuning and bots/fill rules (UNRESOLVED).
- Level 5 graduation runs after the match ends ([[PLACE_AND_MATCH_ARCHITECTURE]] §2).
