# The Top 3 stage (postmatch hero asset)

The postmatch podium: a crooked little storybook theatre in the Crooked Suburb style. The three best monsters of the round stand on it while the Top 3 ribbons print their names, scores and ranks ([PRESENTATION_ARCHITECTURE](../../architecture/PRESENTATION_ARCHITECTURE.md) §5). It replaces the 2D TEMP plinths in `UI/Screens/Match/Postmatch`.

**Status: MODELED in Blender, INTEGRATED in code, IMPORTED under RolaWorks (2026-10-15). NOT YET SEEN IN GAME.** The 8 meshes were imported with creator RolaWorks (ownership checked with `GetProductInfo`), assembled by `tools/roblox/assemble-top3-stage.luau`, saved as `assets/top3/Top3Kit.rbxmx` and mounted at `ReplicatedStorage.Top3Kit` in `default.project.json`, `production-test.project.json` and `crooked-suburb.project.json`. The stage has not been seen in a Studio Podium phase yet, so the checklist below is still open. Without the kit, clients build the TEMP stand-in, whose parts carry a `TempArt` attribute. `assets/top3/stage.json` reads `"imported": true` with the eight mesh ids under `roblox.meshes`, extracted from the `.rbxmx` by a script. The Blender builder still writes `"imported": false` and no `roblox` section, so after a rebuild and re-import, record them again (step 5).

## Source and outputs

| What | Where | In git |
|---|---|---|
| Builder (background Blender only) | `tools/blender/top3/build_top3_stage.py` | yes |
| Source scene | `art/blender/top3/Top3Stage.blend` | LFS |
| Import file (all pieces, material-free) | `art/export/top3/TOP3_Stage.fbx` | no (regenerated) |
| Per-piece files (re-import one piece) | `art/export/top3/TOP3_<Piece>.fbx` | no |
| Review renders | `docs/art/review/top3/Top3Stage_{Front,ThreeQuarter,Winner}.png` | LFS |
| Design sheet (silhouettes) | `docs/art/reference/Top3Stage_DesignSheet.png` | LFS |
| Manifest: pieces, sizes, plinth tops, medallions, contract | `assets/top3/stage.json` | yes |
| Studio assembly script | `tools/roblox/assemble-top3-stage.luau` | yes |

