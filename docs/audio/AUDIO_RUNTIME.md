# Audio runtime

**Status 2026-10-15: wired to the approved sounds.** The owner listened to the 82 REVIEW masters and approved every one with a chosen take ([audio_approval_2026-10-15.json](../../assets/audio/audio_approval_2026-10-15.json)). The chosen takes are uploaded under RolaWorks ([audio_uploads_2026-10-15.json](../../assets/audio/audio_uploads_2026-10-15.json), type and creator verified in Studio by the lead) and their ids are in the registry and the manifest. Nobody has heard them **in the game** yet: the levels below are computed from the measured loudness, not set by ear (see "Studio listening still to do"). The candidate review is in [AUDIO_REVIEW_2026-10-15](AUDIO_REVIEW_2026-10-15.md).

## Sound groups

`SoundService.Master` holds four SoundGroups. Each takes its own Settings slider times Master:

| Group | Settings slider (`ControlSettings`) |
|---|---|
| Music | Music (`MusicVolume`) |
| SFX | Sound effects (`SfxVolume`) |
| Ambience | Ambience (`AmbienceVolume`) |
| UI | Menu sounds (`UiVolume`) |

- The numbers come from the pure `src/shared/Audio/AudioMix.luau`.
- Master's own SoundGroup stays at volume 1. The master factor is folded into each child group, so the result is right whether or not the engine compounds nested SoundGroup volumes.
- `UI/Session.applySettings` calls `AudioPlayer.applySettings` on every preview and save. `Controllers/AudioController` creates the groups at the defaults if the player's settings have not arrived yet.
- **Routing (checked 2026-10-15).** `Presentation/Cinematic/SequencePlayer` plays a map slot (`Maps/<map>/Audio`) by name through `AudioPlayer.play`, which gives every Sound its cue's SoundGroup: the Crooked Suburb bed is Ambience (never the Sound effects slider), the stings are Music, the bells, lanterns and pumpkin beat are SFX. UI cues are UI. `tests/Audio.spec.luau` ("routing") checks that every cue follows exactly its own slider and each map slot's group; static check rule 14 fails any Sound made outside `AudioPlayer`. `AudioPlayer.play` refuses a looping cue (a loop played as a one-shot would never end): loops go through `setLoop`.

## One registry, one player

| Module | Role |
|---|---|
| `src/shared/Audio/SoundRegistry.luau` | `ASSETS`: the 82 approved sounds, the only ones that can hold an asset id, with each chosen take's group, LUFS and true peak. `cues`: every hook's sound (`source` = an approved sound; no source = silent by design, `pending` says what it waits for), group, mix tier, level, pitch range, loop, spatial roll-off, rate limit, masks |
| `src/shared/Audio/CueThrottle.luau` | Per-cue gap and burst limits, plus focus settling |
| `src/shared/Audio/PumpkinAudioCues.luau` | Pumpkin attribute diff to cues (pickup / re-grab / new carrier, throw, heavy throw, impact, reset, burst, fuse loop) |
| `src/shared/Audio/ScoreAudioCues.luau` | Live board (`MatchState.Scores`, `Carrier`) to the score tick and the lead taken / lost / changed |
| `src/shared/Audio/MonsterAudioCues.luau` | An ability use (`abAt`) to its timed beats per monster |
| `src/shared/Audio/MatchAudioCues.luau` | Match phase cue to sound, the intermission, the loadout / 3-2-1 / final-seconds beats from the server deadline, everyone ready |
| `src/shared/Audio/AmbienceSchedule.luau` | The Hub's sparse random one-shots |
| `src/shared/Audio/CharacterSounds.luau` | The stock humanoid sound names that are suppressed |
| `src/client/Presentation/Audio/AudioPlayer.luau` | The only code that creates a Sound or a SoundGroup (static check rule 14) |
| `src/client/Presentation/Audio/GameAudio.luau` | Follows the replicated pumpkin, actor and MatchState attributes |
| `src/client/Presentation/Audio/HubAmbience.luau` | Schedules the Hub one-shots (Hub place only) |
| `src/shared/Audio/MusicState.luau` | Pure: the facts (place role, Router route, shop open, MatchType, time left, HOT latch) to the music state, its loop cue and the outcome sting |
| `src/client/Presentation/Audio/MusicDirector.luau` | The one music owner: samples the facts on change, drives `AudioPlayer.setMusic` |
| `src/client/Controllers/CharacterSoundsController.luau` | Mutes any stock character sound that still appears |

