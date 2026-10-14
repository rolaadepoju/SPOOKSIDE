# Audio event map V1

**Status: PROPOSED, 2026-10-14. This is a contract only. No runtime code was changed.** It maps each game event to its sound, using the hooks that exist in the code today (replicated attributes, phases, cues, animation markers). Every sound id is listed with its files, status and QA in [AUDIO_IMPORT_MANIFEST_V1](AUDIO_IMPORT_MANIFEST_V1.md); the design rules are in [SPOOKSIDE_AUDIO_DIRECTION_V1](SPOOKSIDE_AUDIO_DIRECTION_V1.md). No Roblox asset ids exist yet (`robloxAssetId: null`).

## 1. How to play a sound

- **Group:** set `Sound.SoundGroup` to the manifest `category`. The groups already exist in `src/client/UI/Session.luau`: `UI`, `SFX`, `Ambience` and `Music`, with volume = setting × Master.
- **Takes:** if `variationGroup` is set, pick a random take and avoid repeating the previous one.
- **Pitch:** set `PlaybackSpeed` to a random value inside `pitchRange`.
- **2D:** parent to SoundService or a non-positional object.
- **3D:** parent to the actor's root, the pumpkin, or an emitter Attachment. Use `RollOffMode = InverseTapered` with the manifest's `rolloffMin` and `rolloffMax`.
- **Loops:** set `Looped = true`. Cross-fade between stage loops over 0.25 s. Stop a loop with an 80 ms fade.
- **Rate limits** below are minimum gaps between plays of the same id for one listener.
- **Accessibility:** every sound here has a visual equivalent that already exists or is specified. Audio is never the only signal (CROSS_PLATFORM_REQUIREMENTS §7).

## 2. Keep the Pumpkin

The pumpkin replicates through attributes, not remotes (`src/shared/Gameplay/Objective.luau`, `KeepThePumpkinRules.luau`, `src/shared/Pumpkin/LitFuse.luau`).

| Event (hook) | Sound | Space | Notes |
|---|---|---|---|
| Pumpkin spawns; intro beat `pumpkin_cue` (t = 3.0) | `SPK_KEEP_Pumpkin_Appear` | 3D at pumpkin | Also fills the CrookedSuburb `Audio.pumpkin_cue` slot |
| Pickup: `holder` changes and the gain is `grab` or `recovery` (`PossessionTracker.gain`) | `SPK_KEEP_Pickup` (3 takes) | 3D at pumpkin | Everyone hears it |
| …and the local player is the new holder | + `SPK_KEEP_Carry_Start` | 2D | Local only |
| Steal: the gain is `steal` | `SPK_KEEP_NewCarrier` (2 takes) | 3D at pumpkin | Replaces Pickup. Must cut through |
| Carry, for as long as `holder ≠ 0` | `SPK_KEEP_Carry_Loop_Subtle` (loop) | 3D at pumpkin | Stop on release |
| `LitFuse.setHolder` returns `restored` (same player within `FUSE_PERSIST` 3 s) | `SPK_KEEP_Regrab_SamePlayer` | 3D at pumpkin | Replaces Pickup |
| Fuse stage 1 / 2 / 3 (objective attr `fuse`, thresholds 0.02 / 0.5 / 0.8) | `SPK_KEEP_LitFuse_Stage1` / `_Stage2` / `_Stage3` (loops) | 3D at pumpkin | Cross-fade 0.25 s on change. Stage 0 means silence. Pair with `FuseController`'s `FuseGlow` pulsing at 1.5 / 2 / 3 Hz |
| Burst: objective `burstAt` is set (release reason `burst`) | `SPK_KEEP_LitFuse_Burst` | 3D, world_oneshot | Stop the stage loop. Duck Music −4 dB and Ambience −3 dB for 0.6 s. **Nothing reads `burstAt` on the client yet** |
| Charge starts: the carrier presses, model attr `chg` appears | `SPK_KEEP_HeavyThrow_Charge` | 3D at carrier | The "armed" mark at 0.48 s equals `CHARGED_THROW` 0.6 × `THROW_CHARGE_TIME` 0.8. Stop on release |
| Throw with `thrownCharge` < 0.6 | `SPK_KEEP_QuickThrow` (2 takes) | 3D | |
| Throw with `thrownCharge` ≥ 0.6 | `SPK_KEEP_HeavyThrow_Release` | 3D | |
| A thrown pumpkin lands, or a light hit (`Combat.thrownHits`, not heavy) | `SPK_KEEP_Impact_Light` (3 takes) | 3D | Rate limit 0.15 s |
| A thrown heavy hit on a player (victim `hTier` = 2, `hBy` = thrower) | `SPK_KEEP_Impact_Heavy` (2 takes) | 3D at victim | Lands on hit-stop `hStart` |
| Release reason `forcedDrop` | `SPK_KEEP_ForcedDrop` | 3D | Rattle Apart's `selfDrop` uses the Skeleton's own sounds |
| `Objective.reset` (out of bounds, loose 10 s, new round) | `SPK_KEEP_Pumpkin_Reset` | 3D at `PumpkinHome` | For out of bounds, also play the first 0.3 s at the old position |
| Local score rises by a whole point (`MatchState.Scores`, published every 0.5 s) | `SPK_KEEP_ScoreTick_Subtle` (4 takes) | 2D | Local carrier only. Rate limit 0.9 s |
| The local player becomes leader (derived from the order of `Scores`) | `SPK_KEEP_LeaderChange` over `SPK_UI_Leader_Change` | 2D | Rate limit 3 s |
| The local player loses the lead | `SPK_KEEP_LeaderLost` over `SPK_UI_Leader_Change` | 2D | Rate limit 3 s |
| Any other leader change | `SPK_UI_Leader_Change` | 2D | Rate limit 2 s |

