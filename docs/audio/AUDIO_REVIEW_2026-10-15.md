# Audio review 2026-10-15

**Nobody listened to these sounds.** This review is objective analysis only: every number below was measured by `tools/audio-review/analyze_masters.py` from the WAV files, and every classification comes from those numbers plus the policy defaults listed under Method. No sound is FINAL_CANDIDATE, because that requires a human ear. The best any sound reaches here is **REVIEW (pending human listening)**. Nothing has been uploaded to Roblox.

## Summary

| Classification | Sounds | Files |
|---|---|---|
| FINAL_CANDIDATE | 0 | 0 |
| REVIEW | 82 | 121 |
| TEMP_AUDIO | 33 | 62 |
| REJECT | 0 | 0 |
| **Total** | 115 | 183 |

The 82 REVIEW sounds (121 files) are copied to `assets/audio/review/` (Git LFS) and listed in `assets/audio/audio_manifest.json` with `status: pending-human-review` and `robloxId: 0`. TEMP_AUDIO and REJECT files are not copied; they stay reproducible from the generator branch.

No sound failed a hard objective check (clipping, true peak above âˆ’1 dBTP, DC offset, a truncated tail that would click, a loop seam step), so REJECT is empty. That says the files are technically clean, not that they sound good.

## Source and reproducibility

- Source: branch `origin/cloud/audio-system-v1` (not merged). Its WAV binaries were never pushed (the authoring session could not reach Git LFS), so the 183 masters were regenerated locally by running its `tools/audio/build.py --out <scratch>` with `python -I`, as its README describes.
- Local toolchain: Python 3.12.15, numpy 2.5.4, scipy 1.18.1, soundfile 0.14.0, numba (from requirements).
- **The regenerated files do not match the branch manifest's sha256 values (0 of 183).** The generator promises bit-for-bit output only on the same numpy/scipy/numba versions, which were not pinned. The measured files are therefore this machine's renders; they may differ numerically from the author's. The build's own QA reported 0 flagged files.
- The generator branch's own self-assessment (status/verdict) is recorded in the manifest and used as an input below, not trusted as a listening result.

## Method

