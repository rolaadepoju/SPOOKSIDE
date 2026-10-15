# The Mastery shrine: the Candle Moon

Mastery is shown as a small storybook scene, not as a card with candles on it. A crooked carved-wood crescent, horns up, cradles the monster. Its ten candles climb the crescent from the left horn (candle I), through the low middle, to the tall right horn (candle X, the capstone). Behind the monster, a leaning arched window frames a big moon, a gnarled branch curls across the moon, and a witch-hat hood flops over the top. A blank paper plaque is pinned to the crescent's front, and the UI letters the monster's name on it. When all ten candles are lit, a plum wax seal lands on the plaque.

**Status: MODELED in Blender and INTEGRATED in code (2026-10-15). NOT IMPORTED. NOT SEEN IN GAME.** Until `ReplicatedStorage.MasteryKit` exists, every Mastery surface falls back to the 2D TEMP candles (`UI/Ink/MasteryCandles`) without errors. The presenter prints one warning that says why.

![Design sheet](../reference/mastery/MasteryShrine_DesignSheet.png)

## Source and outputs

| What | Where | In git |
|---|---|---|
| Builder (background Blender only) | `tools/blender/mastery/build_mastery_shrine.py` (+ `mastery_sheet.py`, which composes the design sheet) | yes |
| Source scene | `art/blender/mastery/MasteryShrine.blend` | LFS |
| Import file (shrine + ten candles, material-free, named empties) | `art/export/mastery/MASTERY_Shrine.fbx` | no (regenerated) |
| Templates (imported alone) | `art/export/mastery/MASTERY_Wick.fbx`, `MASTERY_Flame.fbx` | no |
| Per-piece files (to re-import one piece) | `art/export/mastery/MASTERY_<Piece>.fbx` | no |
| Review renders | `art/renders/mastery/*.png` | LFS |
| Design sheet | `docs/art/reference/mastery/MasteryShrine_DesignSheet.png` | LFS |
| Manifest: pieces, tris, candle wick and flame points, plaque, moon, framings, UI zones, hit boxes, wax colours | `assets/mastery/shrine.json` | yes |
| Studio assembly script | `tools/roblox/assemble-mastery-shrine.luau` | yes |
| Pure rules (contract, geometry, states, copy, ignition, framing, lighting) | `src/shared/UX/MasteryShrineView.luau`, specs in `tests/MasteryShrine.spec.luau` | yes |
| 3D scene | `src/client/Presentation/Mastery/MasteryShrinePresenter.luau` | yes |
| UI over it | `src/client/UI/Ink/MasteryStage.luau`, `Screens/Hub/MasteryPanel.luau` (Locker), `Screens/Match/ProgressBand.luau` + `Screens/Match/MasteryMoment.luau` (postmatch), `Ink/RewardArtifacts.luau` (the Mastery prize) | yes |

Rebuild:

```bash
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/blender/mastery/build_mastery_shrine.py
```

The builder refuses to run outside background Blender. It uses the **pass-1 Crooked Suburb kit atlas** (colour `110862611782267`, roughness `103757705399792`, both already uploaded), so no new texture is needed. The review renders append the real Werewolf and Witch default skins from `art/blender/monsters/` as scale figures, and never save them. After a rebuild, copy the manifest's numbers into `MasteryShrineView.GEOMETRY` and `FRAMINGS`. The spec checks the framing and the hit boxes against the builder's numbers.

## Design

Everything shares **one pivot**: the monster's stand point on the ground. The pieces import already assembled. Front is −Z in Roblox, and the viewer's right is −X.

| Piece | Tris | What |
|---|---|---|
| `Mantle` | 4,400 | The crescent: a lofted dark-wood body with a plum-bark shelf board, ten carved pads stepping up the horns with their bases (iron-gold cups, gold saucers with a finger loop, wax puddles), years of wax build-up, three short wax runs over the lip, the old-gold bead, Curl scrolls hanging under both horns, two small Curl brackets by the plaque, bracket legs with Curl feet, the stone footing, the dais the monster stands on (0.36 studs), the paper plaque with two nails and a curled corner, and the V and X gold collars with their numerals |
| `Rear` | 1,816 | A plum wall with a moonlit teal inner arch, leaning posts with gold caps, a pointed arch beam, the witch-hat hood (its slopes bulge, its tip flops right) with a hanging Curl finial, the out-of-round moon ring, the Curl branch, three pale craters and two paper tags on strings |
| `MoonGlass` | 92 | The moon disc. Runtime colours it Neon, cool, then warm when the shrine wakes |
| `Seal` | 172 | A plum wax seal with a Curl, on the plaque. Hidden until all ten candles are lit |
| `Candle01`–`Candle10` | 220–466 (3,266 together) | The candle family: wax bodies with a height of 0.95–2.2, a radius of 0.21–0.31, a lean of −6° to +5.5°, a melted rim, and 1–4 drips that hug the side. Runtime colours them by state |
| `CandleWick` (template) | 36 | A bent, charred wick. Its pivot is at its base. Each candle has its own tilt in the manifest |
| `CandleFlame` (template) | 160 | A teardrop flame whose tip flicks into a small Curl. Its pivot is at its base |

