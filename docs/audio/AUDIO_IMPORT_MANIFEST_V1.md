# Audio import manifest V1

**Generated from `audio/manifests/spookside_audio_v1.json` by `tools/audio/write_manifest_doc.py`. Do not edit by hand.** Masters are in `audio/masters/`; design rules are in [SPOOKSIDE_AUDIO_DIRECTION_V1](SPOOKSIDE_AUDIO_DIRECTION_V1.md); hooks are in [AUDIO_EVENT_MAP_V1](AUDIO_EVENT_MAP_V1.md).

**Nothing has been uploaded to Roblox and nothing is `APPROVED_FOR_UPLOAD`.** Every `robloxAssetId` is null. Uploading, and under which owner, is the developer's decision (CLAUDE.md; audio-brief §5).

## Statuses

| Status | Meaning |
|---|---|
| `REVIEW` | A candidate for the developer's ear. The material suits synthesis (UI, bells, plucks, woodblocks, whooshes, crackle, wooden clacks). It passed QA but has **not been heard** |
| `PROTOTYPE` | A placeholder. Usable to wire up and playtest timing and readability, but it needs final sound design: recorded Foley, a composer, or an approved generator (direction §9) |
| `NEEDS_REWORK` | Known bad. None in V1 (anything that was rejected was redone) |
| `APPROVED_FOR_UPLOAD` | The developer approved it after listening. None in V1 |

Review verdicts are `KEEP` (strong candidate), `REVISE` (usable, with a named concern), `TEMP` (placeholder) and `REJECT`. Rejected takes were reworked before commit, so none remain.

## Export for Roblox

```
pip install -r tools/audio/requirements.txt
python3 tools/audio/export_roblox.py                 # all sounds -> audio/export/roblox/*.ogg + upload_list.csv
python3 tools/audio/export_roblox.py --status REVIEW # only the REVIEW set
```

The export is OGG Vorbis at 48 kHz, mono for SFX and stereo for beds and music. MP3 padding would break gapless `Looped` sounds; each OGG decodes to its master's exact sample count. Check the current Creator Hub audio format and size/length limits at upload time. After an approved upload, put the id in `robloxAssetId`, and in the CrookedSuburb `Audio.luau` slot for map cues.

## Field reference

`category` is the SoundGroup (`UI`, `SFX`, `Ambience`, `Music`). `spatial` means 3D. `rolloff*` are studs for `RollOffMode.InverseTapered`. `volumeBaseline` is the starting `Sound.Volume`; the loudness hierarchy is baked into the files. `pitchRange` is the safe `PlaybackSpeed` range. `variationGroup` names takes to choose between at random.

`loudnessTarget` is BS.1770 momentary-max LUFS for one-shots and integrated LUFS for loops, with mono measured as dual-mono. Each file also has measured `metrics`: duration, peak, true peak, momentary/integrated LUFS, crest, DC, clipped samples, band shares (`phone` = 500 Hz–4 kHz), centroid, stereo correlation and loop seam. Each file has a `sha256`.

## Summary

- **115 sounds, 183 files.** 46 PROTOTYPE/TEMP, 132 REVIEW/KEEP, 5 REVIEW/REVISE.
- **QA:** 0 clipped samples; highest true peak -3.03 dBTP; largest DC offset 8.4e-05; 0 files with QA flags. Every loop passes the seam check (table below).

| Section | Sounds | Files | REVIEW files | PROTOTYPE files |
|---|---|---|---|---|
| UI / Ink Snap (P0) | 26 | 48 | 48 | 0 |
| Keep the Pumpkin (P0) | 20 | 30 | 21 | 9 |
| Match lifecycle, Top 3, Crooked Suburb slots (P0/P1) | 23 | 24 | 22 | 2 |
| Monster attacks (P0) | 13 | 26 | 19 | 7 |
| Monster presentation and footsteps (P1) | 16 | 28 | 20 | 8 |
| Ambience and Beginner (P1) | 16 | 26 | 7 | 19 |
| Music (P2) | 1 | 1 | 0 | 1 |

