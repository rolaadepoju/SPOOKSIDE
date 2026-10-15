# The First Knock (one-time first-player tutorial)

The First Knock is SPOOKSIDE's first-time player experience. It is a short, world-led walk through a crooked lane, played **once**, in **its own private place**, before the Beginner yard. Every lesson is the real game: the real Keep the Pumpkin simulation, the real monsters, the real Lit Fuse.

**Status (2026-10-14):**

- Implemented and played end to end in Studio with real input.
- The Tutorial place exists in the private dev universe.
- The live cross-place teleports (Router → Tutorial → Beginner) are not yet verified on published servers.
- Reward amounts are PLACEHOLDER, pending approval.
- Review stills and clips: [runtime-review/](runtime-review/README.md).

## Routing

| Player | Router sends them to |
|---|---|
| First-ever player (`Onboarding.needsTutorial`) | **Tutorial**, a reserved server per player (solo by construction) |
| Returning, levels 1–4 (or tutorial done) | Beginner |
| Level 5+ | Hub |

- `Shared/Routing/PlayerRouting` decides.
- `Server/Platform/ArrivalRouter` reserves the Tutorial server (`ctx.reservations.reserve`). If the reservation fails, the player stays on the Router with `teleportFailed`, and the normal Router retry applies.
- `TeleportPolicy.toTutorial` uses a reserved destination. `TeleportCoordinator.RESERVED_ROLE` maps `toTutorial` to the Tutorial role.
- A Tutorial server keeps routing players who have already completed it: they go on to Beginner (`PlatformRuntime.arrive`).
- At the end, the town gate teleports the player to Beginner (`tutorial.leave`). If that fails, the gate notice offers **Try again**. The completion and the reward are already committed, so a failure costs nothing.

**The place:** `PlaceConfig.Tutorial = 78418564011821`, in the private universe 10770745836, owned by RolaWorks.

- It still has its default name, "immaNickuh's Place: 10152026_1". Rename it to "SPOOKSIDE DEV - The First Knock" on the Creator Hub (Creations → the experience → Places → the place → Basic Info → Name).
- Optionally set Max Players to 1 under Places → the place → Access. Solo play is already guaranteed by the per-player reserved server, so this is cosmetic.

## The beats (`Shared/Tutorial/FirstKnockFlow.STAGES`)

| Stage | The world does | The player learns |
|---|---|---|
| ARRIVAL | Title card; the lane's lanterns wake one by one; the sign flips to "NEW MONSTER? KNOCK." | Move; follow the lights |
| KNOCK | The door answers: a slit glows, the door rattles and opens ("SOMETHING STIRS…") | The contextual action button |
| DASH | An inner gate shuts on a walk and lets a dash through ("THROUGH!"). After a few tries it gives up and stays open. | Dash |
| GRAB | Past the gate, the hero pumpkin is revealed (`PumpkinPresenter.reveal`) | Grab |
| THROW_QUICK, THROW_HEAVY | — | Quick tap and charged throw (the real throw charge) |
| LIT_FUSE | The real fuse heats up in their hands and bursts ("IT'S HOT. HOLD ON…" → "POP!") | Lit Fuse, without punishment |
| MONSTER_CHOICE | The Monster Hall: four display monsters on plinths, each showing its real attack when you come near; stand at a door and CHOOSE. A confirmation asks "START WITH GHOST?" ("You'll unlock the others as you grow.", YES — THIS ONE / LOOK AGAIN); only YES sends `tutorial.pickMonster` | All four launch monsters; the one they start with |
| MONSTER_ATTACK | — | Their chosen monster's attack. Ghost's Phase Glide counts without a hit. |
| FINAL_TEST | A 35-second timed Keep in a ring, sealed while the clock runs; the bell ends it. No score: it simply runs again (no fail state). | Keep the Pumpkin |
| REWARD | The Welcome sheet: coins, XP and "Your first monster" | — |
| GATE_OPEN | The town gate opens ("THE TOWN LETS YOU IN"). Walking through, or waiting 20 s, starts the transfer. | — |

**Fail-safes:**

- per-stage checkpoints (a fall or a reset respawns you at the current stage);
- the pumpkin never strands (out of reach at rest, it goes home);
- gates seal behind the player only once they and the camera are 16 studs clear;
- the reset button is locked during the run;
- a runner who leaves frees the server for a waiting player.

## Data, reward and grandfathering

- **Profile v2** adds `Onboarding`: tutorial version completed, reward version claimed, first monster, `Grandfathered`.
- **Migration 2** marks every existing profile complete and grandfathered, with **no reward**. Existing players never see the tutorial.
- **Welcome reward** (`Shared/Economy/TutorialRewardConfig`): 100 Coins + 100 XP (a third of Level 1 → 2, so it never reaches Level 2 by itself; 150 XP until 2026-10-15). **PLACEHOLDER, pending approval.**
  - It is paid exactly once through Entitlements/RewardClaim under the ledger key `tutorial:v1`.
  - `Onboarding.completeAndReward` commits completion and reward together.
  - Never Battle Pass XP or season currency: the reward shape has no field for them.