A silent cue returns at once. It creates nothing and schedules nothing. Audio is client-only presentation: nothing here is sent to the server or feeds gameplay.

## Mix

Each cue sits in a tier with a target loudness; its `Sound.Volume` is the gain from the chosen take's measured integrated loudness to the target, capped so the take's true peak stays under -1 dBTP and the gain under +6 dB (`SoundRegistry.volumeFor`). A cue may set its own `level` inside its tier.

| Tier | Target (LUFS, before the sliders) | Cues |
|---|---|---|
| critical | -21 (Burst -17, the loudest; fuse loops -27 / -25 / -23) | pumpkin beats, abilities and their follow-ups |
| world | -24 (score tick -35, lead lost -28) | match countdown / final seconds / end, map and Yard bells, monster spawns and result poses, the lead |
| ui | -31 (hover -38, focus -34) | buttons, panels, stamps, toasts, rewards, monster select, tutorial cards |
| ambience | -38 | the Hub's bell and chime |

`tests/Audio.spec.luau` ("mix") checks the hierarchy (tier means critical > world > UI > ambience, the quietest one-shot gameplay beat above the loudest UI cue, the burst the loudest one-shot) and the headroom cap. This assumes `Sound.Volume` is a linear gain with 1 = unity; it is a starting point for the Studio pass, not a mix done by ear.

## Cue mapping (2026-10-15)

Remaps where the old source was never approved, and why:

| Cue | Was | Now | Why |
|---|---|---|---|
| `Pumpkin_Pickup` | SPK_KEEP_Pickup (TEMP) | SPK_KEEP_Carry_Start | the approved "it's yours" pluck; played 3D at the pumpkin for everyone |
| `Ability_Werewolf` | SPK_MON_Werewolf_Pounce_Start (TEMP) | SPK_MON_Werewolf_Pounce_Air | the lunge's air rush; plays on the release (`pwStart`), after the windup |
| `Mastery_CandleLit` | nearest SPK_UI_Challenge_Complete | same, now its source | "Ink Snap, a candle catch and a plucked rise": a small warm candle beat |
| `Mastery_CandleTen` | nearest SPK_UI_Level_Up | same, now its source | the larger beat for the tenth candle |
| `Yard_Bell` | nearest SPK_MAP_CS_BellToll | same, now its source | the tower bell's two slow tolls |
| `Yard_Choose`, `UI_Stamp` | nearest SPK_UI_Select | same, now its source | the Ink Snap selection; the chosen monster's own Select plays over Yard_Choose |
| `Tutorial_Bell` | nearest SPK_AMB_Hub_DistantBell | SPK_MAP_CS_LanternIgnite (group now SFX) | the beat is "the lane's lanterns wake, one by one": literally the lantern ignite |
| `Tutorial_FinalBell` / `_Reward` / `_PumpkinReveal` | nearest | BellToll / Reward_Unlock / Pumpkin_Appear | the same beats as the Keep map and the reward claim |
| `Fuse_Stage3` | SPK_KEEP_LitFuse_Stage3 (TEMP) | SPK_KEEP_LitFuse_Stage2 at 1.12x speed, +2 dB | silence at the most urgent stage would read as the fuse going out; **verify by ear** |
| `Crate_Curio_Turn` / `_Lid` | new (2026-10-19, crate family) | SPK_UI_Crate_Latch 1.20-1.26x / SPK_UI_Crate_LidOpen 1.08-1.12x | the curio trunk's light brass turn-button and stepped lid (`UX/CrateTypes`); **verify by ear** |
| `Crate_Monster_Bolt` / `_Lid` | new | SPK_UI_Crate_Latch 0.78-0.82x / SPK_UI_Crate_LidOpen 0.80-0.84x | the monster trunk's heavy iron bolt and fanged lid; **verify by ear** |
| `Crate_Parcel_Peel` / `_Lid` | new | SPK_UI_Open_Panel 0.84-0.88x / SPK_UI_Close_Panel 0.72-0.76x (group UI) | the parcel's sealed paper band and its light box lid; **verify by ear** |
| `Crate_Seasonal_Hook` / `_Lid` | new | SPK_UI_Crate_Latch 1.34-1.40x / SPK_UI_Crate_LidOpen 1.16-1.20x | the hatbox's small bronze hook and drum lid; **verify by ear**. All eight wait for their own masters (`tools/music/sfx.mjs`) |

