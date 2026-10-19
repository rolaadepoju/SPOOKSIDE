# THE YARD (the Beginner place)

**Status (2026-10-15): built, art imported, roster flow played in Studio (§7); graduation not yet verified.** The Beginner place (levels 1–4) is THE YARD: a compact, crooked monster training yard just inside town, built at runtime beside the Beginner Keep arena (the real Crooked Suburb match map). Beginners play real Keep the Pumpkin rounds in the arena, meet in the Yard between rounds, unlock their roster at the Monster Hall doors, and graduate through the Graduation Gate at Level 5. Back to [[00_HOME]]. Platform rules: [[HUB_AND_BEGINNER]].

It replaces the DEV GREYBOX YARD (`dev/production-test/server/DevTestMap.server.luau`), which now serves only `production-test.project.json`.

> **"Beginner" is internal terminology only.** Code, logs, place roles and dev tooling may say Beginner; nothing a player reads ever does. The player-facing name of the place is **THE YARD**. No player-facing copy may say BEGINNER, BEGINNER QUEUE/MATCH, NEW PLAYER LOBBY, TRAINING LOBBY, LEVEL 1–4 SERVER, TUTORIAL AREA, ROOKIE or STARTER SERVER (static-check enforced).

## 0. Audit (2026-10-15): why the Yard forced players into rounds

The owner's correction: the Yard must be a smaller, warmer, Hub-like **social** space with the **same** player flow as the Hub's same-server Casual (SOCIAL → PLAY → QUEUED/LOADOUT → PLAYING → POSTMATCH → SOCIAL). Before this change it behaved like "spawn → automatically thrown into a match". The causes, found in the code:

| # | Where | What forced the round |
|---|---|---|
| 1 | `Beginner/YardService.start` | Mounted the match runtime with **no host** (`MatchRuntime.mount(arena, nil, nil, adjust)`): the **local** host of `Match/MatchService`, whose `start` admits **every** player on `PlayerAdded` and every present player at boot. Nobody chose to play. |
| 2 | `YardService.start` | `MatchRuntime.bindBodies(function() return "actor" end)`: every body was a simulation actor from the moment it spawned, so every player was part of the round's logic (grab, score, be hit) whether they wanted it or not. |
| 3 | `Match/MatchService.nextRound` + `Match/MatchCycle.shouldRestart` | The local host restarts a round `NEXT_ROUND_SECONDS` (20 s) after Closed for **everyone still present**: auto-requeue, with no PLAY AGAIN. |
| 4 | `YardService` `adjustSpawns` / `returnToYard`, `Maps/Yard/Layout.zoneFor` | Bodies were moved by the **server phase**, not by the player's choice: into the arena at Loading, back to the Yard at Closed. |
| 5 | `Shared/UX/UiRoute.route` | Every non-Hub role followed **MatchState.Phase** alone: on a Beginner server every client saw Waiting → monster select → HUD → results, i.e. the match screens on arrival. |
| 6 | `Shared/UX/PostmatchView.choice` | Returned **nil** for Beginner ("the next round starts by itself"), so the results ended on the "No haul" sheet with the `Screens/MatchScreens` countdown "Next match in …". |
| 7 | `Controllers/UiController` | Beginner mounted `MatchScreens` + `BeginnerScreens` only: **no** Hub shell (no Gate Ticket, PLAY, Locker, Profile, Rewards, Settings seal), so there was nothing to choose with. |
| 8 | `Platform/Handlers/MatchHandlers` | `casual.join` / `casual.playAgain` were Hub-only (`casualHost` refused other roles); `hub.return` on Beginner meant "travel to the Hub". |
| 9 | `Platform/RoundGate`, `Platform/BeginnerRuntime` | Locker, roster choice and the graduation hand-off keyed on the **server's** phase (`server.localPhase`), so a player who was not playing still waited for everyone else's round. |

**How the Hub does it (the model to share).** `Casual/HubCasualHost` mounts the one shared runtime with a **Host** (`MatchService.Host`): only players who press PLAY are enrolled (`MatchService.enroll`); bodies are **social** (`CharacterService.prepareSocial`, `SpkSocialBody` tag, never an actor) unless the player's state is `playing`/`postmatch`; the pure `Platform/HubCasualSession` decides PLAY / Play Next / Return per player (SOCIAL, QUEUED, LOADOUT, READY, PLAYING, POSTMATCH) and publishes `CasualState`, `CasualDecideBy` and `SpkData.CurrentGame`. The client runs `Screens/HubScreen` (Gate Ticket over `UX/GateTicketView`, tabs, `Books`, `SettingsPanel`, Feedback), `UI/Router` over `UX/UiRoute` hides the round's screens from social and queued players, and `Screens/GateTransition` covers the same-server respawn. `query.hub` (`Platform/HubState`) feeds the shell.

