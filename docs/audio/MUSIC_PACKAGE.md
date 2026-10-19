# SPOOKSIDE music package (launch)

Original music for the private launch, rendered by pure synthesis (no samples, no soundfonts). The binding brief is `MUSIC_DESIGN.md`. All source (instruments, score data, render and analysis scripts) lives in `tools/music/`; the rendered masters are in `assets/audio/music/masters/` (Git LFS) and are indexed by `assets/audio/music/music_manifest.json` (`robloxId` is `0` until the owner uploads; `status` is `rendered`).

Nothing here has been uploaded to Roblox and no listening review has happened yet: everything was checked numerically (see "Self-review"), not by ear. A human listen is the remaining gate before upload.

## Re-rendering

```
node tools/music/render.mjs                 # every cue
node tools/music/render.mjs SS_Hub_Theme    # one or more stems
node tools/music/analyze.mjs                # measure masters, rewrite music_manifest.json, print the table
node tools/music/selftest.mjs SS_Hub_Theme  # instrument sanity + score event sanity
```

Renders are deterministic (humanisation is hashed from track, beat and pitch, not random), so the same source gives the same WAV. A loop renders in about 10 to 30 s.

## Toolkit (`tools/music/`)

| File | Role |
|---|---|
| `lib/dsp.mjs` | sample rate, hash/PRNG, RBJ biquads, Freeverb-style stereo reverb, WAV encode/decode |
| `lib/instruments.mjs` | the palette: `celesta` (FM bell), `musicbox` (tine partials + comb click), `marimba` (modal, `xylo` option), `pizz` and `upright` (Karplus-Strong with fractional-delay tuning), `clarinet` (odd harmonics, breath, delayed vibrato; `bass` option), `strings` (detuned saws), `choir` (saws through "oo" formants 300/870/2240 Hz), `theremin` (vibrato, portamento `from`, `bend`), `piano` (felt-muted, inharmonic), `kick`, `brush`, `snap`, `clap`, `shaker`, `tom`, `woodblock`, `warpbell` (pitch-bent FM), `toll` (inharmonic church bell), `creak` |
| `lib/theory.mjs` | note names, chord parsing, compact note strings (`"D5:.5 F5:.5 E5:1 r:1"`), harmony strings (`"Dm Bb Gm+A"`), step patterns and arpeggios |
| `lib/patterns.mjs` | bass lines (root-fifth, walking, waltz), pads, stabs |
| `lib/mixer.mjs` | scheduler (swing warp, hashed timing/velocity humanisation), per-track pan/send/filter, reverb, loop fold, master chain |
| `lib/loudness.mjs` | BS.1770 K-weighted gated LUFS, 4x oversampled true peak, bus compressor, lookahead limiter (circular for loops) |
| `scores/*.mjs` | one file per cue family; `scores/index.mjs` is the registry |
| `render.mjs`, `analyze.mjs`, `selftest.mjs` | CLI |

How seamless loops work: the cue is rendered into a buffer of loop length plus a 6 s tail (all notes and the reverb ring on), the tail is folded back onto the head (`out[i] += out[loopLen + i]`), so the start already contains the previous pass's decay. Notes humanised to before the downbeat wrap to the loop end. The high-pass, compressor and limiter then run on a three-times-repeated copy and keep the middle copy, so their state is continuous across the seam. Loop length is an exact whole number of bars in samples (`round(bars * beatsPerBar * 60 / bpm * 44100)`).

Master chain per cue: 32 Hz high-pass, 2:1 glue compressor, gain to the LUFS target, 4 ms lookahead limiter, iterated until the oversampled true peak is at most -1 dBTP and loudness is within about 0.3 LU of the target.

## The Curl in the package