## 3. Match lifecycle

Phases come from `ReplicatedStorage.MatchState` (`Phase`, `PhaseEndsAt`, `Cue`, `Ready`, `Present`); see `src/shared/Match/MatchTypes.luau` and `MatchLifecycle.luau`.

| Event (hook) | Sound | Group | Notes |
|---|---|---|---|
| Phase `Waiting` / Beginner next round (`NEXT_ROUND_SECONDS`) | `SPK_MATCH_Intermission_Start` | UI | |
| Cue `LoadoutSelect` (phase `Loadout`) | `SPK_MATCH_Loadout_Open` | UI | |
| `Ready == Present` (loadout shrinks to `READY_GRACE_SECONDS`) | `SPK_MATCH_Ready_All` | UI | Once per match |
| The local `ReadyUp` succeeds (button reads "Ready!") | `SPK_UI_Ready_Lock` | UI | |
| Countdown: `PhaseEndsAt` − 3 / − 2 / − 1 | `SPK_MATCH_Countdown_3` / `_2` / `_1` | SFX | On the server deadline. Never replay after snapping forward |
| Phase `Live` after `Countdown` (cue `MatchStart`, "GO!") | `SPK_MATCH_Live_Start` | SFX | Ambience −3 dB, recovering over 0.8 s |
| `Live` and `PhaseEndsAt − now` crosses 30 s | `SPK_MATCH_Final30` | SFX | **Derived client-side; no hook exists** (copy key `hud.final`) |
| …crosses 10 s | `SPK_MATCH_Final10`, then `SPK_MATCH_Final10_Tick` each second from 9 to 1 | SFX | Alternate takes 01 and 02 as tick-tock. **Derived** |
| Phase `Ending` (cue `MatchEnding`, TIME! / "X WINS!") | `SPK_MATCH_End` | SFX | Ambience −3 dB for 1.5 s |
| Phase `Podium` (cue `TopThree`): 3rd, then 2nd, then 1st revealed | `SPK_MATCH_Top3_Third` / `_Second` / `_First` | Music | On each doorway rise (UI_MOTION_V1, about 4 s total). If skipped, play only `_First` |
| …each winner's pose | `SPK_MON_<Monster>_ResultPose` | SFX | Optional; 0.3 s after its doorway sound |
| Cue `Scoreboard` | `SPK_MATCH_Scoreboard` | UI | |
| Cue `Rewards` | `SPK_MATCH_Rewards`, then per line `SPK_UI_XP_Gain` / `_Coin_Gain` / `_Reward_Unlock`, plus `_Level_Up` when `levelFrom ≠ levelTo` | UI | |
| Intent `casual.playAgain` | `SPK_MATCH_PlayNext` | UI | |
| Intent `hub.return` / staging `returning` | `SPK_MATCH_ReturnSocial` | UI | |
| Staging push `matchFound` | `SPK_UI_MatchFound` | UI | |

