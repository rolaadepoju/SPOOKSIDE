# The First Knock: runtime review

Real Studio captures of [The First Knock](../THE_FIRST_KNOCK.md) on the Tutorial place (78418564011821), 2026-10-14. Nothing is mocked or composited.

**How they were taken:**

- Stills: PrintWindow captures of the Studio window during play, cropped to the game viewport.
- Clips and the frames marked "clip": an OBS recording of the same session (Display Capture).
- The Claude app window sat over the right part of the viewport during recording, so every clip is cropped to the unobstructed 1152×824 region, without audio.
- Input was the real keyboard input in play mode, through the Studio MCP.

The pumpkin in every capture here is the **TEMP orange ball** and the props are the TEMP stand-ins: these captures predate the 2026-10-15 imports of the hero pumpkin ([hero-pumpkin](../../art/objective/hero-pumpkin.md)) and the FirstKnockKit. Stills with the imported art: `docs/art/review/ingame/`.

| File | Shows | Source |
|---|---|---|
| `01_Arrival.png` | Title card, the lanes' lanterns lit, "FOLLOW THE LANTERNS" | still, later run |
| `02_KnockDoor.png` | The knock lands: "KNOCK KNOCK" stamp, "SOMETHING STIRS…" | still, later run |
| `03_DashGate.png` | "DASH THROUGH BEFORE IT SHUTS" at the inner gate | still, later run |
| `04_PumpkinReveal.png` | Past the gate: the glowing pumpkin in the yard, "GRAB THE PUMPKIN" | still, later run |
| `05_ThrowLesson.png` | Carrying overhead, "TAP TO TOSS IT" | run 1 still |
| `06_LitFuse.png` | The fuse heats in their hands: "IT'S HOT. HOLD ON…" | clip frame |
| `06b_LitFuse_Burst.png` | The burst: "POP!" stamp, the pumpkin thrown clear | run 1 still |
| `07_MonsterHall.png` | The Monster Hall: name boards and the Ghost's attack lesson | run 1 still |
| `08`–`11_MonsterChoice_*.png` | CHOOSE at each door: Werewolf, Witch, Ghost, Skeleton | run 1 stills |
| `12_FinalTest.png` | The final test: timer 0:20, score, "KEEP IT UNTIL THE BELL" | still, later run |
| `13_WelcomeReward.png` | The Welcome sheet: +100 Coins, +150 XP, "Your first monster" (Skeleton) | still, later run |
| `14_GateOpen.png` | The town gate open: "THE TOWN LETS YOU IN" | clip frame (`video/Tutorial_GateOpen.mp4` at 0:21.5) |
| `14b_GateNotice_StudioTeleport.png` | Crossing the gate in Studio: the teleport fails (Studio can't teleport), so the notice offers **Try again** | still, later run |
| `15_Phone.png` | Studio device simulator, iPhone 17 Pro: "KNOCK ON THE DOOR" in the top band, with Dash, Grab, Pounce and Jump clear | still, after the phone slip fix |
| `16_Tablet.png` | Studio device simulator, iPad 10th gen: the same beat | still |
| `HeroPumpkin_BlenderPreview.png` | The v2 hero pumpkin, Blender render (not in-game) | Blender |

**What changed after run 1** (so the run-1 stills are slightly older than the build):

- display nameplates hidden;
- the Witch and Ghost displays turned to face the path;
- hall houses made camera occluders;
- the sign card made matte;
- gates seal 16 studs behind the player;
- the arena seals only while the clock runs;
- the DASH prompt waits for the door ("SOMETHING STIRS…");
- the phone slip moved to the top band.

## Clips (`video/`)

All are cut from one continuous OBS recording of a real run:

| Clip | Length |
|---|---|
| `Tutorial_FullRun.mp4` | 258 s |
| `Tutorial_FirstKnock.mp4` | 38 s |
| `Tutorial_LitFuse.mp4` | 64 s |
| `Tutorial_MonsterHall.mp4` | 54 s |
| `Tutorial_WelcomeReward.mp4` | 14 s |
| `Tutorial_GateOpen.mp4` | 35 s |
