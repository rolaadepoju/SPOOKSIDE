# Retention and progression presentation audit (2026-10-15)

This audit checks what a player sees that gives them a reason to come back, and checks that none of it is predatory. It was done from source and from the live and Studio runs of 2026-10-15. Systems are not changed here; that is a separate decision.

## What exists and how it is presented

| System | Rule (source) | Presented where | Verdict |
|---|---|---|---|
| Account level | XP from matches. Level 2 / 3 pick a monster, 4 unlocks, 5 graduates to the Hub. | Postmatch progress band (level hex, XP tube, this match's XP), the Level stamp, the unlock choice screen | Clear at the moment it happens |
| Locked monsters | Unlock by level | Monster Select and Locker: "Unlocks at Level N" | Clear |
| Mastery | Per-monster XP; 10 candles on the Candle Moon shrine | Postmatch band candle row, 3D ignition moment, Locker shrine, Profile book Candles page | Strong. Candles carry no gameplay reward (`MasteryView.nextReward` is always nil). That is intended: Mastery is pride, not power. |
| Daily reward | Claim-next sequence of modest Coins/XP; **a missed day never resets** (`Meta/DailyRewards`, LOCKED) | Hub Rewards book tile, "Back tomorrow" | Non-predatory |
| Playtime | 4 milestones a day; value per minute falls and stops at 90 min (`MetaRewardConfig`) | Hub Rewards book | Non-predatory: a long session is never paid more than a normal one |
| Challenges | Easy / normal / hard daily, weekly | Hub | Fine. They expire with their period, but missing one costs nothing. |
| Store | Cosmetic-only prototype, flag off, no purchase path | Not visible | Not live |

**Not present, on purpose:** loss-on-miss streaks, countdown FOMO offers, loot boxes, energy/stamina, paid XP boosts, pay-to-win.

## Gaps (presentation only)

1. **The next goal is not shown after a match.** The progress band shows XP into the current level. It does not say what the next level gives, for example "Level 3: choose your next monster". In the Yard (levels 1–4) this is the strongest reason to play one more round. **Do next:** add a one-line "NEXT" note under the level hex from `RosterView` unlock levels. Pure view-model change plus band text; cheap.
2. **Mastery has no "next candle" distance.** The band warms the candle row, but there is no "N more rounds" or numeric progress to the next candle. A small fill on the next unlit candle would do. Avoid adding a number that turns it into a grind meter.
3. **The Hub Rewards book is easy to miss.** Claimable daily or playtime rewards have no badge on the Hub nav. A small ink dot on the Rewards book while something is claimable is enough; no pop-up.
4. **Graduation lands well** ("THE TOWN IS WAITING" → Hub). After it, the Hub gives no first-visit pointer to Casual or Ranked beyond the Gate Ticket. Watch this in the supervised test (SUPERVISED_PLAYTEST_KIT question 5).

None of these is a P0 or P1. Item 1 is the highest-value change for the private test.