**Crooked Suburb presentation slots** (`src/shared/Maps/CrookedSuburb/Audio.luau`, played by `SequencePlayer.playCue`). Put the exported asset id in each slot's `soundId` after an approved upload.

| Slot | Sound |
|---|---|
| `intro_sting` | `SPK_MAP_CS_IntroSting` |
| `lantern_ignite` | `SPK_MAP_CS_LanternIgnite` |
| `bell_stinger` | `SPK_MAP_CS_BellStinger` |
| `pumpkin_cue` | `SPK_KEEP_Pumpkin_Appear` |
| `outro_sting` | `SPK_MAP_CS_OutroSting` |
| `bell_toll` | `SPK_MAP_CS_BellToll` |
| `ambience` | `SPK_AMB_CrookedSuburb_Bed` |

## 4. Monsters

Attack ids and tunables are in `src/shared/Catalog/AttackCatalog.luau`. Marker times are measured in `docs/art/<monster>/<monster>-production.md`. All sounds are 3D on the attacker unless noted.

| Event (hook) | Sound | Notes |
|---|---|---|
| Pounce WindupStart (0.15 s before `pwStart`) | `SPK_MON_Werewolf_Pounce_Start` | The push-off is built in at 0.15 s |
| Pounce AttackRelease (`pwStart`) | `SPK_MON_Werewolf_Pounce_Air` | 0.35 s lunge. Carrier variant: `PlaybackSpeed` 1.15 |
| Pounce lands at `pwEnd`, or the Impact marker at +0.367 s | `SPK_MON_Werewolf_Pounce_Land` | Hit or miss |
| Pounce hits (victim knocked, `hBy` = attacker) | + `SPK_MON_Werewolf_Pounce_Hit` | 3D at victim |
| Hex Gust WindupStart | `SPK_MON_Witch_HexGust_Cast` | The release flick is built in at 0.2 s (`gsAt`) |
| Hex Gust fires (`gsFired`) | `SPK_MON_Witch_HexGust_Travel` | An instant cone with no projectile. Place it at the cone's mid-point if possible |
| The gust hits a player or nudges the pumpkin | `SPK_MON_Witch_HexGust_Impact` | 3D at target |
| Phase Glide WindupStart (PhaseStart at 0.1 s) | `SPK_MON_Ghost_Phase_Start` | Satisfying with no hit |
| PhaseStart to TrailOff (`phEnd`) | `SPK_MON_Ghost_Phase_Loop` | About 0.57 s in practice. 80 ms fade-out |
| TrailOff | `SPK_MON_Ghost_Phase_End` | |
| Rattle Collapse (`collEnd` set) | `SPK_MON_Skeleton_RattleApart_Start`, then `_Burst` at +0.05 s | |
| Reassembly at `reasmAt` | `SPK_MON_Skeleton_RattleApart_Reform` | **Start it 0.15 s before `reasmAt`** so the snap lands on Reassemble. Stop it if the Rattle is broken (heavy hit clears `collEnd`) |
| Loadout / Locker selection | `SPK_MON_<Monster>_Select` over `SPK_UI_Select` | 2D |
| Spawn or respawn | `SPK_MON_<Monster>_Spawn` | |
| `Footstep` animation marker | `SPK_MON_<Monster>_Footstep` (4 takes) | Rate limit 0.12 s. Remote players' steps beyond 40 studs can be skipped |