**The refactor (§2, §2a):** the Yard is now a **variant** of that runtime, not a fork. `HubCasualHost.start(options)` takes the Yard's prebuilt arena, its log label and its milestone rules; `PlaceDirectory.hostsSameServerCasual` admits Hub and Beginner; the platform routes `casual.join`, `casual.playAgain`, `hub.return` and `query.hub` to the host on both; `UiRoute` treats both roles as social hosts; the client mounts the same `HubScreen` with a Yard variant. Points 1–9 are removed at the source, not delayed.

## 1. Layout (studs, floor y = 0, north = −Z)

The arena is Crooked Suburb built by `Maps/MapLoader` at the **origin, unmoved** (its walls at ±114, its Old Gate to the Woods at z 106). The Yard sits directly south, 16 studs clear of the arena's south wall. Data: `src/shared/Maps/Yard/Layout.luau` (spec-checked).

| Piece | Where |
|---|---|
| Yard bounds (invisible walls) | x −64…64, z 130…246 |
| Keep Gate (north edge, toward the arena) | (0, 130), 12 wide; kit iron arch + `YARD_KeepGate` leaves; a dirt path runs on to the Old Gate at (0, 106) |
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

**BEGINNER IS INTERNAL TERMINOLOGY ONLY.** The role, modules and logs say Beginner; every player-facing line says THE YARD (`tools/tests/ui-static-checks.mjs` rule 16 fails the build on a visible "Beginner", "Rookie" or "Newbie" in the client UI and the UX view models).

`GameplaySystem` starts `Beginner/YardService` on a **Beginner** role server (or an unconfigured Studio session with the workspace attribute `DevYard = true`). It builds the Yard and the arena and runs the **Hub's same-server host** (`Casual/HubCasualHost.start(options)`, over `Platform/HubCasualSession`) with the Yard's arena, label and Policy. The Yard is a **variant** of the Hub, not a fork. The match contracts are unchanged.