The whole scene is **9,746 tris**, against a budget of 11,000. A phone renders it in one ViewportFrame.

Design choices:

- **Silhouette.** The crescent reads as a moon lying on its back. The hood's flop and the branch's Curl break the top. The moon sits behind the monster's head, so every skin separates from the background by value: the Witch's hat fills the moon.
- **Asymmetry.** The right horn is higher than the left. The hood is lopsided. The posts lean at different angles. The candles differ in height, lean and wick bend, and are never evenly spaced.
- **Curl motifs.** There are a few, at accents only: the horn scrolls, the hood finial, the branch tip, the seal and the flame tips.
- **No sci-fi rings, no confetti, no slot-machine light.** The moment is wax, flame and warm light.

## Runtime contract

`ReplicatedStorage.MasteryKit` (a Folder, saved as `assets/mastery/MasteryKit.rbxmx`) holds:

- the Model `MasteryShrine`, with PrimaryPart `Mantle` and the MeshParts `Mantle`, `Rear`, `MoonGlass`, `Seal` and `Candle01`–`Candle10`;
- the MeshParts `CandleWick` and `CandleFlame`.

The kit SurfaceAppearance goes on `Mantle`, `Rear`, `Seal` and `CandleWick` only. Every part is Anchored, with collision, touch, queries and shadows off. No attachments are needed: the code finds the pivot from the Mantle's bounds centre and reads every point from `MasteryShrineView.GEOMETRY`.

Each layer of the scene:

- **Background.** The UI's night gradient (plum, then teal, then moon-base) shows through the transparent ViewportFrame.
- **Midground.** The monster's real skin stands on the dais (`PresentationRegistry.templateFor`: the equipped skin in the Locker, the replicated `skn` after a match). It plays its profile's idle clip, plus one small personality touch done with looping tweens on the root: the Werewolf breathes heavy and hunched, the Witch sways like a charm, the Ghost floats, the Skeleton gives a double rattle every few seconds. None of this is gameplay logic.
- **Light.** ViewportFrames render one directional light and ambient only. `MasteryShrineView.lighting` warms the light colour and ambient as candles are lit. The flames are Neon with a bright core. Each lit candle has two soft transparent halo shells. There are no Light instances and no particles.
- **Candle states.** Unlit candles have cold lavender wax and a dark wick. The current candle's ember glows with its progress (never below 15%). Lit candles have warm cream wax, an amber flame and a halo. When all ten are lit, the moon warms and the seal shows.

## Where it appears

- **Locker.** `MasteryPanel` shows the portrait framing at 16:9, 230–420 canvas px tall, with these words:
  - "MASTERY" and the name, top left;
  - "2 / 10 candles", a progress tube and "1,250 Mastery XP to candle III", top right;
  - MASTERED by the plaque, when all ten are lit;
  - the name lettered on the plaque, when the plaque is at least 60 px wide.

  Ten invisible candle buttons respond to hover, tap and controller focus (left and right between candles). Each is at least 44 px wide on screen. The response is restrained: the wax brightens a little, a faint glow appears, and a paper tooltip names the candle ("Candle IV · 1,250 Mastery XP to go").
- **Postmatch band.** `ProgressBand` shows the candle row (`row` framing) in the existing 118 px band. There are no words in the scene.
- **Postmatch moment.** When this match lit a candle and the kit exists, `MasteryMoment` opens over the rewards sheet and plays `MasteryShrineView.ignition`:
  1. At 0 s, the camera pushes to the candle.
  2. At 0.45 s, the wick glows.
  3. At 0.85 s, a spark.
  4. At 0.95 s, the flame catches and plays `Mastery_CandleLit`.
  5. At 1.0 s, warm light spreads.
  6. At 1.25 s, the monster reacts.
  7. At 1.75 s, the "CANDLE III LIT" stamp lands.
  8. At 2.5 s, the camera settles.
  9. At 2.7 s, Continue appears.
  10. The moment closes on its own about 4.5 s after it opens.

  Candle X plays `Mastery_CandleTen`, flares every flame in turn, lands the seal and MASTERED, and closes after about 5.3 s. When one match lights two candles, the earlier one catches first, quickly. Without the kit, the band plays the 2D moment in place, as before.