## 5. UI (Midnight Paper and Ink)

| Event | Sound | Notes |
|---|---|---|
| Pointer hover | `SPK_UI_Hover_Subtle` (3) | Rate limit 0.08 s. Not on touch |
| Gamepad or TV focus move | `SPK_UI_Focus_Controller` (3) | Rate limit 0.06 s |
| Primary / secondary button press | `SPK_UI_Press_Primary` (3) / `SPK_UI_Press_Secondary` (3) | On press-in (70 ms) |
| Back / close | `SPK_UI_Back` (2) | |
| Panel or modal enter / exit | `SPK_UI_Open_Panel` / `SPK_UI_Close_Panel` | |
| Tab change | `SPK_UI_Tab` (3) | |
| Card or monster select | `SPK_UI_Select` (3) | |
| Success / error / warning | `SPK_UI_Success` / `SPK_UI_Error` / `SPK_UI_Warning` | Error uses `SliceViews.errorText(code)` and always shows text |
| Settings saved (`settings.update` ok) | `SPK_UI_Save` | |
| MEDIUM toast | `SPK_UI_Toast` | **No toast system exists yet** (NOTIFICATION_SYSTEM_V1). LOW toasts stay silent |
| UI timer ticks / final tick | `SPK_UI_Countdown_Tick` (2) / `SPK_UI_Countdown_Final` | |
| Coin gain | `SPK_UI_Coin_Gain` (4) | 1–6 plays, 45–70 ms apart, scaled by amount |
| XP gain, score count-up | `SPK_UI_XP_Gain` (3), `SPK_UI_Score_Gain` (4) | At most 3 per second |
| Challenge +1 / complete | `SPK_UI_Challenge_Progress` / `SPK_UI_Challenge_Complete` | **No challenge UI at runtime yet** |
| Claim (`reward.*` intents, CLAIMED! stamp) | `SPK_UI_Reward_Unlock` | |
| Level up | `SPK_UI_Level_Up` | The stamp lands at 0.44 s, after the bar fill |

## 6. Ambience

| Place | Bed (2D loop) | One-shots (3D, random emitters) |
|---|---|---|
| Hub (`HubPlaza`) | `SPK_AMB_Hub_Bed` | `_DistantBell` every 60–120 s; `_WoodCreak`, `_LeafRustle`, `_WindChime` every 8–25 s, at random among them |
| Crooked Suburb | `SPK_AMB_CrookedSuburb_Bed`, plus `_Woods` and `_Town` fading in by distance to those zones | `_SignCreak`, `_DistantDoor` every 10–30 s |
| Beginner (`dev_greybox_yard` until The Yard exists) | `SPK_AMB_Yard_Bed` | `SPK_AMB_Yard_FenceCreak` every 15–30 s |
| Beginner tutorial (`TutorialFlow`) | `SPK_YARD_Tutorial_Objective`, `_StepComplete`, `_Hint` (UI); `SPK_YARD_Scarecrow_Tumble` on a practice-target hit (SFX, 3D) | |

## 7. Gaps and contract notes for the runtime lane

1. **Final 30 / 10 s, leader change, Top 3 order:** there is no server event for these. Derive them on the client from `PhaseEndsAt`, `Scores` and `Results`. That is enough for audio.
2. **`burstAt` is not read on the client.** The Burst needs a client reader, the same way `FuseController` reads `fuse`.
3. **`SequencePlayer.playCue`** (`src/client/Presentation/Cinematic/SequencePlayer.luau:111-126`) parents a bare Sound with no SoundGroup. It also scales the `ambience` bus by `SfxVolume`. When the map cues get ids, they should use the matching SoundGroup so the Ambience and Music settings apply.
4. **No toast or challenge runtime** exists yet; their sounds wait for it.
5. **Hub and The Yard have no map ids.** The bed is chosen by place role (`PlaceDirectory`).
