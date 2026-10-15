# SPOOKSIDE TikTok ad — edit notes (2026-10-15)

Not posted anywhere. No TikTok login was used. The user decides when to post.

## Deliverables

| File | What | Length | Format |
|---|---|---|---|
| `SPOOKSIDE_TikTok_Hero_v1.mp4` | A — hero ad | 15.0 s | 1080×1920, 60 fps, H.264 + AAC stereo |
| `SPOOKSIDE_TikTok_Hook_v1.mp4` | B — hard hook cut | 7.8 s | 1080×1920, 60 fps, H.264 + AAC stereo |
| `SPOOKSIDE_TikTok_Cover.png` | Vertical cover | — | 1080×1920 PNG |
| `TikTok_Copy.md` | Captions, hashtags, CTA | — | — |
| `source/` | Rebuild kit: `edit.py` (Blender VSE timeline), `lettering_ad.mjs` (the ad's words in SPOOKSIDE lettering), the lettering PNGs, `shade.png` | — | — |

C (progression cut) was not made. The only progression footage (`docs/recordings/2026-10-15/`
FirstKnock_StarterChoice, Level2-4Unlock, YardOverview, Graduation_Live) is Studio captures with the
editor panels in frame, from builds before the Top 3 stage was lit. Capturing it fresh needs an
account that has not graduated yet, to replay The First Knock and the Yard live. Do that before
the next ad pass.

## Structure

**Hero (15.0 s)**

| Time | Shot | Text | Sound |
|---|---|---|---|
| 0.0–1.9 | The Witch holds a lit pumpkin under the plaza shrine (HUD fuse "POP!"); it bursts at 0.85 s and throws her | KEEP IT · IF YOU CAN | Lit Fuse stage 2 → Lit Fuse burst |
| 1.9–2.9 | The pumpkin back on its shrine, glowing | — | Pumpkin appear |
| 2.9–4.7 | She grabs it; it lands on her head, the score climbs | HOLD IT · TO SCORE | Carry start |
| 4.6 | Ink wipe (the game's `wipe_ink` texture) | — | Ink press |
| 4.7–7.5 | Monster Select previews: Werewolf, Ghost, Skeleton, Witch | PICK YOUR · MONSTER | UI select ×4 |
| 7.4 | Ink wipe | — | — |
| 7.5–9.1 | The live rewards sheet: Witch Mastery, "CANDLE 2 LIT" | LIGHT YOUR · CANDLES | Reward unlock |
| 9.1–10.6 | The night town: the map intro's clock tower and moon, then the plaza card "THE CROOKED SUBURB" | — | Bell toll |
| 10.6–12.4 | Top Keepers: the Witch rises onto plinth 1 on the lit stage | — | Bell stinger |
| 12.4–15.0 | End card over the stage | SPOOKSIDE · PRIVATE TESTING · SOON | Reward unlock |

**Hook (7.8 s):** grab (pumpkin lands at 0.2 s) → burst (~1.6 s) → the four monsters at 0.45 s each →
Top Keepers → end card. Text: STEAL THE · PUMPKIN, then SPOOKSIDE · PRIVATE TESTING · SOON.

## Sources

All gameplay is real SPOOKSIDE on the published private builds (no concept art, no renders):

- **New footage** captured for the ad: `C:/Users/rolaa/Videos/2026-10-15 09-47-22.mp4`. A live
  Roblox Player session on the private dev universe (published ade099a): Monster Select, the run,
  the grabs, two Lit Fuse bursts, the lit Top 3 stage. No dev commands were used during the capture.
- `C:/Users/rolaa/Videos/2026-10-15 07-43-44.mp4`: live round earlier this morning (the "CANDLE 2
  LIT" rewards moment).
- `docs/recordings/2026-10-15/MonsterSelect.mp4`: the Ghost preview and the map intro.

The raw recordings stay local (55–110 MB each) and are not committed.

**Framing:** recordings are 1920×1080 (OBS output of the 2560×1440 display). Each shot is a 9:16
crop chosen per shot (the Witch and pumpkin, the monster preview on the left, the stage centre),
scaled to 1080×1920 (about 1.8×, so slightly soft). The crops also leave out what should not be
in an ad: the Roblox "Ready to playtest?" notice, the DEV place banner, the session window on the
right, the computer-use frame edge, and the mouse cursor. A bottom ink shade over the Top 3 shots
hides the podium ribbon's account name.

**Text:** SPOOKSIDE's own display lettering (`tools/ui-art/lettering.mjs` letterforms, the same
hand-cut capitals as the uploaded logo), generated for the ad's words with paper and candle faces.
Every beat is 1–3 words, stamped in (overshoot and settle), placed in the lower-middle band clear of
TikTok's top bar, the right-side buttons and the caption area.

**Transitions:** hard cuts, two ink sweeps (the game's `wipe_ink.png`) and slow push-ins. No
generic transitions, glitches, speed lines or white flashes.

## Audio

- Only project sounds: `assets/audio/review/` (seeded synthesis from the project's own generator,
  no samples). The recordings' own audio (Roblox default character sounds and desktop audio) is
  not used.
- No music: the project has no approved music track. The cuts work silent and under any sound the
  user picks in TikTok (nothing depends on narration or lyrics).
- **No human has listened to these sounds yet** (see `docs/audio/AUDIO_REVIEW_2026-10-15.md`).
  The mix keeps them at moderate levels. Before posting, play the hero once with sound, or mute the
  original audio and use a TikTok sound.

## Review passes

Each version was reviewed frame by frame (sheets every 0.25–0.34 s), as a scroller would see it.

- **v1 → v2:** the hook had ~1.4 s of near-stillness before the burst (moved so it pops at 0.85 s).
  A carry shot had a pink foreground blur, and its second burst repeated the hook (both cut). The
  candle beat ran long (2.1 → 1.6 s). The Top 3 opened on an empty plinth for ~1.2 s (now starts as
  she rises). Added the night-town identity shot.
- **v2 → v3:** "HOLD IT TO SCORE" lingered over the monster shots. The end card ran past the podium
  footage into a dark frame. The hook cut opened on two near-identical holding shots; it now opens
  on the grab.
- **v3 → v4:** the bottom shade sat above the end-card lettering, dimming it; it now sits below.
  Cover reframed: no HUD, pumpkin not clipped, wordmark in the lower band.

## Honesty check

Everything shown exists in the build: Keep the Pumpkin (holding scores), the Lit Fuse burst, the
four launch monsters, Mastery candles, the Crooked Suburb, the Top Keepers stage. Nothing implies
modes, monsters, cosmetics, a Battle Pass or a public launch. The CTA is PRIVATE TESTING SOON.

## Still visible / known softness

- The in-game HUD (score, timer, "You have it" pill, hint banner) is part of the gameplay shots. It
  explains the rule, so it stays.
- The candle row on the rewards sheet is small at phone size.
- The upscaled 1080p capture is slightly soft. A 1440p OBS output would be sharper next time.
- The Mastery card on the rewards sheet is TEMP art (`masteryDoor: FINAL_ART_REQUIRED`); it is
  small in frame.
