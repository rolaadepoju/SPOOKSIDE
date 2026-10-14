# Locker and collection UI V1

**WIP, NOT APPROVED.** The Locker is a **paper book**: category ribbons on its left edge, a monster switcher, an item grid and a preview doorway. Preview: [LK-01](previews/LK-01.jpg).

## Categories

Monsters · Skins · Attacks · Titles · Stamps · Banners. Future categories (Eyelights, emotes, victory poses) add a ribbon only when they exist; a ribbon never opens an empty book.

## Item states

| State | Look |
|---|---|
| Default | the free starting item; no badge |
| Owned | moss "Owned" stamp |
| Equipped | candle "Equipped" stamp; also the preview's button reads "Equipped" |
| Locked (Mastery) | art visible, desaturated, padlock + "Mastery 7" + progress in the preview |
| Locked (Level) | padlock + "Level 10" |
| Coin purchase eligible | candle price tag with the coin (framework only; prices TBD) |
| Coming soon | carved-eyes veil + "Coming soon" (max one per category) |
| New | teal "New" stamp; clears on focus |

## No rarity

No Common/Rare/Epic/Legendary. Skins carry a **craft class** label: Default · Finish · Costume · Remake · Heirloom ([MONSTER_SKIN_CONCEPTS](../content/MONSTER_SKIN_CONCEPTS.md)). The label is a small ink tag in the preview, the same colour for every class: it describes how much work went into the item, not how lucky you were.

## Copy rules

Mastery items say how they're earned and "Earned through Mastery. Not for sale." Shop items never say "limited" or show countdowns.