## UI / Ink Snap (P0)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_UI_Back` | REVIEW · KEEP | UI | 2D |  | 0.476 | 2 | 0.97–1.02 | -30.0 | 0.97 | Card slid back into the deck: falling paper slide, then a lower knock. The ink plip is reversed (falls) so Bac… |
| `SPK_UI_Challenge_Complete` | REVIEW · KEEP | UI | 2D |  | 0.923 | 1 | 1.0 | -23.0 | 0.49 | Challenge complete: Ink Snap, a candle catch and a plucked D-F#-A rise. |
| `SPK_UI_Challenge_Progress` | REVIEW · KEEP | UI | 2D |  | 0.763 | 1 | 1.0 | -30.0 | 1.00 | 'Challenge +1': a short pen tick on paper and a soft F#5 felt note. |
| `SPK_UI_Close_Panel` | REVIEW · KEEP | UI | 2D |  | 0.553 | 1 | 1.0 | -31.0 | 0.96 | 140 ms Quad In exit; shorter and darker than Open. |
| `SPK_UI_Coin_Gain` | REVIEW · KEEP | UI | 2D |  | 0.512 | 4 | 0.97–1.03 | -29.0 | 0.98 | One old-metal coin set down on a wooden tray. Play 1-6 staggered 45-70 ms apart, scaled by amount (MIDNIGHT_PA… |
| `SPK_UI_Countdown_Final` | REVIEW · KEEP | UI | 2D |  | 1.072 | 1 | 1.0 | -24.0 | 1.00 | Final UI timer beat: the tick an octave up with a crooked bell. |
| `SPK_UI_Countdown_Tick` | REVIEW · KEEP | UI | 2D |  | 0.438 | 2 | 0.995–1.005 | -27.0 | 1.00 | Generic UI timer tick (loadout last 5 s, ready timers). A dry A5 woodblock. |
| `SPK_UI_Error` | REVIEW · KEEP | UI | 2D |  | 0.511 | 1 | 1.0 | -28.0 | 0.46 | Two muffled knocks a semitone apart with the ±4 u shake. Never a buzzer; always paired with the rose tone bar … |
| `SPK_UI_Focus_Controller` | REVIEW · KEEP | UI | 2D |  | 0.504 | 3 | 0.98–1.02 | -33.0 | 0.94 | Gamepad/TV focus move: card straightens onto the candle mat plus a felt tick on D6. Louder than hover because … |
| `SPK_UI_Hover_Subtle` | REVIEW · KEEP | UI | 2D |  | 0.317 | 3 | 0.97–1.03 | -38.0 | 0.59 | Paper card lifting. Rate-limit to one per 80 ms; skip on mobile touch (no hover). |
| `SPK_UI_Leader_Change` | REVIEW · KEEP | UI | 2D |  | 0.652 | 1 | 1.0 | -26.0 | 0.69 | Leader plaque flips (220 ms): a card flip whoosh and a stamp. Neutral; the local player's own lead gain/loss i… |
| `SPK_UI_Level_Up` | REVIEW · KEEP | UI | 2D |  | 2.075 | 1 | 1.0 | -21.0 | 0.34 | Level up (≤ 1.2 s): the bar fills on a rising glass breath, LEVEL stamp lands, then a plucked D-Lydian answer … |
| `SPK_UI_MatchFound` | REVIEW · KEEP | UI | 2D |  | 1.747 | 1 | 1.0 | -24.0 | 0.99 | 'MATCH FOUND' stamp (staging stage matchFound): soft bell per MIDNIGHT_PAPER_AND_INK §13. |
| `SPK_UI_Open_Panel` | REVIEW · KEEP | UI | 2D |  | 0.556 | 1 | 1.0 | -30.0 | 0.90 | Panel slides 24 u over 200 ms; the plate lands 30 ms after (UI_MOTION_V1). |
| `SPK_UI_Press_Primary` | REVIEW · KEEP | UI | 2D |  | 0.43 | 3 | 0.97–1.03 | -27.0 | 0.66 | Ink Snap tier 1. Lands on the 70 ms press-in; the ink plip covers the 140 ms Back Out. |
| `SPK_UI_Press_Secondary` | REVIEW · KEEP | UI | 2D |  | 0.425 | 3 | 0.97–1.03 | -30.0 | 1.00 | Lighter sibling of Press_Primary: crack and a small wood knock, no ink. |
| `SPK_UI_Ready_Lock` | REVIEW · KEEP | UI | 2D |  | 1.145 | 1 | 1.0 | -23.0 | 0.57 | READY! stamp: 180 ms Back Out from 1.25, then a 60 ms settle. Heavy Ink Snap, then a plucked A3-D4 'locked in'… |
| `SPK_UI_Reward_Unlock` | REVIEW · KEEP | UI | 2D |  | 1.77 | 1 | 1.0 | -22.0 | 0.52 | Reward reveal / claim: tile drops (240 ms), candle catches, stamp lands, crooked bell. The candle 'fwoomp' is … |
| `SPK_UI_Save` | REVIEW · KEEP | UI | 2D |  | 0.585 | 1 | 1.0 | -31.0 | 0.98 | Settings saved: a paper tucked into a folio, a ceramic tick, a tiny charm. |
| `SPK_UI_Score_Gain` | REVIEW · KEEP | UI | 2D |  | 0.567 | 4 | 0.98–1.02 | -31.0 | 1.00 | HUD score count-up tick with the 1.06 squash. Felt tick plus a tiny ink drop. Rate-limit to about 3 per second… |
| `SPK_UI_Select` | REVIEW · KEEP | UI | 2D |  | 0.677 | 3 | 0.98–1.02 | -27.0 | 0.89 | Card/monster selection: Ink Snap plus a felt-mallet A5 (the 2-frame ink wipe). |
| `SPK_UI_Success` | REVIEW · KEEP | UI | 2D |  | 0.907 | 1 | 1.0 | -26.0 | 0.96 | Moss stamp lands (180 ms): Ink Snap and a rising D5-A5 mallet pair. |
| `SPK_UI_Tab` | REVIEW · KEEP | UI | 2D |  | 0.361 | 3 | 0.96–1.04 | -30.0 | 0.63 | Page-tab flick. Three takes so fast tabbing does not machine-gun. |
| `SPK_UI_Toast` | REVIEW · KEEP | UI | 2D |  | 1.08 | 1 | 1.0 | -29.0 | 0.97 | Toast slides in (160 ms): paper slide and a soft glass F#5. Use for MEDIUM toasts; LOW toasts may stay silent … |
| `SPK_UI_Warning` | REVIEW · REVISE | UI | 2D |  | 0.656 | 1 | 1.0 | -27.0 | 0.61 | A heads-up, not a failure: a soft woodblock and a low breathy D4-G#4 (tritone) wobble. Pair with the amber text. |
| `SPK_UI_XP_Gain` | REVIEW · KEEP | UI | 2D |  | 0.712 | 3 | 0.98–1.02 | -31.0 | 1.00 | XP drip: a high ink plip and a glass breath. Pairs with the XP bar fill. |

## Keep the Pumpkin (P0)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_KEEP_Carry_Loop_Subtle` | REVIEW · REVISE | SFX | 3D 12–180 | yes | 6.0 | 1 | 1.0 | -38.0 | 1.00 | Loop, on the pumpkin for the whole carry: the carved-light glow, a quiet glass shimmer on D/A so others can lo… |
| `SPK_KEEP_Carry_Start` | REVIEW · KEEP | SFX | 2D |  | 0.934 | 1 | 1.0 | -25.0 | 0.68 | LOCAL carrier only, 2D, layered on Pickup: 'it's yours' — a plucked D4-A4 and an ink plip. |
| `SPK_KEEP_ForcedDrop` | PROTOTYPE · TEMP | SFX | 3D 12–180 |  | 1.073 | 1 | 1.0 | -19.0 | 0.22 | Release reason 'forcedDrop' (heavy hit knocks it loose): a hollow bonk and a skittering roll (audio-brief GP-0… |
| `SPK_KEEP_HeavyThrow_Charge` | REVIEW · REVISE | SFX | 3D 12–180 |  | 1.6 | 1 | 1.0 | -26.0 | 0.72 | Starts on charge press (attr chg). Wood tension and candle rise for 0.8 s (THROW_CHARGE_TIME); a soft 'armed' … |
| `SPK_KEEP_HeavyThrow_Release` | REVIEW · KEEP | SFX | 3D 12–180 |  | 0.696 | 1 | 1.0 | -18.0 | 0.51 | Throw with charge >= 0.6 (CHARGED_THROW): a deep swing, a heavy snap and the candle roaring as the pumpkin lea… |
| `SPK_KEEP_Impact_Heavy` | PROTOTYPE · TEMP | SFX | 3D 10–160 |  | 0.649 | 2 | 0.97–1.03 | -17.5 | 0.19 | Heavy thrown hit on a player (THROWN_HEAVY_CHARGE; victim hTier 2). The gameplay Ink Snap: heavy stamp, gourd … |
| `SPK_KEEP_Impact_Light` | PROTOTYPE · TEMP | SFX | 3D 10–160 |  | 0.517 | 3 | 0.95–1.05 | -22.0 | 0.22 | Thrown pumpkin lands or bumps something without a heavy hit: a gourd bonk and a dirt/leaf scuff. |
| `SPK_KEEP_LeaderChange` | REVIEW · KEEP | SFX | 2D |  | 1.512 | 1 | 1.0 | -21.0 | 0.73 | LOCAL player takes the lead (derived from MatchState.Scores order), over SPK_UI_Leader_Change: the candle catc… |
| `SPK_KEEP_LeaderLost` | REVIEW · KEEP | SFX | 2D |  | 1.002 | 1 | 1.0 | -27.0 | 0.84 | LOCAL player loses the lead: a soft falling A4-F4 pluck. Informative, never a sad trombone. |
| `SPK_KEEP_LitFuse_Burst` | REVIEW · KEEP | SFX | 3D 20–260 |  | 1.613 | 1 | 1.0 | -13.0 | 0.38 | Burst (objective burstAt): the loudest SFX in the game. The pop is at t=0: a big paper-firework pop with a mod… |
| `SPK_KEEP_LitFuse_Stage1` | REVIEW · KEEP | SFX | 3D 12–180 | yes | 4.0 | 1 | 1.0 | -31.0 | 0.13 | Loop while fuse stage = 1 (heat >= 0.02). Warm flicker, sparse crackle, a soft gourd 'heartbeat' at 1.5 Hz. 4.… |
| `SPK_KEEP_LitFuse_Stage2` | REVIEW · KEEP | SFX | 3D 12–180 | yes | 3.0 | 1 | 1.0 | -27.0 | 0.22 | Loop while stage = 2 (heat >= 0.5). Same engine: pulse 2 Hz, denser crackle, the fuse starts to sizzle, a brea… |
| `SPK_KEEP_LitFuse_Stage3` | REVIEW · REVISE | SFX | 3D 12–180 | yes | 2.0 | 1 | 1.0 | -23.5 | 0.26 | Loop while stage = 3 (heat >= 0.8). Pulse 3 Hz (the art bible's ceiling, no faster), busy crackle, a hot sizzl… |
| `SPK_KEEP_NewCarrier` | REVIEW · KEEP | SFX | 3D 12–180 |  | 0.544 | 2 | 0.97–1.03 | -17.0 | 0.80 | Steal (PossessionTracker gain 'steal', carrier changes to another player): a sharp wooden ratchet and a whoosh… |
| `SPK_KEEP_Pickup` | PROTOTYPE · TEMP | SFX | 3D 12–180 |  | 0.608 | 3 | 0.96–1.04 | -21.0 | 0.22 | Grab or recovery (PossessionTracker gain 'grab'/'recovery'): a soft gourd thunk into arms, cloth, and a short … |
| `SPK_KEEP_Pumpkin_Appear` | REVIEW · KEEP | SFX | 3D 12–180 |  | 1.746 | 1 | 1.0 | -20.0 | 0.49 | Pumpkin spawns / the intro beat's pumpkin_cue (t=3.0): the candle inside catches, two crooked bell notes, the … |
| `SPK_KEEP_Pumpkin_Reset` | REVIEW · KEEP | SFX | 3D 20–260 |  | 1.192 | 1 | 1.0 | -22.0 | 0.36 | Objective.reset (out of bounds, loose 10 s, new round): a paper 'poof' where it vanishes, then the candle reli… |
| `SPK_KEEP_QuickThrow` | REVIEW · KEEP | SFX | 3D 12–180 |  | 0.482 | 2 | 0.96–1.04 | -22.0 | 0.66 | Throw with charge < 0.6: a quick swish and a light snap. Short and high so it is clearly the opposite of the h… |
| `SPK_KEEP_Regrab_SamePlayer` | REVIEW · KEEP | SFX | 3D 12–180 |  | 0.675 | 1 | 1.0 | -22.0 | 0.35 | LitFuse HolderChange 'restored' (same player within FUSE_PERSIST 3 s): the fuse flicks back alight; a rising c… |
| `SPK_KEEP_ScoreTick_Subtle` | REVIEW · KEEP | SFX | 2D |  | 0.487 | 4 | 0.98–1.02 | -35.0 | 1.00 | LOCAL carrier, each whole point scored (rate-limit 1/s). An ember pop in a soft ceramic tick. Very quiet: the … |

## Match lifecycle, Top 3, Crooked Suburb slots (P0/P1)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MAP_CS_BellStinger` | REVIEW · KEEP | SFX | 2D |  | 4.528 | 1 | 1.0 | -20.0 | 0.56 | Slot bell_stinger (bus sfx, t=2.0): one strike of the crooked tower bell on D4, with a high answering strike. … |
| `SPK_MAP_CS_BellToll` | REVIEW · KEEP | SFX | 2D |  | 6.008 | 1 | 1.0 | -19.0 | 0.72 | Slot bell_toll (bus sfx, outro t=0.4): two slow tolls of the tower bell on D4 (an A3 bell measured 2% phone-ba… |
| `SPK_MAP_CS_IntroSting` | PROTOTYPE · TEMP | Music | 2D |  | 3.724 | 1 | 1.0 | -19.0 | 0.43 | Slot intro_sting (bus music, t=0.2 of crooked_suburb_intro): a short storybook opening on plucks, a low mallet… |
| `SPK_MAP_CS_LanternIgnite` | REVIEW · KEEP | SFX | 2D |  | 1.831 | 1 | 1.0 | -21.0 | 0.38 | Slot lantern_ignite (bus sfx, t=1.1): the street lanterns catch one after another, receding (each later one qu… |
| `SPK_MAP_CS_OutroSting` | PROTOTYPE · TEMP | Music | 2D |  | 3.537 | 1 | 1.0 | -20.0 | 0.30 | Slot outro_sting (bus music, outro t=0): the intro phrase answered downward, settling on D. 2.5 s. |
| `SPK_MATCH_Countdown_1` | REVIEW · KEEP | SFX | 2D |  | 0.808 | 1 | 1.0 | -20.0 | 0.63 | Countdown '1': heaviest stamp, pluck A3. Never replays if the client snaps forward. |
| `SPK_MATCH_Countdown_2` | REVIEW · KEEP | SFX | 2D |  | 0.842 | 1 | 1.0 | -20.5 | 0.67 | Countdown '2': the same gesture, slightly heavier, pluck F#3. |
| `SPK_MATCH_Countdown_3` | REVIEW · KEEP | SFX | 2D |  | 0.827 | 1 | 1.0 | -21.0 | 0.85 | Countdown '3' stamp on the server deadline (PhaseEndsAt - 3). Woodblock A5, pluck D3. |
| `SPK_MATCH_End` | REVIEW · KEEP | SFX | 2D |  | 3.378 | 1 | 1.0 | -16.0 | 0.55 | TIME! / '<NAME> WINS!' stamp (phase Ending, cue MatchEnding; 180 ms stamp, 1.5 s hold): heavy Ink Snap, a town… |
| `SPK_MATCH_Final10` | REVIEW · KEEP | SFX | 2D |  | 1.398 | 1 | 1.0 | -20.0 | 0.93 | Start of the final 10 s: three quickening woodblocks over a low pluck, then per-second SPK_MATCH_Final10_Tick.… |
| `SPK_MATCH_Final10_Tick` | REVIEW · KEEP | SFX | 2D |  | 0.494 | 2 | 0.995–1.005 | -27.0 | 1.00 | Once per second for the last 9 s (TEAM_MODE_HUD_REQUIREMENTS final 10 s tick). A dry low woodblock; alternate … |
| `SPK_MATCH_Final30` | REVIEW · KEEP | SFX | 2D |  | 3.26 | 1 | 1.0 | -21.0 | 0.42 | 'Last 30 seconds!' (client derives from PhaseEndsAt while Live; copy key hud.final). A crooked tower bell doub… |
| `SPK_MATCH_Intermission_Start` | REVIEW · KEEP | UI | 2D |  | 1.72 | 1 | 1.0 | -27.0 | 0.88 | Phase Waiting / Beginner next round (NEXT_ROUND_SECONDS): a page turns and a low plucked D-A settles. Calm. |
| `SPK_MATCH_Live_Start` | REVIEW · KEEP | SFX | 2D |  | 1.78 | 1 | 1.0 | -16.0 | 0.62 | GO! (phase Live after Countdown; cue MatchStart): the biggest Ink Snap, a bright D-A-D bell chord, a candle wh… |
| `SPK_MATCH_Loadout_Open` | REVIEW · KEEP | UI | 2D |  | 1.609 | 1 | 1.0 | -25.0 | 0.93 | Cue LoadoutSelect: a hand of monster cards fans out (three slides) and a soft bell. |
| `SPK_MATCH_PlayNext` | REVIEW · KEEP | UI | 2D |  | 0.918 | 1 | 1.0 | -24.0 | 0.65 | Play Again / next match chosen (intent casual.playAgain): an Ink Snap and a rising plucked A-D-F#: forward mot… |
| `SPK_MATCH_Ready_All` | REVIEW · KEEP | UI | 2D |  | 1.483 | 1 | 1.0 | -23.0 | 0.61 | MatchState.Ready == Present (loadout shrinks to READY_GRACE_SECONDS): three small stamps land in a row and a p… |
| `SPK_MATCH_ReturnSocial` | REVIEW · KEEP | UI | 2D |  | 1.841 | 1 | 1.0 | -26.0 | 0.45 | Back to Hub (intent hub.return, staging 'returning'): a page closes, a soft door-ish wood knock and a warm, se… |
| `SPK_MATCH_Rewards` | REVIEW · KEEP | UI | 2D |  | 1.61 | 1 | 1.0 | -25.0 | 0.61 | Cue Rewards screen opens: a candle catches and a soft bell. Individual lines use SPK_UI_Coin_Gain / XP_Gain / … |
| `SPK_MATCH_Scoreboard` | REVIEW · KEEP | UI | 2D |  | 0.878 | 1 | 1.0 | -27.0 | 0.89 | Cue Scoreboard: the sheet slides up and rows deal in 25 ms apart (max 400 ms): a long paper slide and a quick … |
| `SPK_MATCH_Top3_First` | REVIEW · KEEP | Music | 2D |  | 3.007 | 1 | 1.0 | -17.0 | 0.54 | 1st, clearly the strongest: a deeper creak, three candles lighting one by one, a heavy rank stamp, a full D-Ly… |
| `SPK_MATCH_Top3_Second` | REVIEW · KEEP | Music | 2D |  | 1.953 | 1 | 1.0 | -20.0 | 0.51 | 2nd: the same gesture one step up: two candles, a D-F#-A chord, a small bell. |
| `SPK_MATCH_Top3_Third` | REVIEW · KEEP | Music | 2D |  | 1.642 | 1 | 1.0 | -22.0 | 0.41 | 3rd doorway rises: a soft creak, one candle lights, a plucked D-A dyad and a paper rank stamp. |

## Monster attacks (P0)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MON_Ghost_Phase_End` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.863 | 2 | 0.97–1.03 | -22.0 | 0.65 | At TrailOff (~0.667 s): the taffy snaps back (a falling glass glide) and a soft pop as it turns solid again, t… |
| `SPK_MON_Ghost_Phase_Loop` | REVIEW · REVISE | SFX | 3D 10–140 | yes | 1.2 | 1 | 1.0 | -27.0 | 0.93 | Loop from PhaseStart to TrailOff (about 0.57 s; HEAT_MULT 2 means the carrier's fuse heats twice as fast). Fad… |
| `SPK_MON_Ghost_Phase_Start` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.852 | 2 | 0.97–1.03 | -21.0 | 0.72 | At WindupStart (PhaseStart lands at 0.1 s): an anticipation squash, then the body stretches like taffy in soft… |
| `SPK_MON_Skeleton_RattleApart_Burst` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.686 | 2 | 0.97–1.03 | -24.0 | 0.95 | While collapsed (0.05-0.45 s, under the ragdoll): the loose pieces jiggling in a playful rhythmic rattle, deca… |
| `SPK_MON_Skeleton_RattleApart_Reform` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.574 | 2 | 0.97–1.03 | -18.0 | 0.80 | Reassembly. The snap is at 0.15 s: start it 0.15 s before reasmAt (known when collapse begins) so the snap lan… |
| `SPK_MON_Skeleton_RattleApart_Start` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.696 | 2 | 0.97–1.03 | -19.0 | 0.91 | At Collapse (collEnd set): the skull pops, the pieces scatter as a falling bone-xylophone clatter, the jaw cha… |
| `SPK_MON_Werewolf_Pounce_Air` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.67 | 2 | 0.96–1.04 | -22.0 | 0.66 | From AttackRelease for the 0.35 s lunge (DURATION): a low-mid air rush with fur flutter. Carrier variant (no l… |
| `SPK_MON_Werewolf_Pounce_Hit` | PROTOTYPE · TEMP | SFX | 3D 10–160 |  | 0.444 | 2 | 0.97–1.03 | -17.0 | 0.23 | On the authoritative knock (victim hBy/hTier 2), layered over Land: the gameplay Ink Snap plus three claw rake… |
| `SPK_MON_Werewolf_Pounce_Land` | PROTOTYPE · TEMP | SFX | 3D 10–140 |  | 0.481 | 3 | 0.95–1.05 | -19.0 | 0.37 | At pwEnd (or the Impact marker, +0.367 s) when it lands, hit or miss: a heavy padded thud, a dirt scuff and a … |
| `SPK_MON_Werewolf_Pounce_Start` | PROTOTYPE · TEMP | SFX | 3D 10–140 |  | 0.554 | 2 | 0.96–1.04 | -21.0 | 0.28 | At WindupStart (0.15 s before AttackRelease / pwStart): fur and body coil, a short nasal huff (no growl), then… |
| `SPK_MON_Witch_HexGust_Cast` | REVIEW · KEEP | SFX | 3D 10–140 |  | 1.309 | 2 | 0.97–1.03 | -21.0 | 0.86 | At WindupStart: the hat brim and robe gather (cloth, a reversed breath drawing in), then the release flick at … |
| `SPK_MON_Witch_HexGust_Impact` | REVIEW · KEEP | SFX | 3D 10–160 |  | 1.14 | 2 | 0.97–1.03 | -19.0 | 0.89 | Gust hits a player (or nudges the pumpkin, PUMPKIN_NUDGE): the Ink Snap with a curl of paper and a hexed littl… |
| `SPK_MON_Witch_HexGust_Travel` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.776 | 2 | 0.96–1.04 | -21.0 | 0.57 | At gsFired (the cone fires instantly; there is no projectile): the hex wind sweeping the cone, a spiralling gu… |

## Monster presentation and footsteps (P1)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MON_Ghost_Footstep` | REVIEW · KEEP | SFX | 3D 6–70 |  | 0.52 | 4 | 0.94–1.06 | -37.0 | 0.75 | The Ghost floats, so no step: a faint glass breath on the run cycle (audio-brief CH-03). Quietest of the four;… |
| `SPK_MON_Ghost_ResultPose` | REVIEW · KEEP | SFX | 2D |  | 1.476 | 1 | 1.0 | -22.0 | 0.94 | Ghost strikes its Top 3 / results pose: the leitmotif, a rank stamp and a plucked D chord. |
| `SPK_MON_Ghost_Select` | REVIEW · KEEP | UI | 2D |  | 1.454 | 1 | 1.0 | -25.0 | 0.99 | Ghost card chosen in loadout / Locker, layered with SPK_UI_Select: the Ghost's leitmotif. |
| `SPK_MON_Ghost_Spawn` | REVIEW · KEEP | SFX | 3D 10–140 |  | 1.505 | 1 | 1.0 | -23.0 | 0.83 | Ghost spawns into the map (or respawns after OOB): a paper-and-candle poof, then the leitmotif. |
| `SPK_MON_Skeleton_Footstep` | REVIEW · KEEP | SFX | 3D 6–70 |  | 0.15 | 4 | 0.94–1.06 | -33.0 | 0.26 | Footstep marker f0/f10: a heavy knuckle-stride knock with a dry bone click on top. |
| `SPK_MON_Skeleton_ResultPose` | REVIEW · KEEP | SFX | 2D |  | 1.464 | 1 | 1.0 | -22.0 | 0.71 | Skeleton strikes its Top 3 / results pose: the leitmotif, a rank stamp and a plucked D chord. |
| `SPK_MON_Skeleton_Select` | REVIEW · KEEP | UI | 2D |  | 0.624 | 1 | 1.0 | -25.0 | 0.94 | Skeleton card chosen in loadout / Locker, layered with SPK_UI_Select: the Skeleton's leitmotif. |
| `SPK_MON_Skeleton_Spawn` | REVIEW · KEEP | SFX | 3D 10–140 |  | 0.68 | 1 | 1.0 | -23.0 | 0.62 | Skeleton spawns into the map (or respawns after OOB): a paper-and-candle poof, then the leitmotif. |
| `SPK_MON_Werewolf_Footstep` | PROTOTYPE · TEMP | SFX | 3D 6–70 |  | 0.145 | 4 | 0.94–1.06 | -33.0 | 0.26 | Footstep marker (run lope): a padded paw thump and a claw tick. Rate-limit to the marker. |
| `SPK_MON_Werewolf_ResultPose` | REVIEW · KEEP | SFX | 2D |  | 1.481 | 1 | 1.0 | -22.0 | 0.60 | Werewolf strikes its Top 3 / results pose: the leitmotif, a rank stamp and a plucked D chord. |
| `SPK_MON_Werewolf_Select` | REVIEW · KEEP | UI | 2D |  | 1.414 | 1 | 1.0 | -25.0 | 0.64 | Werewolf card chosen in loadout / Locker, layered with SPK_UI_Select: the Werewolf's leitmotif. |
| `SPK_MON_Werewolf_Spawn` | REVIEW · KEEP | SFX | 3D 10–140 |  | 1.469 | 1 | 1.0 | -23.0 | 0.54 | Werewolf spawns into the map (or respawns after OOB): a paper-and-candle poof, then the leitmotif. |
| `SPK_MON_Witch_Footstep` | PROTOTYPE · TEMP | SFX | 3D 6–70 |  | 0.15 | 4 | 0.94–1.06 | -34.0 | 0.79 | Footstep marker f0/f8: a scuttle under the robe: a robe swish and a soft heel tap. |
| `SPK_MON_Witch_ResultPose` | REVIEW · KEEP | SFX | 2D |  | 1.567 | 1 | 1.0 | -22.0 | 0.88 | Witch strikes its Top 3 / results pose: the leitmotif, a rank stamp and a plucked D chord. |
| `SPK_MON_Witch_Select` | REVIEW · KEEP | UI | 2D |  | 1.622 | 1 | 1.0 | -25.0 | 0.99 | Witch card chosen in loadout / Locker, layered with SPK_UI_Select: the Witch's leitmotif. |
| `SPK_MON_Witch_Spawn` | REVIEW · KEEP | SFX | 3D 10–140 |  | 1.684 | 1 | 1.0 | -23.0 | 0.74 | Witch spawns into the map (or respawns after OOB): a paper-and-candle poof, then the leitmotif. |

## Ambience and Beginner (P1)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_AMB_CrookedSuburb_Bed` | PROTOTYPE · TEMP | Ambience | 2D | yes | 60.0 | 1 | 1.0 | -26.0 | 0.51 | Crooked Suburb match bed, 60 s stereo loop (also the map's 'ambience' slot): moonlit wind with more movement, … |
| `SPK_AMB_CrookedSuburb_DistantDoor` | PROTOTYPE · TEMP | Ambience | 3D 20–260 |  | 2.419 | 2 | 0.96–1.04 | -31.0 | 0.09 | Somewhere a door creaks and shuts: the town is lived in. |
| `SPK_AMB_CrookedSuburb_SignCreak` | PROTOTYPE · TEMP | Ambience | 3D 20–260 |  | 2.526 | 2 | 0.95–1.05 | -30.0 | 0.97 | A crooked shop sign swinging on its iron hooks: two slow creaks. |
| `SPK_AMB_CrookedSuburb_Town` | PROTOTYPE · TEMP | Ambience | 2D | yes | 40.0 | 1 | 1.0 | -30.0 | 0.30 | Zone layer among the houses, 40 s stereo loop: chimney fires behind walls, far-off doors and knocks, a clink, … |
| `SPK_AMB_CrookedSuburb_Woods` | PROTOTYPE · TEMP | Ambience | 2D | yes | 40.0 | 1 | 1.0 | -29.0 | 0.64 | Zone layer near the woods' edge, 40 s stereo loop over the bed: wind in the trees (brighter, more whistle), de… |
| `SPK_AMB_Hub_Bed` | PROTOTYPE · TEMP | Ambience | 2D | yes | 60.0 | 1 | 1.0 | -27.0 | 0.32 | Hub plaza night bed, 60 s stereo loop: soft wind, a hearth behind the walls, a well dripping now and then, dis… |
| `SPK_AMB_Hub_DistantBell` | REVIEW · KEEP | Ambience | 3D 20–260 |  | 5.011 | 2 | 0.98–1.02 | -30.0 | 0.58 | A far tower bell, once. At most every 60-120 s. |
| `SPK_AMB_Hub_LeafRustle` | PROTOTYPE · TEMP | Ambience | 3D 20–260 |  | 2.228 | 3 | 0.95–1.05 | -31.0 | 0.68 | A swirl of leaves near a tree emitter. |
| `SPK_AMB_Hub_WindChime` | REVIEW · KEEP | Ambience | 3D 20–260 |  | 3.997 | 2 | 0.99–1.01 | -31.0 | 1.00 | A porch wind chime caught by a gust (D-Lydian tubes). |
| `SPK_AMB_Hub_WoodCreak` | PROTOTYPE · TEMP | Ambience | 3D 20–260 |  | 2.124 | 3 | 0.95–1.05 | -31.0 | 0.45 | A beam or porch board settling. Every 15-40 s at a random building emitter. |
| `SPK_AMB_Yard_Bed` | PROTOTYPE · TEMP | Ambience | 2D | yes | 60.0 | 1 | 1.0 | -28.0 | 0.38 | Beginner 'The Yard' bed, 60 s stereo loop: a gentle breeze, a garden chime that rings a little more often (fri… |
| `SPK_AMB_Yard_FenceCreak` | PROTOTYPE · TEMP | Ambience | 3D 20–260 |  | 2.111 | 2 | 0.95–1.05 | -31.0 | 0.46 | The garden gate or fence leaning in the breeze. |
| `SPK_YARD_Scarecrow_Tumble` | PROTOTYPE · TEMP | SFX | 3D 10–160 |  | 0.681 | 2 | 0.95–1.05 | -21.0 | 0.54 | FTUE practice target: a scarecrow hit by an attack tumbles comically (straw rustle, a wooden post knock, a clo… |
| `SPK_YARD_Tutorial_Hint` | REVIEW · KEEP | UI | 2D |  | 1.077 | 1 | 1.0 | -30.0 | 0.99 | A hint appears (idle too long): a soft glass note and a paper whisper. Gentle nudge. |
| `SPK_YARD_Tutorial_Objective` | REVIEW · KEEP | UI | 2D |  | 1.084 | 1 | 1.0 | -25.0 | 0.93 | A new FTUE objective card ('[Attack] Pounce a scarecrow'): a card placed and a curious plucked D-E-A question … |
| `SPK_YARD_Tutorial_StepComplete` | REVIEW · KEEP | UI | 2D |  | 1.268 | 1 | 1.0 | -23.0 | 0.89 | A tutorial step completed: an Ink Snap tick-mark and the answer to the objective's question (D-E-A resolving t… |

## Music (P2)

| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |
|---|---|---|---|---|---|---|---|---|---|---|
| `SPK_MUS_Motif_Sketch` | PROTOTYPE · TEMP | Music | 2D |  | 21.501 | 1 | 1.0 | -21.0 | 0.72 | Direction sketch only: 8 bars at 100 BPM in D (D | C/D | Bb | A | D | E/D | Bb | A-D). Pizzicato melody, pluck… |

## Loop seams

`local_jump` is the wrap step divided by the mean step within 2 ms of it (about 1 means continuous; > 4 means a splice). `hf_pct` is the percentile of the seam's > 9 kHz energy among all 10 ms windows.

| Loop | Length (s) | local_jump | hf_pct | Integrated LUFS |
|---|---|---|---|---|
| `SPK_KEEP_Carry_Loop_Subtle` | 6.0 | 0.49 | 63.9 | -38.0 |
| `SPK_KEEP_LitFuse_Stage1` | 4.0 | 0.2 | 91.7 | -31.0 |
| `SPK_KEEP_LitFuse_Stage2` | 3.0 | 1.54 | 99.7 | -27.0 |
| `SPK_KEEP_LitFuse_Stage3` | 2.0 | 0.0 | 95.0 | -23.5 |
| `SPK_MON_Ghost_Phase_Loop` | 1.2 | 1.51 | 44.1 | -27.0 |
| `SPK_AMB_CrookedSuburb_Bed` | 60.0 | 0.62 | 95.3 | -26.0 |
| `SPK_AMB_CrookedSuburb_Town` | 40.0 | 0.8 | 76.3 | -30.0 |
| `SPK_AMB_CrookedSuburb_Woods` | 40.0 | 0.69 | 95.7 | -29.0 |
| `SPK_AMB_Hub_Bed` | 60.0 | 1.23 | 26.6 | -27.0 |
| `SPK_AMB_Yard_Bed` | 60.0 | 1.75 | 9.4 | -28.0 |
