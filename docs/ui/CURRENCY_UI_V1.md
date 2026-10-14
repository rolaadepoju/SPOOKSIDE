# Currency UI V1

**WIP, NOT APPROVED.** Coins, presented as a game-first, economy-second element. Previews: coin in [ICONS](previews/ICONS.jpg), chips in [COMP-B](previews/COMP-B.jpg), Hub in [HUB-01](previews/HUB-01.jpg).

## Coin identity

A **copper coin with a patina face and a crescent punched in**: copper rim `#D08A45`, patina face `#7CC9AE`, dark crescent `#6B3A17`, ink outline. Deliberately not gold: gold collides with the candle CTA and reads simulator. Fallback if playtesters don't read it as money at a glance: warm brass with the same crescent.

## Where it shows

| Surface | Form |
|---|---|
| Hub | small night chip top-right (≈ 140×44). Never in the profile chip, never large |
| Results | Coins reward tile + count-up |
| Hub return after earning | chip stamps "+120" and counts up once |
| Shop (future) | price tags; balance chip in the shop header |
| Match HUD | never |
| First Haunt | hidden (only Level 5 matters there) |

## States

| State | Look |
|---|---|
| Balance | coin + tabular number; abbreviate only above 99,999 ("120K") |
| Earn | candle "+120" stamp beside the chip, count-up, one squash |
| Spend | "−400" in moon text, never red (spending isn't failure) |
| Insufficient | price tag stays; rose-ink line "Need 420 more Coins" |
| Purchase confirmation | the confirmation modal shows balance before → after |
| Note | ink-note tooltip "Save Coins for attacks and style, coming soon." while nothing is spendable |