**The flow (the Hub's, per player):** SOCIAL → (the player presses PLAY, `casual.join`) → QUEUED → LOADOUT / Monster Select → READY → PLAYING (the Keep) → POSTMATCH → SOCIAL.

- **First Knock arrival lands in SOCIAL.** Nobody is enrolled by anything but their own PLAY: no auto-queue, no auto-match start, no auto-requeue after a round (no choice in time returns the player to SOCIAL).
- **Social isolation.** A SOCIAL, QUEUED, LOADOUT or READY player has a social body (`HubCasualSession.bodyKind`): it cannot score, grab or be targeted, it earns no rewards or Mastery (settlement covers actors only) and its client shows no match HUD (`UX/UiRoute`: the Yard follows the player's own CasualState like the Hub). Another player's round never holds a social player's Locker or roster choice (`Platform/RoundGate`).
- **Milestone rounds.** A round that crossed Level 2, 3 or 4 ends with only **BACK TO THE YARD** (`HubCasualSession.Policy.holdAfter` over `Maps/Yard/YardFlow.holdNext`; Play Next behaves as back to the Yard). The moments ANOTHER DOOR OPENED / THE LAST DOOR OPENS are stamped by `UI/Screens/BeginnerScreens`; the roster choice (Level 2 / 3) opens from the player's own state (SOCIAL or QUEUED), never from the server's phase.
- **Level 5** routes the graduate to the Hub (THE TOWN IS WAITING., §5) and PLAY is refused for graduates with `GRADUATION_IN_PROGRESS` (`YardFlow.playBlock`).
- **The shell.** `UI/Screens/HubScreen` in its `yard` variant: three tabs (Locker, Rewards, Profile; no Ranked; focus map `HUB-01-YARD`), no Hub welcome book, and a first-visit PLAY wake (`query.hub` `yard.firstVisit`: no Yard round played yet). The Gate Ticket / Current Game and PLAY lettering are the Hub's.
- Bodies are not moved by the server's phase: `Layout.zoneFor` is gone. Entering the round respawns the player as an actor on the arena's starts; leaving it respawns them as a social body at `Layout.ARRIVALS`.
- The Keep Gate shows open (client) in Locked, Loading and Closed. Its collider never opens: the round's move is the runtime's.
- Round minimum: the canonical mode minimum (2), the private dev universe's declared test value (1) through `MatchMapRules`, or 1 in an unconfigured Studio session. Below the minimum a lone player starts after 20 s; an uncontested round is practice, and in the Yard it still grants Account XP toward graduation only (PLAYER_DATA_AND_PROGRESSION.md, "Uncontested Casual rounds are practice").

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

The art is authored by two scripts, both run in background Blender only:

- `tools/blender/yard/build_yard_doors.py`: the doors and the graduation gate (manifest `assets/yard/doors.json`).
- `tools/blender/yard/build_yard_props.py`: the props (manifest `assets/yard/props.json`).

Both use the shared helpers in `tools/blender/props_common.py`. `Beginner/YardWorld` asks `Maps/PropKit` for each model. A model that is missing falls back to TEMP parts with the same names, structure and attachments, each with a `TempArt` attribute. With the kit imported (2026-10-15) the Yard builds with 4 TEMP parts (95 before the import): the four `Interior` glow cards, which `YARD_DoorInterior` (authored, not yet imported) replaces.

| Model | Required | Replaces | Tris | Status |
|---|---|---|---|---|
| `YARD_Door_Werewolf`, `_Witch`, `_Ghost`, `_Skeleton` | parts `Frame`, `Leaf`; Attachment `Hinge` on the Leaf at the hinge edge | TEMP door (same names) | 1158 / 2014 / 1444 / 1996 | Imported |
| `YARD_GradGate` | parts `Frame`, `LeafL`, `LeafR`; Attachments `HingeL`, `HingeR` | TEMP gate (same names) | 3478 | Imported |
| `YARD_KeepGate` | parts `LeafL`, `LeafR`; Attachments `HingeL`, `HingeR` | `TEMP_GateLeaves_Keep` (the kit iron arch stays) | 2292 | Imported |
| `YARD_Plaque` | parts `Frame`, `Plaque` | `TEMP_Plaque` (the client writes on the `Plaque` part) | 912 | Imported |
| `YARD_LockBar` | part `LockBar` | the code-made lock bar | 510 | Imported |
| `YARD_Candle` | parts `Wax`, `FlameCup`; Attachment `Flame` | `TEMP_Candle_*` (×12) | 604 | Imported |
| `YARD_DisplayStep` | part `Step` | `TEMP_Step_*` (×4); an invisible drum keeps the collision | 428 | Imported |
| `YARD_HeroBell` | parts `Frame`, `Yoke`, `Bell`; Attachment `Axle` | new: a copy of `FirstKnockKit.FK_HeroBell` (no new meshes) at `Layout.BELL_STAND` (0, 162), facing the Keep path, with an invisible collider | 2240 | Imported |
| `YARD_DoorInterior` | parts `Vestibule`, `Interior` | the per-door TEMP `Interior` Neon card: plaster reveals, a boarded ceiling, an inner arched doorway, a hung lantern and a coat stand (pointed hat, cloak) in silhouette before the warm `Interior` light, all clear of the leaf's 22° and 96° swings and standing on the house's stoop | 1620 | Authored, awaiting import |

Placement and motion:

- **Doors and gates.** WorldPivot at the ground centre of the doorway or gateway, front −Z. A door's opening is 4.6 × 7. Each leaf swings about its Hinge's position, in the pivot's rotation: door leaves swing inward (+Z), the graduation gate out of the Yard (+Z), and the Keep Gate toward the arena (−Z; its pivot keeps an identity rotation).
- **Plaque.** It goes inside its door model as `Plaque`. Its `Frame` is renamed `PlaqueFrame`, so the door's own `Frame` stays the only one.
- **Lock bar.** Placed where the TEMP bar was, and hidden unless the door is LOCKED.
- **Door interior.** Pivoted to the door's pivot and parented inside the door model as `DoorInterior`. `Interior` carries no texture: the server makes it warm Neon and hides it, and the client shows it (0.15 transparency) while the door is ajar or open, with `InteriorGlow`.
- **Candles.** The tagged model carries `IgniteOrder`. The light sits in its `Flame` attachment. `FlameCup` carries no texture: the server makes it dim Neon, and the client switches it between dim and candle colour with the light.
- **Bell.** The model is tagged `YardBell`. The graduation beat swings every part but the Frame about the `Axle` (`Cinematic/BellSwing`; skipped under Reduced Motion).

**Import (done 2026-10-15).** The 10 models were imported with the 3D Importer under **RolaWorks** (group 446344096; mesh ownership checked with `GetProductInfo`), plus `YARD_HeroBell`, a copy of `FK_HeroBell`. `tools/roblox/assemble-prop-kits.luau` (generated from `assets/yard/doors.json` and `props.json` by `node tools/roblox/gen-assemble-prop-kits.mjs`) renamed the parts, copied the kit atlas, placed the attachments and set the pivots. The Folder is saved as `assets/yard/YardKit.rbxmx` and mounted at `ServerStorage.YardKit` in `default.project.json`, `production-test.project.json` and `crooked-suburb.project.json`. The display step's atlas emissive was zeroed (it glowed white). To re-import after a Blender change, follow the same steps as [THE_FIRST_KNOCK](../tutorial/THE_FIRST_KNOCK.md) §Art and save over the `.rbxmx`.

A model missing a required part or attachment is refused with one warning (`Maps/PropKit`), and its TEMP stand-in is used. Code-made state dressing is added to every door unless the art carries it: `LockBar`, `Interior`, and the lights `Lamp/Glow` and `InteriorLamp/InteriorGlow` on the Frame. Every client-animated piece is a Persistent model.

Audio hooks (cues in `Shared/Audio/SoundRegistry`, silent until an approved id is set; see [AUDIO_RUNTIME](../audio/AUDIO_RUNTIME.md)): `Yard_Bell`, `Yard_DoorWake`, `Yard_DoorOpen`, `Yard_Choose`, `Yard_GateOpen`.

## 5. Graduation

Level 5 finishes the Yard, never mid-round. PLAY is refused for a graduate (`GRADUATION_IN_PROGRESS`), and "outside a round" is **the player's own state** (SOCIAL again): other players' rounds never hold a graduate. Server-authoritative (`Shared/Maps/Yard/YardGraduation`, pure):

1. `Platform/BeginnerRuntime.tick` routes a graduation-pending player only when they are not in a round (the player's CasualState is SOCIAL; without the Yard's host, the server phase Waiting or Closed). With the Yard running (`server.beginnerYard`, `Ports.BeginnerYard`, set by `PlatformSystem.setBeginnerYard`), it first asks `release(userId)`.
2. The first ask begins **that player's** beat, published to them alone in `PlayerGui.SpkData.YardGraduation`: the bell rings, all four of their doors light and open, the candles wake toward the exit, the line **THE TOWN IS WAITING.** shows, and after 1.8 s their Graduation Gate opens (their client also opens the gate's collider for their own character).
3. The server checks the gate's threshold (the alcove) itself. Walking through, or 14 s after the beat began (inside the 20 s `MatchCycle` gap), releases them; the tick then sends them to the Hub through the **existing** hand-off: purpose `graduation`, the `graduation` push, the Hub's sequence and `graduation.complete`.
4. A round that starts first cancels an unreleased beat; it begins again after that round. Everyone else keeps playing; nobody else sees the beat.

## 6. Code map

| Area | Modules |
|---|---|
| Shared, pure (spec: `tests/Yard.spec.luau`) | `Maps/Yard/Layout`, `Maps/Yard/DoorState`, `Maps/Yard/YardGraduation` |
| Server | `Beginner/YardWorld` (builds `workspace.Yard`; YardKit props via `Maps/PropKit`), `Beginner/YardService` (arena, rounds, bodies, displays, graduation port); `Systems/GameplaySystem`; `Platform/BeginnerRuntime` + `Ports.BeginnerYard`; `Match/MatchRuntime.mount(…, adjust)`; `Characters/CharacterService.spawnDisplay` |
| Client | `Controllers/YardController`, `Presentation/Cinematic/YardPresentation`, `Cinematic/BellSwing` |
| Build | `tools/roblox/build-dev-places.mjs` builds Beginner from `default.project.json` and checks for `MapKit2`, `YardWorld`, `YardService`, `YardPresentation` and `MapLoader` and the absence of `DevTestMap` |

## 7. Verification

**Studio (play mode, the Beginner place, 2026-10-15), with the imported YardKit:**

- A fresh profile with the tutorial completed by dev command (no starter) got the Yard's starter sheet "Choose your monster". START WITH WITCH left the Witch as the only owned monster; Monster Select showed the others as "Unlocks at Level 2".
- `/spk test-level2` mid-round: nothing interrupted the round. After the round the Level 2 sheet "A new monster wants in" (with LATER) appeared. LATER, then CHOOSE at the Ghost door (ProximityPrompt, E), unlocked the Ghost (`monster_unlocked`); the remaining two then read "Unlocks at Level 3".
- `/spk test-level3`: the sheet offered the last two ("Pick one of the last two. The other joins you at Level 4."); Skeleton picked.
- `/spk test-level4`: the Werewolf unlocked automatically, roster 4/4.
- Stills: `docs/art/review/ingame/Yard_*.png` (starter choice, Level 3 choice, Monster Hall with the kit).

**Social flow (2026-10-15, headless):** `tests/YardSocial.spec.luau` covers no auto-enrol, PLAY required, social isolation, postmatch back to SOCIAL with no requeue, a milestone round offering only BACK TO THE YARD, and Level 5 refusing PLAY and routing to the Hub; `tests/HubUi.spec.luau` the three-tab Yard shell and its focus map. **Studio validation of the social flow is still owed** (one client and two clients: SOCIAL on arrival, PLAY, a round with a bystander, milestone return, Level 5).

**Not verified yet:** the Level 5 graduation beat and hand-off (`/spk test-level5` is refused in Studio by design; it needs the live dev universe), multi-client door isolation, streaming, the published Beginner place running this build (not yet republished) and phone/console input on the doors.