- **Mastery prize.** `RewardArtifacts` draws a pocket Candle Moon: the monster's portrait before the moon in an arched niche, a crescent cradle with one lit candle, and the amount on the paper plaque. It is TEMP art (`masteryShrineCard: FINAL_ART_REQUIRED`).

**Reduced Motion** removes the camera push and settle, the idle sway and flicker, the monster's reaction, the spark and the flare ripple, and holds the idle clip still. The ignition still plays as short fades, along with the light change, the seal and the stamp. **Reduced Flash** removes the spark and the flare. Nothing runs per frame. Every tween, track and connection stops when the stage leaves the tree, and the moment closes itself.

## Import (needs the developer: uploads under RolaWorks)

1. Import `art/export/mastery/MASTERY_Shrine.fbx` with **Set Pivot to Scene Origin**, creator RolaWorks. Then import `MASTERY_Wick.fbx` and `MASTERY_Flame.fbx` the same way. Leave all three in Workspace under their default names.
2. Make sure `ServerStorage.MapKit` is present (Rojo serves it), then run `tools/roblox/assemble-mastery-shrine.luau` in the command bar.
3. Save `ReplicatedStorage.MasteryKit` as `assets/mastery/MasteryKit.rbxmx`.
4. Add `"MasteryKit": { "$path": "assets/mastery/MasteryKit.rbxmx" }` under `ReplicatedStorage` in `default.project.json`, and in the test projects that mount `Top3Kit`. Rojo fails on a missing path, so this mapping must wait for the file.
5. Record the mesh ids in `assets/mastery/shrine.json` under `roblox.meshes`, read from the `.rbxmx` by a script, and set `"imported": true`.

## Studio checklist (not yet run)

1. Locker, Mastery page:
   - the shrine renders with the equipped monster on the dais and the moon behind its head;
   - the camera frames the whole crescent at 16:9, on a phone (iPhone, landscape), on an iPad and in a narrow window;
   - the words sit in their zones without covering the candles;
   - the plaque name is legible or hidden.
2. Candle targets:
   - with the mouse, hover shows the tooltip and the wax brightens;
   - with touch, a tap shows the tooltip;
   - with a controller, Down from the page reaches candle I, and left and right walk I to X;
   - every target is at least 44 px on a phone.
3. `/spk test-mastery` from 0 to 10: the candle states are right, the current candle's ember grows, and at 10 the seal and MASTERED appear.
4. Each monster's idle motion: the Werewolf breathes, the Witch sways, the Ghost floats, the Skeleton rattles. The skinned body follows the anchored root inside the WorldModel. This is unverified: if it does not follow, the motion falls back to the clip only.
5. Postmatch with `/spk test-mastery-near`: the band row, then the moment. Check:
   - the push, wick, spark, flame, light, reaction, stamp, settle and Continue all play;
   - Continue takes controller focus and gives it back afterwards;
   - the moment closes on its own and the countdown is never held up.

   Repeat for candle X.
6. Reduced Motion on: no push, no settle, no sway, no reaction, no spark; the ignition fades, the light, the stamp and Continue remain. Reduced Flash on its own: no spark and no flare.
7. Performance: on a phone the Locker and the moment stay smooth with one ViewportFrame of about 10k tris plus the skin. Nothing keeps running after the Locker closes (check the script profiler).
8. Without `MasteryKit`: the 2D candles appear everywhere, with exactly one warning in the output.

## Known weaknesses

- **Untested in Roblox.** Nothing here has been seen in Roblox. The ViewportFrame lighting is an approximation of the review renders, which use real point lights.
- **Wax colouring.** The wax uses a plain material coloured by state, not the painted atlas. This keeps the cold-to-warm read, but the wax loses the atlas's painted gradient.
- **Moon craters.** The craters are kit-atlas discs over a Neon moon. They read as painted spots, a little darker than intended.
- **Flame shape.** The flame is one shared mesh, given a different yaw on each candle. There is no flame animation beyond a transparency breath.
- **Placeholder prize.** The Mastery prize is still TEMP UI art, waiting for an exported print.