- **First monster = the starter (2026-10-15):** `Onboarding.chooseFirstMonster` records the pick, equips it and makes it the **only launch monster owned** after the tutorial (`Meta/MonsterRoster.grantStarter`; a re-pick in a restarted, unfinished run replaces it). The others unlock at Levels 2–4 and all four are owned at Level 5 ([[PLAYER_DATA_AND_PROGRESSION]] §2.1). Profiles from before (schema v2 or older) own all four (migration 3).
- **The confirmation:** CHOOSE at a door (the CHOOSE button, or Grab at a display) never picks by itself: the server only publishes an `offer` (`FirstKnockService`, view `offer`/`offerSeq`), the client asks "START WITH GHOST?", and only YES sends `tutorial.pickMonster`. The starter is worn when the attack lesson begins. This is the one confirmation in the tutorial, because the choice is permanent.
- **Server authority:** every step is observed on the server (`FirstKnockObserver`) from the real simulation. The client only presents.

## Art (`ServerStorage.FirstKnockKit`)

The world is the Crooked Suburb kit (`MapKit`, `MapKit2`) plus the tutorial's own hero props, authored in Blender by `tools/blender/firstknock/build_firstknock_props.py` (background Blender only: `blender -b --factory-startup --python tools/blender/firstknock/build_firstknock_props.py`). They reuse the kit atlas (colour 110862611782267, roughness 103757705399792), so only meshes are new. Manifest: `assets/firstknock/props.json`. Source: `art/blender/firstknock/FK_Props.blend`. FBX: `art/export/firstknock/` (gitignored, regenerated). Review stills: `docs/art/review/firstknock/`. Design sheet: `docs/art/reference/FirstKnockProps_DesignSheet.png`.

`Tutorial/FirstKnockWorld` asks `Maps/PropKit` for each model. A model that is missing, or that lacks a required part or attachment, is refused with one warning, and the TEMP stand-in (same names, `TempArt` attribute) is built instead. Nothing breaks before the import.

| Model | Parts (Attachments) | Replaces | Tris | Status |
|---|---|---|---|---|
| `FK_KnockDoor` | `Frame`, `Leaf`, `PeepSlit` (`Hinge` on Leaf) | `TEMP_GateLeaves_Door`, the TEMP posts and lintel | 3352 | Blender done, not imported |
| `FK_KnockSign` | `Frame`, `Board`, `Notice` | kit `CS_Sign_Crooked` + board, `TEMP_SignNotice` | 1442 | Blender done, not imported |
| `FK_DashGate` | `LeafL`, `LeafR` (`HingeL`, `HingeR`) | `TEMP_GateLeaves_Dash` (kit iron arch stays) | 1650 | Blender done, not imported |
| `FK_HallGate` | `LeafL`, `LeafR` (`HingeL`, `HingeR`) | `TEMP_GateLeaves_Hall` (kit iron arch stays) | 2404 | Blender done, not imported |
| `FK_ArenaGate` | `LeafL`, `LeafR` (`HingeL`, `HingeR`) | `TEMP_GateLeaves_Arena` (kit iron arch stays) | 2100 | Blender done, not imported |
| `FK_TownGate` | `Frame`, `LeafL`, `LeafR` (`HingeL`, `HingeR`) | `TEMP_GateLeaves_Exit` and its kit iron arch | 4502 | Blender done, not imported |
| `FK_NameBoard` | `Frame`, `Face` | `TEMP_NameBoard_*` (×4) | 1320 | Blender done, not imported |
| `FK_Plinth` | `Plinth` | `TEMP_Plinth_*` (×4); an invisible drum keeps the collision | 1356 | Blender done, not imported |
| `FK_HeroBell` | `Frame`, `Yoke`, `Bell` (`Axle` on Bell) | new: a bell frame beside the ring (`FirstKnockLayout.BELL_STAND`), swung when the final test ends | 2240 | Blender done, not imported |
| `TEMP_FarGround` | — | the dark plane past the woods | — | TEMP_ART, no asset planned |

How the code uses each part:

- **Door.** The door faces the lane. The Frame stays as art. The Leaf and PeepSlit move into `Gates/GateLeaves_Door`, and the Leaf gets the `Hinge` attribute: the Hinge attachment's world position, with no rotation. The client rattles the leaf and swings it open as before. PeepSlit carries no texture: the server makes it dark, and when the door answers the client turns it to candle Neon and raises its `SlitGlow` light.
- **Sign.** The Frame stays as art. Board and Notice form the tagged `SignBoard` model, which the client turns 180° about its centre. The client writes "NEW MONSTER? KNOCK." on the Notice's front face (−Z).
- **Gates.** Each leaf becomes a `LeftLeaf`/`RightLeaf` model with `Side` and `Hinge` attributes, so the client's swing code is unchanged. The front (−Z) faces the arriving player. A gate model with a `Frame` replaces the kit iron arch.
- **Name boards.** The client writes the monster's name on the `Face` part, which is tagged `FirstKnockDisplay` and carries the board light.
- **Bell.** The model is tagged `FirstKnockBell`. When `BellAt` is set, the client swings every part but the Frame about the `Axle` (`Cinematic/BellSwing`; skipped under Reduced Motion).

