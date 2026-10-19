# Last Train

A moonlit trainyard that hosts both **Keep the Pumpkin** and **Capture the Pumpkin** on one set of collision. Catalog id `last_train`, flag `map_last_train`, status `dev`, stage `blockout` (never offered to players until the owner flips it after the Studio playtest and the kit upload). Requirements: [[TEAM_MODE_MAP_REQUIREMENTS]] (the "Last Train" concept in section 3 is the brief), [[CAPTURE_DESIGN]]. Data: `src/shared/Maps/LastTrain/`.

## Concept

Painted wood, old iron, plum and teal moonlight, warm lamps (Crooked & Candlelit, art-bible section 9). Two crooked depots face each other across a yard, 292 studs apart. A turntable with a steam engine and its crew carriage is the landmark at the centre, a signal gantry spans it 12 studs up, and the flanks are a coal yard and a water tower. The yard is a 180 degree rotation: team A (Moon) holds the west depot, team B (Bone) the east.

![Layout](last_train_layout.svg)

Legend: white line = main route, cyan dashed = the two flank routes, orange = Keep pumpkin hub and the two Capture homes, amber dots = 16 Keep FFA spawns, blue and pink dots = Capture team spawns, yellow = lamps. The diagram is generated: `node tools/mode-design/render-last-train.mjs --svg docs/maps/last_train_layout.svg --routes 1`.

| Place | What it is |
|---|---|
| Depot A / B (x = -150 / +150) | Hearth hall, 18 tall walls. Three entrances: the platform gate (16 wide), a freight door and a ticket door (16 wide each), plus two 8 x 6 throw windows. Stand dais (1.0) at the centre. Two pillars behind the stand. |
| Platforms | Low lantern-lit decks (1.2) with ramps on all four sides and a canopy. Reachable by every monster. |
| Ticket office | A solid on the main axis (x = -91 / +91). It breaks the stand-to-stand line and splits the main field into two 23-wide sub-lanes. |
| Track field | Two rakes of boxcars each side (z = +/-34) with a 14-wide crossing between them. Rake roofs are 12. |
| Turntable | Rim 0.5, deck 1.0, hub dais 1.5 (the Keep pumpkin rests at y 1.6). Engine (north) and tender (south) at the bridge ends; the hub between them is open. |
| Signal gantry | A 12-high deck over the hub, entered by two 40-stud ramps (17 degrees) on the main track. Open sides: players drop off into the lanes. |
| Flanks | North-west and south-east: coal yard (two hills, trestles, wagons). North-east and south-west: water tower and pump house. Each flank passes both. |
| Spawn pods | Engine shed (north-west) and ticket yard (south-west) per team, four spawns each, 18 apart. Each has two exits: toward the hall door and forward (east). |

The turntable and the engine **never move players**. A slow bridge spin would be presentation on a separate visual part and is not built (see TEMP below); the engine stack steam and a yard mist are presentation emitters.

## Measured metrics

Measured by `Maps/LastTrain/Analysis` on the real collision (2 stud grid, exact clearance; lane width 14 = clearance 7) at the production walk speed (`Gameplay/Config.WALK_SPEED` = 16). Asserted by `tests/LastTrain.spec.luau`; mirrored into the planning checks by `node tools/mode-design/export-last-train.mjs --write` (`lib/last-train-graph.json`, read by `tools/mode-design/maps.mjs` as `capture_last_train_built`, which passes every `map-checks` target).

### Capture

