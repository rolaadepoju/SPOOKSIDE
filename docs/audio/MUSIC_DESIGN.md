# SPOOKSIDE music: design brief (launch package)

Status 2026-10-19: owner-mandated launch requirement, owner pre-approved original music that meets this brief. Lead-authored brief; the composition lane renders, the director lane wires.

## Identity

CROOKED & CANDLELIT in sound: spooky-cute (about 70 cute / 30 creepy), mischievous storybook Halloween, a monster party under a plum moon. Not horror drone, not phonk/trap/EDM, not an imitation of any existing soundtrack. Simple is fine; cheap is not.

## The Curl (the SPOOKSIDE motif)

Six notes, original. In D minor:

| Note | D5 | F5 | E5 | A4 | C#5 | D5 |
|---|---|---|---|---|---|---|
| Length (beats) | 0.5 | 0.5 | 1 | 1.5 | 0.5 | 1 (held) |

It falls in a curl (D F E A, a drop of a fourth) and turns back up through the raised leading tone (C# to D): the "crooked" lean. Transformations used across the cues:

- **Major (Yard, results win):** F major, F5 A5 G5 C5 E5 F5.
- **Inverted answer:** D5 B4 C5 G5 E5 D5 (phrase answers in Hub B section).
- **Augmented** (every value ×2) for slow pads and the Ranked theme head.
- **Diminished / stretched to 16ths** for the HOT layer and stings.
- **Tritone lean (creepy 30%):** substitute G#4 for A4 in the third bar of a phrase only.

## Palette (choose a few per cue, never all at once)

celesta / music box (FM bell), pizzicato strings (plucked), muted upright piano, clarinet / bass clarinet (odd-harmonic reed with breath and vibrato), marimba / xylophone (modal), plucked upright bass, brushed snare, soft kick, snaps, claps, shaker, toms, warped bell, light "oo" choir pad, theremin-like sine with vibrato and portamento.

## Cues

| File stem | Use | Key / tempo / metre | Length | Loop | Character |
|---|---|---|---|---|---|
| SS_Hub_Theme | Hub social plaza | D minor, 100 BPM, 4/4 swung 8ths | about 96 s (40 bars) | seamless | Welcoming, memorable, non-fatiguing. A (motif on celesta over pizz + bass), B (inverted answer on clarinet, relative major), A' (motif on marimba, countermelody), breakdown (music box alone, 4 bars), return. Brushed kit, quiet. |
| SS_Yard_Theme | The Yard (Levels 1–4) | F major, 92 BPM, 4/4 straight | about 84 s (32 bars) | seamless | Simpler, warmer, playful. Major motif on music box and marimba, plucked bass, light shaker, no drums kit. |
| SS_Keep_Normal | Keep gameplay | D minor, 128 BPM, 4/4 | 60 s (32 bars) | seamless | Momentum without max intensity. Pizz 8th ostinato, bass on 1 and 3, soft kick + snaps, motif on clarinet every 8 bars. |
| SS_Keep_Hot | Keep HOT / final minute | same key, tempo and bar grid as Keep Normal | 60 s (32 bars) | seamless | Same harmony and structure as Normal so a crossfade at any bar lands in key: adds 16th shaker, toms, claps on 2 and 4, motif an octave up on celesta and in diminished 16ths, theremin swoops. Urgent, still fun. |
| SS_Shop_Theme | Curiosity Shop | D minor, 84 BPM, 3/4 waltz | about 64 s (30 bars) | seamless | Intimate curiosity-shop: music box motif, creaky plucked bass, muted piano, ticking clock-like woodblock. |
| SS_MonsterSelect | Monster Select | D minor, 120 BPM, 4/4 | 32 s (16 bars) | seamless | Short hero-pick bed that builds within the loop: toms and pizz, motif teased in fragments, exciting but loopable. |
| SS_Ready_Sting | READY pressed | D major ending | about 1.5 s | one-shot | Motif in 16ths on celesta + a pizz chord hit + a snap. |
| SS_Results_TopKeepers | Top Keepers / a win | D minor → D major (Picardy) | about 7 s | one-shot | Fanfare of the motif, celebratory, ends on a held major chord with bell. |
| SS_Results_Finish | Normal finish | D minor → F major | about 5 s | one-shot | Warm and friendly, never punishing. |
| SS_Results_Practice | Practice / no haul | F major | about 4 s | one-shot | Light, shrugging, playful (a music-box twinkle and a pizz "boop"). |
| SS_Ranked_Theme | Ranked staging and Ranked game | D minor with Phrygian Eb, 116 BPM, 4/4 | 64 s (31 bars) | seamless | Same language, sharper and more prestigious: augmented motif on low strings/bass clarinet, bell tolls, tight toms, choir pad. Not esports EDM. |

Optional if time allows (same rules): SS_FirstKnock_Theme, SS_Graduation_Sting, SS_LevelUp_Sting, SS_Mastery_Sting, SS_RankUp_Sting, SS_Unlock_Sting.

## Technical bar

- Original synthesis only (no samples of unclear ownership, no soundfonts of unclear licence). Source (score data and render scripts) is kept in `tools/music/`.
- 44.1 kHz, 16-bit PCM WAV, stereo; each file under 19 MB (Roblox upload limit).
- No clipping: true peak at most -1 dBTP. Loops integrated loudness about -18 LUFS (Hub/Yard/Shop -20), stings about -17 LUFS.
- **Seamless loops:** render with a pre-roll and fold the reverb/decay tail that runs past the loop end back onto the head, so sample N-1 to sample 0 has no click and no level dip. Loop length is an exact whole number of bars.
- Keep Normal and Keep Hot have identical length and bar grid (the director crossfades them in sync by time position).
- Leave headroom for SFX: the music sits under pumpkin cues, abilities and UI confirmations (Music group, its own slider).

## Director (runtime)

One client music owner (`src/client/Presentation/Audio/MusicDirector.luau`), one channel, crossfades between states: SOCIAL_HUB, YARD, SHOP, MONSTER_SELECT, KEEP_NORMAL, KEEP_HOT, RESULTS (one-shot sting, then silence or back to the social bed), RANKED_STAGING, RANKED_GAME, CUSTOM_GAME (Keep music), FIRST_KNOCK (Yard theme until its own exists). Keep Normal → Hot does not restart on pumpkin handoffs; it switches once for the final minute (or the HOT state) and keeps the time position. Obeys Master and Music volume through the Music SoundGroup; never two music loops at once; no duplicate after respawn or rejoin.
