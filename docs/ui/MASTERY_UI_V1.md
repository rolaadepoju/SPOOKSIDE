# Mastery UI V1

**WIP, NOT APPROVED.** Monster Mastery as **ten candles on a crooked shelf**. Preview: [MS-01](previews/MS-01.jpg); compact candles in [LS-01](previews/LS-01.jpg), [PF-01](previews/PF-01.jpg), [PM-30](previews/PM-30.jpg).

Reward structure is the content plan's, not invented here ([MASTERY_REWARD_PLAN](../content/MASTERY_REWARD_PLAN.md) §3): M2 Title · M3 Banner · M4 attack eligibility + stamp · M5 signature emote · M6 attack eligibility + title · M7 Mastery Finish · M8 attack eligibility + victory pose · M9 eyelight pattern (needs the Eyelight approval; fallback a second banner) · M10 Inkwork skin + epithet + gilded stamp. **No Coins.** Attack eligibility is a sidegrade slot, never power.

## The metaphor

Each level is a candle on a crooked wooden shelf. Lit candles are levels reached; the current one burns brightest; unlit ones show their wick. M7, M9 and M10 candles are taller (the big moments). M10 is carved with Inkwork hatching. Under each candle: M number, reward icon, one-line reward name. Not a horizontal battle-pass bar.

## Surfaces

| Where | Form |
|---|---|
| Monster Mastery page | full shelf + "Next candle" card + other monsters' compact candles |
| Monster select | compact 10-candle row + "Mastery 4 · Next: signature emote at 5" |
| Results | Mastery bar (candle colour) with numbers; candle lights on level up |
| Profile | one row per monster with its candles |
| Locker | requirement line on Mastery items: "Reach Werewolf Mastery 7" + bar |

## States

Unlit · Lit · Current (brightest + glow) · Milestone (taller) · Completed track (all lit, M10 Inkwork candle gilded, "The Hunchback Hunter" epithet shown) · Locked reward preview (art visible, padlock + "Mastery 7").

## Moments

- **Mastery level up:** candle lights (400 ms), reward name stamps, Medium toast if it happened mid-session.
- **M7 Finish / M9 eyelight:** preview of the monster with the new look in the reward tile.
- **M10:** the one longer celebration (≤ 6 s, skippable): all ten candles flare in sequence, the Inkwork skin reveals in the doorway, epithet stamps. Reduced Motion: shown lit, no sequence.