**Import (needs the user; nothing is uploaded by these scripts):**

1. In Studio, open the 3D Importer and import each `art/export/firstknock/FK_*.fbx` as a Model, with creator **RolaWorks** (group 446344096).
2. Inside each model, rename the meshes `<Model>_<Part>` → `<Part>` (for example `FK_KnockDoor_Leaf` → `Leaf`).
3. Give every MeshPart the kit's SurfaceAppearance (ColorMap 110862611782267, RoughnessMap 103757705399792), except `PeepSlit` (the code strips it anyway).
4. Set each model's WorldPivot so that every part's centre sits at the manifest's `boundsCentreFromPivot`: the doorway, gateway or post base on the ground, front −Z.
5. Add each Attachment named in the manifest (`Hinge`, `HingeL`, `HingeR`, `Axle`) on its part, at the model pivot × `fromPivot`.
6. Put the models in a Folder `ServerStorage.FirstKnockKit`. Copy `FK_HeroBell` into `ServerStorage.YardKit` as `YARD_HeroBell` (THE YARD's bell; no new meshes).
7. Extract them with `node tools/roblox/extract-skin-templates.mjs --from ServerStorage/FirstKnockKit <place.rbxlx> assets/firstknock/kit FK_KnockDoor …`, then map `ServerStorage.FirstKnockKit` → `assets/firstknock/kit` in `default.project.json`. It is not mapped yet, because the folder does not exist.

The build log says `[FirstKnock] world built: … N TEMP pieces, kits present, FirstKnockKit present|missing`. With every model imported, the only TEMP piece left is `TEMP_FarGround`.

## Code map

| Area | Modules |
|---|---|
| Shared, pure (headless specs) | `Tutorial/FirstKnockFlow`, `FirstKnockLayout`, `DashGate`, `FirstKnockObserver`, `FirstKnockAudio` (11 hooks, no SoundIds); `UX/FirstKnockView`; `UX/UiLayout.firstKnock`; `Onboarding/Onboarding`; `Economy/TutorialRewardConfig` |
| Server | `Tutorial/FirstKnockWorld` (Crooked Suburb kit via `Maps/KitPlacer`, hero props via `Maps/PropKit`), `FirstKnockService` (the run, stages, gates, displays), `TutorialSessions` (sessions, reward, transfer); `Platform/Handlers/TutorialHandlers`; `GameplaySystem` starts the service when `PlaceDirectory.runsTutorial` |
| Client | `UI/Screens/TutorialScreens` (slip, stamps, reward sheet, gate notice, travel card); `Presentation/Cinematic/FirstKnockPresentation` (gates, lanterns, sign, name boards, bell, audio hooks), `Cinematic/BellSwing`; the hero pumpkin via `Presentation/Objective/PumpkinPresenter` ([hero-pumpkin](../art/objective/hero-pumpkin.md)) |
| Dev | `/spk tutorial-status`, `/spk tutorial-reset`, `/spk tutorial-complete` (`Server/Profile/DevTutorialProfile`); `/spk test-level2`, `test-level3`, `test-level4` (`Server/Profile/DevLevelProfile`) for the roster unlocks after the tutorial. Changes are allowed only in Studio memory profiles, or on the private dev universe in the `dev` scope for an allow-listed developer. |
| Specs | `tests/FirstKnock.spec.luau`, plus the routing, profile and progression specs |

## Verification

**Studio (play mode, keyboard input, the Tutorial place).** Every beat was played for real:

- the knock;
- a walk shut out by the dash gate, a dash through, and the gate giving up;
- a real grab, and quick and heavy throws (charge 0.13 / 1.0);
- a real Lit Fuse burst;
- the Monster Hall previews;
- choices of Witch, Ghost (Phase Glide, no hit) and Skeleton;
- the 35 s final test with the arena sealed;
- the reward paid once;
- the gate opening, and crossing it.

In Studio the cross-place teleport fails ("Request Context Failure"), as Studio can't teleport. The notice and **Try again** worked, and the completion stayed committed.

**Phone and tablet** (Studio device simulator, iPhone 17 Pro and iPad 10th gen): `15_Phone.png` and `16_Tablet.png`. The phone capture showed the slip across the middle of the view, so with no Keep strip or plaque on screen the slip now takes the top band (`UiLayout.firstKnock().slipHigh`, spec-checked on every device).

**Not verified:**

- the live Router → Tutorial → Beginner teleports and the live dev commands (these need the published private places);
- a physical controller;
- the hero pumpkin mesh in-engine (it needs upload approval);
- the FirstKnockKit props in-engine: they are authored and exported, but not imported. The kit-art code path (door, sign, gates, boards, plinths, bell swing) has not run in Studio. The TEMP path is unchanged in behaviour, but this change has not been replayed in Studio either.
