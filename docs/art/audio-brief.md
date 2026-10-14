# SPOOKSIDE audio brief (PROPOSED, 2026-10-14)

> **Update 2026-10-14:** at the developer's request, a V1 candidate sound set was synthesised from code. It covers UI, Keep the Pumpkin, the match lifecycle, the four attacks, ambience and a music sketch. It lives in `audio/`, the toolkit in `tools/audio/`, and the docs in [docs/audio/](../audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md). That direction lists where it departs from this brief (§10). Nothing is wired into the game or uploaded, and nothing is approved.

The first audio direction for SPOOKSIDE. **Status: PROPOSED.** The developer approves it before any sound is commissioned, made or uploaded. **No audio exists in the game today, and none may be presented as final until it is approved.** It follows the art bible's identity (CROOKED & CANDLELIT, 70% cute, 30% creepy, never realistic horror) and the UI sound concept in [MIDNIGHT_PAPER_AND_INK](../ux/MIDNIGHT_PAPER_AND_INK.md) §13.

## 1. Identity: "toy-box after dark"

The game should sound like a collectible-figure neighbourhood at night: wood, paper, candle, glass and soft bells, played warm and close. Its spookiness is playful, the way a kids' Halloween special is.

- **Palette:**
  - Plucked and bowed strings (pizzicato, a little detuned).
  - Celesta and music box.
  - Wooden percussion: blocks, ratchets, creaky floorboards.
  - Low clarinet and bassoon.
  - Theremin or musical saw as the "spooky" colour, used sparingly.
  - Soft choir "ooh"s.
- **Never:**
  - Jump scares or screams.
  - Realistic gore or bone-crunch.
  - Distorted horror drones.
  - Generic royalty-free "spooky" packs.
  - Trap or EDM drops.
  - Harsh high-frequency stingers that are tiring on phone speakers.
- **Readable on a phone speaker.** Every gameplay cue has energy between 500 Hz and 4 kHz and survives mono.
- **Every meaningful sound has a visual equivalent** (accessibility; [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §7). Audio is never the only signal.

## 2. Mix structure (implemented hooks)

The client already creates four `SoundGroup`s under `SoundService` (`src/client/UI/Session.luau`). Each one's volume is the player's own setting times Master, from `Input/ControlSettings` and saved in the profile.

| Group | Setting (default) | Contents |
|---|---|---|
| Music | MusicVolume (0.8) | Hub theme, match loop, final-30 s layer, results sting |
| SFX | SfxVolume (1.0) | Attacks, impacts, pumpkin events, footsteps, Lit Fuse |
| Ambience | AmbienceVolume (0.8) | Night bed, wind, crickets, lamp hum, distant owl |
| UI | UiVolume (1.0) | Card focus, confirm stamp, claim, MATCH FOUND, coin clinks |

**Priority when everything plays at once:** the pumpkin events, then the local player's attacks, then other players' impacts, then music and ambience. Music ducks by about 4 dB for 0.6 s under a steal or a Lit Fuse burst. Ducking is a PROPOSED value.

## 3. Cue list for the vertical slice

| ID | Cue | Group | Notes |
|---|---|---|---|
| AMB-01 | Crooked Suburb night bed | Ambience | A 60–90 s loop. Crickets, soft wind through trees, a far-off wind chime. No voices. |
| AMB-02 | Hub plaza bed | Ambience | Like AMB-01, warmer: lamp hum, a little fountain or well drip. |
| MUS-01 | Hub theme | Music | 90–120 s loop, ~100 BPM, music box plus pizzicato. Inviting, not tense. |
| MUS-02 | Keep the Pumpkin match loop | Music | 120 s loop with a stem layer added in the final 30 s (MUS-03). Playful chase energy, ~128 BPM. |
| MUS-03 | Final-30 s layer | Music | Adds a ticking woodblock and a low string ostinato over MUS-02. |
| MUS-04 | Results sting | Music | 3–5 s, warm major resolve with celesta; one variant for Top 3. |
| GP-01 | Pumpkin grab | SFX | A soft "thunk" plus a candle "fwoomp", 0.3 s. |
| GP-02 | Steal | SFX | A sharp wooden ratchet plus a whoosh. Must cut through, 0.4 s. |
| GP-03 | Forced drop / pumpkin knocked loose | SFX | A hollow gourd bonk plus a skittering roll. |
| GP-04 | Recovery (snatching a loose pumpkin) | SFX | Like GP-01, brighter. |
| GP-05 | Lit Fuse: fuse lit, then the burst | SFX | A crackling fuse loop over the 9 s timer, rising in pitch. The burst is a big paper-firework pop with sparkle, the loudest SFX in the game (art bible §6). |
| GP-06 | Countdown 3-2-1-GO | SFX/UI | Wood-block ticks and a bell on GO. |
| GP-07 | Out of bounds | SFX | A soft "bloop" and a whoosh back. Never punishing. |
| ATK-01 | Werewolf Pounce | SFX | A growl-breath anticipation, a leap whoosh, a heavy padded landing; the claw rake on contact. |
| ATK-02 | Witch Hex Gust | SFX | A hat-flutter anticipation, a swirling wind spiral, a sparkly chime tail. |
| ATK-03 | Ghost Phase Glide | SFX | A taffy "stretch" squeak, an airy glass whoosh, a soft pop when solid again. |
| ATK-04 | Skeleton Rattle Apart | SFX | A xylophone bone clatter on collapse and a reverse clatter on reassembly. Comedic, never a crunch. |
| CH-01..04 | Footsteps per monster | SFX | Werewolf padded thumps, Witch robe swish, Ghost faint chime (it floats), Skeleton wooden clicks. Quiet, 3D. |
| UI-01..05 | UI set from MIDNIGHT_PAPER_AND_INK §13 | UI | Card shuffle (focus, rate-limited), wood-stamp thump (confirm), candle fwoomp (claim), soft bell (MATCH FOUND), coin clinks scaled by amount (at most 6). |

## 4. Technical targets (PROPOSED)

- **Format:** OGG or MP3 at 44.1 or 48 kHz. SFX mono, so they position in 3D; music and ambience stereo.
- **Loudness:** music and ambience mastered around −18 LUFS integrated; SFX peaks no higher than −3 dBFS. In-game balance is done with the SoundGroups, not by re-mastering.
- **Length:** SFX under 2 s except the fuse loop. Loops are seamless with no click at the boundary.
- **3D:** gameplay SFX are parented to the actor or the pumpkin with rolloff tuned so a 16-player match stays readable. UI, music and ambience are 2D.
- **Variation:** two or three takes for frequent cues (footsteps, grab, impacts), with ±5% pitch randomisation.

## 5. Sourcing and approval rules

- **Original or properly licensed only.** Commissioned work, or a library licence that covers Roblox games. No Toolbox audio of unknown origin.
- **Ownership:** audio used in the group's experience must be uploaded to, or usable by, the group RolaWorks. Uploading needs the developer's approval. Audio uploads may need verification and moderation; nothing is uploaded autonomously.
- **Approval steps:**
  1. Approve this brief.
  2. Approve a short reference playlist per cue family.
  3. Approve the first three delivered cues in game (GP-01, GP-02, GP-05).
  4. Approve the rest.
- **Until approved:** the SoundGroups exist and the settings work, but no sound plays. No placeholder audio ships in a build presented as final.

## 6. Open questions for the developer

1. Do the four monsters have voice reactions (no words), or SFX only? Proposal: SFX only for Early Access.
2. Does each map get its own music, or one match loop with a per-map ambience? Proposal: one loop plus per-map ambience.
3. Is there a budget for a composer, or is it library plus sound design?
