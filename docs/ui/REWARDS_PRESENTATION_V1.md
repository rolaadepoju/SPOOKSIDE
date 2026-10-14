# Rewards presentation V1

**WIP, NOT APPROVED.** How SPOOKSIDE shows what you earned. Previews: [PM-30](previews/PM-30.jpg), [M-PM30](previews/M-PM30.jpg), reward cards in [COMP-B](previews/COMP-B.jpg).

## Principles

1. **Only what the server granted.** The client never predicts or rounds up a reward. If a reward type isn't granted by the runtime, its card does not exist.
2. **Satisfying, not extracting.** Count-ups, stamps and one candle light; no rarity fireworks, no loot-box language, no "claim" spam, no fake urgency, no casino sounds.
3. **Fast.** Each step ≤ 0.8 s, the whole sequence ≤ 4 s, and any press finishes everything instantly.
4. **Open.** Every reward is visible before you earn it (Mastery shelf, challenge cards); nothing is a mystery box.

## Order on the results sheet

XP counts up → Level stamp (if any) → Coins → Mastery bar fills and candle lights (if a level was reached) → challenge ticks → unlocks (Title, Stamp, Banner, Finish, attack eligibility) as New tiles.

## Reward types

| Reward | Tile art | Amount line | Extra |
|---|---|---|---|
| XP | lantern (`xpart`) | +180 | Level bar under the tiles; overflow fills, stamps LEVEL n, restarts from the remainder |
| Coins | coin (`coinart`) | +120 | Coin chip stamps "+120" when the Hub returns |
| Level up | stamp "Level 8" on the XP tile | n/a | Medium toast in the Hub if missed |
| Mastery progress | candles | +180 Werewolf Mastery | bar in candle colour with numbers |
| Mastery level up | candle lights on the tile | Mastery 5 | names the reward: "Signature emote" |
| Challenge progress | challenge ticket row | 47 / 60 | no tile unless completed |
| Challenge complete | flame seal | Claim | one press; Claim all on the Challenges screen |
| Cosmetic unlocked | the item's art | name | New stamp; Equip shortcut |
| Attack eligibility | attack icon + signal stripe | Eligible | "New attack slot", never "more power" |
| Title / Stamp / Banner | ink label / round stamp / banner swatch | Unlocked | New stamp |
| Multiple rewards | tiles in one row, max 5 | n/a | 6+ collapses into "+3 more" opening a list |

## Level and XP

Level is a hex ink badge with a candle outline (Hub profile chip, results, profile). XP is Moon Blue. Level never dominates a screen: on the Hub it's a 30 px badge. Max level state (if one exists later): the bar is replaced by a candle-bright "Maxed" stamp.