| Metric | Target | Measured |
|---|---|---|
| Stand spacing | 260-300 | 292 |
| Main route, stand to stand | 14-22 s | **312.9 studs, 19.6 s**, narrowest 14.1 |
| North / south flank (stand to stand) | 18-28 s | **384.8 / 384.9 studs, 24.0 / 24.1 s** (1.23x main), narrowest 14.0 |
| Independent routes (hub bypass: hub banned after the first) | >= 3 | **3**: 16.4 s, 19.2 s (1.17x), 20.5 s (1.25x) between hearth exits; second <= 1.35, third <= 1.6 |
| Lane widths on all three routes | >= 14 | 14.0 / 14.1 (every choke under 16 has a bypass) |
| Spawn to own stand | 3-7 s | 4.8-5.8 s |
| Spawn to centre (first contact) | 7-13 s | 10.7-11.8 s |
| Defensive depth (own spawn to own stand / enemy spawn to it) | <= 0.45 | 0.30 |
| Enemy spawn to my stand | n/a | >= 19.2 s |
| Hearth exits open | >= 3 | 3 (front, left, right) + 2 throw windows |
| Spawns with an open line to the enemy stand | 0 | **0** (all 16) |
| Longest open line to a stand from outside the centre | long lines only across the centre | **111 studs** from the main sub-lanes. The gate is 16 wide and nothing baffles it 20 studs out, so the stand is visible along the sub-lanes. Regression guard 115. Candidate fix after the Studio feel pass: a waiting-room baffle on each platform. |

Graph view (`capture_last_train_built`): main 320 studs 20 s walk / 15.9 s carry, 3 node-disjoint routes, ratios 1 / 1.2 / 1.21, spawn to own pedestal 5.1 s, spawn to centre 12 s, narrowest main edge 16.1.

### Keep the Pumpkin

16 FFA spawns (eight per wing, eight per compass district) in the flank yards behind the rakes; every one is hidden from the hub by a real solid or cover piece (a rake, coal hill, shed, annex), 18 apart, 93-140 studs from the hub (5.8-8.8 s). `MapLayout.validate` returns no problems. 30 lanterns (limit 32). Four loops, lanes >= 14.

### Symmetry, bands, bounds

Every collision box, spawn group, lantern and home has a 180 degree twin (`Analysis.symmetryProblems`). Height bands (M3): resting surfaces are <= 4 (crates, decks, daises, sills) or >= 10 and tagged `NoRest` by the builder (walls, roofs, rake roofs 12, coal hills 11, water tower 30, engine 14); the gantry deck (12) is a raised route with a ramp at both ends, the only walkable above 4. Nothing needs a particular monster's movement: every measured route is a ground path. Invisible boundary walls (40 tall) close the yard; floor Y 0, kill depth 40.

## Blender kit

`tools/blender/environment/last_train/` builds `art/blender/environment/last_train/LT_Kit.blend` with the Crooked Suburb pass-2 pipeline (shared atlas, painted gradients, validate, FBX) on a Last Train palette (`lt_common.py`). Run only in background Blender: `blender -b --factory-startup --python tools/blender/environment/last_train/build_kit.py` (flags after `--`: `--only core,dressing`, `--no-save`, `--no-review`). Outputs: FBX per asset and `LT_Kit_Pack_NoMat.fbx` in `art/export/environment/last_train/` (gitignored), `assets/environment/last_train/manifest.json`, review renders in `docs/art/last_train/review/` (overview, plan, both depots and platforms, turntable, engine, gantry). Then `node tools/blender/environment/last_train/kit-manifest.mjs` regenerates `src/shared/Maps/LastTrain/Kit.luau` (`--check` for staleness). 46 assets, 36,964 triangles in total, all PASS (no inward islands, within budget).

Core (always built, 24 assets):