Left silent (no approved sound honestly fits; `pending` names what each waits for): `Pumpkin_Impact`, `Hit_Heavy` (Impact_Light / Impact_Heavy are TEMP), `Match_Top3` (Top3 stings are TEMP; the monsters' ResultPose sounds carry the podium), `Map_CS_IntroSting`, `Map_CS_OutroSting`, `Map_CS_Ambience` (TEMP sting and bed), `Yard_DoorWake`, `Yard_DoorOpen`, `Yard_GateOpen`, `Tutorial_Knock`, `Tutorial_DoorOpen`, `Tutorial_DashGate`, `Tutorial_GateOpen` (no door, knock or gate master), `Tutorial_Arrival` (no music), `Tutorial_LitFuseLesson` and `Tutorial_MonsterPreview` (the pumpkin's fuse loop and the display monster's ability cue already sound there).

**Dash** has no cue: no approved sound is a dash. The Werewolf's Pounce_Air is the closest whoosh, but it is that monster's ability signature; reusing it for every monster's Dash would blur both. Dash stays silent until a dash master is made and approved.

**Approved but not hooked:** `SPK_UI_Challenge_Progress` (no challenge UI exists at runtime) and `SPK_UI_Save` (the Settings sheet saves on every close, changed or not; a save chime each time would be noise until it knows a value changed). The spec pins this list.

## Hooks

| Hook | Where | Cue(s) |
|---|---|---|
| Hover | `UI/Ink/Feel` (every Ink control) | `UI_Hover`: at most 3 per 0.6 s sweep and 80 ms apart; never on touch |
| Gamepad focus | `UI/Ink/Feel` | `UI_Focus`: plays only where focus rests (90 ms settle) |
| Press | `UI/Ink/Feel` via `Controls` | `UI_Press_Primary`, `UI_Press_Secondary`, `UI_Back`, `UI_Tab`; a disabled control is silent |
| Ready accepted | `Screens/Match/MonsterSelect` | `UI_Ready` (masks the stamp) |
| Monster picked | `Screens/Match/MonsterSelect.choose`, `Cinematic/YardPresentation.choose` | `Select_<Monster>` (+ `Yard_Choose` in the Yard) |
| Panel open / close, stamp | `UI/Ink/Motion` | `UI_Paper_Open` / `UI_Paper_Close`, `UI_Stamp` |
| Toast | `UI/Ink/Pieces.toast` | success `UI_Success`, warning `UI_Toast`, error `UI_Error` |
| Mastery candle lit | `UI/Ink/MasteryCandles` | `Mastery_CandleLit`; candle 10 `Mastery_CandleTen` |
| Roster unlock | `Screens/Beginner/RosterChoice` | `Roster_Unlock` |
| Rewards count-up | `Screens/Match/Postmatch` (each slip as it starts counting) | coins `Rewards_Coin`, Account XP `Rewards_XP`, Mastery `Rewards_Score`; a level up `Rewards_LevelUp` |
| Play Again accepted | `Screens/Match/Postmatch` | `Match_PlayNext` |
| Match found (Ranked) | `Screens/TravelCard` (staging `matchFound`) | `UI_MatchFound` |
| Contextual tip | `Screens/Match/KeepHud.showTip` | `Tutorial_Hint` |
| First Knock objective / finished beat | `Screens/TutorialScreens` (new slip beat, beat stamp) | `Tutorial_Objective`, `Tutorial_StepComplete` |
| Yard doors and graduation | `Cinematic/YardPresentation` | `Yard_*` |
| The First Knock | `Cinematic/FirstKnockPresentation` | the 11 `Tutorial_*` hooks, in `FirstKnockAudio.GROUPS` |
| Top 3 | `Cinematic/Top3StagePresenter.reveal` (each figure takes its plinth; Reduced Motion: winners only) | `ResultPose_<Monster>` |
| Pumpkin | `GameAudio` (objective attributes) | `Pumpkin_Pickup`, `_Regrab` (same player within FUSE_PERSIST), `_NewCarrier` (another player within STEAL_WINDOW of a non-throw drop), `_Throw`, `_ThrowHeavy`, `_Impact`, `_Reset`, `Fuse_Burst`; `Fuse_Stage1..3` loop while carried (3D at the pumpkin) |
| Spawn | `GameAudio` (actor `spawned` turns true) | `Spawn_<Monster>` at the body |
| Abilities | `GameAudio` (actor `abAt`, `MonsterAudioCues`) | Werewolf `Ability_Werewolf` at the release; Witch `Ability_Witch`, `Witch_GustTravel` on `gsFired`, `Witch_GustImpact` on each monster the gust hits; Ghost `Ability_Ghost`, `Ghost_PhaseEnd` at `phEnd`; Skeleton `Ability_Skeleton`, `Skeleton_Burst` +0.05 s, `Skeleton_Reform` 0.15 s before `collEnd` unless a heavy hit broke the collapse |
| Heavy hits | `GameAudio` (victim `hitImmEnd`, `hTier` 2) | `Hit_Heavy` (silent) |
| Live board | `GameAudio` (`MatchState.Scores`, `Carrier`) | `Keep_ScoreTick` (local carrier, each whole point), `Keep_LeaderTaken`, `Keep_LeaderLost`, `UI_LeaderChange` (anyone else; ties never count) |
| Match lifecycle | `GameAudio` (MatchState) | `Match_Intermission` (back to Waiting), `_LoadoutOpen`, `_LoadoutTick` / `_LoadoutFinal` (last 5 s), `_ReadyAll`, `_Countdown3/2/1`, `_LiveStart`, `_Final30`, `_Final10`, `_Final10Tick`, `_End`, `_Top3`, `_Scoreboard`, `_Rewards`, `_Return` |
| Crooked Suburb sequences | `SequencePlayer` (map slots) | `Map_CS_*` |
| Hub ambience | `HubAmbience` (Hub place only) | `Hub_DistantBell` every 60-120 s, `Hub_WindChime` every 20-45 s, random, 2D, Ambience |

Sound is never the only signal. Every hook sits on a beat that already has a visual.

## Anti-spam

Every cue has a gap; frequent ones also have a burst limit where every attempt counts, so a continuous sweep stays quiet. The spec ("throttle") simulates 20 attempts in one second: hover plays at most 3, tabs 4, stamps 3; score ticks at most 2 (and a 30-second carry at most 6); the loadout, countdown and final-ten ticks at most 2; a gust hitting a crowd 3; sixteen bodies spawning at once 3 per monster.

## Default character sounds

The stock Roblox humanoid sounds (Running footsteps, Jumping, Landing, FreeFalling, Climbing, Swimming, Splash, GettingUp, Died) are suppressed for every character. No approved footstep, jump or landing master exists, and none of the approved sounds honestly fits those, so there is no replacement yet.

1. **Override (primary).** `src/playerscripts/RbxCharacterSounds.client.luau` is an empty LocalScript mounted as `StarterPlayer.StarterPlayerScripts.RbxCharacterSounds` in the production, production-test, Crooked Suburb and hero-pumpkin projects. A player script of that name in StarterPlayerScripts takes the place of the engine's default, so the default never runs and never creates the sounds. This is the standard way to replace a default player script and costs nothing at runtime.
2. **Safety net.** `Controllers/CharacterSoundsController` watches every player's character and mutes (Volume 0, held at 0) any sound with one of those names that still appears under the HumanoidRootPart, re-applied on every respawn, in case a place is built without the override or the engine changes how it adds them.

It never creates a sound and never touches ours: no registry cue uses one of those names (spec). The gameplay cues (abilities, pumpkin, spawns) are untouched.

## Capture the Pumpkin cues (silent until the sound pass)

`GameAudio.watchCapture` plays a cue for each new `MatchState.CaptureEvents` entry (de-duplicated by `seq`, `Presentation/Objective/CaptureClient`; the mapping is `UX/CaptureHudView.describe`, pure and specced). Team-relative: "ours" and "theirs" are different cues. The pumpkins' own pickup / throw / impact sounds already follow each team pumpkin (`watchObjective` is per part). **No approved master fits any of these yet, so all twelve are registered with no source (id 0 = silent) and `pending` names the sound each waits for**: `Capture_StolenMine` (cracked bell and hollow knock), `Capture_StolenTheirs` (wooden creak), `Capture_ReturnedMine` (warm chime), `Capture_ReturnedTheirs` (muted pluck), `Capture_ScoredMine` (sting, 2 s or less), `Capture_ScoredTheirs` (low drum), `Capture_LastStand` and `Capture_Overtime` (one bell toll each), `Capture_CandleWarn` (slow tick, at most 2 per second), `Capture_Jostle` (dry crack), `Capture_Fumble` (pop and rattle), `Capture_Pending` (soft held tone). Each has a visual twin and a feed / banner line on the Capture HUD, so no information is audio-only. Music is unchanged: `MusicDirector` stays the only music owner and `MusicState` has no Capture state (its HOT latch keys off `PhaseEndsAt`, which is the Live backstop in Capture, so it does not fire mid-round).

## Shipping a sound

1. A human listens to the master and the owner approves it with a chosen take in an `assets/audio/audio_approval_*.json` record.
2. With the owner's explicit approval, the lead uploads the chosen take and records the verified id in an `assets/audio/audio_uploads_*.json` map.
3. `node tools/audio/apply-uploads.mjs <map.json>` writes the ids into the registry's `ASSETS` and the manifest's `robloxId` (marking the master approved with its chosen take). It refuses any name that is not approved.
4. `node tools/audio/apply-uploads.mjs --check` (also static check rule 14, so CI) fails when an id sits on an unapproved sound, the registry and manifest disagree, a non-zero id differs from the verified upload map, or a cue's source is not approved.
5. Map the cue in `cues` (`source = "<SPK name>"`). Every cue with that source plays it.

## Studio listening still to do

Nothing in this pass was listened to; the lead verifies by ear:

- The overall level and the tier balance (critical over world over UI, ambience low), especially the boosted cues (Carry_Start pickup, monster selects, the score tick) and whether +6 dB boosts distort.
- `Fuse_Stage3` (Stage 2 at 1.12x): does it read as an escalation, and does the loop seam hold at that speed?
- The Pounce air rush lining up with the lunge, Ghost Phase_End on the TrailOff, and the Skeleton Reform snap on the reassembly.
- Score tick and lead sounds in a real match: not tiring over a long carry.
- The Hub bell and chime: frequency feels sparse, not looping.
- Footsteps, jumps and landings are silent on every monster (check `HumanoidRootPart` has no audible Running/Jumping/Landing sounds), and every approved cue still plays.
- A sweep across the Hub buttons plays at most 3 hovers.

## Repetition and gap audit (2026-10-15, from source)

What can repeat in a normal round, and its limit (from `SoundRegistry` cue options and the throttle spec):

| Cue | Fires on | Limit | Pitch varies |
|---|---|---|---|
| `Keep_ScoreTick` | each whole point while you carry | gap 0.9 s, 6 per 8 s | ±2% |
| `UI_Hover` | button hover | gap 0.08 s, 3 per 0.6 s | yes |
| `Rewards_Coin` / `_XP` / `_Score` | reward count-up | gap 0.3 s | coin only |
| `Match_LoadoutTick` / `_Final10Tick` | last seconds of a timer | gap 0.5 s | no (a clock should not vary) |
| `Pumpkin_Regrab` | grabbing the same pumpkin again | gap 0.15 s | no |
| `Hub_WindChime` / `Hub_DistantBell` | random Hub ambience | every 20–45 s / 60–120 s | no |

No cue can stack into a continuous buzz. What a player will notice is **silence** where they expect sound, because those masters are not approved, so they stay silent rather than playing TEMP audio:

1. **Movement:** no footsteps, jumps or landings on any monster (the stock sounds are suppressed and no replacement exists). This is the biggest gap.
2. `Pumpkin_Impact` (the pumpkin landing after a throw) and `Hit_Heavy` (an attack connecting).
3. `Match_Top3` first-place sting, the Crooked Suburb intro and outro stings, and the map ambience bed.
4. Yard and tutorial doors and gates.

Next audio batch to record and approve, in that order.

## Launch monster ability sounds (2026-10-19, uploaded under RolaWorks)

Seven original one-shots (six abilities; the Gargoyle's Stone Drop has a dive and a landing) fill the gap where five launch monsters had no ability sound and the Vampire borrowed the Werewolf's air rush. Pure synthesis (noise, sines, biquads; no samples) by `node tools/music/sfx.mjs` (deterministic, mono 44.1 kHz 16-bit), written to `assets/audio/sfx/abilities/` (LFS-tracked) with the measured values in `measurements.json`. Owner pre-approved ([audio_approval_sfx_2026-10-19.json](../../assets/audio/audio_approval_sfx_2026-10-19.json)); registered like the music masters (ASSETS with id 0 and the measured LUFS / true peak, manifest entries). **Not uploaded and not heard in game: every one is silent until the lead listens and uploads them with the music** (`apply-uploads.mjs`).

| Sound | Ability | Length | LUFS | dBTP |
|---|---|---|---|---|
| `SPK_MON_Vampire_BatBurst` | Vampire, Bat Burst: two wing-flutter hops, soft whoosh, tiny bat squeaks | 0.78 s | -22 | -7.7 |
| `SPK_MON_Mummy_TangleWrap` | Mummy, Tangle Wrap: bandage lash, cloth snap, short wrap rustle | 0.8 s | -22 | -4.2 |
| `SPK_MON_Patchwork_StaticSlam` | Patchwork, Static Slam: stitched thud, playful crackle and zap ring | 0.95 s | -20 | -7.8 |
| `SPK_MON_Scarecrow_CrowScatter` | Scarecrow, Crow Scatter: cartoony caws and flaps scattering away | 1.3 s | -22 | -7.3 |
| `SPK_MON_Gargoyle_StoneDrop_Dive` | Gargoyle, Stone Drop dive: stone chip, falling stone whoosh | 0.62 s | -22 | -10.8 |
| `SPK_MON_Gargoyle_StoneDrop_Land` | Gargoyle, Stone Drop landing: chunky thud, stone crack, bouncing bits | 0.9 s | -19.6 | -2.1 |
| `SPK_MON_Slime_SludgeSlide` | Slime, Sludge Slide: gloopy squelch glide, bubble pops | 1 s | -22 | -10.5 |

Loudness sits with the existing ability effects (-19.6 to -24.6 LUFS), all true peaks at most -1 dBTP, no clipped samples. Cues (SFX, critical, spatial, ATTACK roll-off, 0.2 s gap): `Ability_Vampire`, `Ability_Mummy`, `Ability_Patchwork`, `Ability_Scarecrow`, `Ability_Gargoyle`, `Gargoyle_StoneLand`, `Ability_Slime`.

- **Wiring.** `MonsterAudioCues.ability` returns the monster's own cue at once (Mummy, Patchwork, Scarecrow, Slime). The Gargoyle's press is silent (the takeoff rise); the dive and the landing are stamped later by the simulation (`sdDive`, `sdLand`), so `GameAudio` plays `MonsterAudioCues.stoneBeat` when each stamp changes: `Ability_Gargoyle` on the dive (also the early double-press dive), `Gargoyle_StoneLand` on the landing. A flight a hit ends has no `sdLand`, so no landing sound.
- **Vampire fallback.** A cue with id 0 is silent and nothing that sounds today may go silent, so the Vampire plays `Ability_Vampire` only when `SoundRegistry.silent("Ability_Vampire")` is false, and the borrowed `Ability_Werewolf` air rush until then. The other five were silent before, so they simply start sounding when uploaded.
- **Listen for:** the Bat Burst reads as bats, not a second Werewolf; the Land thud has enough weight against the Pumpkin cues; the Crow Scatter caws read as cute, not harsh; the Static Slam crackle is playful rather than harsh in a 16-player crowd; the level of each against the existing ability cues.

## Monster unlock reveal (Vampire first)

`UX/MonsterUnlockView.CUES` names the cues; a spec checks each is in the registry. Silent today for lack of an approved master (listed in `CUE_GAPS`): `Yard_DoorWake` (lock/latch release) and `Yard_DoorOpen` (heavy door). Reused: `Mastery_CandleLit` (candles, one per candle), `Yard_Bell` (the silhouette), `Ability_Werewolf` (the flourish; Bat Burst has its own `Ability_Vampire` now and falls back to the same cue until it is uploaded), `UI_Paper_Open` (title), `UI_Stamp` (OWNED, via Motion.stamp), `Roster_Unlock` (actions). Still missing for the Vampire: bat wings, capelet cloth. Reduced Motion plays no travelling cues.

## Music

The original music (brief: [MUSIC_DESIGN](MUSIC_DESIGN.md); stems in `assets/audio/music/`, source in `tools/music/`) has **one owner**, `MusicDirector`, and one channel in `AudioPlayer` (`setMusic`): one loop at a time, a 1.5 s crossfade (0.6 s into a sting), every new loop starts at volume 0 and fades in (a rejoin or teleport never spikes), Sounds live in SoundService (a respawn touches nothing), everything goes through the Music SoundGroup (Master x the Music slider). The current loop plus the next likely one are preloaded (`AudioPlayer.preload`).

`MusicState.resolve` (pure, `tests/MusicState.spec.luau`) decides the state from the facts the client already has: the UI Router's route (`UX/UiRoute` over PlaceRole, this player's CasualState, `MatchState.Phase`, the local select / skip choices), `MatchState.MatchType` and `PhaseEndsAt` against the server clock, and the LocalPlayer attribute `UiShopOpen` (set by `Screens/Hub/ShopV2` while the shop is open; the dev-only `CuriosityShop` table does not set it).

| State | When | Loop cue (stem) |
|---|---|---|
| SOCIAL_HUB | Hub, not in a round (also a Match-place Waiting phase for Casual / Custom) | `Music_Hub` (SS_Hub_Theme) |
| YARD | The Yard, not in a round | `Music_Yard` (SS_Yard_Theme) |
| SHOP | Hub shop open | `Music_Shop` (SS_Shop_Theme) |
| MONSTER_SELECT | Router route select / quickSelect (Casual, Custom) | `Music_MonsterSelect` (SS_MonsterSelect) |
| KEEP_NORMAL | Live, Casual | `Music_KeepNormal` (SS_Keep_Normal) |
| KEEP_HOT | Live, Casual, last 60 s (latched for the match, never back) | `Music_KeepHot` (SS_Keep_Hot), same time position |
| CUSTOM_GAME | Live, Custom match: the same two Keep beds | `Music_KeepNormal` / `Music_KeepHot` |
| RANKED_STAGING / RANKED_GAME | Ranked: Waiting, select and the pre-live cinematic / Live | `Music_Ranked` (SS_Ranked_Theme), no restart between the two |
| RESULTS | Podium, Scoreboard, Rewards, choice | no loop: one outcome sting per match (`Sting_TopKeepers` / `Sting_Finish` / `Sting_Practice`), then quiet until the player is back in the social space |
| FIRST_KNOCK | Tutorial place | `Music_Yard` until it has its own |
| SILENT | Router place, Casual / Custom pre-live cinematic, the TIME! and Outro beats, a place with no match | none |

HOT is the clock (the last `HOT_SECONDS` of Live) latched per MatchId; the pumpkin, its carrier and hand-offs are not inputs, so it cannot flip back and forth. The sting outcome (`MusicState.outcome`, from `MatchState.Results`): practice when fewer than two finished, top for a podium place in the better half of the field, otherwise finish. `Sting_Ready` plays beside `UI_Ready` when READY is accepted. No ducking yet: the music sits under the SFX tiers by level (-28 / -29 LUFS beds, about -25 stings, before the sliders).

**Uploaded (2026-10-19).** All 16 music masters and the 7 ability sounds are uploaded under RolaWorks (`assets/audio/audio_uploads_2026-10-19.json`, ids verified in Studio as Audio owned by group 446344096) and applied with `apply-uploads.mjs`; they play from this build on. Levels are from measured loudness, not yet set by ear.

**Shipping the music.** The eleven stems are registered (`ASSETS` "SS_*", group Music, id 0 = silent, targeted loudness from the brief), approved by [audio_approval_music_2026-10-19.json](../../assets/audio/audio_approval_music_2026-10-19.json) and listed in the manifest. When a render is uploaded: set its measured lufs / peak in `ASSETS` and run `node tools/audio/apply-uploads.mjs <map.json>` (`{ "ids": { "SS_Hub_Theme": 123 } }`), the same audited path as the effects; every cue that names the stem plays it from then on. Not yet heard in game: the levels, the crossfades, the Normal to Hot seam and the sting timing are to be checked by ear in Studio.