Metrics, per file (ranges shown across a sound's takes):

- **Peak dBFS**: sample peak. **TP dBTP**: true peak at 4Ã— oversampling.
- **LUFS-I / LUFS-M max**: ITU-R BS.1770-4 K-weighted integrated (gated) and momentary-max (400 ms) loudness; mono measured as dual-mono (+3 dB), the generator's convention, so its targets stay comparable.
- **Clipped**: samples at |x| â‰¥ 0.9999. **|DC|**: largest per-channel mean.
- **Centroid Hz**: power-weighted spectral centroid of the whole file. **<200 Hz**: share of energy below 200 Hz (phone and tablet speakers reproduce little of it).
- **Attack ms**: 10 % to 90 % rise of the 1 ms RMS envelope before its maximum (onset sharpness).
- **Floor dBFS**: 10th percentile of 20 ms RMS frames inside the active region (first to last sample above âˆ’60 dBFS). For a decaying one-shot this is its quiet tail, not a hiss floor.
- **Head ms / Tail s**: leading and trailing time below âˆ’60 dBFS. **Seam** (loops only): start/end sample jump divided by the 99th-percentile sample step.

Classification rules (objective only):

- **REJECT**: any clipped sample, true peak above âˆ’1 dBTP, |DC| above 0.005, a one-shot whose last 10 ms is louder than âˆ’45 dBFS (truncated tail, clicks), or a loop seam ratio above 1.
- **TEMP_AUDIO**: by policy, synthetic body impacts and footsteps, ambience beds and synthesised music; also anything the generator itself marked PROTOTYPE/TEMP or REVISE.
- **REVIEW**: everything else. Objective checks pass; **pending human listening**.
- **FINAL_CANDIDATE**: never assigned by this tool. Only a human listening pass can promote a REVIEW sound.

Notes in the Why column flag late onsets (over 30 ms of leading silence on UI/SFX), take loudness spreads over 3 LU and UI sounds with over 40 % of their energy below 200 Hz.

Spectrogram sheets (objective renders, not listening verdicts): [UI core](review/ui_core.png), [Mastery and progression](review/mastery_progression.png).

## UI: Ink Snap and button feel (hover, focus, press, back, Ready)

The Ink Snap is the generator's shared material (`ink_snap`): Press_Primary, Select and Ready_Lock are built on it.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_UI_Press_Primary` | 3 | UI | 0.41â€¦0.43 | -9.7â€¦-8.2 | -9.7â€¦-8.2 | -27.0 | -27.0 | 0 | 0.0000 | 470â€¦484 | 27% | 13 | -66â€¦-65 | 0 | 0.13â€¦0.17 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Press_Secondary` | 3 | UI | 0.41â€¦0.42 | -12.3â€¦-10.9 | -12.3â€¦-10.9 | -30.0 | -30.0 | 0 | 0.0000 | 795â€¦823 | 0% | 2â€¦3 | -63â€¦-59 | 0 | 0.18â€¦0.21 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Hover_Subtle` | 3 | UI | 0.31â€¦0.32 | -21.1â€¦-20.7 | -21.0â€¦-20.6 | -38.0 | -38.0 | 0 | 0.0000 | 3540â€¦4064 | 0% | 11â€¦14 | -63â€¦-46 | 0 | 0.23â€¦0.23 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Focus_Controller` | 3 | UI | 0.46â€¦0.50 | -17.9â€¦-16.7 | -17.9â€¦-16.7 | -35.5â€¦-33.0 | -33.0 | 0 | 0.0000 | 1180â€¦1190 | 0% | 15â€¦17 | -45â€¦-40 | 2â€¦3 | 0.21â€¦0.25 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Back` | 2 | UI | 0.46â€¦0.48 | -14.7â€¦-14.6 | -14.7â€¦-14.6 | -30.0 | -30.0 | 0 | 0.0000 | 628â€¦630 | 0% | 40â€¦43 | -61â€¦-51 | 2â€¦3 | 0.19â€¦0.25 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Tab` | 3 | UI | 0.31â€¦0.36 | -9.7â€¦-7.0 | -9.7â€¦-6.9 | -30.0 | -30.0 | 0 | 0.0000 | 2375â€¦2771 | 0% | 0â€¦2 | -66â€¦-60 | 0 | 0.15â€¦0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Select` | 3 | UI | 0.67â€¦0.68 | -12.8â€¦-11.5 | -12.8â€¦-11.5 | -30.5â€¦-30.0 | -27.0 | 0 | 0.0000 | 879 | 0% | 13â€¦14 | -41â€¦-40 | 0 | 0.22â€¦0.24 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Ready_Lock` | 1 | UI | 1.15 | -8.1 | -8.1 | -28.1 | -23.0 | 0 | 0.0000 | 1208 | 0% | 7 | -50 | 0 | 0.12 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## UI: Paper_Open / Paper_Close / Stamp_Hit

**GAP: no dedicated Stamp_Hit master exists.** The runtime cue `UI_Stamp` points at `SPK_UI_Select` as its nearest stand-in and stays silent.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_UI_Open_Panel` | 1 | UI | 0.56 | -14.9 | -14.9 | -32.0 | -30.0 | 0 | 0.0000 | 1342 | 10% | 46 | -60 | 5 | 0.22 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Close_Panel` | 1 | UI | 0.55 | -16.6 | -16.5 | -32.5 | -31.0 | 0 | 0.0000 | 604 | 0% | 29 | -59 | 4 | 0.27 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Mastery candle ignition (candle 1-9, stronger candle 10)

**GAP: the branch has no Mastery candle sounds.** These are the nearest candle-tier masters (`candle_fwoomp` material). Runtime cues `Mastery_CandleLit` and `Mastery_CandleTen` are wired and silent.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_UI_Challenge_Progress` | 1 | UI | 0.76 | -23.2 | -23.2 | -32.5 | -30.0 | 0 | 0.0000 | 740 | 0% | 48 | -51 | 1 | 0.26 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Challenge_Complete` | 1 | UI | 0.92 | -12.2 | -12.1 | -25.7 | -23.0 | 0 | 0.0000 | 943 | 27% | 3 | -58 | 0 | 0.23 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Level_Up` | 1 | UI | 2.08 | -7.2 | -7.2 | -25.2 | -21.3 | 0 | 0.0000 | 862 | 10% | 109 | -47 | 0 | 0.14 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MAP_CS_LanternIgnite` | 1 | SFX | 1.83 | -10.6 | -10.6 | -24.7 | -21.3 | 0 | 0.0000 | 452 | 47% | 242 | -58 | 0 | 0.47 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Monster unlock door

**GAP: no door sound exists** (Yard_DoorWake / Yard_DoorOpen have no master). `Roster_Unlock` uses Reward_Unlock as its source.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_UI_Reward_Unlock` | 1 | UI | 1.77 | -10.1 | -10.0 | -26.8 | -22.1 | 0 | 0.0000 | 908 | 11% | 142 | -44 | 6 | 0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Graduation bell and gate

**GAP: no gate sound exists.** The bells are the nearest stand-ins for `Yard_Bell`.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MAP_CS_BellToll` | 1 | SFX | 6.01 | -11.7 | -11.7 | -23.8 | -19.0 | 0 | 0.0000 | 522 | 1% | 24 | -44 | 0 | 0.57 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MAP_CS_BellStinger` | 1 | SFX | 4.53 | -13.8 | -13.8 | -26.5 | -20.1 | 0 | 0.0000 | 393 | 9% | 179 | -48 | 0 | 0.57 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_AMB_Hub_DistantBell` | 2 | Ambience | 4.86â€¦5.01 | -24.2â€¦-23.7 | -24.2â€¦-23.7 | -36.2â€¦-35.5 | -30.0 | 0 | 0.0000 | 363â€¦550 | 21% | 85â€¦206 | -55â€¦-51 | 1 | 0.87â€¦1.00 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Keep the Pumpkin: pickup, carry, throw, impact

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_KEEP_Pickup` | 3 | SFX | 0.58â€¦0.61 | -8.7â€¦-7.3 | -8.7â€¦-7.3 | -23.1â€¦-23.0 | -21.0 | 0 | 0.0000 | 460â€¦483 | 29% | 1â€¦9 | -59â€¦-53 | 4â€¦6 | 0.19â€¦0.20 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |
| `SPK_KEEP_Carry_Start` | 1 | SFX | 0.93 | -12.9 | -12.9 | -29.0 | -25.0 | 0 | 0.0000 | 826 | 0% | 76 | -56 | 0 | 0.16 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_Carry_Loop_Subtle` | 1 | SFX | 6.00 | -29.6 | -29.6 | -38.0 | -35.2 | 0 | 0.0000 | 726 | 0% | 195 | -44 | 0 | 0.00 | 0.20 | **TEMP_AUDIO** | generator author marked REVISE |
| `SPK_KEEP_QuickThrow` | 2 | SFX | 0.47â€¦0.48 | -10.6â€¦-8.0 | -10.6â€¦-7.6 | -22.0 | -22.0 | 0 | 0.0000 | 3665â€¦3814 | 0% | 74â€¦76 | -63â€¦-60 | 3â€¦4 | 0.14â€¦0.17 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_HeavyThrow_Charge` | 1 | SFX | 1.60 | -16.9 | -16.8 | -28.7 | -26.0 | 0 | 0.0000 | 1670 | 8% | 440 | -44 | 0 | 0.01 | â€“ | **TEMP_AUDIO** | generator author marked REVISE |
| `SPK_KEEP_HeavyThrow_Release` | 1 | SFX | 0.70 | -4.5 | -4.4 | -19.9 | -18.0 | 0 | 0.0000 | 800 | 26% | 7 | -47 | 0 | 0.17 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_Impact_Light` | 3 | SFX | 0.48â€¦0.52 | -7.2â€¦-3.3 | -7.2â€¦-3.3 | -22.2â€¦-22.0 | -22.2â€¦-22.0 | 0 | 0.0000 | 673â€¦947 | 67% | 3â€¦6 | -54â€¦-53 | 0 | 0.09â€¦0.11 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic body impact |
| `SPK_KEEP_Impact_Heavy` | 2 | SFX | 0.62â€¦0.65 | -4.2â€¦-3.3 | -4.2â€¦-3.1 | -21.2â€¦-19.9 | -18.8â€¦-17.5 | 0 | 0.0001 | 539â€¦547 | 55% | 5â€¦32 | -52â€¦-51 | 0 | 0.13â€¦0.14 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic body impact |
| `SPK_KEEP_ForcedDrop` | 1 | SFX | 1.07 | -3.2 | -3.2 | -24.0 | -19.0 | 0 | 0.0000 | 1575 | 12% | 1 | -45 | 0 | 0.12 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic body impact |
| `SPK_KEEP_NewCarrier` | 2 | SFX | 0.54â€¦0.54 | -4.6â€¦-3.7 | -4.6â€¦-3.6 | -18.1â€¦-17.9 | -17.0 | 0 | 0.0000 | 1539â€¦1612 | 18% | 1â€¦119 | -61â€¦-60 | 0 | 0.12â€¦0.13 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_Regrab_SamePlayer` | 1 | SFX | 0.68 | -8.3 | -8.3 | -24.0 | -22.0 | 0 | 0.0000 | 1333 | 27% | 49 | -56 | 0 | 0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_Pumpkin_Appear` | 1 | SFX | 1.75 | -8.5 | -8.5 | -25.5 | -20.1 | 0 | 0.0000 | 1006 | 8% | 109 | -45 | 0 | 0.10 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_Pumpkin_Reset` | 1 | SFX | 1.19 | -8.7 | -8.7 | -23.4 | -22.0 | 0 | 0.0000 | 515 | 37% | 378 | -47 | 4 | 0.13 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_ScoreTick_Subtle` | 4 | SFX | 0.46â€¦0.49 | -22.9â€¦-22.2 | -22.9â€¦-22.1 | -35.0 | -35.0 | 0 | 0.0000 | 1324â€¦1431 | 0% | 1â€¦5 | -59â€¦-45 | 0 | 0.24â€¦0.30 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_LeaderChange` | 1 | SFX | 1.51 | -9.8 | -9.8 | -26.5 | -21.0 | 0 | 0.0000 | 948 | 2% | 115 | -44 | 0 | 0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_LeaderLost` | 1 | SFX | 1.00 | -17.9 | -17.7 | -30.2 | -27.0 | 0 | 0.0000 | 1268 | 0% | 1 | -58 | 0 | 0.17 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Lit Fuse escalation

Stages are loops; the seam ratio column is the start/end sample jump over the 99th percentile sample step (below 1 means no audible-step evidence at the loop point).

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_KEEP_LitFuse_Stage1` | 1 | SFX | 4.00 | -15.4 | -15.4 | -31.0 | -28.9 | 0 | 0.0000 | 369 | 59% | 345 | -41 | 0 | 0.00 | 0.04 | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_LitFuse_Stage2` | 1 | SFX | 3.00 | -14.3 | -14.1 | -27.0 | -26.0 | 0 | 0.0000 | 743 | 43% | 259 | -33 | 0 | 0.00 | 0.81 | **REVIEW** | objective checks pass; pending human listening |
| `SPK_KEEP_LitFuse_Stage3` | 1 | SFX | 2.00 | -10.6 | -10.6 | -23.5 | -22.6 | 0 | 0.0000 | 1159 | 40% | 174 | -31 | 0 | 0.00 | 0.00 | **TEMP_AUDIO** | generator author marked REVISE |
| `SPK_KEEP_LitFuse_Burst` | 1 | SFX | 1.61 | -3.3 | -3.3 | -17.1 | -13.4 | 0 | 0.0000 | 712 | 37% | 17 | -46 | 0 | 0.11 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Monster abilities

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MON_Ghost_Phase_End` | 2 | SFX | 0.83â€¦0.86 | -12.4â€¦-12.2 | -12.4â€¦-12.1 | -23.4 | -22.0 | 0 | 0.0000 | 682â€¦707 | 0% | 39â€¦41 | -49â€¦-47 | 1 | 0.18â€¦0.22 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Ghost_Phase_Loop` | 1 | SFX | 1.20 | -19.6 | -19.6 | -27.0 | -26.5 | 0 | 0.0000 | 2163 | 0% | 30 | -33 | 0 | 0.00 | 0.40 | **TEMP_AUDIO** | generator author marked REVISE |
| `SPK_MON_Ghost_Phase_Start` | 2 | SFX | 0.85â€¦0.85 | -13.9â€¦-12.9 | -13.8â€¦-12.8 | -22.6â€¦-22.5 | -21.1 | 0 | 0.0000 | 963â€¦1022 | 0% | 100â€¦104 | -51â€¦-49 | 0 | 0.17â€¦0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Skeleton_RattleApart_Burst` | 2 | SFX | 0.66â€¦0.69 | -12.8â€¦-11.5 | -12.8â€¦-11.4 | -26.5â€¦-26.4 | -24.0 | 0 | 0.0000 | 1965â€¦1966 | 0% | 0â€¦2 | -51â€¦-50 | 0 | 0.14â€¦0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Skeleton_RattleApart_Reform` | 2 | SFX | 0.57 | -3.4â€¦-3.3 | -3.4â€¦-3.2 | -18.7â€¦-18.4 | -18.6â€¦-18.0 | 0 | 0.0000 | 1588â€¦1714 | 10% | 67â€¦150 | -59â€¦-51 | 4â€¦79 | 0.12â€¦0.14 | â€“ | **REVIEW** | objective checks pass; pending human listening; SPK_MON_Skeleton_RattleApart_Reform_02_v01: 79 ms leading silence (late onset) |
| `SPK_MON_Skeleton_RattleApart_Start` | 2 | SFX | 0.69â€¦0.70 | -8.9â€¦-8.7 | -8.8â€¦-8.5 | -19.8â€¦-19.6 | -19.0 | 0 | 0.0000 | 1826â€¦1959 | 0% | 105â€¦316 | -50â€¦-50 | 0 | 0.15â€¦0.17 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Werewolf_Pounce_Air` | 2 | SFX | 0.64â€¦0.67 | -10.2â€¦-8.3 | -10.2â€¦-8.3 | -22.9â€¦-22.7 | -22.0 | 0 | 0.0000 | 899â€¦913 | 5% | 137â€¦189 | -58â€¦-57 | 6â€¦12 | 0.17â€¦0.20 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Werewolf_Pounce_Hit` | 2 | SFX | 0.44â€¦0.44 | -3.3 | -3.2â€¦-3.2 | -19.1â€¦-18.6 | -19.1â€¦-18.6 | 0 | 0.0001 | 1924â€¦2177 | 17% | 4â€¦7 | -59â€¦-59 | 0 | 0.13â€¦0.13 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic body impact |
| `SPK_MON_Werewolf_Pounce_Land` | 3 | SFX | 0.46â€¦0.48 | -4.6â€¦-3.0 | -4.5â€¦-3.0 | -20.4â€¦-19.0 | -20.4â€¦-19.0 | 0 | 0.0000 | 1418â€¦1744 | 49% | 1â€¦7 | -56â€¦-54 | 0 | 0.09â€¦0.13 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic body impact |
| `SPK_MON_Werewolf_Pounce_Start` | 2 | SFX | 0.55â€¦0.55 | -7.6â€¦-5.9 | -7.6â€¦-5.9 | -23.1â€¦-23.0 | -21.0 | 0 | 0.0000 | 210â€¦374 | 86% | 31â€¦34 | -63â€¦-62 | 3â€¦4 | 0.16â€¦0.16 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |
| `SPK_MON_Witch_HexGust_Cast` | 2 | SFX | 1.21â€¦1.31 | -11.4â€¦-8.4 | -11.3â€¦-8.3 | -24.6â€¦-24.3 | -21.2 | 0 | 0.0000 | 1153â€¦1301 | 0% | 210â€¦217 | -41â€¦-39 | 4â€¦5 | 0.10â€¦0.22 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Witch_HexGust_Impact` | 2 | SFX | 1.14â€¦1.14 | -7.0â€¦-6.6 | -7.0â€¦-6.6 | -23.4â€¦-23.3 | -19.0 | 0 | 0.0000 | 939â€¦947 | 0% | 6â€¦7 | -40â€¦-39 | 0 | 0.17â€¦0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Witch_HexGust_Travel` | 2 | SFX | 0.77â€¦0.78 | -10.6â€¦-9.8 | -10.3â€¦-9.7 | -23.2â€¦-23.1 | -21.0 | 0 | 0.0000 | 1678â€¦1837 | 9% | 120â€¦238 | -52â€¦-51 | 8â€¦9 | 0.18â€¦0.19 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Monster presentation (select, spawn, result pose)

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MON_Ghost_ResultPose` | 1 | SFX | 1.48 | -14.4 | -14.4 | -26.6 | -22.0 | 0 | 0.0000 | 1232 | 2% | 256 | -44 | 1 | 0.21 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Ghost_Select` | 1 | UI | 1.45 | -19.5 | -19.4 | -29.4 | -25.0 | 0 | 0.0000 | 1241 | 0% | 151 | -45 | 0 | 0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Ghost_Spawn` | 1 | SFX | 1.50 | -16.5 | -16.4 | -26.8 | -23.1 | 0 | 0.0000 | 1221 | 0% | 51 | -45 | 1 | 0.14 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Skeleton_ResultPose` | 1 | SFX | 1.46 | -10.9 | -10.7 | -25.9 | -22.0 | 0 | 0.0000 | 1082 | 21% | 254 | -62 | 0 | 0.28 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Skeleton_Select` | 1 | UI | 0.62 | -13.2 | -13.1 | -27.0 | -25.0 | 0 | 0.0000 | 2126 | 0% | 31 | -49 | 0 | 0.20 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Skeleton_Spawn` | 1 | SFX | 0.68 | -12.2 | -12.1 | -24.3 | -23.0 | 0 | 0.0000 | 1794 | 9% | 126 | -46 | 0 | 0.19 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Werewolf_ResultPose` | 1 | SFX | 1.48 | -11.3 | -11.2 | -26.3 | -22.0 | 0 | 0.0000 | 954 | 9% | 125 | -56 | 0 | 0.19 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Werewolf_Select` | 1 | UI | 1.41 | -14.7 | -14.6 | -29.0 | -25.0 | 0 | 0.0000 | 1118 | 2% | 155 | -58 | 0 | 0.19 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Werewolf_Spawn` | 1 | SFX | 1.47 | -13.0 | -13.0 | -26.9 | -23.1 | 0 | 0.0000 | 1149 | 7% | 59 | -57 | 1 | 0.10 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Witch_ResultPose` | 1 | SFX | 1.57 | -12.6 | -12.6 | -25.4 | -22.2 | 0 | 0.0000 | 938 | 1% | 219 | -40 | 6 | 0.21 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Witch_Select` | 1 | UI | 1.62 | -17.2 | -17.2 | -28.1 | -25.1 | 0 | 0.0000 | 953 | 0% | 232 | -41 | 0 | 0.24 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MON_Witch_Spawn` | 1 | SFX | 1.68 | -12.3 | -12.3 | -26.7 | -23.3 | 0 | 0.0000 | 958 | 0% | 61 | -41 | 1 | 0.22 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Monster footsteps

Synthetic footsteps default to TEMP_AUDIO by policy.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MON_Ghost_Footstep` | 4 | SFX | 0.52 | -25.5â€¦-23.9 | -25.2â€¦-23.8 | -39.3â€¦-39.0 | -37.0 | 0 | 0.0000 | 1917â€¦2030 | 0% | 35â€¦54 | -58â€¦-52 | 6â€¦9 | 0.04â€¦0.06 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic footstep |
| `SPK_MON_Skeleton_Footstep` | 4 | SFX | 0.15 | -14.9â€¦-13.7 | -14.9â€¦-13.6 | -33.0 | -33.0 | 0 | 0.0000 | 765â€¦804 | 0% | 5 | -48â€¦-48 | 0 | 0.05â€¦0.05 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic footstep |
| `SPK_MON_Werewolf_Footstep` | 4 | SFX | 0.14â€¦0.14 | -16.1â€¦-12.1 | -16.0â€¦-12.1 | -33.0 | -33.0 | 0 | 0.0000 | 1258â€¦1625 | 0% | 1â€¦2 | -40â€¦-39 | 0 | 0.06â€¦0.07 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic footstep |
| `SPK_MON_Witch_Footstep` | 4 | SFX | 0.15 | -16.7â€¦-14.5 | -16.7â€¦-14.4 | -34.0 | -34.0 | 0 | 0.0000 | 807â€¦851 | 7% | 12â€¦23 | -44â€¦-41 | 3â€¦4 | 0.03â€¦0.03 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic footstep |

## Match lifecycle

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MATCH_Countdown_1` | 1 | SFX | 0.81 | -3.6 | -3.6 | -24.3 | -20.0 | 0 | 0.0000 | 1002 | 1% | 3 | -50 | 0 | 0.12 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Countdown_2` | 1 | SFX | 0.84 | -5.7 | -5.6 | -24.5 | -20.5 | 0 | 0.0000 | 919 | 26% | 7 | -52 | 0 | 0.15 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Countdown_3` | 1 | SFX | 0.83 | -4.7 | -4.7 | -25.0 | -21.0 | 0 | 0.0000 | 1466 | 1% | 6 | -51 | 0 | 0.14 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_End` | 1 | SFX | 3.38 | -8.3 | -8.3 | -22.7 | -16.0 | 0 | 0.0000 | 394 | 11% | 4 | -46 | 0 | 0.48 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Final10` | 1 | SFX | 1.40 | -10.0 | -9.9 | -22.9 | -20.0 | 0 | 0.0000 | 1363 | 1% | 283 | -50 | 0 | 0.14 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Final10_Tick` | 2 | SFX | 0.47â€¦0.49 | -14.0â€¦-13.9 | -14.0â€¦-13.9 | -27.0 | -27.0 | 0 | 0.0000 | 555â€¦589 | 0% | 1 | -46â€¦-46 | 0 | 0.23â€¦0.26 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Final30` | 1 | SFX | 3.26 | -14.1 | -14.1 | -25.3 | -21.3 | 0 | 0.0000 | 453 | 0% | 348 | -45 | 12 | 0.53 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Intermission_Start` | 1 | UI | 1.72 | -18.3 | -18.3 | -30.6 | -27.0 | 0 | 0.0000 | 1261 | 1% | 54 | -58 | 15 | 0.19 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Live_Start` | 1 | SFX | 1.78 | -5.7 | -5.6 | -22.5 | -16.0 | 0 | 0.0000 | 887 | 3% | 4 | -38 | 0 | 0.20 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Loadout_Open` | 1 | UI | 1.61 | -14.3 | -14.2 | -28.9 | -25.1 | 0 | 0.0000 | 985 | 0% | 142 | -40 | 3 | 0.21 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_PlayNext` | 1 | UI | 0.92 | -11.7 | -11.7 | -27.5 | -24.0 | 0 | 0.0000 | 1304 | 0% | 6 | -56 | 0 | 0.12 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Ready_All` | 1 | UI | 1.48 | -14.3 | -14.1 | -25.4 | -23.0 | 0 | 0.0000 | 1095 | 0% | 87 | -60 | 0 | 0.21 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_ReturnSocial` | 1 | UI | 1.84 | -15.7 | -15.6 | -28.9 | -26.1 | 0 | 0.0000 | 1069 | 0% | 162 | -64 | 8 | 0.31 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Rewards` | 1 | UI | 1.61 | -13.7 | -13.7 | -30.2 | -25.1 | 0 | 0.0000 | 1172 | 5% | 93 | -45 | 5 | 0.12 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_MATCH_Scoreboard` | 1 | UI | 0.88 | -15.6 | -15.5 | -30.0 | -27.2 | 0 | 0.0000 | 2486 | 0% | 80 | -51 | 9 | 0.20 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Countdown_Tick` | 2 | UI | 0.44â€¦0.44 | -13.9â€¦-13.6 | -13.8â€¦-13.6 | -27.0 | -27.0 | 0 | 0.0000 | 885 | 0% | 1 | -61 | 0 | 0.19â€¦0.19 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Countdown_Final` | 1 | UI | 1.07 | -11.4 | -11.4 | -29.4 | -24.0 | 0 | 0.0000 | 1245 | 0% | 1 | -40 | 0 | 0.21 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_MatchFound` | 1 | UI | 1.75 | -17.5 | -17.4 | -27.7 | -24.0 | 0 | 0.0000 | 777 | 0% | 251 | -38 | 0 | 0.28 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## Tutorial

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_YARD_Tutorial_Hint` | 1 | UI | 1.08 | -21.1 | -20.9 | -33.1 | -30.2 | 0 | 0.0000 | 898 | 0% | 49 | -43 | 4 | 0.27 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_YARD_Tutorial_Objective` | 1 | UI | 1.08 | -13.1 | -12.3 | -27.4 | -25.0 | 0 | 0.0000 | 1299 | 0% | 3 | -59 | 0 | 0.30 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_YARD_Tutorial_StepComplete` | 1 | UI | 1.27 | -10.1 | -10.1 | -28.2 | -23.0 | 0 | 0.0000 | 1248 | 0% | 6 | -44 | 0 | 0.17 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## The Yard

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_AMB_Yard_Bed` | 1 | Ambience | 60.00 | -11.9 | -11.9 | -28.0 | -20.0 | 0 | 0.0000 | 961 | 57% | 4233 | -38 | 0 | 0.00 | 0.08 | **TEMP_AUDIO** | default TEMP family: ambience bed |
| `SPK_AMB_Yard_FenceCreak` | 2 | Ambience | 2.06â€¦2.11 | -16.7â€¦-16.6 | -16.7â€¦-16.6 | -33.9â€¦-33.8 | -31.1â€¦-31.0 | 0 | 0.0000 | 765â€¦798 | 2% | 216â€¦251 | -64â€¦-63 | 36â€¦37 | 0.72â€¦0.83 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |
| `SPK_YARD_Scarecrow_Tumble` | 2 | SFX | 0.68 | -8.1â€¦-6.8 | -8.1â€¦-6.7 | -23.9 | -21.0 | 0 | 0.0000 | 1022â€¦1134 | 4% | 0â€¦2 | -56â€¦-52 | 0 | 0.12â€¦0.14 | â€“ | **TEMP_AUDIO** | default TEMP family: synthetic body impact |

## Hub

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_AMB_Hub_Bed` | 1 | Ambience | 60.00 | -7.8 | -7.8 | -27.0 | -22.7 | 0 | 0.0000 | 1275 | 42% | 3453 | -35 | 0 | 0.00 | 0.14 | **TEMP_AUDIO** | default TEMP family: ambience bed |
| `SPK_AMB_Hub_LeafRustle` | 3 | Ambience | 1.94â€¦2.23 | -20.3â€¦-17.4 | -20.1â€¦-17.4 | -34.0â€¦-33.5 | -31.2â€¦-31.0 | 0 | 0.0000 | 3175â€¦3204 | 1% | 247â€¦440 | -64â€¦-62 | 29â€¦54 | 0.73â€¦0.83 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |
| `SPK_AMB_Hub_WindChime` | 2 | Ambience | 3.62â€¦4.00 | -27.9â€¦-25.0 | -27.9â€¦-25.0 | -34.4â€¦-34.2 | -31.2â€¦-31.0 | 0 | 0.0000 | 1406â€¦2173 | 0% | 304â€¦442 | -60â€¦-51 | 0â€¦1 | 1.07â€¦1.16 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_AMB_Hub_WoodCreak` | 3 | Ambience | 1.90â€¦2.12 | -17.6â€¦-14.8 | -17.6â€¦-14.8 | -34.3â€¦-33.7 | -31.1â€¦-31.0 | 0 | 0.0000 | 604â€¦678 | 4% | 117â€¦246 | -64â€¦-61 | 33â€¦40 | 0.73â€¦0.83 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |

## Ambience: Crooked Suburb

Ambience beds default to TEMP_AUDIO by policy.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_AMB_CrookedSuburb_Bed` | 1 | Ambience | 60.00 | -8.7 | -8.6 | -26.0 | -20.6 | 0 | 0.0000 | 2341 | 23% | 27314 | -40 | 0 | 0.00 | 0.15 | **TEMP_AUDIO** | default TEMP family: ambience bed |
| `SPK_AMB_CrookedSuburb_DistantDoor` | 2 | Ambience | 2.38â€¦2.42 | -22.9â€¦-21.9 | -22.9â€¦-21.9 | -33.9 | -31.0 | 0 | 0.0000 | 287â€¦302 | 1% | 3â€¦40 | -69â€¦-62 | 520 | 0.79â€¦0.85 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |
| `SPK_AMB_CrookedSuburb_SignCreak` | 2 | Ambience | 2.44â€¦2.53 | -27.1â€¦-26.0 | -27.0â€¦-25.9 | -33.4â€¦-32.9 | -30.1â€¦-30.0 | 0 | 0.0000 | 1952â€¦1959 | 0% | 31â€¦76 | -70â€¦-69 | 92 | 0.89â€¦0.97 | â€“ | **TEMP_AUDIO** | generator marked PROTOTYPE/TEMP |
| `SPK_AMB_CrookedSuburb_Town` | 1 | Ambience | 40.00 | -11.2 | -11.2 | -30.0 | -19.0 | 0 | 0.0000 | 542 | 36% | 382 | -37 | 0 | 0.00 | 0.13 | **TEMP_AUDIO** | default TEMP family: ambience bed |
| `SPK_AMB_CrookedSuburb_Woods` | 1 | Ambience | 40.00 | -12.1 | -11.8 | -29.0 | -24.7 | 0 | 0.0000 | 3081 | 7% | 9234 | -47 | 0 | 0.00 | 0.28 | **TEMP_AUDIO** | default TEMP family: ambience bed |

## Music

Synthesised music defaults to TEMP_AUDIO by policy.

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MAP_CS_IntroSting` | 1 | Music | 3.72 | -11.8 | -11.8 | -23.7 | -19.0 | 0 | 0.0000 | 826 | 14% | 6 | -40 | 0 | 0.60 | â€“ | **TEMP_AUDIO** | default TEMP family: synthesised music |
| `SPK_MAP_CS_OutroSting` | 1 | Music | 3.54 | -10.3 | -10.3 | -23.9 | -20.2 | 0 | 0.0000 | 348 | 39% | 894 | -43 | 0 | 0.49 | â€“ | **TEMP_AUDIO** | default TEMP family: synthesised music |
| `SPK_MATCH_Top3_First` | 1 | Music | 3.01 | -5.7 | -5.7 | -21.9 | -17.1 | 0 | 0.0000 | 1025 | 16% | 385 | -39 | 32 | 0.17 | â€“ | **TEMP_AUDIO** | default TEMP family: synthesised music |
| `SPK_MATCH_Top3_Second` | 1 | Music | 1.95 | -8.5 | -8.5 | -24.2 | -20.1 | 0 | 0.0000 | 850 | 26% | 207 | -46 | 32 | 0.20 | â€“ | **TEMP_AUDIO** | default TEMP family: synthesised music |
| `SPK_MATCH_Top3_Third` | 1 | Music | 1.64 | -9.7 | -9.7 | -24.8 | -22.0 | 0 | 0.0000 | 826 | 30% | 244 | -57 | 24 | 0.16 | â€“ | **TEMP_AUDIO** | default TEMP family: synthesised music |
| `SPK_MUS_Motif_Sketch` | 1 | Music | 21.50 | -10.5 | -10.4 | -24.9 | -21.0 | 0 | 0.0000 | 1471 | 2% | 1491 | -38 | 8 | 0.80 | â€“ | **TEMP_AUDIO** | default TEMP family: synthesised music |

## Other UI

| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_UI_Coin_Gain` | 4 | UI | 0.43â€¦0.51 | -17.5â€¦-14.8 | -17.5â€¦-14.8 | -31.6â€¦-29.0 | -29.0 | 0 | 0.0000 | 1909â€¦2193 | 0% | 2â€¦3 | -49â€¦-45 | 0 | 0.14â€¦0.23 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Error` | 1 | UI | 0.51 | -15.2 | -15.2 | -29.6 | -28.0 | 0 | 0.0000 | 532 | 0% | 2 | -52 | 0 | 0.22 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Leader_Change` | 1 | UI | 0.65 | -13.1 | -13.1 | -28.2 | -26.0 | 0 | 0.0000 | 786 | 27% | 167 | -57 | 8 | 0.23 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Save` | 1 | UI | 0.58 | -19.8 | -19.7 | -32.3 | -31.0 | 0 | 0.0000 | 1672 | 0% | 62 | -52 | 3 | 0.22 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Score_Gain` | 4 | UI | 0.54â€¦0.57 | -22.5â€¦-19.8 | -22.5â€¦-19.8 | -33.1â€¦-32.7 | -31.0 | 0 | 0.0000 | 660â€¦664 | 0% | 4â€¦10 | -53â€¦-45 | 0 | 0.27â€¦0.29 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Success` | 1 | UI | 0.91 | -13.5 | -13.5 | -30.2 | -26.0 | 0 | 0.0000 | 775 | 0% | 13 | -53 | 0 | 0.18 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Toast` | 1 | UI | 1.08 | -21.5 | -21.5 | -31.5 | -29.2 | 0 | 0.0000 | 756 | 0% | 52 | -45 | 5 | 0.26 | â€“ | **REVIEW** | objective checks pass; pending human listening |
| `SPK_UI_Warning` | 1 | UI | 0.66 | -16.3 | -16.3 | -30.5 | -27.0 | 0 | 0.0000 | 356 | 0% | 1 | -49 | 0 | 0.20 | â€“ | **TEMP_AUDIO** | generator author marked REVISE |
| `SPK_UI_XP_Gain` | 3 | UI | 0.69â€¦0.71 | -16.7â€¦-16.2 | -16.6â€¦-16.2 | -35.4â€¦-33.9 | -31.0 | 0 | 0.0000 | 908â€¦1118 | 0% | 1 | -51â€¦-42 | 0 | 0.21â€¦0.27 | â€“ | **REVIEW** | objective checks pass; pending human listening |

## What needs a human ear

Before any id goes into `src/shared/Audio/SoundRegistry.luau`, a person must listen, on a phone speaker and on headphones, and decide:

1. **The Ink Snap family** (Press_Primary, Press_Secondary, Back, Tab, Select, Ready_Lock): does it read as paper and ink, not a generic click; is it tiring at 20 presses a minute; Press_Primary has the lowest spectral centroid of the UI set (about 470 Hz, 27 % of its energy below 200 Hz), so check it on a phone speaker; Ready_Lock runs 1.15 s, long for a confirm.
2. **Hover and focus** (Hover_Subtle, Focus_Controller): quiet enough under the throttle (at most 3 hovers per 0.6 s sweep, focus only where it settles)?
3. **Paper open / close**: do they match the panel motion (paper slide, unfold)?
4. **Progression stand-ins** (Challenge_Complete, Level_Up, Reward_Unlock, LanternIgnite, the bells): good enough as Mastery candle / candle 10 / unlock / graduation stand-ins, or must dedicated sounds be made (the GAPs above)?
5. **Pumpkin and Lit Fuse**: is the fuse escalation legible (Stage1 â†’ 3 loops, then the burst) and does Stage 3 (generator: REVISE) need rework?
6. **Abilities and match lifecycle**: Witch, Ghost and Skeleton ability starts; countdown 3/2/1, GO, final 30/10, end.
7. **Everything TEMP_AUDIO** needs replacement by recorded or professionally designed audio before launch: footsteps, body impacts, ambience beds, music.

Listening protocol: import a REVIEW master locally in Studio (no upload) or play the WAV; mark the result in `assets/audio/audio_manifest.json` (status `approved` or `rejected`); only after approval upload it and put the id in the registry and the manifest (`tools/tests/ui-static-checks.mjs` rule 14 checks they agree).

## Listening pass (for the owner)

A private listening sheet holds all 82 REVIEW sounds (121 takes): https://claude.ai/artifact/7HYtGgP2GmwazZmvzaaoMj. Play each take, click the take to ship, then mark the sound Approve, Needs work or Reject (with an optional note). Verdicts save in the sheet's own store (`verdicts/<sound name>`: `verdict`, `take`, `note`), where Claude reads them. Only sounds marked Approve, and only the chosen take, get uploaded under RolaWorks and wired in through `Shared/Audio/SoundRegistry` (the only place an audio asset id lives). Until that pass, every cue stays silent.