| Asset | Tris | Anchors |
|---|---|---|
| LT_DepotA / LT_DepotB | 1356 / 1348 | hearth halls (50 x 43.5, 18 walls, roof to 28) |
| LT_StandDais | 612 | stand dais |
| LT_Platform_A / _B | 2976 each | platforms with canopy and aprons |
| LT_TicketOffice | 544 | 18 x 12, 14 tall |
| LT_FreightShed / LT_Annex | 704 / 1072 | 26 x 12, 14 tall |
| LT_CoalHill / LT_CoalHill_S | 252 / 252 | coal mounds (12 / 11) |
| LT_CoalTrestle | 488 | 10 x 8, 12 tall |
| LT_CoalWagons | 1320 | two wagons under a loader arch |
| LT_WaterTower | 1548 | 13 wide, 30 tall |
| LT_PumpHouse | 300 | 12 x 12, 12 tall |
| LT_BoxcarRake | 2316 | two boxcars, 26 x 9, 12 tall |
| LT_CrateStack | 204 | 6 x 6, 4 tall cover |
| LT_Turntable | 2564 | apron, deck, hub dais, bridge rails |
| LT_Engine / LT_Tender | 1740 / 1116 | 9 x 24, 14 tall |
| LT_SignalGantry | 2044 | pivot at the deck underside, legs to -11 |
| LT_GantryRamp | 848 | 10 x 40 rising 12 |
| LT_EngineShed / LT_TicketYard | 624 / 624 | spawn pod shells (mirrors in Y) |
| LT_LampPost | 532 | lamp socket (-0.95, 7.15, 0) as the Crooked kit |

Dressing, with its quality tier (22 assets, 8,604 triangles):

| Tier | Assets |
|---|---|
| LOW | LT_Ground_Cinder, LT_Ground_Yard, LT_Ground_Cobble, LT_Banner_Moon, LT_Banner_Bone, LT_HearthRing_Moon, LT_HearthRing_Bone |
| MEDIUM | LT_Rail_Straight, LT_Rail_Buffer, LT_Fence_Iron, LT_Embankment, LT_Sign_Station, LT_Bench_Platform |
| HIGH | LT_Signal_Post, LT_Barrel_Cluster, LT_Handcart, LT_Luggage, LT_CoalPile, LT_Weeds, LT_Puddle, LT_Water_Crane, LT_Brazier |

### LOW tier behaviour

`Dressing.forQuality(level)`: **LOW keeps core plus LOW dressing only**; MEDIUM adds MEDIUM; HIGH adds HIGH. LOW therefore drops only dressing (rails, fences, benches, signs, the embankment, all clutter). It never drops collision, the objective, the lamps, the stand or any landmark, and it keeps the ground, both teams' banners and both hearth rings, so team identity and the Hearth circle (M10) stay readable. The builder tags every dressing model with `DressingTier` and the collection tag `Dressing<Tier>`; the server builds everything (it cannot know a client's quality), so the client quality controller must hide `DressingMEDIUM` and `DressingHIGH` on LOW. That client hook does not exist yet (follow-up, outside this lane). The headless spec asserts the tier rules.

## Wiring

- Registration: `MapCatalog` (`last_train`: Keep and Capture, `dev`, `blockout`, flag, `last_train_intro` / `last_train_outro`, `last_train_moonlit`); `UX/SequenceRegistry` (two authored entries).
- Loader: `MapLoader` dispatches `last_train` to `Server/Maps/LastTrainBuilder` (the only generic change; `buildCrookedSuburb` is untouched). The builder reuses `KitPlacer` and `MapVisuals`.
- Markers on the one map. Keep: `PumpkinHome` on the hub, 16 `ffa` spawns (`SpawnModes` keep_the_pumpkin). Capture (the `Match/CaptureStage` contract): a part tagged `CaptureHome` with attribute `Team` 1 / 2 per hearth (y 1.0, on the dais) and eight spawns per team in groups `teamA` / `teamB` (`SpawnModes` capture_the_pumpkin). Cameras include `capture_side_reveal_1/2`.
- Crooked Suburb audit: its catalog entry declared `capture_the_pumpkin` and `pumpkin_hoard` with no Capture homes, no team spawn groups and no Hoard banks. **Changed to `{ "keep_the_pumpkin" }`** (a map must not be advertised for a mode it cannot host). `tests/SliceFlow.spec` expected `noRuntime` for that pair and now expects `modeNotSupported`. `tests/LastTrain.spec` also asserts that no catalog map declares Capture without a valid Capture variant, and none declares Hoard.

## Test place

