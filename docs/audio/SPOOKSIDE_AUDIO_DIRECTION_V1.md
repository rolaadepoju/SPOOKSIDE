# SPOOKSIDE audio direction V1

**Status: PROPOSED, 2026-10-14.** The sound language for SPOOKSIDE and the rules the V1 sound set follows. It builds on [audio-brief.md](../art/audio-brief.md) (mix groups, cue list, sourcing rules) and the UI sound concept in [MIDNIGHT_PAPER_AND_INK §13](../ux/MIDNIGHT_PAPER_AND_INK.md). Where this page and the brief differ, the differences are listed in §10.

Companion pages:

- [AUDIO_EVENT_MAP_V1](AUDIO_EVENT_MAP_V1.md) maps each game event to its sound.
- [AUDIO_IMPORT_MANIFEST_V1](AUDIO_IMPORT_MANIFEST_V1.md) lists every file, with its status and QA.
- [AUDIO_PRIVATE_TEST_CHECKLIST_V1](AUDIO_PRIVATE_TEST_CHECKLIST_V1.md) lists what to ask testers.

**Honesty note.** Every sound in V1 is synthesised from code (`tools/audio/`). No audio-generation model was available, so none was used, and nothing was recorded or downloaded. Nobody has listened to the set yet. It was checked with measurements (loudness, true peak, spectrum, loop seams) and spectrograms only. Nothing is `APPROVED_FOR_UPLOAD`, and the files marked TEMP are placeholders (§9).

## 1. Identity: handmade toy-box after dark

SPOOKSIDE sounds like painted collectible monsters in a crooked storybook town at night. It is played warm and close, with real-feeling materials, and its spookiness is playful. The split is 70% cute, 30% creepy, as in the art bible.

| Is | Is not |
|---|---|
| Playful, physical, tactile | Gore, realistic horror, jump-scare stingers |
| A little strange: crooked tunings, a raised 4th, a soft tritone | Generic Halloween stock, theremin everywhere, music-box cliché |
| Handmade: tiny timing offsets between layers | Sci-fi lasers, esports UI clicks |
| Warm, moonlit, candlelit | Casino coins, gacha jingles, EDM drops, bass-boosted memes |
| Readable on a phone speaker | Babyish cartoon sounds |

## 2. The material palette

The same few materials recur everywhere so the game sounds authored. They are all in `tools/audio/spkaudio/materials.py`.

| Material | Used for |
|---|---|
| Paper: crack, flick, slide, flutter | UI, panels, Witch, confetti |
| Ink plip: a short *rising* liquid blip | The signature inside every Ink Snap |
| Wood: knock, woodblock, stamp | UI weight, countdowns, footsteps |
| Bone-like wood: dry clack, five-note "bone xylophone" | Skeleton, ratchet (steal) |
| Hollow gourd: shell modes, cavity boomph, rind knock | Every pumpkin event |
| Candle: fwoomp, crackle, flame breath, fuse sizzle | Claim, Lit Fuse, lanterns, hearths |
| Small crooked bell, crooked town bell (minor-third tierce) | Rewards, Witch, Crooked Suburb tower |
| Soft glass, ceramic, tiny charm | Ghost, toasts, saves, score ticks |
| Cloth, fur, brush/broom swish, air, gust | Throws, Werewolf, Witch, wind |
| Plucked string, felt mallet, breath tone | Musical answers, Top 3, music |

