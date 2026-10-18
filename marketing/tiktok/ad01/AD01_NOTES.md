# SPOOKSIDE TikTok Ad #1: "Who are you picking?" (2026-10-18)

Not posted. Nothing was uploaded, published or made public. The owner reviews the MP4 first.

## Deliverables

| File | What |
|---|---|
| `SPOOKSIDE_AD01_WhoAreYouPicking.mp4` | The ad. 15.000 s, 1080×1920, 60 fps, H.264 + AAC stereo 48 kHz, with the lettering |
| `SPOOKSIDE_AD01_Clean.mp4` | The same edit and mix, no text and no end-card shade |
| `source_clips/` | 17 trimmed takes (H.264, 1080×1920/60, no audio). `_USED` clips are in the edit; `_alt` clips are strong alternates |
| `source/edit_ad01.py` | The Blender VSE edit (picture, lettering, sound). Rebuild: see the end of this file |
| `source/lettering_ad01.mjs`, `source/lettering/` | The ad's words in SPOOKSIDE's own lettering (the logo's letterforms, plus new `?` and `.` glyphs) |
| `source/capture.project.json`, `source/capture/` | The capture place and the two capture-only scripts (below) |
| `source/export_clips.py` | Re-exports `source_clips/` from the raw recordings |

Measured on the exports (Blender/Audaspace probe): 900 frames, 15.000 s; audio peak −1.4 dBFS, RMS −21.0 dBFS, no clipped samples.

## Structure

| Time | Shot | Text |
|---|---|---|
| 0.00–0.80 | HOOK: the Skeleton holds the lit pumpkin on the shrine inside a crowd of all five; the Lit Fuse bursts; the Vampire vaults for it | WHO ARE YOU / PICKING? |
| 0.80–2.30 | Five identity beats, 0.30 s each: Werewolf pounce at the lens, Witch Hex Gust, Ghost phase, Skeleton, Vampire Bat Burst at the lens | (held) |
| 2.30–4.20 | The Witch hops the shrine, the pumpkin pops onto her, the camera swings round, she runs at the lens with the crowd behind | — |
| 4.20–6.15 | WEREWOLF POUNCE from behind: Ink Snap claw streaks, the in-game camera punch, the pumpkin knocked loose and bouncing | — |
| 6.15–8.20 | VAMPIRE BAT BURST: a vault over the plaza against the moon, landing on the shrine and stealing the pumpkin | — |
| 8.20–10.50 | Chase: wide (the Vampire and the pack), then close (the Werewolf at her shoulder, the Skeleton leaping behind) | — |
| 10.50–12.50 | The Ghost grabs at the shrine and the whole crowd converges on the lens | — |
| 12.50–15.00 | Hero: the Vampire holds the pumpkin on the candlelit shrine in front of the moon, the others close in, slow in-game push | SPOOKSIDE / KEEP THE PUMPKIN. / DROPS THIS WEEK |

Mostly hard cuts. Two restrained digital punches (5–6 %, ~0.2 s) on the burst and the pounce impact. No transitions, no speed ramps, no white flashes (Ink Snap is the game's own dark-plum / claw-streak effect).

## How it was captured (read this before claiming anything about the footage)

- **Real SPOOKSIDE runtime, Studio Play, unpublished.** `source/capture.project.json` is the production tree (`src/`) plus the real Crooked Suburb map (the DEV assembler from `crooked-suburb.project.json`) and the Vampire draft skin with the `SS_VampireTest` gate (as `production-test.project.json` does). Streaming is off in this capture place only. No production code was changed.
- **Monsters.** One real player (the camera client, parked off-camera). The five on screen are server-owned actors made with the existing harness primitive `CharacterService.spawnDummy`, driven by `source/capture/AdDirector.server.luau` only through inputs the production simulation already reads: `Humanoid:Move` (walking, auto-jump onto the shrine), and the `tGrab` / `tAbility` hooks. Every grab, carry, Pounce, knock-loose, Bat Burst, Hex Gust, phase, Lit Fuse burst, ragdoll and effect is the production simulation and presentation. **They are choreographed, not human players**: the "multiplayer chaos" is staged with five real game actors, not five people.
- **Camera.** `source/capture/AdCamera.client.luau` is a cinematic spectator camera (follow / fixed / hold-on-impact, a small FOV punch on heavy hits). It rolls 90° so the landscape Studio viewport records a portrait frame at full resolution; OBS window-captures Studio (unaffected by overlapping windows), crops the viewport (and the Roblox top-bar strip), rotates it back and records 1080×1920 at 60 fps (AMD AMF, HQ). The client measured 59.7 fps with the capture camera running.
- **Clean frame.** The script hides every ScreenGui, the core GUI and chat. **No HUD appears in the ad**; no Studio UI, Explorer, console, cursor, DEV banner or test text is in frame.
- **Monsters shown:** Werewolf, Witch, Ghost, Skeleton, Vampire. None of the five new launch monsters (Mummy, Patchwork, Scarecrow, Gargoyle, Slime) appears.
- **Vampire honesty note:** the Vampire is test-gated in the build (`vampireTest`); it is fully playable in the dev places but not in the current published build. The ad's "DROPS THIS WEEK" is the owner's copy.
- Raw recordings stay local: `C:/Users/rolaa/Videos/SPOOKSIDE_AD01_raw/` (32 takes; `takes.log` names each one).

## Reference translation

From `user references (must look)/` (both reviewed frame by frame): the hero object fills the frame from the first frame, constant motion, a dark stage with one warm hero, and a closing push. Here: a pumpkin-led crowd in frame one, close framing throughout (monsters fill most of the height), the amber pumpkin as the warm hero against the plum/teal night and the moon, and an in-game push-in on the end frame. Their blue crystal look, particle density and branding were not copied.

## Audio

Only project sounds from `assets/audio/review/` (seeded synthesis from the project's own generator, no samples, no music, nothing copyrighted), and only the exact takes the owner approved on the 2026-10-15 listening pass (`assets/audio/audio_approval_2026-10-15.json`; checked file by file). **The mix itself has not been heard by a human** (it was checked by measurement only: peak −1.4 dBFS, RMS −21 dBFS, no clipping), so play the ad once with sound before posting, or mute it under a TikTok sound. Mixed to picture: Lit Fuse sizzle and burst, each monster's ability cue on its identity beat, grab and new-carrier stings, the score ticks while someone carries, the Werewolf's growl and Pounce, a Hex Gust impact on the hit, the Bat Burst (it borrows the Werewolf's air cue in game, too), the clock-tower ticks under the chase, and the bell stinger on the end card.

## Logged, not fixed (none of these is visible in the ad)

- Console: `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` (repeats at join).
- Console: `Insufficent permissions to set DevEnableMouseLockOption` (a client script sets a property it may not).
- Console: `Removed invalid attribute 'Source' from instance ShopKit` (asset attribute).
- The Vampire's Bat Burst has no sound of its own (`MonsterAudioCues` borrows the Werewolf's).
- A dummy left holding the pumpkin keeps bursting and banking score (`BURST on 9002 (score kept: ...)`); expected Lit Fuse behaviour, noted only because it ended a capture round.

## Rebuild

```
blender -b --factory-startup --python marketing/tiktok/ad01/source/edit_ad01.py -- final marketing/tiktok/ad01/SPOOKSIDE_AD01_WhoAreYouPicking.mp4
blender -b --factory-startup --python marketing/tiktok/ad01/source/edit_ad01.py -- clean marketing/tiktok/ad01/SPOOKSIDE_AD01_Clean.mp4
node marketing/tiktok/ad01/source/lettering_ad01.mjs
```

The edit reads the raw recordings from `C:/Users/rolaa/Videos/SPOOKSIDE_AD01_raw/`. To capture more: `rojo build marketing/tiktok/ad01/source/capture.project.json -o ad01-capture.rbxlx`, open it in Studio, Play, then drive `ServerStorage.AdDirector` (spawn / role / give / reset / place / state) and the `ReplicatedStorage.AdCapture` camera attributes from the command bar (see the script headers). The OBS profile and scene collection `SPOOKSIDE_AD01` hold the rotated 1080×1920 capture setup; OBS was switched back to the owner's `Untitled` profile afterwards.
