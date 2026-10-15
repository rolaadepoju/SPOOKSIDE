# Audio runtime

**Status 2026-10-15: wired, silent.** Every hook below fires today and plays nothing, because every cue id in the registry is 0. No sound has been approved or uploaded. The candidate masters and their objective review are in [AUDIO_REVIEW_2026-10-15](AUDIO_REVIEW_2026-10-15.md).

## Sound groups

`SoundService.Master` holds four SoundGroups. Each takes its own Settings slider times Master:

| Group | Settings slider (`ControlSettings`) |
|---|---|
| Music | Music (`MusicVolume`) |
| SFX | Sound effects (`SfxVolume`) |
| Ambience | Ambience (`AmbienceVolume`) |
| UI | Menu sounds (`UiVolume`) |

- The numbers come from the pure `src/shared/Audio/AudioMix.luau`, which `tests/Audio.spec.luau` covers.
- Master's own SoundGroup stays at volume 1. The master factor is folded into each child group, so the result is right whether or not the engine compounds nested SoundGroup volumes.
- `UI/Session.applySettings` calls `AudioPlayer.applySettings` on every preview and save. `Controllers/AudioController` creates the groups at the defaults if the player's settings have not arrived yet.

**Fixed 2026-10-15.** `Presentation/Cinematic/SequencePlayer` used to create raw Sounds outside every group and scale them by hand. A map's `ambience` slot was scaled by the Sound effects slider. Map slots (`Maps/<map>/Audio`) now name registry cues, and those cues play in their own group. The Crooked Suburb bed is in Ambience and the stings are in Music.

## One registry, one player

| Module | Role |
|---|---|
| `src/shared/Audio/SoundRegistry.luau` | Every cue: id (0 = silent), group, volume, pitch range, loop, spatial roll-off, rate limit, masks, the reviewed master (`source`) or the nearest one for a GAP (`nearest`), and its review class |
| `src/shared/Audio/CueThrottle.luau` | Per-cue gap and burst limits, plus focus settling |
| `src/shared/Audio/PumpkinAudioCues.luau` | Pumpkin attribute diff to cues (pickup, throw, heavy throw, impact, reset, burst, fuse loop) |
| `src/shared/Audio/MatchAudioCues.luau` | Match phase cue to sound, the 3 / 2 / 1 and final-seconds beats from the server deadline, everyone ready |
| `src/client/Presentation/Audio/AudioPlayer.luau` | The only code that creates a Sound or a SoundGroup (static check rule 14) |
| `src/client/Presentation/Audio/GameAudio.luau` | Follows the replicated pumpkin, actor and MatchState attributes |

A silent cue returns at once. It creates nothing and schedules nothing.

## Hooks

| Hook | Where | Cue(s) |
|---|---|---|
| Hover | `UI/Ink/Feel` (every Ink control) | `UI_Hover`: at most 3 per 0.6 s sweep and 80 ms apart; never on touch |
| Gamepad focus | `UI/Ink/Feel` | `UI_Focus`: plays only where focus rests (90 ms settle) |
| Press | `UI/Ink/Feel` via `Controls` | `UI_Press_Primary` (candle buttons), `UI_Press_Secondary`, `UI_Back` (back glyph, back/close seals), `UI_Tab` (index tabs); a disabled control is silent |
| Ready accepted | `Screens/Match/MonsterSelect` (one hook) | `UI_Ready` (masks the stamp) |
| Panel open / close | `UI/Ink/Motion.panelIn` / `panelOut` | `UI_Paper_Open` / `UI_Paper_Close` (`UI_Stamp` for stamp panels) |
| Stamp | `UI/Ink/Motion.stamp` | `UI_Stamp` |
| Mastery candle lit | `UI/Ink/MasteryCandles` (flame catches) | `Mastery_CandleLit`; candle 10 plays `Mastery_CandleTen` |
| Roster unlock | `Screens/Beginner/RosterChoice` (server accepted) | `Roster_Unlock` |
| Yard doors and graduation | `Presentation/Cinematic/YardPresentation` | `Yard_Bell`, `Yard_DoorWake`, `Yard_DoorOpen`, `Yard_Choose`, `Yard_GateOpen` |
| The First Knock | `Presentation/Cinematic/FirstKnockPresentation` | the 11 `Tutorial_*` hooks, in `FirstKnockAudio.GROUPS` |
| Pumpkin | `GameAudio` (objective attributes) | `Pumpkin_Pickup`, `_Throw`, `_ThrowHeavy`, `_Impact`, `_Reset`, `Fuse_Burst`; `Fuse_Stage1..3` loop while carried (3D at the pumpkin) |
| Abilities, heavy hits | `GameAudio` (actor `abAt`, `hStart` + `hTier` 2) | `Ability_Werewolf`, `_Witch`, `_Ghost`, `_Skeleton`, `Hit_Heavy` |
| Match lifecycle | `GameAudio` (MatchState) | `Match_LoadoutOpen`, `_ReadyAll`, `_Countdown3/2/1`, `_LiveStart`, `_Final30`, `_Final10`, `_Final10Tick`, `_End`, `_Top3`, `_Scoreboard`, `_Rewards`, `_Return` |
| Crooked Suburb sequences | `SequencePlayer` (map slots) | `Map_CS_*` |

Sound is never the only signal. Every hook sits on a beat that already has a visual.

## Shipping a sound

1. A human listens to the master in `assets/audio/review/` (see the review's "What needs a human ear").
2. If it is approved, set its manifest entry in `assets/audio/audio_manifest.json` to `status: approved`. Uploading it needs the developer's explicit approval.
3. Put the asset id in the master's `robloxId` and in the cue's `id` in `SoundRegistry`. Static check rule 14 fails when a non-zero registry id is not an approved manifest master.
4. Nothing else changes. The hook starts playing.

## Studio verification still to run

None of this has been played in Studio yet. Still to check:

- With all ids at 0, nothing is created under SoundService except `Master` and its four groups. In Studio, `SoundService:GetAttribute("LastAudioCue")` names the last cue that played, so it only appears after a non-zero id.
- Moving the five sliders changes the four group volumes.
- After one test id is set locally, a sweep across the Hub buttons plays at most 3 hovers.
