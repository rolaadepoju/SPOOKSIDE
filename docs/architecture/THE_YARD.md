# THE YARD (the Beginner place)

**Status (2026-10-15): built in code, not yet played in Studio.** The Beginner place (levels 1–4) is THE YARD: a compact, crooked monster training yard just inside town, built at runtime beside the Beginner Keep arena (the real Crooked Suburb match map). Beginners play real Keep the Pumpkin rounds in the arena, meet in the Yard between rounds, unlock their roster at the Monster Hall doors, and graduate through the Graduation Gate at Level 5. Back to [[00_HOME]]. Platform rules: [[HUB_AND_BEGINNER]].

It replaces the DEV GREYBOX YARD (`dev/production-test/server/DevTestMap.server.luau`), which now serves only `production-test.project.json`.

## 1. Layout (studs, floor y = 0, north = −Z)

The arena is Crooked Suburb built by `Maps/MapLoader` at the **origin, unmoved** (its walls at ±114, its Old Gate to the Woods at z 106). The Yard sits directly south, 16 studs clear of the arena's south wall. Data: `src/shared/Maps/Yard/Layout.luau` (spec-checked).

| Piece | Where |
|---|---|
| Yard bounds (invisible walls) | x −64…64, z 130…246 |
| Keep Gate (north edge, toward the arena) | (0, 130), 12 wide; kit iron arch + TEMP leaves; a dirt path runs on to the Old Gate at (0, 106) |
| Bell yard (centre) | the kit bell tower `CS_BellTower2` at (0, 186), footprint 16; ring paving; plaza radius 24 |
| Spawns | 16 on a ring of radius 16 around the bell |
| Monster Hall (west) | x −64…−40; doors at x −63.2, z 159 / 177 / 195 / 213 (Werewolf, Witch, Ghost, Skeleton), facing +X; display monsters at x −55; a kit house behind each door |
| Practice Corner (east) | x 40…64, z 150…222: scarecrows, hay, toy wagon, rocking horse, notice board, benches, string lights |
| Candle path | x −6…6, z 210…246; 12 candles at x ±5 |
| Graduation Gate (far edge) | (0, 246), 10 wide; a walled alcove to z 254 behind it (the threshold) |
| Lamp posts | 14 warm pools along the paths and districts |
| Moon fill | 4 cool high lights at y 38 over the yard |

Arena dressing whose pivot falls in x −84…84, z 116…320 (the woods backdrop rings) is cleared at build time.

## 2. Rounds and bodies

`GameplaySystem` starts `Beginner/YardService` on a **Beginner** role server (or an unconfigured Studio session with the workspace attribute `DevYard = true`). It builds the Yard, builds the arena, and mounts the one shared match runtime over the arena (`MatchRuntime.mount`, the local host: everyone present plays, rounds repeat through `MatchCycle`). The match contracts are unchanged.

- `Layout.zoneFor(phase)`: **Yard** in Waiting, Loadout and Closed; **arena** from Locked to Rewards. The service wraps the simulation's `spawnFor`/`respawnFor` (`MatchRuntime.mount`'s new optional `adjust`), so spawns and out-of-bounds respawns follow it.
- At Loading the match service places everyone on the arena's starts, as always. At Closed the service sends the pumpkin home and brings every body back into the Yard.
- The Keep Gate shows open (client) in Locked, Loading and Closed. Its collider never opens: the round's move is the runtime's.
- Round minimum: the canonical mode minimum (2), the private dev universe's declared test value (1) through `MatchMapRules`, or 1 in an unconfigured Studio session.

## 3. Monster Hall doors (per player)

Each client derives **its own** doors from **its own** published roster (`PlayerGui.SpkData.Roster`, through `Platform/RosterClient`) with `Shared/Maps/Yard/DoorState`:

| State | When | Look (`DoorState.look`) |
|---|---|---|
| LOCKED | not owned, not on offer | iron lock bar across the doorway, dark window, cold, leaf shut; plaque "LEVEL n" |
| OWNED | owned | warm lit window and lamp, leaf shut; "YOURS" |
| UNLOCK AVAILABLE | on offer in the open choice | candle-wake pulse, leaf ajar 22°, warm interior; "CHOOSE ME" (or "AFTER THIS ROUND" while the player's round is in play) |
| SELECTED | the equipped monster | leaf open 96° on a warm interior, bright lamp; "PLAYING AS" |

**The roster choice is wired directly:** a door on offer whose choice is available shows a client-made `ProximityPrompt` "CHOOSE" (keyboard E and gamepad X, the Grab keys; tap; click). Triggering it calls `RosterClient.choose(monsterId)` (the server's `roster.choose`). The door changes only when the republished roster says so. A refusal shows "NOT NOW" on the plaque.

The four launch monsters stand at their doors as **display bodies** (`CharacterService.spawnDisplay`: the gameplay template as a social body, anchored, never an actor, never hit or scored).

## 4. Art contract (`ServerStorage.YardKit`)

Authored by `tools/blender/yard/build_yard_doors.py`. Until the Folder exists (it is not mapped in any project yet), TEMP parts with the same names, structure and attachments stand in, each with a `TempArt` attribute; swapping in the art needs no code change.

| Model | Required | Notes |
|---|---|---|
| `YARD_Door_Werewolf`, `_Witch`, `_Ghost`, `_Skeleton` | parts `Frame`, `Leaf`; Attachment `Hinge` on the Leaf at the hinge edge | WorldPivot at the doorway's ground centre, front −Z. Opening 4.6 × 7. The leaf swings about the Hinge's position in the pivot's rotation, inward (+Z). |
| `YARD_GradGate` | parts `Frame`, `LeafL`, `LeafR`; Attachments `HingeL`, `HingeR` | Same pivot rule; the leaves swing out of the Yard (+Z). |

The Blender export (`assets/yard/doors.json`) names its meshes `YARD_Door_<Monster>_Frame` / `_Leaf` and `YARD_GradGate_Frame` / `_LeafL` / `_LeafR`: the Studio import renames them to `Frame`, `Leaf`, `LeafL`, `LeafR` inside each model and adds the hinge Attachments at the manifest's `hingeFromPivot` (doors: (2.3, 0, −0.15); gate: `HingeL` (5, 0, −0.1), `HingeR` (−5, 0, −0.1)). The TEMP stand-ins hinge on the same sides.

A model missing a required part or attachment is refused with a warning and the TEMP stand-in is used. Code-made state dressing is added to every door unless the art carries it: `LockBar`, `Interior` (TEMP), and lights `Lamp/Glow` and `InteriorLamp/InteriorGlow` on the Frame. Plaques (`TEMP_Plaque`), path candles (`TEMP_Candle_*`), display steps and the Keep Gate leaves are TEMP. Every client-animated piece is a Persistent model.

Audio hooks (no SoundIds assigned): `SoundService.YardAudio.Yard_Bell`, `Yard_DoorWake`, `Yard_DoorOpen`, `Yard_Choose`, `Yard_GateOpen`.

## 5. Graduation

Level 5 finishes Beginner, never mid-round. Server-authoritative (`Shared/Maps/Yard/YardGraduation`, pure):

1. `Platform/BeginnerRuntime.tick` routes a graduation-pending player only outside a round (Waiting, Closed). With the Yard running (`server.beginnerYard`, `Ports.BeginnerYard`, set by `PlatformSystem.setBeginnerYard`), it first asks `release(userId)`.
2. The first ask begins **that player's** beat, published to them alone in `PlayerGui.SpkData.YardGraduation`: the bell rings, all four of their doors light and open, the candles wake toward the exit, the line **THE TOWN IS WAITING.** shows, and after 1.8 s their Graduation Gate opens (their client also opens the gate's collider for their own character).
3. The server checks the gate's threshold (the alcove) itself. Walking through, or 14 s after the beat began (inside the 20 s `MatchCycle` gap), releases them; the tick then sends them to the Hub through the **existing** hand-off: purpose `graduation`, the `graduation` push, the Hub's sequence and `graduation.complete`.
4. A round that starts first cancels an unreleased beat; it begins again after that round. Everyone else keeps playing; nobody else sees the beat.

## 6. Code map

| Area | Modules |
|---|---|
| Shared, pure (spec: `tests/Yard.spec.luau`) | `Maps/Yard/Layout`, `Maps/Yard/DoorState`, `Maps/Yard/YardGraduation` |
| Server | `Beginner/YardWorld` (builds `workspace.Yard`), `Beginner/YardService` (arena, rounds, bodies, displays, graduation port); `Systems/GameplaySystem`; `Platform/BeginnerRuntime` + `Ports.BeginnerYard`; `Match/MatchRuntime.mount(…, adjust)`; `Characters/CharacterService.spawnDisplay` |
| Client | `Controllers/YardController`, `Presentation/Cinematic/YardPresentation` |
| Build | `tools/roblox/build-dev-places.mjs` builds Beginner from `default.project.json` and checks for `MapKit2`, `YardWorld`, `YardService`, `YardPresentation` and `MapLoader` and the absence of `DevTestMap` |

## 7. Not verified yet

Nothing here has run in Studio: the build, the lighting, the door swings and hinge directions, the prompts, display bodies, streaming, the return at Closed, multi-client door isolation and the graduation beat all need the Studio checklist. The final Blender doors and gate are not imported; `ServerStorage.YardKit` is not mapped in any Rojo project.