**Key.** Musical accents live in D. They use Lydian (G#) for wonder and a borrowed Bb (bVI) or the D/G# tritone for mischief. Success phrases rise and losses fall gently. Nothing is minor-key sad.

## 3. Ink Snap, sonically

Ink Snap is the impact language from art-bible §6 and the motion language from [UI_MOTION_V1](../ui/UI_MOTION_V1.md). Its sound is one gesture in three layers, offset by a few milliseconds so it reads as handmade rather than as a synthetic click:

1. **Snap:** a card-edge paper crack, 3–5 ms.
2. **Stamp:** a rubber stamp landing on paper on a wooden desk. A low "tup" plus a little wood body.
3. **Ink:** about 11 ms later, a short rising *plip*, like a drop of ink landing.

`materials.ink_snap(weight, pitch, plip, crack, low_cut)` scales the gesture. The same function sounds in every tier, but never as the same WAV.

| Tier | Gesture | Examples |
|---|---|---|
| 0 Whisper | Paper only, no ink | Hover, focus |
| 1 Snap | Crack, small stamp, a drop of ink; high-passed ~260 Hz so frequent presses carry no boom | Press, tab, back, panels |
| 2 Stamp | Full Ink Snap plus one pitched wood or string note | Select, Ready, success, leader change, countdown |
| 3 Candle | Ink Snap, a candle catching, a short D-Lydian answer | Challenge complete, reward, level up, GO! |
| Gameplay | Heavy Ink Snap under the impact; it lands on the hit-stop / ink frame | Heavy hits, pumpkin impacts, Rattle reform |

## 4. Loudness and comfort

The relative hierarchy is **baked into the masters**. At the same `Volume` (manifest `volumeBaseline`, 0.5), the sounds already sit in the intended balance. Tune the four SoundGroups first, and individual sounds only after that.

Loudness is measured per ITU-R BS.1770 (K-weighted). One-shots are measured at their momentary maximum (400 ms window); loops and beds at their integrated level. Mono files are measured as dual-mono, the way Roblox plays them. True peak never exceeds −3 dBTP (−6 for beds).

| Tier | Target (LUFS) | Examples |
|---|---|---|
| Loudest | −13 | Lit Fuse Burst (the loudest SFX, per art-bible §6) |
| Big moments | −16 to −19 | GO!, TIME!, heavy impact, steal, Top 3 first place, Werewolf land |
| Gameplay | −19 to −23 | Pickup, throws, attacks, countdown, Ready, level up |
| Feedback | −24 to −29 | Select, press, success, toasts, coin, final-10 tick |
| Frequent and quiet | −31 to −38 | Score ticks, XP drip, hover, carry glow, footsteps |
| Beds | −26 to −30 (integrated) | Hub, Crooked Suburb, Yard |

**Comfort rules.**

- Sound that must survive 100 repetitions gets 2 to 4 takes plus pitch randomisation, and stays quiet.
- Nothing stings. UI is low-passed at 10 kHz, charms at 8.5 kHz, and the fuse sizzle at 7.5 kHz.
- Frequent sounds carry no big low end. Presses are high-passed, and the low thump is kept for weight moments.
- Phone readability: the brief asks for energy between 500 Hz and 4 kHz. Every file's share of energy in that band is in the manifest (`phone`).
  - All P0 gameplay cues now carry at least 16% of their energy there. Most UI cues carry 60–100%.
  - The band edge is hard. A 490 Hz knock counts as "low-mid", so read the number as a guide, not a pass/fail mark.
- Stereo: SFX are mono, so they spatialise. Beds have an L/R correlation of 0.25–0.5, which is natural width, never phase-wide.
- Pulses never exceed the art bible's 3 Hz. Stage 3 of the Lit Fuse is exactly 3 Hz.

## 5. Monster attack lanes

Players should learn the four attacks by ear without any of them being louder than the rest of gameplay. Each attack sits in its own spectral and temporal lane. Medians are measured over each monster's attack files.

| Monster · attack | Lane | Below 500 Hz | Crest | Noisiness (flatness) |
|---|---|---|---|---|
| Werewolf · Pounce | Low-mid physical: fur, claw on wood, a padded thud | **51%** | 17 dB | 0.03 |
| Witch · Hex Gust | Mid/high wind and chime: broom, paper, crooked bell, reversed breath | 10% | 18 dB | **0.15** |
| Ghost · Phase Glide | Airy, smooth, glassy: taffy-stretched glass over soft air | 24% | **14 dB** | 0.08 |
| Skeleton · Rattle Apart | Dry percussive: a five-note bone xylophone that scatters, then snaps back | 2% | 18 dB | 0.04 |

Each monster also has a **leitmotif** made from the same materials (Select, Spawn, ResultPose). Players learn the identities outside combat too.

- Werewolf: low plucked D3–A3.
- Witch: a crooked G#–A bell.
- Ghost: an E5–B5 glass glide.
- Skeleton: a bone-xylophone run.

## 6. Space: 2D vs 3D

| Kind | Space | Notes |
|---|---|---|
| UI, menus, match lifecycle, Top 3, local-only feedback (Carry_Start, ScoreTick, LeaderChange) | 2D | Parent to SoundService or a non-positional object |
| Pumpkin, attacks, impacts, footsteps, world one-shots | 3D | Parent to the actor, the pumpkin or an emitter attachment |
| Beds | 2D (broad) | One bed per place, with zone layers (Woods, Town) cross-faded by distance |

Rolloff starting points (studs, `RollOffMode = InverseTapered`). Tune them in Studio against a 16-player match.

| Profile | Min | Max | Used by |
|---|---|---|---|
| `pumpkin` | 12 | 180 | Every KEEP 3D cue: the objective must be heard across the map |
| `attack` | 10 | 140 | Attack start/air/cast/loop, spawn |
| `impact` | 10 | 160 | Hits, pumpkin impacts, scarecrow |
| `movement` | 6 | 70 | Footsteps |
| `world_oneshot` | 20 | 260 | Burst, reset, ambience one-shots |

**Variation and pitch.** The manifest's `pitchRange` is the safe `PlaybackSpeed` range per sound. It is typically 0.96–1.04 for impacts and throws, 0.97–1.03 for UI, and 0.995–1.005 for countdown ticks, so the pitch stays the same. Never use more than ±6%: no chipmunk effect. Pick a random take from the `variationGroup` and avoid repeating the last one.

## 7. Mix behaviour (keep it simple)

| Moment | Behaviour |
|---|---|
| Countdown 3-2-1 and GO! | Ambience −3 dB from 3 to 0, recovering over 0.8 s after GO |
| Lit Fuse Burst | Music −4 dB for 0.6 s (audio-brief §2); Ambience −3 dB for 0.6 s |
| TIME! / match end | Ambience −3 dB for the 1.5 s hold |
| Top 3 (Podium) | Ambience −6 dB for the phase; gameplay SFX are already silent |
| Menu or panel open in the Hub | Ambience −2 dB at most. Never mute the world |
| The local player's attack | No ducking. It cuts through by lane, not by level |

Implement it by tweening the SoundGroup `Volume` multiplier on top of the player's setting, and restore it on phase change.

## 8. Music direction (direction, plus one sketch)

**What makes it SPOOKSIDE.** The music is played on the same materials as the SFX: plucked strings, felt mallets, woodblocks, small crooked bells, brushes, and breathy woodwinds (low clarinet or bassoon) as colour. A UI stamp, a countdown woodblock and a music cue then sound like one world. The timing is handmade, with slight swing and small timing drift. It is a little detuned and uses one crooked note per phrase.

**Harmony.** The home key is D.

- Lydian #4 (E/D, G#) for wonder.
- Borrowed bVI (Bb) and bVII (C) for mischief and moonlight.
- No diminished horror clusters, no minor-key dirges.

**Avoid:** orchestral horror, trailer music, EDM lobby beats, circus pastiche, a music box on every cue.

| State | Tempo | Shape |
|---|---|---|
| Hub | 92–104 BPM | 90–120 s loop: inviting, sparse, plucks and mallets, room for voice chat |
| Beginner | 88–96 BPM | Lighter Hub variant: curious, fewer layers |
| Casual match | 120–132 BPM | Playful chase: walking pizzicato bass, brushes, mallet ostinato |
| Final 30 s | Same tempo | A stem layer: a ticking woodblock plus a low string ostinato (audio-brief MUS-03) |
| Results / Top 3 | n/a | 3–5 s stings (V1 has SFX-level Top 3 cues already) |
| Ranked | Later | Out of scope for V1 |

`SPK_MUS_Motif_Sketch_v01` is a 21 s **sketch**: 8 bars at 100 BPM, D | C/D | Bb | A | D | E/D | Bb | A–D. It makes the harmonic idea audible. It is not production music. A composer with real instruments replaces it.

## 9. TEMP assets: the final sound-design brief

Pure synthesis is a legitimate final technique for UI, bells, plucks, woodblocks, whooshes, crackle and wooden clacks. It is weak for organic Foley. These files are `PROTOTYPE · TEMP`: they are usable to wire up and playtest timing and readability, but they are not shippable. Replace them with recorded Foley or with a commercially licensed generator, once one is approved and its terms checked. Each brief keeps the timings and lanes above.

| Asset(s) | Record or generate |
|---|---|
| KEEP Pickup, Impact_Light/Heavy, ForcedDrop | Real pumpkins, 20–35 cm: hands slapping and lifting the rind; drops from 20/50/100 cm onto packed dirt, grass and old boards; a bounce and roll on boards. **No smashes or splats.** Close, dry; keep the hollow "bonk" and the fibrous rind knock. |
| Werewolf Pounce Start/Land/Hit, footsteps | Fur and heavy cloth bunching; a short performed nasal huff (no growl or snarl); claw-like scrapes (a garden fork) on dry wood; a padded body fall on a gym mat over wood; padded paw steps. |
| Witch footsteps | A long robe swishing; soft shoe taps on wood and cobble. |
| Hub, Crooked Suburb, Yard beds, Woods, Town | Night exteriors in a quiet small town with trees: light wind, leaves, distant domestic life (doors, a chimney, a far dog only if very faint). **No voices, no traffic.** 2–3 min seamless per bed at about −26 LUFS. Optional: sparse crickets for the Woods and Yard. |
| Wood creak, sign, fence, door one-shots | Real wooden beams, a sign on iron hooks, a garden gate, a door: each at 5 m and 20 m. |
| Scarecrow tumble | A straw bale and burlap knocked over; a wooden post knock. |
| Map intro/outro stings, motif sketch | A composer brief from §8. |

A generator prompt should name the material, the action, the distance, the length, and the exclusions ("no voices, no music, no gore"). Example: *"A medium hollow pumpkin dropped onto packed dirt from 50 cm: one dull hollow thunk with a fibrous rind knock, a short settle, no splat, dry close perspective, 0.5 s."*

## 10. Changes from audio-brief.md

| Brief | V1 | Why |
|---|---|---|
| ATK-01 "growl-breath anticipation" | A short nasal huff, no growl | The V1 brief forbids realistic animal growling |
| ATK-04 "reverse clatter on reassembly" | Reform has a 0.15 s gather, then a snap | The snap must land on the Reassemble marker. Start it 0.15 s early |
| Music and ambience at about −18 LUFS | Beds at −26 to −30 LUFS integrated | Relative loudness against gameplay SFX is baked in. A −18 bed would sit above the score ticks |
| GP-05 "crackling fuse loop over the 9 s timer, rising in pitch" | Three stage loops (1.5/2/3 Hz pulses) plus a burst | The code has stages 0–3 at heat 0.02/0.5/0.8 and nothing continuous to pitch |
| UI-01 coin clinks | One coin per file, 4 takes. The runtime plays 1–6 of them | The brief's "max 6 clinks scaled by amount" |

## 11. Files, formats, naming, provenance

- **Masters:** `audio/masters/<category>/SPK_<AREA>_<Event>[_NN]_vXX.wav`, 48 kHz, 24-bit. SFX are mono; beds and the motif are stereo. `_NN` is a take in a variation group; `vXX` is the design version. They are stored in Git LFS (`.gitattributes`).
- **Roblox import:** `python3 tools/audio/export_roblox.py` writes OGG Vorbis to `audio/export/roblox/` (gitignored) and an `upload_list.csv`.
  - OGG, not MP3, because MP3 padding breaks gapless `Looped` sounds. Each export decodes to its master's exact length.
  - Check the current Roblox Creator Hub audio formats and size/length limits at upload time.
- **Review:** reels and cue sheets are in `audio/previews/` (`REEL_CUES.md`); spectrogram sheets are in `audio/previews/sheets/`.
- **Provenance:** every file is rendered by `tools/audio/build.py` from seeded numpy/scipy/numba code. There are no samples, no downloads and no third-party audio. A rebuild reproduces the masters bit for bit on the same library versions. The rights are original to the project.