Rebuild:

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/top3/build_top3_stage.py
```

The builder uses the **pass-1 Crooked Suburb kit atlas**, already uploaded as colour `110862611782267` and roughness `103757705399792`. Only the meshes are new. The builder loads the atlas PNGs and never rewrites them. No glowing pumpkin orange is used, because that colour belongs to the objective.

## Design

All eight pieces share **one pivot**: the deck centre on the ground. They import already assembled. Front is −Z in Roblox, and the viewer's left is +X.

| Piece | Tris | What |
|---|---|---|
| `Floor` | 834 | Warped boards over a bowed thrust front, an ink-dark apron and an old-gold lip |
| `Backdrop` | 672 | A painted flat: a swagged night curtain, a treeline, a leaning skyline cut-out with the bell tower, candle-lit windows and a crescent moon |
| `Plinth1` | 764 | 1st place, centre and tallest (4.8 above the deck). A two-tier crooked pedestal with a plum body, old-gold cap, Curl brackets and two drip candles |
| `Plinth2` | 656 | 2nd place, viewer's left (3.4). Bone-stone trim, yawed 7° toward the centre |
| `Plinth3` | 656 | 3rd place, viewer's right and lowest (2.4). Bronze trim, yawed −8° |
| `Arch` | 1,746 | The warped proscenium: leaning, twisting posts, a sagging arched beam, a scalloped plum valance, gathered side curtains with tie-backs, Curl finials and a crescent keystone |
| `Lanterns` | 872 | A sagging lantern string with six paper lanterns, alternating round and tall |
| `Candles` | 1,336 | Eight candle clusters along the front lip |
| **Total** | **7,536** | Budget 8,000. Each piece validated: 1 material, 0 non-manifold edges, 0 exposed inward islands |

Each plinth has a **blank medallion** on its front. The runtime prints the shared rank there ("1", "2", "=1"), so a tie for first never shows a wrong number on the mesh.

**Self-critique (art bible §11):**

- The first pass's plinths read as flat chests: wide, short and boxy. They were rebuilt as taller two-tier pedestals with taper, lean and twist.
- The first arch sat above the game camera's frame. It was lowered, so the valance and keystone frame the shot.
- The first keystone crescent read as a chevron. It was rebuilt as a fat crescent.
- Still to push:
  - The wax drips on the winner's candles read as small cubes.
  - The lanterns render pale in Blender. In Roblox they take the kit's candle-amber glow, which needs checking in Studio.
  - The plinth caps could use a carved edge.

## Art contract (code)

`src/shared/UX/Top3StageView.luau` holds the contract. `src/client/Presentation/Cinematic/Top3StagePresenter.luau` builds the stage on the client (the postmatch is client presentation), so the kit lives in **ReplicatedStorage**:

- `ReplicatedStorage.Top3Kit.Top3Stage`: a Model with PrimaryPart `Floor` and the BaseParts `Floor`, `Backdrop`, `Plinth1`, `Plinth2`, `Plinth3`, `Arch`, `Lanterns` and `Candles`.
- Attachments on `Floor`:
  - `StageOrigin` at the pivot.
  - `Place1`, `Place2` and `Place3` at the plinth tops (`assets/top3/stage.json` `places.PlaceN.topFromPivot`), rotated by `yawDegrees` about Y. A figure's RootPart is placed exactly on its PlaceN, facing that attachment's look direction (the stage front).
- If anything is missing, the presenter warns once and builds the **TEMP stand-in**. It uses the same names and attachments on plain blocks, and every part has `TempArt`.

Runtime behaviour (Podium phase only, local to each client, nothing collides):

- **Where it stands:** at the map's `Top3StageMarker` (a part or attachment facing the audience) if there is one. Otherwise 600 studs above the map pivot.
- **Who stands where:** the server's frozen `MatchState.Results.top`. The plinth is the server's placement. The winner light, reveal beat and printed rank follow the shared rank, so tied scores stand as equals. Fewer than three players leave plinths empty. A contested placement or player stands nowhere.
- **Figures:** clones of the player's skin template (`ReplicatedStorage.MonsterSkins`, the replicated `skn` if it is theirs). They rise onto the plinth, except a Ghost, which glides in from the wing. The pose is the profile's `victory` clip if one exists, else its `idle` clip. **CUSTOM_RESULT_ANIMATION_REQUIRED:** no victory clips are authored. Adding `victory` to a profile's CLIPS is the only change needed.
- **Camera:** a straight cut from `Top3StageView.camera(aspect)`. It keeps 34 studs across, and tall screens step back instead of warping. Leaving Podium restores the camera.
- **Lights:** a lantern fill and a candle fill, plus one warm spot per winner that flares at their reveal.
- **Reduced Motion:** no rise or glide, everyone appears at once, and the pose is held still.
- **Reduced Flash:** the winner's light comes on without the flare.

## Import (done 2026-10-15; repeat these steps after a Blender change)

1. Rebuild with the command above. The FBX files are gitignored.
2. In Studio, File → Import 3D → `art/export/top3/TOP3_Stage.fbx`.
   - Set **Creator to RolaWorks**.
   - Turn on **Set Pivot to Scene Origin**.
   - The FBX has no material, so only the 8 meshes are uploaded.
3. Run `tools/roblox/assemble-top3-stage.luau` in the command bar. It:
   - renames `TOP3_<Piece>` to `<Piece>`;
   - makes the parts anchored and non-colliding;
   - copies the kit SurfaceAppearance from `ServerStorage.MapKit`;
   - adds `StageOrigin` and `Place1`–`Place3` on `Floor`;
   - parents everything to `ReplicatedStorage.Top3Kit.Top3Stage`.
4. Check ownership with `MarketplaceService:GetProductInfo(<meshId>)`. It should return RolaWorks.
5. Save `Top3Kit` as `assets/top3/Top3Kit.rbxmx`.
   - Mount it in `default.project.json` (`ReplicatedStorage.Top3Kit`).
   - In `assets/top3/stage.json`, set `"imported": true` and record the mesh ids.
6. If the Blender build changes, copy the new `places` numbers into `Top3StageView.PLACES` and into the assembly script.

## Studio verification checklist

- [ ] Without the kit: a production-test Podium shows the TEMP stand-in with `TempArt` on every part, warns once and doesn't error.
- [ ] With the kit: no contract warning, and the parts and attachments are where the manifest says.
- [ ] Figures stand on their plinths. Feet sit on the cap, face the camera and don't float or sink.
- [ ] 2nd is on screen-left and 3rd on screen-right.
- [ ] The idle poses play. They hold still under Reduced Motion.
- [ ] Ribbons and printed ranks sit on the medallions at 16:9, 4:3, a phone in landscape and a narrow window.
- [ ] Ribbons shrink instead of overlapping.
- [ ] Ties show "=1" on both plinths and both winner lights come on.
- [ ] With 1 or 2 players, the empty plinths stay empty.
- [ ] CONTINUE or the auto-continue moves to the Scoreboard. Leaving Podium restores the gameplay camera and removes `workspace.Top3Stage`.
- [ ] A Hub social player (not in the round) never sees the stage.
- [ ] Glow swatches read candle-amber, and the lights don't blow out the backdrop.
