# Challenge UI V1

**WIP, NOT APPROVED.** Daily and weekly challenges as **tickets with a stub**. Previews: [RW-01](previews/RW-01.jpg), challenge cards in [COMP-B](previews/COMP-B.jpg).

## Card anatomy

Stub (left): period seal (flame = Daily, moon = Weekly, future event category gets its own seal) · perforation · objective in one line + scope tag (monster face/icon for monster-specific, mode icon for mode-specific) · progress tube with "35 / 60" · reward (Coins or XP, from the server) · Claim when complete.

## States

| State | Look |
|---|---|
| Active | raised paper, blue progress |
| Progress | same; tube fills, number updates |
| Complete | candle-full tube + candle **Claim** button (soft pulse ≤ 1 Hz) |
| Claimed | moss "Claimed" stamp replaces the reward |
| Expired | paper-shade, title struck, "Expired" |
| Monster-specific | monster attack icon + name next to the title ("Werewolf only") |
| Mode-specific | mode icon (pumpkin for Keep) next to the title |

Known constraint applied: the forced-drop challenge ("Knock the pumpkin loose 3 times") is **Werewolf-only** today.

## Screen

Rewards → Challenges tab: Daily list with "New ones in 6h 12m", Weekly list with its timer, a "Ready to claim" box with **Claim all**, and an Expired section. Nothing expires during a match. Results show progress as one row, not a tile, unless a challenge completed.
