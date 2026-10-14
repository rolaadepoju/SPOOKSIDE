# Audio private test checklist V1

**Status: PROPOSED, 2026-10-14.** Ask these in the private playtest, once the sounds are wired in per [AUDIO_EVENT_MAP_V1](AUDIO_EVENT_MAP_V1.md). Test on headphones and on a phone speaker. Record what testers say before you explain anything.

## Before the playtest (developer, by ear)

Listen to `audio/previews/SPK_REEL_00_LISTEN_FIRST.mp3`, then the category reels. [REEL_CUES](../../audio/previews/REEL_CUES.md) has a timestamp for every cue. For each sound, decide `KEEP`, `REVISE` or `REJECT` and note it in the manifest's `review` field. In particular, judge:

- [ ] The five `REVISE` sounds: UI_Warning, KEEP_Carry_Loop_Subtle, KEEP_HeavyThrow_Charge, KEEP_LitFuse_Stage3 and MON_Ghost_Phase_Loop. Each one's concern is written in its manifest notes.
- [ ] Whether the Ink Snap family (press → select → Ready → level up) reads as one family.
- [ ] Whether the TEMP placeholders are good enough to playtest with, or are distracting.

## Questions for testers

1. **Lit Fuse:** without the HUD, can you tell the pumpkin is getting more unstable? When did you notice? Was Stage 3 tense or annoying?
2. **Throws:** with your eyes closed, can you tell a quick throw from a heavy one? Did you hear the "armed" click while charging?
3. **Score ticks:** after a full match, did the carrier's ticks, the HUD count-up or the coins get annoying?
4. **Attacks by ear:** play each attack sound alone. Can you name the monster (Werewolf, Witch, Ghost, Skeleton)?
5. **Steals:** did you notice when someone stole the pumpkin, even off-screen?
6. **The Hub after 10 minutes:** does the ambience get annoying, or did you stop noticing it? Did anything repeat obviously?
7. **Top 3:** did first place feel clearly bigger than second and third, without sounding like a slot machine?
8. **Comfort:** was anything too loud, too sharp, too bassy, or tiring on headphones? Did anything get lost on a phone speaker?

## Pass bar

- Most testers notice the fuse escalation by Stage 2.
- 3 of 4 attacks are identified by ear.
- Nobody calls the Hub ambience or the score ticks annoying.
- No sound is called painful.

Anything below the bar goes back to `REVISE`. Muted play must still work: every cue has a visual equivalent.