`rojo build last-train.project.json -o last-train.rbxlx` (or `rojo serve last-train.project.json`). `dev/last-train/server/BuildLastTrain.server.luau` builds the map through the production loader in dev mode (solo start, 120 s Live). Keep the Pumpkin is the default. To test Capture set the Workspace attribute `DevMode` to `capture_the_pumpkin` (project file `Workspace.$attributes`, or in Studio before Play); `MatchService` reads it only on an unconfigured Studio place. The Last Train kit folder is `ServerStorage.LastTrainKit` (empty folder `assets/environment/last_train/kit`).

## TEMP and greybox status

The kit is **not imported**, so every `imported` flag in `Kit.luau` is false and the map runs on a greybox that is correct for both modes: every layout collider is built as a **visible TEMP part** (name prefix `TEMP_`, attribute and tag `TempArt`, coloured by role: plum solids, ochre cover, teal decks, ramps), lamps are TEMP poles with Neon lanterns, the floor is a TEMP dark plane, and each hearth gets a translucent TEMP disc in the team's kit colour (Moon silver, Bone cream). Collision, markers, lamps, lighting, steam and mist are real. Dressing without a mesh is absent. `map` attribute `TempArt` counts the pieces; as each template appears in `LastTrainKit` the builder swaps that piece's greybox for the kit mesh with no code change. Also TEMP or unbuilt: audio (the `Map_LT_*` cues are pending registry entries and silent), lettering for the map title (no `map_last_train` entry in `UX/Lettering`), the slow turntable spin, final team banners and decals, Figma typography for the cards.

## Upload list (owner step)

Roblox asset imports are refused as real-world transactions, so nothing was uploaded. Everything is prepared in `art/export/environment/last_train/` (gitignored, regenerate with the build command above). Import under RolaWorks (Group 446344096):

1. `LT_Puddle.fbx` first, **with** its material: this uploads the three atlas maps once (`art/textures/environment/last_train/LT_Kit_Color.png`, `_Roughness.png`, `_Emissive.png`).
2. `LT_Kit_Pack_NoMat.fbx` (the other 45 meshes, no material, UVs kept) through the 3D Importer in one row.
3. In Studio: apply one SurfaceAppearance `LT_KitAtlas` (the three maps; emissive tint 255, 136, 36 as the Crooked atlas) to every mesh, set pivots from `manifest.json` (`pivot` base, ground or deck), verify every mesh id's creator is RolaWorks, save the models as `assets/environment/last_train/kit/<asset>.rbxmx` (`tools/roblox/extract-skin-templates.mjs --from ServerStorage/LastTrainKit`).
4. Record the mesh ids in `assets/environment/last_train/imported.json`, then `node tools/blender/environment/last_train/kit-manifest.mjs` and `stylua src/shared/Maps/LastTrain/Kit.luau`. The spec `every map piece names a kit core asset...` asserts `imported == false` until then: flip that assertion with the import.
5. Mount the folder in `last-train.project.json` (it already maps `ServerStorage.LastTrainKit`) and in `default.project.json` when the map goes live (`PlaceConfig.matchMaps`, `MapCatalog` status, `UX/Lettering` entry, SoundRegistry cues).

## Studio checks still needed

No Studio was available. Verify in `last-train.project.json`: the map builds with no warnings and `[LastTrain] map:` prints about 142 layout colliders (a few are decor shells); Keep: 16 players spawn in the flank yards, the pumpkin sits on the hub dais, nobody spawns inside a collider; Capture (`DevMode`): both pumpkins mount on the stands (`CaptureHome` y + 2 rests on the dais), teams spawn in their pods, round reset; walk the three routes and time them against the table; the gantry ramps are walkable (wedge slope) and the drop-offs work; stand-on-roof checks: no monster (Vampire and Gargoyle vertical moves included) reaches a `NoRest` top (lowest are the rake roofs at 12, coal hill 11 and the gantry posts 11); throw a pumpkin onto a roof and over the boundary; camera behaviour in the 14-wide lanes and under the platform canopy (12) and gantry (11 clearance); 16-player lamp and TEMP part count on mobile; lighting profile `last_train_moonlit`; intro and outro cameras and timing; the long sightline (111 studs) feel.