`D5 F5 E5 A4 C#5 D5` with lengths 0.5, 0.5, 1, 1.5, 0.5, 1. Forms used: plain (Hub, Keep, Shop, MonsterSelect, stings), inverted answer `D5 B4 C5 G5 E5 D5` (Hub bar 11, Keep bar 17, MonsterSelect), F-major version `F5 A5 G5 C5 E5 F5` (Yard, Hub A'), augmented x2 (Hub bridge, Ranked head and S3, RankUp), diminished to 16ths (Keep Hot, MonsterSelect finale, TopKeepers, Ready), Phrygian `D Eb D A C# D` (Ranked), tritone lean with G#4 for A4 in the third bar of a phrase (Keep bar 27).

## Cues

Bar numbers below are 1-based; the score files count bars from 0.

### SS_Hub_Theme (D minor, 100 BPM, swing 0.10, 40 bars, 96.0 s, -20 LUFS)
- Bars 1-8 A: Curl on celesta, answer phrases, F-major lean in the second phrase; sparse pizz, upright bass root-fifth, brushed kit, soft kick.
- Bars 9-16 B (relative major, F): clarinet melody containing the inverted answer (bar 11), walking bass, snaps on 2 and 4, muted piano comping, celesta sparkle dyads.
- Bars 17-24 A': Curl on marimba (F-major Curl in bars 21-22), clarinet countermelody, choir "oo", piano.
- Bars 25-28 bridge: augmented Curl on bass clarinet, choir swell, crescendo of brushes, pizz riser, celesta run.
- Bars 29-32 breakdown: music box alone (Curl, then fragments over a rocking left hand).
- Bars 33-40 return: celesta + marimba melody (an octave apart), clarinet countermelody, full kit, turnaround on the dominant with the leading tone into bar 1.

### SS_Yard_Theme (F major, 92 BPM, straight, 32 bars, 83.5 s, -20 LUFS)
Major Curl on music box and marimba; no drum kit (light shaker only). A (1-8) music box over marimba off-beat dyads, pizz bounce, plucked bass; B (9-16) marimba melody with music-box twinkles; A' (17-24) music box again over soft piano, retargeted to Gm in bar 23; C (25-32) call (music box) and response (marimba), busier shaker, closes on C into the loop.

### SS_Keep_Normal / SS_Keep_Hot (D minor, 128 BPM, 32 bars, 60.000 s each, -18 LUFS)
Both are built from the same score: same key, tempo, harmony (four 8-bar sections), bass, pizz 8th ostinato, kick (drops out in bars 17-20 for a breather) and snaps. Because humanisation is hashed from the event, the shared notes are bit-identical in timing, so the two crossfade on the same time position. Normal adds the clarinet Curl every 8 bars (plain, extended, inverted answer, tritone-lean variant), bass clarinet pedal, marimba counter-line (sections 2 and 4), muted piano stabs (section 3) and celesta sparkles. Hot is Normal plus 16th shaker, claps on 2 and 4, toms with a fill at the end of every 4 bars, the Curl an octave up on celesta at bars 1/9/17/25, the Curl in 16ths on celesta every 8 bars, and theremin swoops into each section.

### SS_Shop_Theme (D minor waltz, 84 BPM, 3/4, 30 bars, 64.3 s, -20 LUFS)
A (1-8) music box Curl (the A4 crosses the bar line), piano oom-pah-pah, creaky plucked bass, ticking woodblock (tock on 1, tick on 2 and 3), a faint filtered-noise creak at each section start. B (9-16) piano melody in F, sustained clarinet thirds, light pizz. A' (17-24) muted piano Curl with music-box twinkles. Tag (25-30) through Em7b5 and the dominant back to the loop.

### SS_MonsterSelect (D minor, 120 BPM, 16 bars, 32.0 s, -18 LUFS)
Builds inside the loop: bars 1-4 toms, sparse pizz, a warped bell strike, three-note Curl fragment; 5-8 bass, kick, snaps, celesta Curl then inverted fragment; 9-12 shaker, claps, marimba ostinato, clarinet Curl and inverted answer; 13-16 Curl in 16ths on celesta over the clarinet, descending tom runs, rising celesta arpeggio and bell into the loop point.

### SS_Ranked_Theme (D minor with Phrygian Eb, 116 BPM, 31 bars, 64.1 s, -18 LUFS)
Head (1-8) augmented Curl on bass clarinet then strings, tolling bell on D (Eb in bar 7), choir; (9-16) tight toms, pizz 8ths, pulsing bass, Phrygian Curl on bass clarinet, warped-bell 16th Curl; (17-24) strings and bass clarinet in octaves on the augmented Curl, clarinet line above; (25-31) development with the plain Curl on clarinet, 16th Curl on the warped bell, tom roll, and a tolled pickup that rings across the loop point.

### Stings (one-shots)
| Stem | Length | Content |
|---|---|---|
| SS_Ready_Sting | 1.7 s | Curl in 16ths on celesta (D major), pizz D chord, bass, snap, celesta D6 ring |
| SS_Results_TopKeepers | 7.2 s | D minor Curl with drum roll, A-major celesta flourish, major Curl in 16ths, Picardy: held D major with choir, strings, tolled bell and warped bell |
| SS_Results_Finish | 5.4 s | Music-box and marimba Curl in D minor, Bb to C, resolving to a held F major with piano, music box shimmer |
| SS_Results_Practice | 4.0 s | Music-box twinkle in F, marimba "ta", a descending pizz "boop", a shrugging Bb to A |
| SS_LevelUp_Sting (optional) | 2.6 s | Rising D major arpeggio, chord hit, warped bell, shimmer |
| SS_Unlock_Sting (optional) | 1.9 s | G to D music-box "ding-ding", woodblock, sparkle |
| SS_Mastery_Sting (optional) | 4.4 s | Marimba roll, major Curl on celesta and clarinet, choir D major with bell |
| SS_RankUp_Sting (optional) | 6.0 s | Tolled bell, augmented Curl on strings and clarinet, tom run, D major landing |
| SS_Graduation_Sting (optional) | 9.6 s | Fanfare: Curl, Curl a fourth up, A-major flourish and tom roll, long D major with choir, strings, bells |

Not made: `SS_FirstKnock_Theme` (the director falls back to the Yard theme, as the brief allows).

## Self-review

Nobody has listened to these. Checks run instead:
- Every instrument renders finite, non-silent audio (`selftest.mjs`); tuned voices measured within a few cents of target by autocorrelation (pizz, bass, clarinet, marimba).
- Lint in `render.mjs`: every melodic note of the melody tracks is in the cue's scale (0 out of scale in all cues); long strong-beat non-chord tones are counted (a handful per cue, these are passing or suspension colour, not errors).
- No clipping (0 samples at full scale in every file), true peak at most -1 dBTP everywhere.
- Section energy varies in every loop (per-4-bar RMS in the table below), none is static; the quietest 1 s window of each loop is between -24 and -30 dBFS RMS, so there is no dropout.
- Seam: |last - first| is within about 2x the typical neighbouring-sample step in every loop. The head-versus-tail 5 ms RMS difference of a few dB in Yard, Keep, Ranked is the downbeat onset (kick or bass attack at sample 0), not a level dip; the fold means the previous pass's decay is already present at the head.

## Analysis table (`node tools/music/analyze.mjs`)

| Stem | Dur s | Loop | BPM | Bars | LUFS | TP dBTP | Peak dBFS | Seam jump | Typ. step | Seam RMS d dB | Clips | MB |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| SS_Hub_Theme | 96 | yes | 100 | 40 | -20 | -5.62 | -5.62 | 0.01062 | 0.01093 | -1.28 | 0 | 16.15 |
| SS_Yard_Theme | 83.478 | yes | 92 | 32 | -20 | -6.1 | -6.22 | 0.03113 | 0.01927 | 4.79 | 0 | 14.04 |
| SS_Keep_Normal | 60 | yes | 128 | 32 | -18 | -1.63 | -1.7 | 0.07181 | 0.03489 | 4.59 | 0 | 10.09 |
| SS_Keep_Hot | 60 | yes | 128 | 32 | -18 | -2.34 | -2.34 | 0.04013 | 0.04975 | 2.15 | 0 | 10.09 |
| SS_Shop_Theme | 64.286 | yes | 84 | 30 | -20 | -3.87 | -3.87 | 0.00406 | 0.0087 | 0.64 | 0 | 10.81 |
| SS_MonsterSelect | 32 | yes | 120 | 16 | -18 | -3.79 | -3.88 | 0.01712 | 0.01236 | -3.1 | 0 | 5.38 |
| SS_Ready_Sting | 1.7 | no | 120 | - | -17 | -6.21 | -6.53 | - | - | - | 0 | 0.29 |
| SS_Results_TopKeepers | 7.2 | no | 120 | - | -17.01 | -1.01 | -1.01 | - | - | - | 0 | 1.21 |
| SS_Results_Finish | 5.4 | no | 108 | - | -17.01 | -1.05 | -1.51 | - | - | - | 0 | 0.91 |
| SS_Results_Practice | 4 | no | 120 | - | -17 | -4.96 | -4.98 | - | - | - | 0 | 0.67 |
| SS_Ranked_Theme | 64.138 | yes | 116 | 31 | -18 | -3.74 | -3.75 | 0.00723 | 0.00738 | 5.15 | 0 | 10.79 |
| SS_LevelUp_Sting | 2.6 | no | 132 | - | -17 | -5.35 | -5.35 | - | - | - | 0 | 0.44 |
| SS_Unlock_Sting | 1.9 | no | 132 | - | -17 | -3.18 | -3.18 | - | - | - | 0 | 0.32 |
| SS_Mastery_Sting | 4.4 | no | 120 | - | -17 | -3.35 | -3.79 | - | - | - | 0 | 0.74 |
| SS_RankUp_Sting | 6 | no | 120 | - | -17 | -6.77 | -6.8 | - | - | - | 0 | 1.01 |
| SS_Graduation_Sting | 9.6 | no | 120 | - | -17 | -1.05 | -2.32 | - | - | - | 0 | 1.62 |

Total about 84.6 MB; the largest file (Hub, 16.15 MB) is under the 19 MB upload limit.

Per-4-bar RMS (dBFS), loops only:

```
SS_Hub_Theme:     -24.5 -24.6 -23.2 -23.3 -22.9 -22.3 -23.2 -24.6 -21.6 -21.6
SS_Yard_Theme:    -23.2 -23.5 -22.3 -22.5 -22.6 -23.2 -22.8 -22.0
SS_Keep_Normal:   -21.0 -24.5 -20.4 -20.5 -21.9 -21.6 -19.1 -20.1
SS_Keep_Hot:      -21.3 -23.3 -20.7 -20.6 -21.8 -21.6 -19.6 -20.3
SS_Shop_Theme:    -21.0 -21.9 -24.0 -24.2 -24.4 -24.5 -21.8 -20.6
SS_MonsterSelect: -25.4 -21.8 -20.0 -18.9
SS_Ranked_Theme:  -22.0 -21.1 -21.4 -20.9 -20.1 -19.6 -19.2 -18.8
```

## Known limits / follow-ups
- Not auditioned. Balance, mix and taste are untested by ear; expect a listening pass to adjust track gains in `scores/*.mjs` (each track's `gain` is in dB) and re-render.
- The Hub breakdown is only a few dB quieter than its neighbours after loudness normalisation.
- Ranked and Keep sit at -18 LUFS integrated as briefed; the SFX headroom is the Music SoundGroup's job at runtime.
